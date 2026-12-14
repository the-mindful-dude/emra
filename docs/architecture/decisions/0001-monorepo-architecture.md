# ADR 0001: Monorepo architecture

- **Status:** Accepted
- **Date:** 2026-12-14
- **Scope:** Repository organization, package management, build orchestration, and cross-project boundaries

## Context

EMRA is a multi-application system. Its product direction includes a desktop control application, a native Android companion/worker client, a Rust-based local engine, and workload integrations. These components share protocols and domain concepts, but they do not share the same compiler, package manager, runtime, or release process.

Separate repositories would make protocol changes, coordinated refactors, and end-to-end development more cumbersome. Forcing all components into one build tool would be equally problematic: Rust, JavaScript/TypeScript, and Android each have established toolchains that should remain first-class.

The repository therefore needs a monorepo with explicit boundaries and independent build systems.

## Decision

Use one Git repository with these toolchain boundaries:

1. **pnpm workspaces** for JavaScript and TypeScript packages.
2. **Turborepo** for task orchestration and caching across the pnpm workspace.
3. **Cargo workspaces** for Rust crates.
4. **Gradle** for the Android client.

Turborepo is an orchestrator, not a replacement for Cargo or Gradle. Its package graph is based on the JavaScript workspace. Native tasks may be invoked through scripts, but they need explicit inputs, outputs, environment dependencies, and cache behavior. Until a native task is modelled correctly, its Turbo task should have caching disabled rather than risk reusing an invalid result. Remote caching is optional and is not required for local development or builds.

### Proposed repository layout

~~~text
.
├── apps/
│   ├── desktop/                  # Tauri 2, React, TypeScript
│   │   └── src-tauri/            # Rust host; Cargo workspace member
│   └── android-client/           # Kotlin, Jetpack Compose, Gradle
│
├── crates/
│   ├── core/                     # Domain model and shared rules
│   ├── protocol/                 # Protocol Buffer bindings and codecs
│   ├── coordinator/              # Local cluster coordination
│   ├── node/                     # Desktop worker behavior
│   ├── scheduler/                # Placement and resource policy
│   ├── network/                  # Discovery and transport
│   ├── storage/                  # Persistence, cache, artifacts
│   ├── workload/                 # Workload contracts and orchestration
│   └── platform/                 # OS-specific resource capabilities
│
├── packages/
│   ├── ui/                       # Shared React components
│   ├── api-client/               # Typed client for local APIs
│   └── shared-types/             # UI-facing shared types
│
├── schemas/
│   ├── protobuf/v1/
│   └── json-schema/
│
├── adapters/
│   ├── blender/
│   ├── builds/
│   ├── ai/
│   └── wasm/
│
├── docs/
│   ├── architecture/
│   └── assets/
│
├── tools/
│   ├── codegen/
│   └── scripts/
│
├── Cargo.toml
├── Cargo.lock
├── package.json
├── pnpm-workspace.yaml
├── pnpm-lock.yaml
├── turbo.json
└── rust-toolchain.toml
~~~

This is the intended structure, not a claim that all directories or packages already exist. Create packages when they have a real consumer or a clear ownership boundary; do not create empty crates merely to fill out the tree.

### Directory and package naming

Directory names should be concise and should not redundantly include the product name. Use apps/desktop rather than apps/emra-desktop, apps/android-client rather than apps/android, and crates/core rather than crates/emra-core.

Package names, executable names, Android application IDs, and user-visible product names may include EMRA when that improves clarity. The directory naming rule does not restrict artifact naming.

### Rust workspace

The root Cargo.toml is the workspace manifest. It should include the Rust crates and the Tauri Rust host, while leaving the Gradle Android application outside the Cargo workspace.

A representative starting point is:

~~~toml
[workspace]
resolver = "3"
members = [
    "crates/*",
    "apps/desktop/src-tauri",
]

[workspace.package]
version = "0.1.0"
edition = "2024"

[workspace.dependencies]
serde = { version = "1", features = ["derive"] }
tokio = { version = "1", features = ["macros", "rt-multi-thread", "net", "sync", "time"] }
~~~

