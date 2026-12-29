# Workstream G: Architecture & Structural Complexity Audit

**Milestone:** NEQ-01  
**Generated:** 2026-12-29 22:38:28 UTC  

---

## 1. Executive Summary
Workstream G investigated architectural boundaries, layer separation, build provider contracts, and explicitly cataloged the **Protected Capabilities** that must remain uncompromised during any future refactoring.

---

## 2. Protected Architectural Capabilities
The following components represent hard-won reliability boundaries established across AL-11 through AL-14. They must NOT be refactored, consolidated, or removed without an approved Architecture Decision Record (ADR):

1. **Strict Build Provider Selection with Zero Silent Fallback:**
   - *Boundary:* `BuildOrchestrator` strictly fails if the selected build target is unavailable. It never silently switches between Local Server, Cloud API, or Companion Agent.
   - *Protection Rationale:* Silent fallback leads to developer confusion, accidental remote build billing, and non-deterministic build artifacts.
2. **In-Flight Build Provider Snapshotting:**
   - *Boundary:* Once a build begins, changing settings or switching environments does not mutate the active build worker connection.
3. **Local Windows Server Isolation vs Cloud Statics (MS-AL13.1):**
   - *Boundary:* Local server configuration never mutates static `CloudBuildConfig` properties. Each provider maintains strict isolation.
4. **Binary-Safe Project Archiving & Non-Destructive Import (MS-AL14.1):**
   - *Boundary:* ZIP archive import/export supports raw binary files (MF-3) and validates collisions before modifying workspace tree.
5. **Adaptive Tablet/Phone Shell:**
   - *Boundary:* Dual-pane responsive layout clamps splitters within safe bounds and restores tab state across app restarts.

---

## 3. Findings Register (Workstream G)

### Finding AR-001: Separation of Build Provider Client vs Service Abstractions
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/lib/android_build/providers/`
- **Observation:** Each build provider (`CloudBuildProvider`, `LocalServerBuildProvider`, `CompanionBuildProvider`) implements `BuildProvider` directly and wraps its own HTTP/WebSocket client.
- **Evidence:** Clean adherence to interface contracts verified by 15+ orchestrator isolation tests in `test/android_build/providers/`.
- **Existing Purpose:** Enforces complete runtime and configuration isolation between cloud, local, and companion execution paths.
- **Impact Area:** Maintainability, Reliability.
- **Severity:** Informational
- **Confidence:** Confirmed (Intentional & Justified Design)
- **Recommended Direction:** **PRESERVE AS-IS.** This separation is not unnecessary complexity; it guarantees that changes to one build transport cannot break another.
- **Risks and Dependencies:** Refactoring or merging these providers would violate MS-AL13.1 isolation guarantees.
- **Verification Method:** Keep all 15 provider isolation tests in CI suite.

### Finding AR-002: Dual Project Representation Between nomad_core and nomad_mobile
- **Component:** Cross-package boundary
- **Exact Location:** `packages/nomad_core` and `apps/nomad_mobile`
- **Observation:** Headless domain logic in `nomad_core` is under-utilized by `nomad_mobile`, which still maintains its own data access repositories for historical reasons.
- **Evidence:** `nomad_core` exports archive and model interfaces, but `nomad_mobile` directly imports SQLite dependencies.
- **Existing Purpose:** Incremental extraction of core logic during earlier phases.
- **Impact Area:** Architectural Cohesion, Package Reuse.
- **Severity:** Medium
- **Confidence:** Confirmed
- **Recommended Direction:** In NEQ-02, formulate an ADR to establish `nomad_core` as the single source of truth for all domain entities, positioning `nomad_mobile` purely as the Flutter presentation shell.
- **Risks and Dependencies:** High architectural blast radius. Requires formal ADR and gradual migration.
- **Verification Method:** Full workspace and archive test suite validation.

### Finding AR-003: Scattered Diagnostic Channel Protocol Parsing
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/lib/activity/diagnostic_channel_handler.dart`
- **Observation:** JavaScript diagnostic messages from preview WebView are parsed with custom string splitting and JSON decoding inside the channel handler.
- **Evidence:** File contains string prefix matching and manual JSON deserialization for `console.log`, `runtime_error`, and heartbeat messages.
- **Existing Purpose:** Bridges WebView JavaScript context to Flutter Live Activity stream.
- **Impact Area:** Maintainability, Robustness.
- **Severity:** Low
- **Confidence:** Confirmed
- **Recommended Direction:** Extract diagnostic message payload parser into a dedicated typed codec class with fuzz/boundary unit tests in NEQ-02.
- **Risks and Dependencies:** Low risk.
- **Verification Method:** Run `test/activity/live_activity_integration_test.dart`.

---
*End of Workstream G Audit.*
