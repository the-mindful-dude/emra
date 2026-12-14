# ADR 0006: Workload adapters as the application integration boundary

- **Status:** Accepted
- **Date:** 2026-12-14
- **Scope:** Workload definition, planning, execution, collection, and application integrations

## Context

EMRA is intended to manage resources for multiple workload categories: AI inference, 3D rendering, software builds, media processing, data transformation, simulations, and future integrations.

These applications do not expose the same execution model. Some jobs divide naturally into independent units, some require a specialized distributed runtime, and others cannot use remote compute without changes to the application itself.

A general scheduler cannot safely infer how to split an arbitrary program. The application or workload must provide semantics for partitioning, input preparation, execution requirements, output collection, and failure recovery.

## Decision

Use a **workload adapter architecture**. The core platform manages devices, resource capacity, job state, task placement, transfer, and observability. An adapter describes how a particular workload is prepared, partitioned, executed, validated, and reassembled.

The adapter is the boundary between application-specific knowledge and the generic resource-management platform.

An adapter may be built into the platform, shipped as a separately versioned integration, or provided by a third party through a documented SDK. The initial implementation should prefer a small set of trusted, in-process or separately sandboxed adapters over a broad plugin system with unrestricted privileges.

## Workload lifecycle

A compatible workload follows a defined lifecycle:

1. **Inspect:** identify the application and inputs; validate the project and dependencies.
2. **Plan:** produce an execution plan describing tasks, dependencies, required capabilities, resource budgets, and output locations.
3. **Stage:** make required inputs available to selected workers, using the artifact cache and transfer system.
4. **Dispatch:** assign eligible tasks to workers and record the assignment.
5. **Execute:** run each task within its permitted runtime and resource limits.
6. **Collect:** receive outputs and execution metadata.
7. **Validate:** verify output content and task completion status.
8. **Assemble:** combine task outputs into the workload's final result.
9. **Finalize:** record artifacts, clean temporary data according to retention policy, and close the job.

The adapter must define what is safe to retry. A non-idempotent task must not be blindly repeated after an ambiguous disconnect.

## Adapter contract

The exact Rust trait and wire manifest will be refined with the first implementation, but every adapter must express these responsibilities:

| Responsibility | Expected behavior |
|---|---|
| Identify | Determine whether the requested workload is supported |
| Validate | Reject invalid, incomplete, or incompatible inputs |
| Requirements | Describe OS, architecture, runtime, CPU, memory, accelerator, storage, and network needs |
| Plan | Generate bounded tasks and dependency relationships |
| Stage inputs | Declare required files and data, including hashes where applicable |
| Execute | Invoke only the declared runtime operation with explicit arguments |
| Collect | Return output artifacts, exit status, logs, and usage metadata |
| Validate output | Check result integrity and workload-specific correctness |
| Recover | Define retry, checkpoint, resume, and cancellation behavior |

An adapter must not assume all workers are homogeneous or that all input files are already present on every device.

## Workload manifest

Workload metadata should be declarative and versioned. At minimum, a manifest should identify:

- Adapter identifier and version.
- Workload type and schema version.
- Required operating systems and CPU architectures.
- Required execution runtime and runtime version.
- Minimum and preferred memory.
- CPU/GPU/NPU capability requirements.
- Input and output artifact declarations.
- Task parallelism and dependency rules.
- Whether tasks are deterministic and idempotent.
- Retry, timeout, checkpoint, and cancellation behavior.
- Security capabilities and filesystem/network access.
- Resource limits and user policy compatibility.

A manifest is a description, not an authorization grant. The coordinator validates it against policy, and workers enforce their own accepted limits.

## Workload classes

The platform should distinguish at least three execution classes.

### Independent-task distribution

The adapter divides a job into tasks that can run independently or with limited dependencies. Examples include rendering separate animation frames, processing independent media segments, generating embeddings for document batches, or compiling independent build actions.

This is the first class to implement because each worker can complete a task without synchronizing with every other worker at each computational step.

### Application-specific distributed execution

