# Desktop application

The desktop application is EMRA's primary control surface for Windows, macOS, and Linux. Its selected stack is **Tauri 2, React, TypeScript, and a Rust host**.

This directory currently contains documentation only. The frontend package and Tauri application have not been created.

## Responsibilities

The desktop interface brings cluster operations together:

- Inspect clusters, connected devices, worker capabilities, health, and resource availability.
- Pair devices and manage their participation policies.
- Submit, monitor, cancel, and inspect workloads.
- Manage workload inputs, outputs, logs, and artifacts.
- Configure local EMRA-D service behavior and trusted cluster settings.

The desktop application is a client of the local EMRA service. It is not the scheduler, authoritative job store, or worker runtime.

## Runtime boundaries

Keep the responsibilities separate:

- **React and TypeScript** own the interface, navigation, presentation state, and user interaction.
- **The Tauri Rust host** owns the native window lifecycle, narrowly scoped operating-system integration, secure frontend-to-host IPC, and service attachment or startup.
- **EMRA-D** owns cluster state, device sessions, workload admission, scheduling, resource reservations, task state, and worker coordination.
- **Workload adapters and worker runtimes** perform application-specific execution.

The UI must remain replaceable without rewriting the coordinator. Closing a window must not silently terminate an active job or discard cluster state.

## Planned layout

Keep the eventual application structure conventional:

~~~text
apps/desktop/
  src/                  React application
  src-tauri/            Tauri configuration and Rust host
  package.json          Frontend package manifest
  index.html
  vite.config.ts
~~~

Add the frontend manifest when the actual app is introduced. The Tauri host will contain its own Cargo.toml and Tauri configuration. Register it in the root Cargo workspace when that manifest exists.

## Frontend and native boundary

Use typed frontend services rather than invoking Tauri commands throughout the component tree.

- Put local API calls and transport details in packages/api-client.
- Put reusable presentation components in packages/ui.
- Put frontend-facing TypeScript models in packages/shared-types.
- Keep Tauri commands small, explicit, and permission-scoped.
- Validate every value received from the frontend in Rust.
- Never expose unrestricted shell execution, arbitrary filesystem operations, or generic process launching to the webview.
- Transfer large project assets through the artifact/data-transfer path, not ordinary JSON events.

The frontend should communicate with the local coordinator through a versioned, authenticated interface. Tauri IPC may bridge browser-side code to native capabilities, but it must not become a second, undocumented cluster protocol.

## Development workflow

The desktop frontend belongs to the root pnpm workspace at apps/desktop. Shared TypeScript packages belong under packages/*. Rust remains managed by Cargo, not pnpm.

Once the desktop package exists, run its scripts from the repository root with pnpm filters. Document the concrete package name and dev, build, lint, and test commands when its manifest is added.

Install or verify repository-level prerequisites from the repository root:

~~~sh
pnpm run deps:install
pnpm run deps:check
~~~

The equivalent direct commands are tools/scripts/install-deps.sh and tools/scripts/install-deps.sh --check.

## Build and release

Tauri uses the operating system's webview rather than bundling a complete browser runtime. Test rendering, keyboard behavior, accessibility, notifications, file access, window management, and packaging on each supported operating system.

Treat native packaging and signing as platform-specific release work. Keep signing keys, certificates, local paths, and machine-specific configuration out of source control.

Keep scheduling rules, resource allocation, cluster persistence, and workload execution out of the desktop UI. The interface is for control and visibility; EMRA-D owns cluster behavior.
