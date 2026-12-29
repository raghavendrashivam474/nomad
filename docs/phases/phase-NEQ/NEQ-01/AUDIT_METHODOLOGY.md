# NEQ-01 Audit Methodology & Classification Framework

**Milestone:** NEQ-01  
**Generated:** 2026-12-29 22:23:22 UTC  

---

## 1. Audit Taxonomy & Finding Prefixes

Every finding recorded during NEQ-01 must be tagged with a unique identifier following this prefix convention:

| Prefix | Workstream | Focus Area |
|---|---|---|
| **CQ** | Code Quality | Readability, complexity, error handling, maintainability |
| **RD** | Redundancy | Duplicate logic, overlapping services, repeated utilities |
| **DC** | Dead Code & Files | Unused classes, unreachable code, abandoned assets/scripts |
| **DP** | Dependencies | Unused packages, overlapping libraries, heavy transients |
| **RE** | Runtime Efficiency | Memory leaks, unclosed streams, redundant I/O, heavy polling |
| **AF** | Application Footprint | APK size, bundled asset overhead, native binary weight |
| **AR** | Architecture | Abstraction layers, contract boundaries, circular coupling |

---

## 2. Mandatory Finding Schema

Every finding entered into any audit workstream document or the central `FINDINGS_REGISTER.md` must strictly adhere to the 13-point schema:

1. **Finding ID:** e.g., `CQ-001`, `RD-004`, `DC-002`
2. **Title:** Concise descriptive name
3. **Component:** e.g., `apps/nomad_mobile`, `packages/nomad_core`, `services/cloud_api`
4. **Exact Location:** File path, class name, line numbers, or method signature
5. **Observation:** What was found
6. **Evidence:** Static analysis output, AST reference check, profiling metric, or code quote
7. **Existing Purpose:** What the code currently does and why it was introduced
8. **Impact Area:** Maintainability, Reliability, Performance, Memory, Storage, Size, DX
9. **Severity:** `Critical` \| `High` \| `Medium` \| `Low` \| `Informational`
10. **Confidence:** `Confirmed` \| `Strong Indication` \| `Needs Further Investigation`
11. **Recommended Direction:** High-level proposal for resolution in NEQ-02
12. **Risks and Dependencies:** Potential breaking changes, protected capabilities affected
13. **Verification Method:** How to prove correctness once modified in NEQ-02

---

## 3. Proposal Schema Standard

Every proposal in `CHANGE_PROPOSALS.md` must satisfy:
`Evidence → Reason → Expected Benefit → Risk → Verification → Approval`

### Proposal Classification States
- **Approved:** Authorized for implementation in NEQ-02.
- **Rejected:** Determined to be intentional or necessary for architectural protection.
- **Deferred:** Valid improvement, but postponed to a later milestone.
- **Requires Investigation:** Needs active runtime profiling or platform testing before decision.

---

## 4. Evidence Verification Guidelines
1. **Dead Code:** A lack of direct Dart/Python references is *insufficient* on its own. Dynamic invocations, reflection, service locators, dependency injection, platform channels, generated code, and test usages must be inspected before classifying as dead.
2. **Redundancy:** Similar implementations must be checked for intentional lifecycle or platform divergence before recommending consolidation.
3. **Performance/Efficiency:** Theoretical inefficiencies must be marked as `Confidence: Strong Indication` or `Needs Further Investigation` unless accompanied by profiling/measurement data.
