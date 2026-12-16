# EMRA-D — local daemon

EMRA-D is the long-running Rust process that will own local cluster coordination independently of the desktop window. It is the intended control-plane authority for device sessions, workload admission, scheduling, resource reservations, and task state on a coordinating computer.

This directory contains the first executable service foundation, not a finished cluster manager. The current implementation starts an HTTP server, exposes health and status endpoints, handles graceful shutdown, and deliberately refuses non-loopback bind addresses. Device pairing, durable state, job submission, scheduling, worker execution, and LAN transport are not implemented yet.

## Runtime boundary

<p align="center">
  <img src="assets/daemon-boundary.svg" alt="EMRA Desktop and local clients call the loopback API exposed by EMRA-D. The daemon owns coordinator state and communicates with authenticated worker agents over the LAN in the target architecture." width="960">
</p>

Keep the ownership boundary explicit:

- **EMRA Desktop** presents cluster state and operator actions. The Tauri Rust host is a thin native shell and service-lifecycle integration point.
- **EMRA-D** owns coordinator state and policy decisions. Closing the desktop window must not terminate active jobs.
- **Worker agents** advertise capabilities and execute only tasks assigned through an authorized workload adapter.
- **Android** is a native client and may host supported worker capabilities under Android lifecycle restrictions. It is not a Unix-style daemon.

Do not move scheduling into React components or duplicate coordinator rules in Tauri commands. The desktop should call a typed client for the local service API.

## Current implementation

The daemon currently provides:

- **GET /healthz** — returns HTTP 204 when the process is accepting requests.
- **GET /v1/status** — returns service identity, API version, readiness, uptime, and an explicit list of implemented capabilities.
- Graceful shutdown on Ctrl-C and SIGTERM (Unix).
- Loopback-only binding on IPv4 or IPv6.
- Unit tests for accepted and rejected bind addresses.

The capability flags in /v1/status are intentionally false for features that do not exist yet. Do not interpret a healthy process as proof that cluster coordination or workload execution is available.

## Build and run

Run commands from the repository root.

~~~sh
# Compile and run the daemon
cargo run -p emra-daemon

# Select another loopback port
cargo run -p emra-daemon -- --bind 127.0.0.1:4766

# Build an optimized binary
cargo build -p emra-daemon --release

# Run daemon unit tests
cargo test -p emra-daemon

# Check formatting and lints
cargo fmt --all -- --check
cargo clippy -p emra-daemon --all-targets -- -D warnings
~~~

The default listener is 127.0.0.1:4765. Set EMRA_DAEMON_BIND to another loopback socket address. The --bind argument overrides the environment variable.

Verify the running process:

~~~sh
curl --fail --silent --show-error http://127.0.0.1:4765/healthz
curl --fail --silent --show-error http://127.0.0.1:4765/v1/status
~~~

The health endpoint intentionally returns an empty 204 response. The status endpoint returns JSON.

## Bind and trust boundary

<p align="center">
  <img src="assets/loopback-trust-boundary.svg" alt="Only processes on the same host can reach the initial loopback listener; non-loopback bind addresses are rejected until authenticated device access is implemented." width="960">
</p>

The initial API is read-only and binds only to loopback. The daemon rejects 0.0.0.0, LAN interface addresses, and other non-loopback binds. This reduces network exposure; it does not authenticate local processes or make the host inherently trusted. The service does not yet implement device identity, pairing, authorization, or authenticated remote transport.

Do not remove the loopback check to make another device connect. Implement authenticated device identity and authorization first, then introduce a separately configured LAN listener with explicit trust and firewall behavior. A private LAN is not an authentication mechanism.

The current endpoints expose no mutation operations and do not accept workload paths, shell commands, or arbitrary process instructions.

## Process lifecycle

<p align="center">
  <img src="assets/daemon-lifecycle.svg" alt="EMRA-D starts, validates a loopback address, binds its local API, serves health and status requests, then drains and shuts down cleanly on Ctrl-C or SIGTERM." width="960">
</p>

The desktop application must be able to attach to an already-running daemon or start it through a platform service manager. Do not make the lifetime of the coordinator depend on the Tauri window. Service installation, automatic startup, restart policy, and OS-specific service registration are separate implementation tasks and are not included in this initial scaffold.

## Workspace layout

~~~text
daemon/
  Cargo.toml
  README.md
  src/
    main.rs
  assets/
    daemon-boundary.svg
    daemon-lifecycle.svg
    loopback-trust-boundary.svg
~~~

The root Cargo workspace also includes apps/desktop/src-tauri. Shared dependency versions and Rust edition metadata are defined in the root Cargo.toml.

## Planned internal boundaries

Keep the first daemon crate small while the service contracts are still being established. Split modules or crates when responsibilities become concrete:

- **Configuration:** validated bind settings, data directories, resource policies, and service options.
- **API:** versioned local HTTP endpoints, request validation, response models, and API compatibility.
- **Coordinator:** device sessions, job lifecycle, authorization, and state transitions.
- **Scheduler:** capability filtering, resource reservations, placement, backpressure, and cancellation.
- **Persistence:** durable device identity, job records, policy, and artifact metadata.
- **Worker management:** local worker registration, capability reporting, and task supervision.
- **Workload adapters:** application-specific planning, staging, execution, and result validation.

Keep domain rules independent of Axum and Tauri. Keep bulk artifact transfer separate from JSON control requests. Bound queues, request sizes, concurrent tasks, and retained logs before adding remote workloads.

## Configuration and compatibility

The initial bind address is configured by EMRA_DAEMON_BIND or --bind. Only numeric loopback socket addresses are accepted. The HTTP surface is versioned under /v1; preserve compatibility deliberately as request and response models grow.

Do not expose internal Rust structs as a permanent network contract. Define the cross-language contract under schemas/, generate language bindings where practical, and keep the TypeScript client in packages/api-client.

## Operational requirements before production use

Before enabling LAN clients or real workloads, implement and test:

1. Device identity, pairing, revocation, and authenticated sessions.
2. Authorization for every mutating control-plane operation.
3. Durable job and task state with explicit recovery behavior.
4. Resource accounting and bounded scheduler queues.
5. Worker isolation, per-task limits, and cancellation semantics.
6. Structured logs, health/readiness distinctions, and diagnostic export.
7. Platform service registration, startup policy, upgrades, and clean shutdown.
8. Protocol compatibility tests across Rust, TypeScript, and Kotlin clients.

## Related documentation

- [System architecture](../docs/architecture/README.md)
- [Rust core engine decision](../docs/architecture/decisions/0003-rust-core-engine.md)
- [Desktop application](../apps/desktop/README.md)
- [Schemas and protocol contracts](../schemas/README.md)
