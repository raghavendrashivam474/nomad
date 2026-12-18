# Cloud Build Environment — AL-5 (CB-01.3)

> Pinned to the existing local implementation at commit 369af5a.
> Environment: Docker image `nomad-cloud-builder:al5`

## Toolchain

| Component     | Version                  | Source of truth |
|---------------|--------------------------|-----------------|
| Base image    | eclipse-temurin:17-jdk-jammy | ADR-002 (glibc required by aapt2) |
| JDK           | Temurin 17               | apps/nomad_mobile/android/app/build.gradle.kts (VERSION_17) |
| Gradle        | 9.1.0 (via wrapper) | apps/nomad_mobile/assets/gradle_wrapper/.../gradle-wrapper.properties |
| AGP           | 8.7.3                  | apps/nomad_mobile/android/settings.gradle.kts |
| Kotlin        | 2.0.21               | apps/nomad_mobile/android/settings.gradle.kts |
| Platform      | android-35  | Android project template inspection (Block 4 Part A) |
| Build tools   | 35.0.0          | paired with pinned platform |
| min/target SDK| 24 / 35 | template inspection |

## Build

    docker build -t nomad-cloud-builder:al5 cloud-build-worker/

First build downloads ~1.5–2 GB (JDK base + SDK + Gradle distribution + Maven deps).
Expect 10–30 minutes depending on network.

## Validate

    docker run --rm nomad-cloud-builder:al5 bash -lc "cd /opt/test-project && ./gradlew --no-daemon assembleDebug && ls -la app/build/outputs/apk/debug/ && sha256sum app/build/outputs/apk/debug/*.apk"

## Design notes

- **Gradle via wrapper, not system install**: mirrors the local invocation
  (`gradlew assembleDebug`) and is the first *Direct reuse* provenance entry.
- **Dependency warm-up is baked into the image layer**: the minimal project is
  compiled once during `docker build`, so per-build network usage is near zero.
- **Rebuild triggers**: any change to Gradle/AGP/Kotlin/SDK versions or to the
  dependency set requires an image rebuild.
- **Resource expectation**: build runs comfortably under 4 GB RAM / 2 CPUs.