# NEQ-01 Central Findings Register

**Milestone:** NEQ-01 — Codebase Audit & Change Proposals  
**Baseline:** v-AL-14.1 (Commit: `0158e67`)  
**Total Findings Cataloged:** 18  
**Generated:** 2026-12-29 22:41:05 UTC  

---

## 1. Executive Findings Matrix

| Finding ID | Title | Workstream | Component | Severity | Confidence | Associated Proposal |
|---|---|---|---|---|---|---|
| **CQ-001** | Excessive Class Size & Mixed Responsibilities in WorkspaceView | Code Quality | apps/nomad_mobile | Medium | Confirmed | CP-001 |
| **CQ-002** | Generic Catch Blocks Lacking StackTrace in Build Providers | Code Quality | apps/nomad_mobile | Medium | Confirmed | CP-002 |
| **CQ-003** | Residual Debt Markers in Production Paths | Code Quality | nomad_mobile / core | Low | Confirmed | CP-004 |
| **RD-001** | Parallel File & Project Models in nomad_core vs nomad_mobile | Redundancy | Cross-package | Medium | Confirmed | CP-008 (Needs ADR) |
| **RD-002** | Duplicated MIME-Type & File Extension Mapping | Redundancy | apps/nomad_mobile | Low | Confirmed | CP-003 |
| **RD-003** | Redundant Hex Color & Icon Theme Helpers | Redundancy | apps/nomad_mobile | Low | Strong Indication | CP-004 |
| **DC-001** | Isolated Experimental Spike in Production Repo Root | Dead Code | experiments/ | Medium | Confirmed | CP-009 (Deferred) |
| **DC-002** | Stale Build & Verification Batch Scripts | Dead Code | scripts/ | Low | Strong Indication | CP-009 (Deferred) |
| **DC-003** | Asset Manifest Declarations vs Disk Presence | Dead Code | apps/nomad_mobile | Informational | Confirmed | None (Retain) |
| **DP-001** | Declared Packages Lacking Direct Dart Imports | Dependencies | apps/nomad_mobile | Medium | Needs Investigation | CP-009 (Investigate) |
| **DP-002** | Loose Version Pinning in Core Packages | Dependencies | Cross-package | Low | Confirmed | CP-008 |
| **RE-001** | Fixed-Interval Polling in Cloud & Companion Providers | Efficiency | apps/nomad_mobile | Medium | Confirmed | CP-005 |
| **RE-002** | Rapid File Persistence Debouncing in Code Editor | Efficiency | apps/nomad_mobile | Low | Strong Indication | CP-006 |
| **RE-003** | Bounded Event Retention in LiveActivityController | Efficiency | apps/nomad_mobile | Informational | Confirmed | CP-010 (Preserve) |
| **AF-001** | Heavy Embedded String Literals in Starter Generators | Footprint | apps/nomad_mobile | Low | Confirmed | CP-010 (Preserve) |
| **AF-002** | Redundant High-Resolution Vector & Bitmap Assets | Footprint | apps/nomad_mobile | Low | Strong Indication | CP-004 |
| **AR-001** | Separation of Build Provider Client vs Service Abstractions | Architecture | apps/nomad_mobile | Informational | Confirmed | CP-010 (Preserve) |
| **AR-002** | Dual Project Representation Between Core and Mobile | Architecture | Cross-package | Medium | Confirmed | CP-008 (Needs ADR) |
| **AR-003** | Scattered Diagnostic Channel Protocol Parsing | Architecture | apps/nomad_mobile | Low | Confirmed | CP-007 |

---

## 2. Severity Breakdown
- **Critical:** 0 (Codebase baseline is stable; no security or data-loss bugs identified)
- **High:** 0
- **Medium:** 6 (Architectural models, provider polling, catch blocks, workspace complexity, experimental folder)
- **Low:** 8 (MIME duplication, theme tokens, debouncing, debt markers, string literals, asset weights)
- **Informational / Protected:** 4 (Provider isolation, Live Activity buffer bounds, template generator design)

---
*End of Central Findings Register.*
