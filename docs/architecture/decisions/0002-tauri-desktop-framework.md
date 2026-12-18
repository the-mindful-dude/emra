# ADR 0002: Tauri 2 for the desktop application

- **Status:** Accepted
- **Date:** 2026-12-14
- **Scope:** EMRA Desktop on Windows, macOS, and Linux

## Context

EMRA needs a desktop application for cluster health, connected devices, resource policies, workload submission, progress, and results. The interface will evolve frequently and benefits from a component-based frontend ecosystem.

The desktop application also needs native integration: local service lifecycle, file access, notifications, and communication with the local coordinator. The project owner has working knowledge of React and TypeScript, and EMRA's core is planned in Rust.

The framework should preserve frontend productivity while providing a native application host and a clear security boundary between the webview and system capabilities.

## Decision

Use **Tauri 2 with Next.js 16, React, and TypeScript** for EMRA Desktop.

- Next.js App Router, React, and TypeScript implement the interface.
- Next.js 16 with the App Router provides the React application, routing, development server, and static build. The desktop build uses `output: "export"`; Tauri bundles the generated `out/` directory and does not ship a Next.js server.
- The Tauri Rust host provides the native application shell, narrowly scoped commands, lifecycle integration, and approved native capabilities.
- The desktop application communicates with the local coordinator service through a local authenticated interface.
- Shared React components may live in packages/ui when there is a real second consumer.

The same desktop application may be installed in coordinator or worker mode. Mode-specific navigation and permissions can differ, but the UI and reusable components should not be duplicated into separate desktop products prematurely.

## Rationale

### Frontend fit

React and TypeScript allow the project to use its existing skill set and ecosystem for routing, state management, forms, charts, visualizations, accessibility, styling, and component testing. Tauri does not require a separate UI language.

### Native host and Rust integration

Tauri pairs a Rust application host with a system webview. Frontend code calls explicitly registered Rust commands through Tauri IPC. Rust can send notifications to the frontend through events or channels.

This is a good fit for a UI that needs to display live state without placing scheduling logic in the frontend. Commands should represent bounded application operations; long-running workload execution belongs to the coordinator service.

### Platform reach

Tauri 2 targets Windows, macOS, and Linux desktop environments, as well as mobile targets. This ADR selects Tauri for the desktop product; it does not require the Android client to use Tauri.

Framework support does not mean every operating-system integration is identical. Native dependencies, packaging, signing, WebView availability, and OS-specific APIs must be handled and tested per platform.

### Rendering differences

Tauri uses the system webview rather than shipping a full browser runtime with every application. The webview technology differs by operating system. In practice, the project must test layout, typography, effects, font rendering, input behavior, accessibility, and performance on all supported targets.

Windows uses WebView2, macOS uses WKWebView, and Linux uses WebKitGTK. The Linux build depends on a compatible WebKitGTK environment.

## Application boundary

The Tauri process is the user interface host, not the authoritative coordinator.

The preferred runtime relationship is:

1. EMRA Desktop starts or attaches to the local EMRA-D service.
2. The UI queries cluster state through the service's local API.
3. User actions invoke bounded coordinator operations.
4. Device, job, and resource updates are delivered to the UI as state changes or streamed updates.
5. Closing the desktop window does not implicitly destroy the coordinator or cancel active jobs.

The Tauri Rust layer should remain thin. It may perform UI-specific integration and manage the local service lifecycle, but it should call shared Rust domain/coordinator APIs instead of reimplementing those rules.

### IPC conventions

- Use Tauri commands for request/response actions such as listing devices, changing an allowed policy, submitting a job, or requesting cancellation.
- Use Tauri events for low-volume notifications such as a worker joining or a job changing state.
- Use Tauri channels or the service's streaming interface for progress streams where ordering or throughput matters.
- Do not stream large project assets or tensor payloads through ordinary JSON events.
- Keep frontend-facing types in a typed API wrapper and avoid scattering raw command names throughout React components.

## Security requirements

Tauri capabilities and plugin permissions must be granted explicitly and only to the windows that need them. Do not enable broad shell, filesystem, HTTP, or process capabilities as a convenience.

- Keep the Content Security Policy restrictive and document each required external origin.
- Validate all frontend-supplied values in Rust; the frontend is not a trust boundary.
- Avoid a generic command that executes arbitrary shell strings.
- Treat paths, workload manifests, imported files, and remote device messages as untrusted input.
- Keep secrets and device credentials out of frontend storage and logs.
- Separate privileged coordinator operations from read-only dashboard queries.
- Review each Tauri plugin's permissions before enabling it.

## Consequences

### Benefits

- Preserves the React and TypeScript development workflow, with file-system routing and static rendering from Next.js.
- Shares the desktop frontend across Windows, macOS, and Linux.
- Provides a Rust native integration layer aligned with the wider project.
- Produces native desktop packages without shipping a complete Chromium distribution.
- Supports separation between the desktop window and the local service.

### Costs and constraints

- System webviews differ and require cross-platform testing.
- Linux packaging depends on system libraries and distributions.
- Windows and macOS release pipelines require platform-specific signing and packaging work.
- Tauri IPC permissions and frontend/native boundaries must be designed deliberately.
- Some native features require separate platform implementations.

## Alternatives considered

- **Electron:** mature ecosystem and consistent bundled Chromium renderer, but a larger runtime footprint and less direct alignment with the Rust-first backend.
- **Flutter:** cohesive UI framework, but introduces Dart and another UI ecosystem despite the project's React/TypeScript expertise.
- **Compose Multiplatform:** a credible option for teams standardizing on Kotlin, with stable Android, iOS, and desktop UI targets; not selected because the project prioritizes React/TypeScript for desktop.

## Revisit when

Revisit if Tauri's system webview differences prevent a required UI capability, a target OS cannot be supported reliably, or native integration costs outweigh the benefits. Evaluate with tested prototypes, packaging results, and actual resource use rather than framework preference.

## Static frontend constraints

The packaged desktop frontend is a static export. Runtime Next.js server features are not available inside the Tauri bundle: do not depend on Server Actions, request-time cookies or headers, middleware/proxy, ISR, rewrites, redirects, or request-dependent Route Handlers. Generate dynamic routes at build time. Fetch live cluster state from the local daemon after the application starts, not during static generation. Keep the production Content Security Policy restrictive and use Tauri's separate `devCsp` for the local Next.js development server.

## References

- [Next.js App Router](https://nextjs.org/docs/app)
- [Next.js static exports](https://nextjs.org/docs/app/guides/static-exports)
- [Tauri Next.js integration](https://v2.tauri.app/start/frontend/nextjs/)
- [Tauri 2](https://v2.tauri.app/)
- [Calling Rust from the frontend](https://v2.tauri.app/develop/calling-rust/)
- [Calling the frontend from Rust](https://v2.tauri.app/develop/calling-frontend/)
- [Tauri capabilities](https://v2.tauri.app/security/capabilities/)
