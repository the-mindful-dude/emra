# Desktop application

EMRA Desktop is the operator-facing application for Windows, macOS, and Linux. It uses **Tauri 2, React, TypeScript, Vite, and a thin Rust host**.

The desktop frontend and Tauri host are now bootstrapped. The current screen is an initial shell; cluster views, pairing flows, workload submission, and service integration have not yet been implemented.

## Responsibilities

Use the desktop application to:

- Inspect clusters, connected devices, worker capabilities, health, and resource availability.
- Pair devices and manage their participation policies.
- Submit, monitor, cancel, and inspect workloads.
- Manage workload inputs, outputs, logs, and artifacts.
- Configure local EMRA-D service behavior and trusted cluster settings.

The desktop application is a client of EMRA-D. It is not the scheduler, authoritative job store, or worker runtime.

## Runtime boundaries

Keep responsibilities separate:

- **React and TypeScript** own the interface, navigation, presentation state, and user interaction.
- **The Tauri Rust host** owns the native window lifecycle, narrowly scoped operating-system integration, secure frontend-to-host IPC, and service attachment or startup.
- **EMRA-D** owns cluster state, device sessions, workload admission, scheduling, resource reservations, task state, and worker coordination.
- **Workload adapters and worker runtimes** perform application-specific execution.

The UI must remain replaceable without rewriting the coordinator. Closing a window must not silently terminate an active job or discard cluster state.

<p align="center">
  <img src="../../daemon/assets/daemon-boundary.svg" alt="EMRA Desktop uses the daemon's local API; EMRA-D owns coordinator state and worker coordination." width="940">
</p>

## Project layout

~~~text
apps/desktop/
  public/
  src/                  React application
  src-tauri/            Tauri configuration and Rust host
  package.json          Frontend package manifest
  index.html
  vite.config.ts
~~~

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

The current Tauri capability grants only core defaults. Add plugin permissions only when a concrete feature requires them. Keep permissions narrow. The Content Security Policy is configured in tauri.conf.json; add an origin only when a concrete feature requires it.

## Development workflow

The desktop frontend belongs to the root pnpm workspace at apps/desktop. Shared TypeScript packages belong under packages/*. Rust remains managed by Cargo, not pnpm.

Install prerequisites and JavaScript dependencies from the repository root:

~~~sh
pnpm run deps:install
pnpm install
pnpm run deps:check
~~~

Start the Tauri development application:

~~~sh
pnpm run desktop:dev
~~~

Build the desktop application:

~~~sh
pnpm run desktop:build
~~~

Run EMRA-D separately while integrating the UI:

~~~sh
cargo run -p emra-daemon
~~~

The daemon currently exposes only loopback health and status endpoints. See [EMRA-D documentation](../../daemon/README.md) before adding service calls.

## Native prerequisites

- **Linux:** install the Tauri 2 development libraries listed by tools/scripts/install-deps.sh. Other distributions must use the current Tauri prerequisites for their package manager.
- **macOS:** install Xcode Command Line Tools. Native signing and packaging require platform-specific release configuration.
- **Windows:** install the Visual Studio C++ Build Tools and WebView2 runtime required by Tauri. The repository Bash prerequisite script currently supports Linux and macOS; run Windows setup using the official Tauri instructions rather than assuming WSL provides the native Windows toolchain.

The frontend uses Vite 8, which requires Node.js 20.19+ or 22.12+. The prerequisite script checks this requirement. The Tauri CLI is installed locally through the desktop package; do not install a second global CLI.

## Build and release

Tauri uses the operating system's webview rather than bundling a complete browser runtime. Test rendering, keyboard behavior, accessibility, notifications, file access, window management, and packaging on each supported operating system.

Treat native packaging and signing as platform-specific release work. Keep signing keys, certificates, local paths, and machine-specific configuration out of source control.

Keep scheduling rules, resource allocation, cluster persistence, and workload execution out of the desktop UI. The interface is for control and visibility; EMRA-D owns cluster behavior.
