# EMRA Architecture

This directory records the architectural direction for EMRA and the decisions that shape its implementation. It explains system boundaries and the reasoning behind them; it is not intended to prescribe every class, function, or implementation detail.

EMRA is a local-first resource-management platform for coordinating work across heterogeneous devices. The architecture must support multiple operating systems and workload categories while keeping local operation independent of cloud services.

## Architectural principles

1. **Local operation is complete in its own right.** A cluster must be discoverable, pairable, manageable, and useful on a local network without an Internet connection or hosted backend.
2. **The coordinator is not the desktop UI.** The local service must continue to manage the cluster independently of the graphical application's lifetime.
3. **Devices remain separate machines.** Memory, processors, accelerators, power states, and operating-system capabilities remain local to each device. EMRA schedules work across them; it does not expose their physical RAM as one transparent shared-memory pool.
4. **Workload semantics determine distribution.** An adapter describes how an application or workload can be divided, executed, retried, and recombined. There is no assumption that an arbitrary desktop application can be accelerated without integration.
5. **Resource policies are explicit.** User-selected performance preferences are interpreted as resource budgets and scheduling policy, subject to device safety and operating-system constraints.
6. **The protocol is language-independent.** Rust, Kotlin, and TypeScript implementations consume shared contracts rather than independently inventing message shapes.
7. **Platform differences are isolated.** Native operating-system behavior belongs behind platform interfaces or in platform-specific clients, not in the shared domain model.
8. **Cloud support is optional.** Any future remote transport must be additive and must not become a dependency of local operation.

## Conceptual model

<p align="center">
  <img src="../assets/workload-distribution.svg" alt="Workload tasks are planned, assigned to eligible workers, and collected into a result." width="900">
</p>

A workload is submitted to a coordinator. Its adapter determines which tasks can run independently or be partitioned in a supported way. The scheduler filters workers by compatibility and current capacity, assigns work, and tracks task states. The adapter validates and assembles the outputs.

<p align="center">
  <img src="../assets/local-first-cluster.svg" alt="The coordinator and participating workers communicate inside a local network boundary; no Internet connection is needed." width="900">
</p>

## Proposed repository boundaries

The repository is a polyglot monorepo. It uses separate tools for separate ecosystems:

- **pnpm workspaces** manage JavaScript and TypeScript dependencies, package linking, workspace filtering, and recursive package scripts.
- **Cargo workspaces** manage Rust crates and their shared dependency resolution and build output.
- **Gradle** manages the Android client, Kotlin plugins, Android SDK configuration, and Android dependencies.

These systems are coordinated at repository level but are not collapsed into one package manager. The Android Gradle project is not a pnpm package, and Rust crates do not become pnpm packages merely because they live in the same repository. A separate JavaScript task runner is deliberately deferred; pnpm already covers the current workspace's installation and script needs.

The current top-level layout and planned module boundaries are:

~~~text
apps/
  desktop/                 Tauri 2 + Next.js + React + TypeScript
  android-client/          Kotlin + Jetpack Compose

daemon/                   EMRA-D local coordinator executable

crates/
  core/                    Shared domain types and rules
  protocol/                Rust protocol bindings and codecs
  coordinator/             Local cluster coordination
  node/                    Desktop worker behavior
  scheduler/               Resource-aware placement decisions
  network/                 Discovery and transport
  storage/                 Local state, cache, and artifacts
  workload/                Workload contracts and orchestration
  platform/                Platform-specific resource interfaces

packages/
  ui/                      Shared React components
  api-client/              Typed frontend client for local APIs
  shared-types/            UI-facing TypeScript types

schemas/
  protobuf/v1/             Versioned cross-language contracts
  json-schema/             Configuration and manifest schemas

adapters/
  blender/
  builds/
  ai/
  wasm/

docs/
  architecture/
  assets/

tools/
  codegen/
  scripts/
~~~

This is the intended structure, not a claim that all directories or packages already exist. Directory names are concise and do not repeat the EMRA product name. Public package names, executable names, and application identifiers may still use EMRA where this improves clarity.

## Decision records

An Architecture Decision Record captures a decision, its context, consequences, and circumstances that would justify revisiting it. Status indicates the agreed project direction; it does not mean implementation is complete.

