# ADR 0007: Policy-based resource allocation

- **Status:** Accepted
- **Date:** 2026-12-14
- **Scope:** Resource telemetry, worker eligibility, scheduling, user performance controls, and safety limits

## Context

EMRA coordinates separate devices with different processors, memory capacities, accelerators, operating systems, network links, battery states, and thermal limits. A count of connected devices or their installed RAM is not a useful measure of available cluster capacity.

The product also needs an understandable performance control. Users should be able to choose whether EMRA behaves conservatively, balances work with normal device use, or uses more of the resources they have made available.

A single slider cannot directly change hardware clock speeds, turn remote memory into local RAM, or guarantee a linear increase in throughput. It must instead control a documented resource policy that the scheduler can enforce.

## Decision

Use a **policy-based allocator** with two levels of control:

1. A cluster-wide performance preference that sets the default resource budget and scheduling aggressiveness.
2. Per-device participation policies that determine when an individual device is eligible to receive work and what limits it must observe.

Hard safety and compatibility constraints always override user-selected throughput preferences.

## Resource model

Each worker reports a capability and availability snapshot. Values should distinguish physical capacity, currently available capacity, configured contribution limits, and measurements that are unavailable.

The model may include:

| Resource | Scheduling use |
|---|---|
| CPU architecture and features | Workload compatibility |
| CPU core/thread capacity | Parallel task limits |
| CPU utilization or load | Current contention estimate |
| Available memory | Memory feasibility and reservation |
| Memory pressure | Admission and throttling signal |
| GPU/NPU backend and limits | Accelerator compatibility |
| Accelerator memory | Device-local memory feasibility |
| Storage capacity and throughput | Staging and temporary-output constraints |
| Network latency and throughput | Transfer cost and communication feasibility |
| Battery and charging state | Mobile participation policy |
| Thermal status | Hard pause or reduced admission |
| Worker availability | Whether the worker accepts new tasks |

Telemetry is time-sensitive. The scheduler must use freshness timestamps and avoid treating stale or missing values as current zero-load measurements.

## Memory is node-local

Memory on different machines is not one transparent shared-memory pool. A worker's RAM is directly available only to processes on that worker. Remote memory must be accessed through network operations, with latency, bandwidth, serialization, failure, and consistency costs.

EMRA should therefore:

- Reserve memory per worker and per task.
- Keep a safety margin for the operating system and the worker agent.
- Avoid scheduling a task if its estimated working set exceeds the worker's admitted budget.
- Stream or stage large data where the workload permits.
- Cache artifacts on local storage instead of keeping every input in RAM.
- Report cluster memory as aggregate capacity metadata, not as memory that a local process can allocate transparently.

Model sharding or other distributed-memory techniques may use remote device memory through a compatible execution runtime. That is a specialized workload capability, not a general-purpose RAM extension.

## Performance control

The global performance preference represents how aggressively EMRA may use resources the user has already made available. Suggested profiles are:

| Profile | Intent |
|---|---|
| Efficiency | Keep device impact low; favor idle or charging workers and limited concurrency |
| Balanced | Use suitable available resources while preserving configured headroom |
| Throughput | Increase concurrency and use more eligible resources within hard constraints |

A slider may be used as a continuous input to these policies, but the displayed value is not a promise of a specific CPU percentage, clock speed, or percentage increase in completion speed.

The policy should translate the user preference into enforceable controls such as:

- Maximum concurrent tasks per worker.
- CPU thread or process limits where supported.
- Memory reservation ceilings.
- Accelerator utilization policy where the backend exposes controls.
- Network transfer concurrency and bandwidth caps.
- Queue priority and admission rules.
- Worker participation eligibility.
- Background versus foreground workload preference.

The UI should explain that actual results depend on the workload, connected devices, local network, runtime, and operating-system restrictions.

## Per-device policy

Users should be able to control participation at device level. Initial policies should include:

- **Disabled:** do not accept work.
- **Manual session:** participate only after an explicit start.
- **While charging:** accept work only while charging.
- **Battery threshold:** stop accepting new work below a user-defined threshold.
- **Foreground-only:** accept work while the client is visibly active.
- **Available where permitted:** continue under the relevant operating-system background-service rules.

