# ADR 0004: Kotlin and Jetpack Compose for the Android client

- **Status:** Accepted
- **Date:** 2026-12-14
- **Scope:** Android companion application and Android worker lifecycle

## Context

The Android application is not only a remote control panel. It is also the user-facing installation and management point for an Android device that may contribute supported compute tasks to a local EMRA cluster.

The client must provide QR pairing, connection status, resource-sharing policies, worker availability, task visibility, and user controls. It also needs access to Android APIs for network discovery, device information, battery and thermal status, notifications, background execution, and lifecycle management.

The application should be straightforward to install and use. A normal user must not need Termux, a shell, SSH, or a manually installed command-line tool to turn an Android device into an EMRA worker.

## Decision

Build apps/android-client as a native Android application using:

- Kotlin as the application language.
- Jetpack Compose for the UI.
- AndroidX lifecycle and ViewModel components for screen state.
- Kotlin coroutines and Flow/StateFlow for asynchronous work and observable state.
- Gradle with Kotlin DSL and a version catalog for dependency management.
- Android platform APIs for networking, lifecycle, battery, thermal, notifications, and protected credential storage.

The Android application is a client and worker host. It joins an existing local cluster; it is not the primary coordinator for the initial product.

## Why native Android

Jetpack Compose is Android's recommended modern native UI toolkit. It provides declarative UI, adaptive layouts, accessibility support, animation APIs, and direct integration with Android APIs.

Kotlin provides direct access to the Android SDK and a mature coroutine model. That is useful because the worker must cooperate with Android's application lifecycle rather than assume it can run indefinitely in the background.

Native development also avoids putting a cross-platform abstraction between EMRA and device-specific features that are central to worker reliability.

## Application responsibilities

The Android client owns:

1. **Onboarding and pairing:** QR scanning, invitation validation, user consent, and display of the paired coordinator.
2. **Device identity:** creation and protected storage of the device's long-term identity material.
3. **Resource reporting:** CPU architecture and topology where available, memory estimates, battery state, thermal status, and supported execution backends.
4. **Availability policy:** whether the device accepts work while the app is open, while charging, above a configured battery threshold, or only during a user-started session.
5. **Worker lifecycle:** starting and stopping a user-visible compute session, receiving work, reporting progress, and handling cancellation.
6. **Safety controls:** pausing new work when device conditions cross configured thresholds and responding to OS-imposed restrictions.
7. **User visibility:** a notification and in-app status that make active resource sharing understandable and controllable.

The client must distinguish measured values from estimates and unsupported values. It must not advertise a mobile GPU backend merely because the phone has a GPU; an execution backend must be detected and tested.

## Background execution constraints

Android background execution is governed by system rules that vary with Android version, target SDK, service type, permissions, and device-vendor behavior.

Long-running user-visible computation may require a foreground service with an appropriate declared service type and notification. Android restricts when foreground services can be started from the background, and newer Android releases add service-specific requirements and time limits. WorkManager is appropriate for deferrable, retryable work, but it is not a way to bypass foreground-service restrictions for continuous compute.

The design must therefore:

- Have the user explicitly start a compute session from a visible app state where required.
- Declare only foreground-service types that accurately describe the operation.
- Show a persistent, understandable notification while a foreground compute session is active.
- Expose pause and stop controls.
- Treat battery and thermal limits as hard scheduling constraints.
- Recover cleanly if Android kills the process or the device disconnects.
- Never promise uninterrupted background participation across all Android devices.

Device manufacturers may impose additional power-management behavior. Compatibility testing must include multiple vendors and Android versions. Any foreground-service classification must match Android's current policy and the actual operation; do not select a service type merely to obtain longer execution time.

## Kotlin/Rust boundary

Kotlin owns Android lifecycle and system API integration. The initial worker can implement its control and task logic in Kotlin while using the shared network contract.

Rust native code may later be embedded through JNI or generated bindings if a measured compute component needs to be shared with desktop workers. This boundary must be explicit, versioned, and tested on the Android ABIs being shipped. The project should not add native binding complexity before it has a reusable Rust component.

## Gradle project ownership

apps/android-client is an independent Gradle project. It owns its Gradle wrapper, Android Gradle Plugin, Kotlin plugin, version catalog, application manifest, SDK settings, signing configuration, and Android dependencies.

Do not add its Kotlin sources or Gradle files to the pnpm workspace. Root-level scripts may invoke Gradle for convenience, but Gradle remains responsible for the Android build.

## Consequences

### Benefits

- Direct access to Android system APIs and lifecycle behavior.
- Native UI patterns and tooling.
- A straightforward path to Android notifications, foreground services, and protected key storage.
- No terminal setup for users.
- A clean separation between Android-specific behavior and the shared network protocol.

### Costs and constraints

- Kotlin and Gradle introduce a separate language and build toolchain.
- Background execution cannot be guaranteed by the application.
- Device capability and thermal behavior vary by model and vendor.
- A shared Rust runtime, if introduced, adds native ABI and packaging complexity.
- Android's security model requires explicit permissions and visible user consent.

## Alternatives considered

- **Tauri mobile:** Tauri 2 has mobile targets, but the Android client depends heavily on platform-specific lifecycle and resource APIs. Native Kotlin provides direct integration.
- **React Native:** could provide a TypeScript-oriented UI, but native modules would still be required for worker lifecycle, thermal and battery monitoring, networking, and compute integration.
- **Flutter:** credible cross-platform UI, but introduces Dart and a separate application ecosystem; the Android worker still requires native integration.
- **Kotlin Multiplatform / Compose Multiplatform:** a possible future choice if EMRA needs an iOS or desktop client with a shared Kotlin UI. It is not required for a native Android client and is not selected as the main desktop framework.

## Revisit when

Revisit if iOS becomes a product requirement, a shared Kotlin client demonstrably reduces maintenance, or the Android client needs substantial cross-platform UI reuse. Do not switch frameworks solely to reduce the number of languages in the repository.

## References

- [Jetpack Compose](https://developer.android.com/compose)
- [Android background tasks](https://developer.android.com/develop/background-work/background-tasks)
- [Foreground-service restrictions](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start)
- [Foreground-service changes by Android version](https://developer.android.com/develop/background-work/services/fgs/changes)