- [0001 — Monorepo architecture](decisions/0001-monorepo-architecture.md): pnpm, Cargo, and Gradle retain separate responsibilities. Turborepo is deferred.
- [0002 — Tauri desktop framework](decisions/0002-tauri-desktop-framework.md): Tauri 2 with React and TypeScript.
- [0003 — Rust core engine](decisions/0003-rust-core-engine.md): Rust for the shared engine and local service.
- [0004 — Android client](decisions/0004-android-kotlin-compose.md): Kotlin and Jetpack Compose.
- [0005 — Local-first networking](decisions/0005-local-first-networking.md): local LAN coordination, QR bootstrap, and authenticated device identity.
- [0006 — Workload adapters](decisions/0006-workload-adapter-architecture.md): adapter-defined workload planning and execution.
- [0007 — Resource allocation](decisions/0007-resource-allocation-model.md): policy-based allocation with hard safety constraints.

## Directory guides

Each planned application and shared boundary has a root README describing its responsibilities and integration rules. These directories currently contain documentation only; implementation is intentionally deferred:

- [Desktop application](../../apps/desktop/README.md)
- [Android client](../../apps/android-client/README.md)
- [Shared UI](../../packages/ui/README.md)
- [API client](../../packages/api-client/README.md)
- [Shared types](../../packages/shared-types/README.md)
- [EMRA-D daemon](../../daemon/README.md)
- [Rust crates](../../crates/README.md)
- [Schemas](../../schemas/README.md)

## Runtime boundaries

The platform has three principal runtime roles:

- **Desktop application:** the operator-facing interface for cluster health, devices, policies, jobs, and results.
- **EMRA-D (EMRA Demon):** the Rust local background service. Its initial executable exposes loopback-only health and status endpoints; coordinator persistence, pairing, scheduling, and worker execution remain future implementation work. See [daemon documentation](../../daemon/README.md).
- **Android client:** a native companion application that pairs with a cluster and can host supported worker tasks under Android lifecycle and foreground-execution rules.

The desktop UI is not the authoritative store of cluster state. The coordinator service owns active jobs, device sessions, resource reservations, and local configuration. Closing the UI must not implicitly discard an active job.

## Control plane and execution plane

The **control plane** handles device identity, discovery, job submission, scheduling decisions, task state, resource policy, and health information.

The **execution plane** transfers task inputs, runs workload-specific operations, streams or stores outputs, and reports completion or failure.

Keeping these planes conceptually separate prevents large project files or task payloads from being forced through UI-oriented command/event APIs. It also allows the control protocol and bulk-data transport to evolve independently.

## Cross-language contracts

Protocol definitions are versioned under schemas. Rust and Kotlin bindings should be generated from the same source definitions. TypeScript types used by the desktop UI should be generated from those definitions or derived from a deliberately versioned API contract.

Generated files should not be edited by hand. Changes to a public message must consider compatibility: Protocol Buffer field numbers are never reused, and removed fields should be reserved.

## Security boundary

A local network is not automatically trusted. Pairing must establish a specific device identity; authenticated sessions must be revocable; the coordinator must authorize workload operations; and worker execution must be constrained by the adapter and runtime.

The initial platform should not expose arbitrary remote shell access as a general-purpose job mechanism. Workload execution must be explicit, auditable, bounded, and limited to capabilities granted to that workload.

## How to propose a change

When a change affects a major boundary, add or amend an ADR before implementation. Small implementation choices belong in code reviews and module documentation; decisions affecting multiple applications, protocol compatibility, trust boundaries, or supported workload classes belong here.

A decision should be revisited when evidence changes—for example, a framework no longer meets a platform requirement, measurements show an execution strategy is counterproductive, or a security review identifies a design flaw. Revisit decisions based on measured constraints rather than preference alone.

## External references

- [Tauri 2 documentation](https://v2.tauri.app/)
- [Cargo workspaces](https://doc.rust-lang.org/cargo/reference/workspaces.html)
- [pnpm workspaces](https://pnpm.io/workspaces)
- [Android Jetpack Compose](https://developer.android.com/compose)
- [Android background work](https://developer.android.com/develop/background-work/background-tasks)
- [Protocol Buffers language guide](https://protobuf.dev/programming-guides/proto3/)