Some workloads need a specialized distributed runtime or integration. A build system may use remote execution and caching semantics; a renderer may have an established render-farm protocol; a simulation may expose a partitioned execution interface.

The adapter integrates with those semantics instead of trying to imitate them generically.

### Partitioned single-workload execution

Some workloads divide one logical computation across multiple workers, such as model-layer placement or tensor parallelism. These require explicit partitioning, synchronization, communication, and failure behavior. They are later-stage capabilities and must be justified by benchmarks.

## Examples and limitations

### 3D rendering

A Blender adapter could initially distribute animation frames where the project, Blender version, renderer, assets, plugins, and output format are compatible. A tile-based single-frame render is a more demanding integration and should be implemented only when the renderer workflow supports it.

Android phones should not be advertised as standard Blender workers unless a supported Blender runtime and rendering backend actually exist for the device. They may still contribute to other compatible tasks in the same project.

### Software builds

Build distribution must respect the build system's action graph, toolchain identity, environment inputs, caches, and reproducibility requirements. A remote compiler is not interchangeable with a generic shell command. Build adapters should integrate with supported systems such as Bazel remote execution or compiler-distribution tools, and must not claim every project can be distributed without build-system support.

### Games

EMRA cannot generically make an existing game use the CPUs or GPUs of nearby phones. Interactive games are often latency-sensitive and tightly coupled to their simulation and rendering pipelines. Remote game streaming moves execution to another capable host; it does not distribute the game's computation across the viewing device.

A game or engine may expose a supported distributed simulation or rendering API, but that is an application-specific integration.

### AI and machine learning

Independent inference requests, embeddings, evaluation batches, and other independent tasks are natural early integrations. Splitting a single model across devices requires a model-aware runtime and may be slowed by network communication. Model partitioning is not implied by the generic adapter contract.

### WebAssembly

WebAssembly/WASI may be offered as one portable task runtime for workloads compiled for the target WASI environment. It is not a universal wrapper for arbitrary desktop applications, GPU workloads, or native software. Runtime capabilities, syscalls, filesystem access, threading, and accelerator access must be declared and tested.

## Execution security

A workload adapter is not permission to execute arbitrary code without controls. The design should include:

- Explicit capabilities for filesystem access, network access, device access, and subprocess creation.
- Per-job working directories and quotas.
- Input validation and path traversal protection.
- Resource limits where the operating system supports them.
- A clear distinction between trusted built-in adapters and third-party adapters.
- Cancellation and cleanup behavior.
- Audit records for dispatched work and worker results.

Process isolation, containers, namespaces, job objects, sandbox runtimes, or WASM isolation may be used where supported. No single sandbox mechanism is assumed to exist on every platform.

## Consequences

### Benefits

- One coordinator and scheduler can support different application categories.
- Application-specific partitioning is explicit and testable.
- The core is not polluted with renderer-, compiler-, or model-specific assumptions.
- New integrations can be added without redesigning device management.
- The platform can accurately communicate which workloads and workers are compatible.

### Costs and constraints

- Each workload category needs an adapter and compatibility testing.
- Some applications cannot be distributed without upstream support or a specialized integration.
- Input staging and output validation add implementation work.
- Adapter security and version compatibility require governance.
- Some forms of partitioned execution may deliver no speed advantage on ordinary Wi-Fi.

## Alternatives considered

- **Generic remote shell:** rejected as the universal job model. A shell command does not describe safe partitioning, resource needs, portability, idempotency, input staging, output validation, or recovery.
- **One adapter per application with no shared contract:** rejected because it duplicates scheduling, transfer, resource policy, progress reporting, and cancellation behavior.
- **Universal process migration:** rejected as the baseline. Moving an arbitrary running process between heterogeneous operating systems and CPU architectures is not a practical general-purpose assumption.

## Revisit when

Revise the adapter contract after implementing the first two real integrations and measuring which lifecycle hooks are truly common. Do not generalize the interface before real workloads validate it.

## References

- [Bazel Remote Execution API](https://github.com/bazelbuild/remote-apis)
- [Blender Flamenco](https://flamenco.blender.org/)
- [WebAssembly System Interface](https://wasi.dev/)