The root workspace owns the shared Cargo.lock and target directory. Common dependency versions can be declared under workspace.dependencies and inherited by member crates. A crate should depend only on libraries it actually uses.

If an Android JNI or UniFFI library is introduced, it can be a Rust package with an explicit build and integration path. The Android project itself remains a Gradle project.

### pnpm workspace and Turborepo

The root pnpm-workspace.yaml should include the desktop frontend and shared TypeScript packages. The Android client is not a pnpm package.

~~~yaml
packages:
  - apps/desktop
  - packages/*
~~~

The root package.json should declare the package manager and provide convenient scripts. The desktop application owns its frontend dependencies. Shared TypeScript packages are linked with workspace dependencies.

Turborepo runs the task graph for the pnpm workspace, respects declared task dependencies, and can cache outputs when task inputs and outputs are correctly configured. A directory containing Cargo.toml is not automatically a Turborepo package.

If Cargo or Gradle tasks are invoked through Turbo, expose them explicitly through scripts and define their input/output and environment behavior. Cargo already has incremental compilation and a build cache; avoid adding a second cache layer without a measured reason. Start with native build tasks uncached in Turbo unless their cache contract is correct.

Turborepo's local task cache is sufficient for local development. Do not configure remote caching as a required service. A future remote cache, if adopted, must remain optional and must not become an application runtime dependency.

### Android project

apps/android-client is a standalone Gradle project. It owns its Gradle wrapper, settings.gradle.kts, root and module build files, version catalog, Android manifest, SDK configuration, Kotlin sources, and Android dependencies.

The project may consume generated Protocol Buffer bindings and a Rust native library, but its build remains Gradle-based. Root scripts may invoke the Gradle wrapper for convenience; pnpm does not resolve Android dependencies.

### Shared protocol sources

Cross-process and cross-language message definitions live under schemas. Protocol Buffers are the preferred starting point for the device/control contract. Code generation should produce language-specific bindings for Rust and Kotlin. TypeScript-facing types should be generated or derived from a versioned API contract rather than maintained as unrelated copies.

Generated source should carry a clear generated-file header and should not be edited manually. The schemas are authoritative.

### Toolchain and CI

- Pin the Rust toolchain in rust-toolchain.toml and use rustfmt and Clippy in CI.
- Pin pnpm through the root package.json packageManager field and commit pnpm-lock.yaml.
- Commit Gradle wrapper scripts and wrapper configuration; keep Android SDK paths and local machine settings out of version control.
- Use platform-appropriate CI runners for native packaging, signing, and release validation.
- Run independent checks for Rust, TypeScript/Tauri, and Android; add an end-to-end job when the local protocol can be exercised in CI.
- Keep secrets, signing keys, local.properties, node_modules, target, and Gradle build/cache directories out of Git.

## Consequences

### Benefits

- Protocol, domain, and application changes can be reviewed in one repository.
- Each ecosystem retains its standard build and dependency tooling.
- Shared UI and protocol contracts can be reused without publishing packages.
- Cross-platform changes can be coordinated in one version history.
- Local development does not depend on a hosted monorepo service or remote cache.

### Costs and constraints

- Contributors must understand which tool owns each package.
- CI must install and cache multiple toolchains.
- Dependency upgrades happen in separate ecosystems.
- A monorepo does not remove the need for versioned network contracts or independent release artifacts.
- Turbo caching of non-JavaScript tasks requires explicit modelling and should not be enabled casually.

## Alternatives considered

- **Separate repositories:** stronger repository-level isolation, but more friction for coordinated protocol changes and refactors.
- **One package manager for everything:** rejected because Cargo and Gradle provide native dependency and build behavior that should not be replaced by indirection.
- **Turborepo as the only build system:** rejected because it does not replace Cargo or Gradle.

## Revisit when

Revisit if the repository becomes difficult to operate, one application needs independent source control or release governance, or build orchestration introduces more complexity than it removes. A change to directory names alone is not sufficient reason to restructure the workspace.

## References

- [Cargo workspaces](https://doc.rust-lang.org/cargo/reference/workspaces.html)
- [pnpm workspaces](https://pnpm.io/workspaces)
- [Turborepo documentation](https://turborepo.com/docs)
