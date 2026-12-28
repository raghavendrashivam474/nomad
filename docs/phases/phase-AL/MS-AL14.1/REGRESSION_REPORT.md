# REGRESSION REPORT
## MS-AL14.1: Adaptive Workspace & Project Import Experience

### 1. Regression Scope
Full suite regression testing executed against all Nomad subsystems:
- **Core Domain & Repositories**: `packages/nomad_core`
- **Mobile Subsystems**:
  - Live Web Activity & Server: `test/activity/`, `test/server/`
  - Android Build & Local Host Provider: `test/android_build/`
  - Portability & Archive Engine: `test/portability/`
  - Workspace, Editor & Navigation UI: `test/ui/`, `test/app/`

---

### 2. Protected Capabilities Audit

| Protected Capability | Verification Method | Outcome |
| :--- | :--- | :---: |
| **AL-11 Auth Tokens & GitHub/Codespaces** | Static audit & auth test suites | **Intact (Unmodified)** |
| **Local Windows Build Server & Discovery** | `test/android_build/providers/` | **100% Pass** |
| **BuildEnvironmentState Persistence** | `test/android_build/build_environment_state_test.dart` | **100% Pass** |
| **Starter Templates (Web & Android)** | `test/web/`, `test/data/` | **100% Pass** |
| **AL-14 Security Validator & Zip-Slip Protection** | `test/portability/project_archive_service_test.dart` | **100% Pass** |
| **Single-AppBar Phone Layout (<600px)** | `test/ui/workspace_responsive_header_test.dart` | **100% Pass** |