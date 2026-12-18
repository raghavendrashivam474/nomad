# Nomad Cloud Build Worker — AL-5

Independent cloud-side Android APK build execution environment.
Sprint: MS-AL5-CB-FOUNDATION. Sprint docs: docs/phases/phase-AL/AL5/

## Status
CB-01.3 — cloud environment foundation.

## Toolchain (pinned to local implementation @ 369af5a)
Gradle 9.1.0 (via wrapper) | AGP 8.7.3 | Kotlin 2.0.21 | JDK 17
Android platform android-35 | build-tools 35.0.0

## Build the image
    docker build -t nomad-cloud-builder:al5 .

## Validate the toolchain
    docker run --rm nomad-cloud-builder:al5 bash -lc "cd /opt/test-project && ./gradlew --no-daemon assembleDebug && ls -la app/build/outputs/apk/debug/"

Details: docs/phases/phase-AL/AL5/BUILD_ENVIRONMENT.md