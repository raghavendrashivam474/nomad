# ADR-002 — Cloud toolchain versioning strategy

Date: 2026-12-19 | Status: Accepted | Scope: AL-5

## Decision
Pin the cloud toolchain to the exact versions used by the existing local
implementation at commit 369af5a:

| Component   | Version | Evidence |
|-------------|---------|----------|
| Gradle      | 9.1.0 | assets/gradle_wrapper/gradle/wrapper/gradle-wrapper.properties |
| AGP         | 8.7.3    | apps/nomad_mobile/android/settings.gradle.kts |
| Kotlin      | 2.0.21 | apps/nomad_mobile/android/settings.gradle.kts |
| JDK         | 17         | app/build.gradle.kts (JavaVersion.VERSION_17) |
| Platform    | android-35 | Android project template inspection (Block 4 Part A) |
| Build tools | 35.0.0 | paired with platform |

Gradle is obtained via the project wrapper (direct-reused asset), not a system
install — matching how the local build invokes `gradlew assembleDebug`.

## Consequences
- Environment parity with the proven local configuration.
- Image rebuild required when toolchain versions change.
- Dependency warm-up baked into the image layer (no per-build downloads).