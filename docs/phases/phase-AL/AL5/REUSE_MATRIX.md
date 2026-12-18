# Component Reuse Matrix — AL-5 Cloud Build Foundation

> **Status:** Preliminary (CB-01.2)
> **Baseline commit:** `369af5a`
> **Date:** 2026-12-19

---

## Classification Key

| Class            | Meaning                                                    |
|------------------|------------------------------------------------------------|
| **Direct**       | Copy with no functional modification                       |
| **Adaptable**    | Copy and independently adapt for Linux/cloud execution     |
| **Conceptual**   | Preserve the design/logic, implement differently            |
| **Local Only**   | Retain exclusively in the Termux implementation            |

---

## Reuse Decisions

### A. Template & Build Assets

| Component                    | Source Path                                              | Class       | Rationale |
|------------------------------|----------------------------------------------------------|-------------|-----------|
| Gradle wrapper (template)    | `apps/nomad_mobile/assets/gradle_wrapper/`             | **Direct**  | Standard Gradle wrapper, platform-independent. Copy as-is into cloud worker templates. |
| Gradle wrapper properties    | `apps/nomad_mobile/assets/gradle_wrapper/gradle/wrapper/gradle-wrapper.properties` | **Direct** | Version-pinned wrapper config. Must match Gradle 9.1.0. |
| Android project template     | TBD (inspect `assets/` and materializer logic)          | **Adaptable** | May contain device-specific paths or assumptions. Inspect before copying. |

### B. Build Execution Logic

| Component                    | Source Path                                              | Class       | Rationale |
|------------------------------|----------------------------------------------------------|-------------|-----------|
| AndroidBuildService          | `apps/nomad_mobile/lib/android_build/android_build_service.dart` | **Adaptable** | Core Gradle invocation logic is reusable, but Termux path assumptions must be replaced with Linux paths. |
| BuildErrorClassifier         | `apps/nomad_mobile/lib/android_build/build_error_classifier.dart` | **Adaptable** | Error categorization logic is platform-independent. May need minor import adjustments. |
| setup_termux.sh              | `experiments/android_lab_on_device/companion_agent/setup_termux.sh` | **Local Only** | Termux-specific. Cloud env uses Dockerfile instead. |

### C. Orchestration & State

| Component                    | Source Path                                              | Class       | Rationale |
|------------------------------|----------------------------------------------------------|-------------|-----------|
| BuildOrchestrator            | `apps/nomad_mobile/lib/android_build/providers/build_orchestrator.dart` | **Conceptual** | The state machine and lifecycle concepts inform the cloud worker's state model, but the cloud worker is simpler (no multi-provider selection). |
| BuildProvider (abstract)     | `apps/nomad_mobile/lib/android_build/providers/build_provider.dart` | **Conceptual** | The interface contract informs the cloud worker's input/output contract. |
| CompanionBuildProvider       | `apps/nomad_mobile/lib/android_build/providers/companion_build_provider.dart` | **Local Only** | Specific to Termux agent communication. |
| LocalHostBuildProvider       | `apps/nomad_mobile/lib/android_build/providers/local_host_build_provider.dart` | **Local Only** | Specific to on-device local execution. |
| AndroidBuildController       | `apps/nomad_mobile/lib/android_build/android_build_controller.dart` | **Conceptual** | UI-facing controller. Cloud worker has no UI. Lifecycle concepts are useful. |

### D. Artifact Handling

| Component                    | Source Path                                              | Class       | Rationale |
|------------------------------|----------------------------------------------------------|-------------|-----------|
| ArtifactManager              | `apps/nomad_mobile/lib/android_build/artifact_manager.dart` | **Adaptable** | APK discovery and validation logic is reusable. Storage paths need adaptation for cloud workspace. |
| SHA-256 verification         | (within ArtifactManager or build_result)                  | **Direct**  | Checksum logic is platform-independent. |

### E. Project Materialization

| Component                    | Source Path                                              | Class       | Rationale |
|------------------------------|----------------------------------------------------------|-------------|-----------|
| ProjectMaterializer          | (referenced in tests: `project_materializer_test.dart`)  | **Adaptable** | Converts Nomad project → buildable Android project. Core logic reusable; file paths need Linux adaptation. |

### F. Companion Agent (Server)

| Component                    | Source Path                                              | Class       | Rationale |
|------------------------------|----------------------------------------------------------|-------------|-----------|
| agent.dart (Shelf server)    | `experiments/android_lab_on_device/companion_agent/agent.dart` | **Local Only** | The cloud worker replaces this entirely. No runtime dependency. |
| Companion provider test      | `experiments/android_lab_on_device/companion_agent/companion_provider_test.dart` | **Local Only** | Tests the local agent contract. |

### G. Tests

| Component                    | Source Path                                              | Class       | Rationale |
|------------------------------|----------------------------------------------------------|-------------|-----------|
| Build error classifier tests | `test/android_build/build_error_classifier_test.dart`  | **Adaptable** | Reuse test patterns for cloud error classification. |
| Artifact manager tests       | `test/android_build/artifact_manager_test.dart`        | **Adaptable** | Reuse test patterns for cloud artifact verification. |
| Project materializer tests   | `test/android_build/project_materializer_test.dart`    | **Adaptable** | Reuse test patterns for cloud materialization. |
| Orchestrator tests           | `test/android_build/providers/build_orchestrator_test.dart` | **Conceptual** | Inform cloud worker state transition tests. |

---

## Provenance Log

| # | Component              | Source commit | Copied to (cloud) | Modified? | Verified by |
|---|------------------------|---------------|--------------------|-----------|-------------|
|   | _(to be filled during implementation)_ | `369af5a` | | | |

---

_This matrix will be updated as implementation proceeds and actual copy decisions are made._
_Every copied file must have a provenance entry before CB-01.4 sign-off._
| 2 | Android template config & files | 369af5a | cloud-build-worker/templates/android/ | Yes — adapted to Kotlin DSL 8.7.3/35 | CB-01.4 worker materialization tests |
| 3 | Build error classifier logic | 369af5a | cloud-build-worker/src/error_classifier.py | Yes — Python 3 standard lib port | CB-01.4 error classification unit tests |
| 4 | Artifact discovery & SHA-256 | 369af5a | cloud-build-worker/src/verifier.py | Yes — Python 3 hashlib port | CB-01.4 APK verification unit tests |
