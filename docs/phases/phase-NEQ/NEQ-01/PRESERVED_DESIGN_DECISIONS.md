# Preserved Design Decisions & Future Reconsideration Options

**Milestone:** NEQ-01 — Codebase Audit & Change Proposals  
**Baseline:** v-AL-14.1 (Commit: `0158e67`)  
**Created:** 2026-12-29 22:46:01 UTC  
**Purpose:** Documents architectural and implementation patterns that were **intentionally preserved** during the NEQ-01 audit. These are not permanent prohibitions — they are correct decisions for the current product stage that may be revisited when specific trigger conditions are met.

> **How to use this document:**  
> When a future engineering discussion raises the question *"Should we refactor X?"*, check this register first. If the pattern is listed here, the trigger conditions will tell you whether the time has come to revisit it.

---

## Decision PDD-001: Embedded Kotlin Starter Templates as Dart String Literals

### Current State
Five complete Android starter applications (Counter, Memo, Penny, GoodHours, Progress) are embedded as multiline Dart string literals inside `apps/nomad_mobile/lib/data/templates/starters/`. This totals approximately 2,500+ LOC and ~150 KB of compiled string constants in the application binary.

### Why This Was Preserved
1. **Offline-first guarantee:** Starter projects generate instantly on-device with zero network dependency. This is a core product differentiator for Nomad's target audience (students, offline learners, field developers).
2. **Byte-identical reproducibility:** The AL-13 compatibility test suite (`al13_starter_template_compatibility_test.dart`) verifies that generated output is byte-identical across runs. Externalizing templates would introduce a new failure surface (asset loading, decompression, file I/O).
3. **Zero runtime cost:** Dart string literals are compiled into the application snapshot. There is no parsing, deserialization, or I/O overhead at generation time.
4. **Test coverage is complete:** All five starters have dedicated integration tests verifying package namespacing, Gradle customization, manifest patching, and cross-template isolation.

### Reconsideration Triggers
Revisit this decision if **any** of the following conditions are met:

| Trigger | Why It Matters |
|---|---|
| Starter count exceeds 10 templates | Binary size contribution becomes non-trivial (>500 KB) |
| Templates require dynamic updates | String literals cannot be patched without app store release |
| APK size becomes a store listing concern | Google Play size thresholds or user complaints about download size |
| Template complexity grows beyond single-file Kotlin | Multi-module Gradle projects with native C++ or Compose Multiplatform would be impractical as string literals |
| A/B testing of starter variants is needed | String literals cannot be swapped at runtime |

### Future Implementation Options (When Triggered)
- **Option A:** Compress templates as gzip-encoded base64 assets in `assets/templates/`, decompressed on first use. Retains offline capability; reduces binary size by ~60%.
- **Option B:** Ship templates as a downloadable asset pack via Google Play Asset Delivery. Eliminates binary weight entirely but requires network on first use.
- **Option C:** Hybrid approach — ship Counter and Memo as embedded literals (instant), download advanced starters on demand.

### Cross-References
- Finding: `AF-001` (Application Footprint Audit)
- Proposal: `CP-010` (Preservation)
- Tests: `test/data/templates/starters/`

---

## Decision PDD-002: Strict Build Provider Isolation (Cloud / Local / Companion)

### Current State
Three independent build providers — `CloudBuildProvider`, `LocalServerBuildProvider`, and `CompanionBuildProvider` — each maintain their own HTTP client, configuration object, authentication state, and lifecycle management. They share the `BuildProvider` interface but have zero shared internal implementation. The `BuildOrchestrator` selects exactly one provider per build and **strictly fails** if the selected target is unavailable (no silent fallback).

### Why This Was Preserved
1. **Zero silent fallback guarantee:** This is the single most important reliability property in the build system. If a developer selects "Cloud Build" and the cloud server is unreachable, the orchestrator reports the failure honestly. It never silently redirects to the local server or companion agent. This prevents accidental remote billing, non-deterministic build artifacts, and developer confusion.
2. **MS-AL13.1 isolation verification:** The `local_server_isolation_test.dart` suite explicitly proves that Local Server configuration never mutates `CloudBuildConfig` static properties. Merging providers would make this isolation impossible to guarantee.
3. **In-flight snapshot immutability:** Once a build begins, the active provider connection is snapshotted. Changing settings mid-build does not redirect the in-flight worker. Separate provider instances make this trivially safe.
4. **Independent failure domains:** A bug in the Companion Agent WebSocket protocol cannot crash the Cloud HTTP client. A TLS certificate issue on the Local Server cannot corrupt Cloud authentication tokens.
5. **Test coverage is comprehensive:** 15+ provider isolation and orchestrator integration tests verify every boundary condition including disconnection, checksum mismatch, cancellation, timeout, and retry.

### Reconsideration Triggers
Revisit this decision if **any** of the following conditions are met:

