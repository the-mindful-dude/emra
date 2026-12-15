# Shared UI

This package is reserved for reusable **React and TypeScript components** shared by EMRA's web-based interfaces, beginning with the Tauri desktop application.

It currently contains documentation only. There is no package manifest, component implementation, styling system, or build configuration.

## Purpose

Keep reusable presentation primitives in one place when a second consumer or a clear shared ownership boundary exists. The package may eventually contain:

- Buttons, inputs, dialogs, menus, tabs, and navigation primitives.
- Device, worker, workload, and resource-policy presentation components.
- Shared layout patterns, typography, spacing, and color tokens.
- Accessible status indicators, progress views, and empty/error states.
- Component tests, stories, and usage examples.

Do not move every desktop component here automatically. A component belongs in this package when it is genuinely reusable and its API can remain independent of one screen or one application workflow.

## Framework boundary

This is a React package, not a cross-platform UI layer for every EMRA client.

- Tauri Desktop consumes React components from this package.
- The Android client uses Kotlin and Jetpack Compose.
- A future iOS client may use SwiftUI or Compose Multiplatform.
- Share design principles and interaction semantics across platforms, not framework-specific component implementations.

Do not introduce React Native, webview wrappers, or platform bridges here to make Android consume React components.

## Component conventions

Keep the package presentation-focused:

- Accept state and callbacks through component props.
- Keep network access, device discovery, scheduler decisions, and job orchestration out of UI components.
- Prefer composition over large components with unrelated configuration flags.
- Support keyboard navigation, visible focus, screen readers, and reduced-motion preferences.
- Expose deliberate variants and sizes; avoid styling APIs that mirror one screen.
- Keep application-specific routes and navigation composition in the consuming application.
- Avoid importing Tauri APIs or Rust implementation details.

Use semantic component names and stable exports. Keep internal implementation files private unless consumers have a clear reason to import them.

## Styling and assets

Establish design tokens before building a large component catalogue. Tokens should describe purpose—surface, text, border, emphasis, spacing, radius, and typography—rather than encode one screen's arbitrary values.

Use accessible contrast and clear state distinctions. A status must not rely on color alone. Give every icon-only control an accessible name.

Assets should be intentional, licensed, and stored with source or attribution information. Do not add decorative images where a semantic icon or clear text communicates the state more accurately.

## Package integration

When implemented, add the package manifest under packages/ui so it is picked up by the root packages/* pnpm workspace pattern. Export only supported public entry points and consume it from desktop through a workspace dependency.

The package should own its build, type-check, lint, and test scripts. Keep runtime dependencies in the package manifest and avoid relying on accidental hoisting from the repository root.

Do not make this package depend on packages/api-client. UI primitives should remain usable with mock state, local state, and different data sources.

## Validation

Test components in isolation and in the desktop application. Check keyboard operation, screen-reader labels, focus behavior, responsive layouts, disabled/loading/error states, and visual consistency.

Do not create the package manifest or component source until the first real consumer and component boundary are clear.
