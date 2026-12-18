# Desktop application

EMRA Desktop is the operator-facing application for Windows, macOS, and Linux. It uses **Tauri 2, Next.js 16 (App Router), React, and TypeScript**.

The frontend is a static-export Next.js application. Tauri serves the generated files from the out/ directory in packaged builds. During development, Tauri opens the Next.js development server. No Node.js server is bundled into the desktop application.

The desktop frontend and Tauri host are bootstrapped. The current page is an initial product shell; cluster views, pairing flows, workload submission, and daemon integration have not yet been implemented.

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

- **Next.js App Router and React** own the interface, routes, presentation state, and user interaction. Keep interactive browser behavior in Client Components; use Server Components for build-time/static composition.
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
  src/app/
    layout.tsx             Root document and metadata
    page.tsx               Initial desktop landing page
    globals.css            Application styles
  public/                  Static public assets
  src-tauri/               Tauri configuration and Rust host
  next.config.ts           Static export and development asset settings
  next-env.d.ts            Next.js TypeScript declarations
  package.json             Frontend package manifest
  tsconfig.json            TypeScript and Next.js configuration
~~~

## Next.js and Tauri integration

The integration deliberately uses two modes:

- **Development:** tauri dev runs next dev on http://127.0.0.1:3000. The Tauri webview loads that URL. TAURI_DEV_HOST can be set when the webview must load development assets from a specific host address.
- **Production:** next build creates a static site in apps/desktop/out. Tauri bundles that directory as its frontend assets. No Next.js Node server is needed at runtime.

next.config.ts sets output: "export" and images.unoptimized: true. The default Next.js image optimizer requires a server and is therefore disabled for the packaged desktop app.

Static export has deliberate constraints. Do not use runtime Server Actions, request-dependent Route Handlers, cookies, rewrites, redirects, middleware/proxy, ISR, or other features that require a running Next.js server in the packaged app. Dynamic routes must be fully generated at build time. Fetch live cluster data from EMRA-D through a browser-side API client or a narrowly scoped Tauri bridge; do not fetch device-specific state during static generation.

Keep the Tauri production CSP restrictive. devCsp is separate and permits the local Next.js development server and its development WebSocket. Do not widen the production policy just to make development work.

## Frontend and native boundary

Use typed frontend services rather than invoking Tauri commands throughout the component tree.

- Put local API calls and transport details in packages/api-client.
- Put reusable React presentation components in packages/ui.
- Put frontend-facing TypeScript models in packages/shared-types.
- Keep Tauri commands small, explicit, and permission-scoped.
- Validate every value received from the frontend in Rust.
- Never expose unrestricted shell execution, arbitrary filesystem operations, or generic process launching to the webview.
- Transfer large project assets through the artifact/data-transfer path, not ordinary JSON events.

The frontend should communicate with the local coordinator through a versioned, authenticated interface. Tauri IPC may bridge browser-side code to native capabilities, but it must not become a second, undocumented cluster protocol.

The current Tauri capability grants only core defaults. Add plugin permissions only when a concrete feature requires them. Keep permissions narrow.

## Development workflow

The desktop frontend belongs to the root pnpm workspace at apps/desktop. Shared TypeScript packages belong under packages/*. Rust remains managed by Cargo, not pnpm.

Install prerequisites and JavaScript dependencies from the repository root:

~~~sh
pnpm run deps:install
pnpm run deps:check
~~~

Start the Tauri desktop application (Next.js development server starts automatically):

~~~sh
pnpm run desktop:dev
~~~

Run only the Next.js development server in a browser:

~~~sh
pnpm run desktop:web:dev
~~~

Build the static frontend:

~~~sh
pnpm run desktop:web:build
~~~

Build the native desktop bundle:

~~~sh
pnpm run desktop:build
~~~

Run EMRA-D separately while integrating the UI:

~~~sh
cargo run -p emra-daemon
~~~

The daemon currently exposes only loopback health and status endpoints. The initial desktop page intentionally does not claim a live daemon connection. See [EMRA-D documentation](../../daemon/README.md) before adding service calls.

## Native prerequisites

- **Linux:** install the Tauri 2 development libraries listed by tools/scripts/install-deps.sh. Other distributions must use the current Tauri prerequisites for their package manager.
- **macOS:** install Xcode Command Line Tools. Native signing and packaging require platform-specific release configuration.
- **Windows:** install the Visual Studio C++ Build Tools and WebView2 runtime required by Tauri. The repository Bash prerequisite script currently supports Linux and macOS; run Windows setup using the official Tauri instructions rather than assuming WSL provides the native Windows toolchain.

Next.js 16 requires Node.js 20.9.0 or newer. The prerequisite script checks this requirement. The Tauri CLI is installed locally through the desktop package; do not install a second global CLI.

## Build and release

Run pnpm run desktop:web:build before packaging to inspect the generated static site independently. pnpm run desktop:build runs the Next.js build through Tauri's beforeBuildCommand and packages out/.

Tauri uses the operating system's webview rather than bundling a complete browser runtime. Test rendering, keyboard behavior, accessibility, file access, window management, and packaging on each supported operating system.

Treat native packaging and signing as platform-specific release work. Keep signing keys, certificates, local paths, and machine-specific configuration out of source control.

Keep scheduling rules, resource allocation, cluster persistence, and workload execution out of the desktop UI. The interface is for control and visibility; EMRA-D owns cluster behavior.