| Trigger | Why It Matters |
|---|---|
| A fourth or fifth build provider is added | N separate implementations may become unwieldy; a shared transport layer with per-provider adapters could reduce boilerplate |
| Build providers need shared retry/circuit-breaker logic | Currently each provider implements its own timeout and retry; a shared resilience layer could reduce duplication |
| Cross-provider build handoff is required | If a build can start locally and migrate to cloud mid-execution, strict isolation becomes an obstacle |
| Provider configuration unification is demanded by UX | If users need a single "build settings" screen that configures all providers simultaneously, the isolated config model may need a facade |
| WebSocket replaces HTTP polling for all providers | A shared WebSocket transport layer could justify merging client implementations |

### Future Implementation Options (When Triggered)
- **Option A:** Introduce a shared `BuildTransport` abstraction (HTTP, WebSocket, gRPC) while keeping provider logic and configuration isolated. Reduces client boilerplate without violating isolation.
- **Option B:** Add a `BuildProviderFacade` that presents unified configuration to the UI layer while internally delegating to isolated provider instances. Preserves runtime isolation; simplifies settings UX.
- **Option C:** Shared resilience middleware (circuit breaker, retry with backoff, health caching) injected into each provider via composition rather than inheritance.

### Cross-References
- Finding: `AR-001` (Architecture Audit)
- Proposal: `CP-010` (Preservation)
- Tests: `test/android_build/providers/` (all isolation and integration tests)
- Protected Capability: MS-AL13.1 Provider Isolation & Codespaces Protection Gate

---

## Decision PDD-003: Bounded 200-Event Live Activity Buffer

### Current State
`ActivityController` maintains an in-memory ring buffer of live diagnostic events (console logs, JavaScript errors, build status changes, resource load failures) with a hard cap of `maxEvents = 200`. When the buffer is full, the oldest event is evicted. Session boundaries are enforced — events from a previous session are ignored. The buffer is tested for eviction, session isolation, uniqueness of event IDs, and malformed payload rejection.

### Why This Was Preserved
1. **Bounded memory consumption:** The 200-event cap prevents unbounded memory growth during long preview sessions with verbose console output. At ~200 bytes per event, the total buffer footprint is approximately 40 KB — negligible on any modern device.
2. **Proven eviction correctness:** The `activity_controller_test.dart` suite explicitly verifies that eviction removes the oldest events, preserves the newest, and maintains correct ordering. This is not an assumption — it is a tested invariant.
3. **Session boundary enforcement:** Events from a previous preview session are silently discarded, preventing stale diagnostics from confusing the user after a page reload.
4. **Malformed payload resilience:** Oversized and malformed JavaScript diagnostic payloads are safely rejected without crashing the event bus.
5. **No persistence requirement:** Live Activity events are ephemeral by design. They represent the *current* preview session, not historical logs. Persisting them to disk would add I/O overhead with no user benefit.

### Reconsideration Triggers
Revisit this decision if **any** of the following conditions are met:

| Trigger | Why It Matters |
|---|---|
| Users request persistent build/diagnostic history | The in-memory buffer is lost on app restart; a SQLite-backed event log would be needed |
| Event payload size grows significantly | If events start carrying full stack traces, source maps, or binary screenshots, 200 events may exceed acceptable memory |
| Real-time event streaming to external tools is needed | A ring buffer is a dead-end for external consumers; a pub/sub or event-sourcing architecture would be required |
| Multi-session diagnostic comparison is requested | Users may want to compare errors between preview runs, requiring persistent session-tagged storage |
| The 200-event cap is hit frequently in practice | If users report missing diagnostics because old events were evicted too quickly, the cap or eviction strategy needs tuning |

### Future Implementation Options (When Triggered)
- **Option A:** Increase `maxEvents` to 500 or 1000 with a configurable setting. Simplest change; still bounded.
- **Option B:** Implement tiered retention — keep all errors/warnings indefinitely, evict only `info` and `debug` events. Preserves important diagnostics while controlling memory.
- **Option C:** Back the buffer with a SQLite `diagnostic_events` table with automatic pruning (e.g., keep last 7 days or last 5000 events). Enables persistent history and cross-session queries.
- **Option D:** Stream events to an external diagnostic service or local log file via a `StreamController.broadcast()` while keeping the in-memory ring buffer for the UI panel.

### Cross-References
- Finding: `RE-003` (Runtime Efficiency Audit)
- Proposal: `CP-010` (Preservation)
- Tests: `test/activity/activity_controller_test.dart` (25 tests)
- Related: `test/activity/live_activity_integration_test.dart`

---

## How to Update This Document

When a reconsideration trigger is met and a decision is revisited:
1. Update the relevant PDD entry status from **PRESERVED** to **REVISITED**.
2. Create a new ADR (Architecture Decision Record) documenting the change.
3. Reference the ADR in the PDD entry.
4. Update the associated proposals in `CHANGE_PROPOSALS.md`.

---

*This document is a living register. It should be reviewed at the start of each NEQ milestone to determine whether any preserved decisions are ready for reconsideration.*
