# EMRA

**Elastic Memory and Resource Allocator**

EMRA is a local-first platform for coordinating the computing resources of devices people already own. It is intended to let computers, phones, and tablets contribute suitable work to a shared local computing environment.

The idea is straightforward: useful computing capacity is often idle on one device while another device is busy. EMRA aims to make that spare capacity discoverable, manageable, and available to workloads that can be divided safely and effectively.

<p align="center">
  <img src="docs/assets/workload-distribution.svg" alt="A workload is divided into independent tasks, assigned to suitable devices, and recombined into a result." width="920">
</p>

## What EMRA is

EMRA is intended to be a **general-purpose resource manager for heterogeneous devices**. It is not limited to artificial intelligence, rendering, or one application category.

Connect supported devices over a trusted local network, choose which devices may contribute resources, and run a compatible workload. EMRA coordinates the work, assigns eligible tasks to available devices, monitors execution, and collects the results.

Potential workload categories include:

- **AI and machine learning:** local inference, embeddings, evaluation, and suitable batch workloads.
- **3D and media work:** render-farm tasks, frame processing, and other partitionable jobs.
- **Software development:** supported compilation, testing, and build tasks.
- **Data processing:** independent transformations, indexing, and batch analysis.
- **Simulation and custom workloads:** tasks exposed through an EMRA-compatible integration.

Applications are not automatically distributable simply because they are installed on a computer. A workload must be safely partitionable, remotely executable, or integrated through an appropriate adapter. EMRA provides the common resource-management layer around those integrations.

## How it is intended to work

1. **Install EMRA** on a computer that will coordinate a local cluster.
2. **Connect devices** using the EMRA companion application. QR-based pairing is the intended onboarding experience.
3. **Choose resource policies** for participating devices, including when they may work and how much capacity they may contribute.
4. **Run a compatible workload.** EMRA identifies eligible workers and distributes work according to the workload's requirements and the cluster's current conditions.
5. **Collect the results** on the coordinating computer or return them to the application that initiated the job.

<p align="center">
  <img src="docs/assets/local-first-cluster.svg" alt="A local coordinator manages trusted devices over a local network without requiring an Internet connection." width="920">
</p>

The intended experience is managed through graphical applications. Normal Android setup should not require a terminal, shell, SSH session, or manually installed command-line environment.

## Local-first by design

A local EMRA cluster should work on a private network without requiring an EMRA account, hosted API, cloud database, or Internet connection. The coordinating computer provides the local control point; participating devices communicate with it over the local network.

An optional remote service may be explored in the future, but it is not a prerequisite for local discovery, pairing, resource management, or local workload execution. Local operation must remain useful when Internet access is unavailable.

<p align="center">
  <img src="docs/assets/adaptive-resource-policy.svg" alt="EMRA adjusts workload concurrency to an operator-selected resource policy while respecting device safety limits." width="920">
</p>

## What makes EMRA different

EMRA focuses on the resource-management layer across different kinds of devices and workload types.

- **Local network as the default:** nearby devices cooperate directly; cloud compute is not required.
- **Heterogeneous by design:** phones, tablets, laptops, and desktop computers have different capabilities and constraints. EMRA should schedule work according to those differences rather than treating every device as equivalent.
- **Workload-oriented:** integrations describe how a job can be divided and what each task needs. This is more practical than pretending every application can use a remote CPU or GPU automatically.
- **User-controlled participation:** people decide which devices participate and how much resource capacity they contribute.
- **One management experience:** the long-term goal is to manage multiple workload categories through one coherent local platform instead of requiring a separate cluster manager for every application.
- **Honest about limits:** network latency, memory locality, operating-system restrictions, thermal conditions, and workload dependencies all affect whether distribution is beneficial.

EMRA does not turn the RAM of several phones into ordinary, low-latency system RAM. It coordinates separate machines and their resources. The practical unit of distribution is a workload or task, not a fictitious shared-memory computer.

## EMRA Desktop and EMRA-D

**EMRA Desktop** is the operator-facing Tauri 2 + Next.js + React application for viewing the cluster, connecting devices, managing resource policies, and starting or monitoring workloads. The Tauri host is a thin native shell; it is not the scheduler.

**EMRA-D (EMRA Demon)** is the Rust background service that owns local coordinator state independently of the desktop window. The initial daemon scaffold exposes loopback-only health and status endpoints. Pairing, scheduling, durable job state, worker execution, and LAN transport remain future implementation work.

The companion applications are intended to make joining a cluster straightforward. The Android client is planned as a native application, with a desktop worker mode using the same platform capabilities as the desktop application where practical.

## Project status

EMRA is in early development. This repository now contains a bootstrapped Tauri desktop shell and an initial EMRA-D service process. The daemon's current API is deliberately limited to health and status; it is not yet a production cluster manager. The broader capabilities and workload integrations described here remain project goals, not claims of completed functionality.

The first implementation should prove the local fundamentals: device pairing, secure connectivity, resource reporting, task dispatch, execution, and result collection. More demanding forms of distributed execution will be added only where measurements show that they are useful.

## Development setup

Install or verify repository toolchains from the repository root:

~~~sh
pnpm run deps:install
pnpm run deps:check
~~~

The prerequisite script checks pinned pnpm and Rust versions, Tauri system libraries, Node.js 20.9+ compatibility, and installs the JavaScript workspace dependencies (including the project-local Tauri CLI) when needed.

Run the desktop shell:

~~~sh
pnpm run desktop:dev
~~~

Run the local daemon in a separate terminal:

~~~sh
cargo run -p emra-daemon
~~~

See [repository scripts](tools/scripts/README.md), [desktop application](apps/desktop/README.md), and [EMRA-D](daemon/README.md) for detailed setup and runtime boundaries.

## Repository guide

- [Desktop application](apps/desktop/README.md)
- [EMRA-D Rust daemon](daemon/README.md)
- [Android client](apps/android-client/README.md)
- [Shared React UI](packages/ui/README.md)
- [Typed API client](packages/api-client/README.md)
- [Frontend shared types](packages/shared-types/README.md)
- [Rust crates](crates/README.md)
- [Schemas and protocol definitions](schemas/README.md)

The desktop frontend now uses Next.js static export inside the Tauri shell, and the daemon has an initial executable scaffold. The remaining application and package directories currently contain architecture guidance only; their implementations are intentionally deferred.

## Documentation

- [Architecture overview and decision records](docs/architecture/README.md)
- [Monorepo architecture](docs/architecture/decisions/0001-monorepo-architecture.md)
- [Desktop framework: Tauri 2](docs/architecture/decisions/0002-tauri-desktop-framework.md)
- [Rust core engine and EMRA-D](docs/architecture/decisions/0003-rust-core-engine.md)
- [Android client: Kotlin and Jetpack Compose](docs/architecture/decisions/0004-android-kotlin-compose.md)
- [Local-first networking](docs/architecture/decisions/0005-local-first-networking.md)
- [Workload adapter architecture](docs/architecture/decisions/0006-workload-adapter-architecture.md)
- [Resource allocation model](docs/architecture/decisions/0007-resource-allocation-model.md)

## License

The project is licensed under the [Apache License, Version 2.0](LICENSE). The license applies to this repository's work unless a file or component states otherwise. Third-party libraries, models, assets, and integrations remain subject to their own licenses and terms.

The EMRA name and project marks are not granted for unrestricted use by the software license.
