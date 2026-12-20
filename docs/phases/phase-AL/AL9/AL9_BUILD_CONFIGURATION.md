# AL-9 Build Configuration & Final Product Artifact Record

**Milestone:** AL-9 (Reliability, Real-Device Validation & Product Readiness)  
**Artifact Name:** Nomad.debug.apk  
**Generated Date:** 2026-12-20 20:12:42  
**Git Branch:** `feature/AL9-reliability-device-validation`  
**Base Commit:** `b9870385321a45a5df42b665d702aecb41736807` (`v-AL-8`)  

---

## 1. Product Artifact Specifications

- **Target File:** `build/artifacts/Nomad.debug.apk`
- **File Size:** 165.3 MB (173,331,193 bytes)
- **SHA-256 Digest:** `7647FEF792143025694B5B1217DADAD5CA9889EF4F18A52229E3DD819FC2CC2F`
- **Application ID:** `com.nomadlab.nomad_mobile`
- **Min Android SDK:** 24 (Android 7.0 Nougat)
- **Target Android SDK:** 34 / 37 (Android 14+)

---

## 2. Deterministic Build Command

```bash
cd apps/nomad_mobile
flutter build apk --debug

```

Staged automatically to:

```bash
cp apps/nomad_mobile/build/app/outputs/flutter-apk/app-debug.apk build/artifacts/Nomad.debug.apk

```

---

## 3. Host Toolchain & Compilation Environment

* **Flutter SDK:** 3.44.2 (Channel stable, Dart 3.12.2)
* **Android Gradle Plugin:** 8.5.0
* **Gradle Runtime:** 9.1.0
* **OpenJDK:** 17.0.12 (Eclipse Adoptium)
* **Target Architecture:** ARM64-v8a / ARMv7 / x86_64
* **Cleartext Traffic Policy:** `android:usesCleartextTraffic="true"` enabled for local LAN Cloud Build

---

## 4. Companion Cloud Services Stack

* **FastAPI Endpoint:** `http://0.0.0.0:8000` (`cloud-build-api`)
* **Python Runtime:** Python 3.13.14 x86_64
* **Worker Subprocess:** Windows `cmd.exe /c gradlew.bat` / POSIX `gradlew`