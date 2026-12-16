# Rust crates

This directory is reserved for EMRA's reusable Rust engine modules. Rust dependencies, compilation, tests, formatting, and linting are managed by the root Cargo workspace.

The directory currently contains documentation only. No Rust crates or placeholder manifests have been created.

## Responsibilities

Keep Rust modules organized around stable ownership boundaries. Candidate crate responsibilities include:

- **core:** domain identifiers, workload state, shared rules, and invariants.
- **protocol:** Rust bindings, codecs, and versioned message handling.
- **coordinator:** cluster control plane, device sessions, job admission, and orchestration.
- **node:** worker lifecycle, task execution contracts, and local resource reporting.
- **scheduler:** compatibility filtering, placement, reservations, and policy enforcement.
- **network:** LAN discovery, authenticated transport, and connection management.
- **storage:** local persistence, artifact metadata, cache indexes, and retention.
- **workload:** adapter contracts and workload lifecycle abstractions.
- **platform:** operating-system-specific resource and process capabilities.

These are candidate boundaries, not a requirement to create nine crates immediately. Create a crate only when it has a real implementation, consumer, or dependency boundary. Avoid empty crates created only to make the directory tree look complete.

## Dependency direction

Keep the domain layer independent of operating-system APIs, network transports, and concrete workload implementations.

- Core domain types should not depend on Tauri, Android, React, or a specific database.
- The scheduler should consume capability and requirement models, not inspect platform APIs directly.
- Platform-specific code should implement narrow interfaces.
- Workload adapters should use explicit runtime capabilities and typed inputs.
- The coordinator should compose modules rather than absorb all their responsibilities.
- Avoid circular dependencies. Promote a shared abstraction only when two real consumers need it.

The Tauri host under apps/desktop/src-tauri is an application integration layer. It may call Rust crates but should not own cluster scheduling or workload semantics.

## Workspace ownership

The root Cargo.toml is the workspace manifest. When a crate is created:

1. Add a directory under crates/.
2. Add that crate's Cargo.toml and source tree.
3. Register the crate in the root workspace manifest.
4. Declare shared dependency versions under [workspace.dependencies] when there is a clear reason.
5. Keep the root Cargo.lock and target directory at the workspace root.

The root workspace already contains the daemon and desktop host; this directory remains reserved for reusable engine libraries. The Android Gradle project is not a Cargo member. A Rust library used by Android through JNI or UniFFI may be a Cargo member, but the Android application remains Gradle-managed.

## Build and validation

Use the root workspace commands to validate the daemon, desktop host, and any crates added here:

~~~sh
cargo check --workspace
cargo test --workspace
cargo fmt --all -- --check
cargo clippy --workspace --all-targets --all-features -- -D warnings
~~~

Run commands from the repository root so Cargo discovers the pinned toolchain and shared workspace. Add platform-specific test and cross-compilation instructions alongside the crate that requires them.

## Resource and execution boundaries

Do not model the cluster as one machine with pooled physical RAM. Each worker retains its own CPU, memory, accelerators, storage, and process state. Remote execution happens through explicit task and artifact protocols.

Never expose unrestricted remote shell execution as a substitute for typed workload adapters. Process execution must be authorized, bounded, observable, and constrained by the worker's runtime and security policy.
