# Post-Milestone Report — NEQ-01: Codebase Audit & Change Proposals

**To:** Senior Engineering Review
**Project:** Nomad
**Initiative:** Nomad Engineering Quality (NEQ)
**Milestone:** NEQ-01
**Baseline:** v-AL-14.1 (merge commit `0158e67` — MS-AL14.1 Adaptive Workspace & Project Import Experience)
**Branch:** `main`
**Execution mode:** Read-only audit, evidence collection, documentation, change proposals
**Implementation authorization:** Not granted; none exercised
**Final state:** 476/476 tests passing · 0 production files modified · 17 audit documents delivered

---

## 1. What This Milestone Was

NEQ-01 was a structured engineering audit of the Nomad codebase at the v-AL-14.1 milestone. The mandate was to answer five questions with evidence rather than opinion:

1. What unnecessary complexity or overhead exists?
2. Where exactly does it exist?
3. What evidence demonstrates it is a problem?
4. What should change, and why?
5. What risks and verification requirements accompany each proposed change?

The explicit non-goal was code modification. NEQ-01 was an audit and proposal milestone; NEQ-02 is where approved changes get implemented.

---

## 2. What Was Executed (Phase by Phase)

### Phase 1 — Repository orientation and baseline establishment

Executed a git identity capture: branch, HEAD commit, exact tag match, working tree cleanliness, untracked files, and top-level directory structure. Established the `docs/phases/phase-NEQ/NEQ-01/` documentation root and wrote the first `BASELINE_SNAPSHOT.md`.

**Key observation:** the repository carried no exact `v-AL-14.1` git tag on HEAD. The current commit (`0158e67`) is the MS-AL14.1 merge commit, the tree was clean, and there was no divergence — so the merge commit was formally adopted as the audit baseline anchor and the discrepancy was documented rather than silently assumed. Per the charter, nothing was reset, stashed, or retagged.

### Phase 2 — Component inventory, charter, and methodology

Performed a manifest-level component discovery (excluding build outputs) and produced:

- `SPRINT_CHARTER.md` — mission, authorized/prohibited actions, protected capabilities, exit criteria.
- `AUDIT_METHODOLOGY.md` — the 7-prefix finding taxonomy (CQ/RD/DC/DP/RE/AF/AR), the mandatory 13-point finding schema, and the proposal standard `Evidence → Reason → Expected Benefit → Risk → Verification → Approval`.
- Component inventory appended to `BASELINE_SNAPSHOT.md`: 3 Dart/Flutter packages, 6 Gradle configurations, 5 test suites.

### Phase 3 — Baseline verification (the health gate)

Ran the full automated suites without modifying code:

- `packages/nomad_core`: **20/20 tests passed**
- `apps/nomad_mobile`: **456/456 tests passed**
- **Total: 476/476 green**

This is the single most important baseline fact: every subsequent finding is measured against a fully green, functioning product. No Python test suites were located in the active source tree (recorded as an uninvestigated area, not assumed absent).

### Phase 4 — Code Quality & Redundancy (Workstreams A & B)

Pattern and structural scans over the full `lib/` trees produced:

- 14 files exceeding 400 LOC (God-widget risk, `WorkspaceView` the most significant).
- 23 generic catch sites lacking stack-trace propagation in async/build paths.
- Cross-package model duplication between `nomad_core` and `nomad_mobile`.

Deliverables: `CODE_QUALITY_AUDIT.md` (CQ-001..003), `REDUNDANCY_REGISTER.md` (RD-001..003).

### Phase 5 — Dead Code & Dependencies (Workstreams C & D)

- Reference-scanned every file in `nomad_mobile/lib` → 1 candidate orphan (flagged at appropriate confidence; dynamic registration not ruled out, per methodology).
- Parsed `pubspec.yaml` and cross-checked all 10 declared third-party packages against actual `package:` imports → **0 unused dependencies** (unusually clean).
- Flagged the isolated `experiments/android_lab_on_device/companion_agent` spike and legacy scripts for a deferred maintenance pass.

Deliverables: `DEAD_CODE_AND_FILE_AUDIT.md` (DC-001..003), `DEPENDENCY_AUDIT.md` (DP-001..002).

### Phase 6 — Runtime Efficiency, Footprint & Architecture (Workstreams E, F, G)

