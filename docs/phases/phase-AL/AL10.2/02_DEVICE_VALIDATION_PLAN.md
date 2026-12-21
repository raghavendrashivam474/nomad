# AL-10.2 Device Validation Plan & Execution Protocol

## Target Validation Environment
- **Device Model**: Physical Android Hardware (or API 34+ Emulator)
- **OS Version**: Android 12+ (API 31–34)
- **Nomad Build**: Feature branch `fix/AL10.2-android-starter-reliability` (commit `ce21987`)

---

## Verification Matrix

| Step | Test Objective | Expected Behavior | Status |
| :--- | :--- | :--- | :--- |
| **D-1** | Project Creation | Project named "Counter Demo" generates Compose starter files via `AndroidTemplateConfig` | Pending Device Run |
| **D-2** | Cloud Build Execution | Cloud worker builds APK without nesting errors; logs show `compileDebugKotlin` compiling `MainActivity.kt` | Pending Device Run |
| **D-3** | Artifact Download & SHA | APK downloaded to device; SHA-256 matches build manifest | Pending Device Run |
| **D-4** | Installation (`adb install`) | Installs cleanly with package name `com.nomad.counterdemo` or custom namespace | Pending Device Run |
| **D-5** | App Launch | Launches immediately without `ClassNotFoundException` or `ActivityNotFoundException` | Pending Device Run |
| **D-6** | Display Name | Home screen app icon displays "Counter Demo" (not UUID/timestamp) | Pending Device Run |
| **D-7** | Interactive UI | Compose UI renders title, counter text `"Count: 0"`, and button `"Increment"` | Pending Device Run |
| **D-8** | State Interaction | Tapping button increments counter (`0 -> 1 -> 2`); state survives recomposition | Pending Device Run |
| **D-9** | Preserved Capabilities | SAF export, `ArtifactManager` cache retention, Share Sheet all functional | Pending Device Run |

---

## ADB Inspection Commands

```bash
# 1. Inspect package and main activity in generated APK
aapt dump badging <path-to-apk>/app-debug.apk | grep -E "package: name|application-label|launchable-activity"

# 2. Verify compiled classes inside APK dex
unzip -l <path-to-apk>/app-debug.apk | grep "classes.dex"

# 3. Stream logcat during launch
adb logcat -c
adb logcat -s AndroidRuntime:E NomadBuild:D ActivityTaskManager:I

```

---

## Validation Evidence Template

```text
[EVIDENCE LOG]
Date: YYYY-MM-DD
Device: <Device / Model Name>
Android Version: <OS / API Level Version>
Package Name: com.nomad.counterdemo
Application Label: Counter Demo
Launch Status: SUCCESS (0 crashes)
UI Interaction: Counter incremented from 0 to 5 successfully
SHA-256: <apk-sha256-hash>

```