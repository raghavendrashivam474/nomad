# NEQ-02 — Sprint Charter

* **Initiative:** Nomad Engineering Quality (NEQ)
* **Milestone:** NEQ-02 — Quality Improvements & Verification
* **Baseline:** `v-NEQ-01` (`853566f`)
* **Execution Mode:** One proposal at a time, isolated feature branches, explicit approvals required.

## Core Rules

1. **Approval Gate:** Recommendation in NEQ-01 does NOT equal implementation approval.
2. **One Proposal per PR:** No combined or mixed cleanups.
3. **Protected Capabilities:** Build provider isolation, binary-safe archive validation, Android starter templates, and adaptive workspace guarantees are immutable invariants.
4. **CP-008 Excluded:** Domain model unification is strictly blocked pending formal ADR-004.
5. **Verified Verification:** Full regression test runs before and after every single proposal commit.