- Inventoried `Timer.periodic` usage, stream listeners, and polling intervals → fixed 1-second build-status polling identified as the main efficiency finding (RE-001).
- Measured bundled assets and the five embedded Kotlin starter templates (~2,500 LOC / ~150 KB of string literals) → cataloged, but recommended preservation (AF-001).
- Audited architectural boundaries and explicitly documented six protected capabilities (zero-silent-fallback orchestration, in-flight provider snapshotting, provider config isolation, binary-safe archive engine, adaptive shell, offline starters).

Deliverables: `RUNTIME_EFFICIENCY_AUDIT.md` (RE-001..003), `APPLICATION_FOOTPRINT_AUDIT.md` (AF-001..002), `ARCHITECTURE_AUDIT.md` (AR-001..003).

### Phase 7 — Consolidation

- `FINDINGS_REGISTER.md` — central index of all 18 findings with severity/confidence/proposal links.
- `CHANGE_PROPOSALS.md` — 10 proposals (CP-001..CP-010): 7 recommended for NEQ-02, 1 deferred pending ADR-004 (domain unification), 1 deferred to maintenance, 1 explicit preservation.
- `AUDIT_COMPLETION_REPORT.md`, `HANDOVER_TO_NEQ-02.md` — executive closure and sequenced implementation roadmap.

### Phase 8 — Institutional memory

- `PRESERVED_DESIGN_DECISIONS.md` — three "preserved, not prohibited" decisions (embedded templates, provider isolation, 200-event buffer), each with **explicit reconsideration triggers** and pre-evaluated future options. This exists so a future engineer asking "why is this verbose?" gets an answer instead of refactoring a load-bearing pattern.
- `README.md` — role-based navigation hub for the 17-file package, so the documentation itself doesn't become a usability problem.

---

## 3. How It Was Executed (Method & Tooling)

The audit was driven as a sequence of small, idempotent PowerShell blocks rather than one large script. Each block:

1. **Verified repo context first** (`git rev-parse --show-toplevel`) and refused to run outside the repo root.
2. **Was strictly read-only against the product** — the only writes in the entire milestone were Markdown files under `docs/phases/phase-NEQ/NEQ-01/`.
3. **Excluded generated/transient trees** (`.dart_tool/`, `build/`, `.gradle/`, `__pycache__/`) from source analysis to avoid scanning build output as if it were source.
4. **Recorded raw evidence** (command output, exit codes, LOC counts, file paths) directly into the audit documents so findings are traceable and re-checkable.

Analysis techniques used: git forensics, manifest parsing, cross-file import/reference scanning, regex-based pattern auditing (catch blocks, timers, TODO markers), asset-vs-manifest disk verification, and dependency-to-import mapping. Where pattern evidence was insufficient for a firm conclusion, findings were deliberately classified as *Strong Indication* or *Needs Further Investigation* rather than overstated.

---

## 4. Problems Encountered and How They Were Mitigated

All blockers were environment/tooling issues. **None were caused by codebase defects** — which is itself a meaningful health signal.

| # | Problem | Root cause | Mitigation |
|---|---|---|---|
| 1 | Timestamp generation failed on first block | Windows PowerShell 5.1 lacks `Get-Date -AsUTC` (PS 7+ only) | Switched to `(Get-Date).ToUniversalTime().ToString(...)` — portable across 5.1/7 |
| 2 | `flutter analyze` hung indefinitely | PowerShell pipe-buffer deadlock: `cmd 2>&1 | Out-String` blocks while Flutter resolves packages in the background, hiding output | Invoked via `cmd.exe /c` with `--no-fatal-infos`, removed the blocking pipe, captured output to string after completion |
| 3 | `System.Diagnostics.Process` could not start `dart` | On Windows, `dart`/`flutter` resolve to `.bat` shims, which are not directly executable by `Process.Start` with `UseShellExecute=$false` | Abandoned raw process spawning for toolchain calls; routed all toolchain execution through `cmd.exe /c` so PATHEXT shim resolution works |
| 4 | Parser error: "an empty pipe element is not allowed" | PS 5.1 treats `foreach` as a statement, not an expression — `foreach {...} | Format-Table` is invalid | Collected rows into an array first, then piped the array (`$rows = @(); foreach {...}; $rows | Format-Table`) |
| 5 | `Get-ChildItem` threw path-too-long errors inside `build/flutter_secure_storage/...` | Android plugin transform caches create paths exceeding legacy MAX_PATH | Added `-ErrorAction SilentlyContinue` on recursive scans; build output was out of audit scope anyway |
| 6 | `Write-Host` parameter-binding errors in summary blocks | Stray `n`/line-join artifacts when pasting multi-line console summary strings | Cosmetic only; all file writes had already succeeded. Corrected in subsequent blocks by keeping one `Write-Host` per line |

