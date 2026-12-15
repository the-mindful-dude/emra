# Android client

The Android client is the native Android companion for an EMRA cluster. Its current implementation direction is **Kotlin, Jetpack Compose, AndroidX, coroutines, and Gradle**.

This directory currently contains documentation only. No Android application or Gradle project has been created.

## Responsibilities

The Android application has two related roles:

- **Cluster client:** connect to a coordinator, complete QR-based pairing, inspect cluster state, manage this device's participation policy, and submit or monitor workloads.
- **Worker host:** report device capabilities, accept compatible tasks when permitted, execute them within Android's lifecycle constraints, and return results and telemetry.

A device can submit work without contributing compute. It can also contribute compute without being the device that originally submitted the job.

## Native Android boundary

Use Android APIs directly for capabilities that depend on the operating system:

- Local network discovery, connectivity, and protected device identity.
- Battery, charging, memory, and thermal telemetry.
- Notifications, foreground services, and worker-session lifecycle.
- File selection, scoped storage, and user-approved project access.
- Hardware and execution-backend detection.

Jetpack Compose owns the Android UI. ViewModels and state holders expose observable screen state; coroutines and Flow handle asynchronous work and event streams.

Do not promise continuous background execution. Android may restrict or terminate background work, and device manufacturers may apply additional power-management behavior. Long-running compute must be user-visible, use an appropriate foreground-service design where permitted, expose pause and stop controls, and respect battery and thermal limits.

## Planned layout

Keep Android under its own Gradle build:

~~~text
apps/android-client/
  app/
    src/main/
      AndroidManifest.xml
      kotlin/
  gradle/
    libs.versions.toml
  gradlew
  gradlew.bat
  settings.gradle.kts
  build.gradle.kts
~~~

The precise module layout can evolve with the first implementation. Keep the Gradle wrapper and version catalog inside this project. Do not add Android sources or Android dependencies to the pnpm workspace.

## Relationship to EMRA-D

The Android client connects to the same versioned control and execution contracts used by desktop workers. It must not implement a separate scheduler or invent Android-only job semantics.

Worker eligibility is determined by workload requirements and capabilities actually detected on the device. A phone must not advertise a Blender, CUDA, Vulkan, or other execution backend unless a compatible runtime has been installed and validated on that device.

For early releases, Android is a client and worker—not the default cluster coordinator. The desktop EMRA-D service is the more reliable initial control point for long-running jobs. A future mobile-led cluster can be evaluated separately, with explicit handling for coordinator availability, battery consumption, network reachability, and Android process lifecycle.

## Kotlin Multiplatform direction

Keep the current Android implementation native. Kotlin Multiplatform is an option for sharing Kotlin code when another Kotlin target becomes real, especially an iOS client.

Start by sharing platform-independent code such as API models, validation, serialization, authentication workflows, and client-side state logic. Keep Android lifecycle, foreground-service management, thermal and battery integration, and platform permissions in Android-specific source sets.

Compose Multiplatform can later share UI between Android, iOS, and desktop. Do not adopt shared UI merely to reduce the number of languages in the repository; first prove that the target applications benefit from the same interaction model. The Tauri desktop application remains separate unless a deliberate architecture decision replaces it.

## Development workflow

Gradle owns Android dependencies, SDK configuration, compilation, tests, and packaging. pnpm does not install or build this application.

When the Gradle project is created, use the wrapper committed in this directory. Typical commands will be:

~~~sh
./gradlew tasks
./gradlew assembleDebug
./gradlew test
~~~

The actual module-qualified task names will be confirmed when the Gradle settings and modules exist.

Install or verify shared repository prerequisites from the repository root:

~~~sh
pnpm run deps:install
pnpm run deps:check
~~~

Android Studio, a compatible JDK, the Android SDK, and accepted SDK licenses remain separate Android setup requirements. The repository prerequisite script does not download the Android SDK or accept licenses on your behalf.
