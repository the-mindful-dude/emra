# ADR 0003: Rust for the core engine and local service

- **Status:** Accepted
- **Date:** 2026-12-14
- **Scope:** Shared domain logic, coordination, scheduling, networking, and desktop worker execution

## Context

EMRA must manage concurrent workloads and devices with different operating systems, memory limits, CPU architectures, accelerators, network conditions, and power constraints. The system needs predictable resource handling, bounded concurrency, reliable cancellation, and careful treatment of untrusted task input.

The core should also be reusable from desktop applications and worker processes without tying domain rules to React, Tauri, or Android UI lifecycles.

Rust is selected as the main systems language because it provides native performance, compile-time memory-safety guarantees for safe Rust, explicit error handling, and mature support for asynchronous I/O and cross-platform compilation.

## Decision

Use Rust for the shared core libraries and the local EMRA-D service.

The Rust workspace will contain independently scoped crates, created when their responsibilities are understood:

| Crate directory | Responsibility |
|---|---|
| crates/core | Domain types, identifiers, validated state transitions, shared rules |
| crates/protocol | Protocol Buffer bindings, codecs, version handling |
| crates/coordinator | Device sessions, job lifecycle, coordinator use cases |
| crates/node | Desktop worker behavior and task execution integration |
| crates/scheduler | Eligibility checks, placement, resource budgets, scheduling policy |
| crates/network | LAN discovery, connection management, transport |
| crates/storage | Durable local state, cache metadata, artifact catalog |
| crates/workload | Workload contracts, planning, orchestration, adapter interfaces |
| crates/platform | OS-specific resource and lifecycle abstractions |

This is a target boundary, not a requirement to create every crate before it has a caller. Keep the initial implementation small and split a crate when the module has a stable responsibility or a distinct dependency boundary.

## EMRA-D (EMRA Demon)

EMRA-D is the local background service. The initial daemon executable is registered in the root Cargo workspace and currently exposes read-only health and status endpoints on loopback. It is an architectural foundation, not a completed coordinator: pairing, persistence, scheduling, workload execution, and LAN transport remain unimplemented. The service is intended to run independently of the desktop window on the coordinating computer.

The target coordinator instance owns the local control plane: paired-device identity, active sessions, job records, resource policy, and scheduling decisions. The current scaffold does not yet implement these capabilities. A worker instance advertises its capabilities and executes only work assigned to it.

The desktop GUI is a client of this service. It may start, stop, or attach to the service through an OS-appropriate mechanism, but cluster state must not exist only in the GUI process. The current process handles Ctrl-C and SIGTERM with graceful HTTP server shutdown. Platform service installation, automatic startup, restart policy, and user-selected startup behavior remain future work.

On Android, the worker is hosted by the native Android client and follows Android lifecycle rules. It is not a separate Unix-style daemon.

## Core design rules

### Keep domain logic independent

The domain crate must not depend on Tauri, React, Android APIs, HTTP handlers, or a particular database implementation. It should define concepts and invariants used by higher-level services.

### Use explicit state machines

Devices, jobs, tasks, and reservations should have explicit states and valid transitions. Avoid loosely typed status strings in core logic. Invalid transitions should return a defined error and be observable.

### Make errors part of the API

Use Result for operations that can fail and define error types that distinguish invalid input, unavailable resources, authorization failure, transport failure, timeout, cancellation, and internal faults. Do not discard errors or rely on panics for expected runtime conditions.

### Bound concurrency and memory

All queues, task buffers, transfer sizes, concurrent executions, and telemetry streams need defined limits. Do not create an unbounded Tokio task or channel for every incoming event. Apply backpressure before memory pressure becomes critical.

### Use async for I/O, not as a substitute for a resource model

Tokio is the initial candidate for async networking, timers, task coordination, and cancellation. CPU-heavy work should not run on an I/O executor thread; use bounded blocking pools or a workload-specific execution process. Keep runtime ownership in application/service layers rather than forcing every library crate to depend on a global runtime.

### Isolate platform capabilities

Resource monitoring, service installation, protected credential storage, and platform lifecycle behavior differ across Linux, Windows, macOS, and Android. Put shared interfaces in the platform boundary and implement them per target. Report unsupported measurements explicitly; do not fabricate values or treat missing telemetry as zero usage.

### Avoid arbitrary remote command execution

The core must not provide an unrestricted shell endpoint as its generic workload mechanism. Execution must go through an authorized workload adapter or a deliberately defined administrative operation with bounded parameters and auditing.

## Local API and desktop integration

The local service exposes a versioned API to the desktop UI and LAN protocol endpoints to paired devices. The Tauri Rust host should call a typed local client or shared use-case interface. It should not become a second scheduler.

The service must be able to continue active jobs after the UI closes. Service shutdown must cancel or checkpoint work according to the workload's declared recovery contract rather than silently abandoning child processes.

## Rust tooling

Use Cargo for dependency and build management. The root Cargo workspace should define shared package metadata and dependency versions where appropriate. Commit Cargo.lock for application binaries and the workspace. Pin the toolchain through rust-toolchain.toml once the initial toolchain is selected.

Use rustfmt and Clippy in CI. Tests should cover domain state transitions, resource eligibility, cancellation, protocol compatibility, and failure handling. Prefer deterministic unit tests for scheduling rules and integration tests for service boundaries.

Serde is suitable for local configuration and JSON-facing structures where required. Protocol Buffers are the shared network contract. Do not expose internal Rust structs directly as a stable wire protocol.

## Consequences

### Benefits

- One implementation of core scheduling and job rules across desktop processes.
- Strong type modelling for resource and lifecycle state.
- Efficient native execution and networking.
- A clear path to platform-specific implementations.
- A coordinator service independent of the UI lifetime.

### Costs and constraints

- Rust ownership, lifetimes, and async patterns require deliberate learning and review.
- JNI/UniFFI integration may be needed for native Rust code inside Android; introduce it only for measured shared functionality.
- Platform-specific monitoring and service management cannot be implemented once and assumed identical everywhere.
- Safe Rust does not eliminate the need for sandboxing, authentication, input validation, or correct OS permissions.

## Alternatives considered

- **TypeScript/Node.js core:** reuses existing skills but is not the preferred foundation for a long-running, resource-sensitive native coordinator and worker runtime.
- **Kotlin Multiplatform core:** viable for shared application logic, but the initial direction prioritizes Rust for native services and execution components.
- **C or C++:** remains useful behind safe Rust interfaces where existing libraries or hardware backends require it, but is not the preferred language for new core code.

## Revisit when

Revisit the Rust boundary if a required platform API cannot be accessed reliably, a specific execution backend requires another language, or integration overhead becomes disproportionate. A specialized workload may use another language without changing ownership of the coordinator and scheduler.

## References

- [The Rust Programming Language](https://doc.rust-lang.org/book/)
- [Cargo workspaces](https://doc.rust-lang.org/cargo/reference/workspaces.html)
- [Tokio tutorial](https://tokio.rs/tokio/tutorial)