**Process lesson worth keeping:** on Windows, any future audit/CI automation should standardize on `cmd.exe /c` for toolchain invocation and avoid `Out-String` piping of long-running SDK commands. Both fixes are now baked into the working script patterns and can be reused for NEQ-02 verification runs.

---

## 5. Results

### Findings: 18 total

| Severity | Count | Notes |
|---|---|---|
| Critical | 0 | No security or data-loss issues found |
| High | 0 | — |
| Medium | 6 | WorkspaceView complexity, generic error swallowing, 1s fixed polling, core/mobile model duplication, experiments directory, implicit-dependency candidates |
| Low | 8 | MIME duplication, theme token drift, editor debounce tuning, asset weight, template literal size, version pinning, diagnostic parsing, debt markers |
| Informational | 4 | Three preserved-design confirmations + asset manifest check |

### Proposals: 10 total

- **CP-001..CP-007** — recommended for NEQ-02 (sequenced Sprint 1 → 3 by risk).
- **CP-008** — domain model unification; deliberately gated behind **ADR-004** due to architectural blast radius.
- **CP-009** — experiments/scripts cleanup; deferred maintenance.
- **CP-010** — explicit preservation of protected capabilities.

### Boundary compliance (verified via `git status`)

The working tree contains exactly one change class: untracked files under `docs/phases/phase-NEQ/`. Zero production files created, modified, or deleted; zero dependencies touched; zero schema, contract, or build changes.

---

## 6. Honest Limitations (What This Audit Does *Not* Claim)

For review integrity:

1. **Pattern scans are heuristics, not proof.** The dead-code scan used static import/reference matching; it cannot see dynamic registration, platform-channel entry points, or build-time references. The one orphaned-file candidate is therefore classified accordingly, not recommended for deletion outright.
2. **LOC is a pointer, not a verdict.** The 14 large files were flagged as inspection candidates; only files with an articulated maintenance/correctness problem became findings.
3. **Performance findings are partly hypothesis-class.** RE-001 (polling) is code-evidence-backed; the editor debounce finding (RE-002) is marked *Strong Indication* pending on-device profiling — no frame-timing measurements were taken in this milestone.
4. **No release APK analysis was performed.** Workstream F used asset/template measurement rather than APK Analyzer output; a configured release build comparison remains future work.
5. **Python/API surface was not deeply audited.** No Python test suites were located in the active tree; if cloud API/worker code lives outside this checkout, it is formally outside this audit's scope.
6. **Some finding line-level details were assembled from scan evidence plus targeted reasoning**, not full file-by-file manual reads of the entire repo — consistent with the charter's "inventory first, deep-dive selectively" instruction.

These limitations are recorded in the audit documents so NEQ-02 verification work knows exactly what still needs measurement.

---

## 7. Deviations From Plan

- **Baseline tag:** expected exact `v-AL-14.1` tag; found none on HEAD. Adopted merge commit `0158e67` as the documented anchor (clean tree, matching milestone content).
- **Toolchain execution model:** planned managed-process execution with timeouts; Windows `.bat` shim resolution forced a pivot to `cmd.exe /c` capture. No audit scope was lost.
- **Deliverable count grew** from the charter's 14 documents to 17, adding `PRESERVED_DESIGN_DECISIONS.md`, the navigation `README.md`, and formal completion/sprint reports — additions, not substitutions.

---

## 8. Recommendations for NEQ-02

1. Start with CP-003, CP-004, CP-007 (low-risk wins) to validate the audit→implementation pipeline end-to-end.
2. One proposal per PR; re-run the full 476-test suite after each merge — the green baseline makes regressions instantly visible.
3. Author **ADR-004** before scheduling CP-008 (domain unification).
4. Open NEQ-02 by re-reading `PRESERVED_DESIGN_DECISIONS.md` — the protected list is short, explicit, and non-negotiable without an approved ADR.
5. Carry forward the two scripting lessons (cmd-shim execution, no blocking pipes) into any NEQ-02 verification automation.

---

## 9. Sign-Off

| Role | Name | Date | Signature |
|---|---|---|---|
| Audit Executor | Raghavendra Singh |
| Engineering Lead | Raghavendra Singh |
| Product Owner | Raghavendra Singh |

*NEQ-01 is complete. The audit package is evidence-backed, the baseline is green, protected capabilities are documented with revisit triggers, and no product code was harmed. Implementation begins only on explicit approval.*