The policy must be visible on the device and in the coordinator. A device can decline a task if conditions have changed since its last telemetry report.

## Scheduling process

The scheduler should use a staged process rather than a single opaque score.

### 1. Validate the workload

Read the adapter's requirements, dependencies, input sizes, resource estimate, retry contract, and security capabilities. Reject invalid or unsupported manifests before assigning work.

### 2. Filter ineligible workers

Remove workers that lack the required operating system, architecture, runtime, memory headroom, accelerator, storage, authorization, or policy permission.

### 3. Estimate placement cost

For each eligible worker, estimate execution cost using measured benchmarks where available, recent queue depth, resource contention, network transfer cost, input-cache locality, and expected output size.

### 4. Apply user and device policies

Enforce task priorities, resource budgets, charging requirements, battery thresholds, thermal limits, memory reserves, and concurrency caps.

### 5. Assign work and observe

Dispatch a bounded amount of work, monitor progress and resource telemetry, and apply backpressure when a worker is saturated or its conditions deteriorate.

### 6. Adapt safely

Stop assigning new tasks to a degraded or disconnected worker. Retry or reassign only tasks whose adapter contract permits it. Avoid moving large in-progress state unless the workload supports checkpointing or migration.

## Placement objectives

The scheduler should balance several objectives:

- **Feasibility:** the task must fit and be executable.
- **Completion time:** use measured worker performance rather than core count alone.
- **Data locality:** avoid transferring inputs unnecessarily.
- **Network cost:** account for latency, throughput, and communication frequency.
- **Fairness:** avoid permanently starving slower workers or lower-priority jobs.
- **Responsiveness:** preserve resources according to the user's policy.
- **Device health:** respect thermal, battery, and memory-pressure signals.
- **Reliability:** favor workers with suitable availability history where the workload warrants it.

Equal distribution is not the default. A fast desktop and an older phone should not automatically receive the same number of tasks. The scheduler should allocate according to measured capability and current conditions.

## Workload classes and allocation strategy

The first scheduling implementation should focus on independent tasks and bounded batches. This provides useful concurrency without requiring frequent synchronization between devices.

Partitioned single-workload execution, such as model-layer placement or tensor parallelism, requires a separate cost model because communication occurs during computation. It should be enabled only for adapters and runtimes that can model these costs and demonstrate a benefit.

## Safety and resource isolation

- User-selected Throughput mode cannot override OS thermal protections.
- A worker must retain memory and CPU headroom for its own operating system and user-facing services.
- The coordinator must limit task concurrency, payload size, queue length, and resource reservations.
- Thermal and battery signals can stop new task admission even while existing tasks are winding down.
- The worker must be able to pause or leave the cluster without losing unrelated device state.
- Resource estimates should be calibrated using benchmarks and observed execution, not treated as exact predictions.

## Consequences

### Benefits

- A consistent performance control can work across different device types.
- Users retain control over participation and impact.
- The scheduler can make decisions based on current capability rather than raw hardware specifications.
- Hard safety limits remain effective regardless of performance preference.
- The design supports both batch distribution and specialized partitioned execution.

### Costs and constraints

- Resource telemetry is platform-specific and may be approximate.
- Performance estimates require benchmarks and refinement.
- Network and storage costs can dominate small or communication-heavy tasks.
- Thermal and battery behavior differs among device vendors.
- A single global speed value cannot guarantee comparable behavior across different workloads.

## Alternatives considered

- **Sum all RAM and present it as one pool:** rejected because it misrepresents remote memory as locally addressable memory and hides latency, transport, and failure boundaries.
- **Equal workload distribution:** rejected as a default because workers differ in capability, current load, and network conditions.
- **Fixed CPU percentage slider:** rejected as the universal model. CPU controls are not equally available across operating systems and do not capture memory, GPU, network, thermal, or workload bottlenecks.
- **Always maximize utilization:** rejected because it conflicts with mobile battery life, thermal limits, user responsiveness, and user control.

## Revisit when

Revisit scheduler weights and profile mappings after representative workloads have been benchmarked on real Linux, Windows, macOS, and Android devices. Keep the policy contract stable where possible, but adjust its implementation when measurements demonstrate better placement or safer resource use.
