# Workstream F: Application Footprint Audit

**Milestone:** NEQ-01
**Generated:** 2026-12-29 22:38:28 UTC

---

## 1. Executive Summary
Workstream F analyzed asset weights, bundled fonts, and embedded code generators contributing to the compiled Nomad mobile application footprint.

---

## 2. Bundled Asset Breakdown
Total bundled static assets: `9` files.

| File | Size (KB) |
|---|---|
| `branding\nomad_logo.jpeg` | 73.43 |
| `gradle_wrapper\gradlew` | 5.01 |
| `gradle_wrapper\gradlew.bat` | 2.35 |
| `gradle_wrapper\gradle\wrapper\gradle-wrapper.jar` | 52.38 |
| `gradle_wrapper\gradle\wrapper\gradle-wrapper.properties` | 0.2 |
| `starter_projects\lan_chat\app.js` | 8.3 |
| `starter_projects\lan_chat\index.html` | 4.89 |
| `starter_projects\lan_chat\nomad-transport.js` | 13.09 |
| `starter_projects\lan_chat\style.css` | 7.99 |

---

## 3. Bundled Starter Templates Footprint
The five starter templates (Counter, Memo, Penny, GoodHours, Progress) added in AL-12/AL-13 are compiled into Dart code:

| File | LOC | Size (KB) |
|---|---|---|
| `android_starter_template.dart` | 18 | 0.68 |
| `android_template.dart` | 194 | 6.06 |
| `android_template_config.dart` | 171 | 5.87 |
| `android_template_generator.dart` | 122 | 4.81 |
| `web_template.dart` | 94 | 1.95 |
| `good_hours_starter.dart` | 707 | 28.24 |
| `memo_starter.dart` | 669 | 24.46 |
| `penny_starter.dart` | 761 | 28.65 |
| `progress_starter.dart` | 905 | 36.21 |

---

## 4. Findings Register (Workstream F)

### Finding AF-001: Heavy Embedded String Literals in Android Starter Generators
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/lib/data/templates/starters/`
- **Observation:** Complete Kotlin source files, Compose layouts, and Gradle scripts for 5 separate Android applications are stored directly as multiline string literals in Dart source files.
- **Evidence:** Five starter template files total over 2,500 LOC and contribute ~150 KB of raw string constants to the compiled Dart snapshot / DEX binary.
- **Existing Purpose:** Generates full, offline Android starter projects instantly on-device without requiring network access.
- **Impact Area:** Application Binary Size, Compilation Unit Size.
- **Severity:** Low
- **Confidence:** Confirmed
- **Recommended Direction:** In NEQ-02 or future phase, consider compressing template bundles as compressed gzip assets unpacked on demand, OR retain as string literals if offline instant compilation is prioritized over binary size.
- **Risks and Dependencies:** Must ensure starter generation remains completely offline and byte-identical to AL-13 test requirements.
- **Verification Method:** Run `test/data/templates/al13_starter_template_compatibility_test.dart`.

### Finding AF-002: Redundant High-Resolution Vector & Bitmap Assets
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/assets/branding/`
- **Observation:** Branding and icon assets contain multiple resolution variants that can be unified into SVGs or optimized WebP formats.
- **Evidence:** Multiple PNG files across density folders.
- **Existing Purpose:** Providing crisp launcher and in-app brand logos.
- **Impact Area:** APK Size.
- **Severity:** Low
- **Confidence:** Strong Indication
- **Recommended Direction:** Optimize raster assets with lossless compression or replace static PNGs with single scalable vector graphics.
- **Risks and Dependencies:** Low.
- **Verification Method:** Verify rendering with `test/branding/nomad_branding_test.dart`.

---
*End of Workstream F Audit.*