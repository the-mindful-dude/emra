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
2. **Cargo workspaces** for Rust crates.
3. **Gradle** for Android and any future Kotlin Multiplatform build.
4. **Tauri 2** for the desktop application host, with React and TypeScript for its interface.

Use pnpm for JavaScript dependency installation, workspace linking, package filtering, and recursive package scripts. Keep Cargo and Gradle responsible for their own dependencies, compilation, tests, and native outputs.

**Do not add Turborepo to the initial repository.** It does not install dependencies or replace pnpm; it adds a task graph, parallel execution, filtering, and local/remote artifact caching on top of the package workspace. pnpm's workspace commands are sufficient while the JavaScript workspace has only a few planned packages and no implemented build graph. Reconsider Turbo when repeated package builds or tests have meaningful dependency ordering, CI is rebuilding unchanged outputs, or affected-package execution is measurably expensive. Add it only with real tasks and accurate input, output, and environment declarations.

Do not wrap Cargo or Gradle tasks in a JavaScript task runner merely for a single top-level command. Their native build caches already exist. Add orchestration only when cross-tool dependency ordering or shared CI behavior has a demonstrated benefit.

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

### pnpm workspace and scripts

The root pnpm-workspace.yaml includes the desktop frontend and shared TypeScript packages. The Android client remains a standalone Gradle project and is not a pnpm package.

~~~yaml
packages:
  - apps/desktop
  - packages/*
~~~

The root package.json pins pnpm and exposes repository-level setup commands. Each JavaScript package owns its dependencies and package scripts. Use pnpm filters to target one package and recursive commands when a task should run across workspace packages.

For the current scaffold, the root commands are limited to repository prerequisite setup:

~~~sh
pnpm run deps:install
pnpm run deps:check
~~~

Add task orchestration only after real package scripts and dependency relationships exist. Cargo and Gradle remain independently buildable and should not be routed through pnpm just to make the toolchain appear uniform.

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
- Cross-tool build orchestration requires explicit modelling and should be added only when it removes measurable complexity.

## Alternatives considered

- **Separate repositories:** stronger repository-level isolation, but more friction for coordinated protocol changes and refactors.
- **One package manager for everything:** rejected because Cargo and Gradle provide native dependency and build behavior that should not be replaced by indirection.
- **Turborepo from the start:** deferred because there are no implemented workspace package tasks to orchestrate or cache. Reconsider when the JavaScript package graph and CI workload justify the additional tool.

## Revisit when

Revisit if the repository becomes difficult to operate, one application needs independent source control or release governance, or build orchestration introduces more complexity than it removes. A change to directory names alone is not sufficient reason to restructure the workspace.

## References

- [Cargo workspaces](https://doc.rust-lang.org/cargo/reference/workspaces.html)
- [pnpm workspaces](https://pnpm.io/workspaces)
