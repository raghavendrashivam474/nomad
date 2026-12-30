# NEQ-02 — Defect Register

## Production defects
None recorded for CP-003.

## Process defects (caught before production impact)
| ID | Description | Impact | Resolution |
|---|---|---|---|
| PD-01 | Initial governance scaffold (Block 2) inferred proposal titles/scope from numbering, conflicting with authoritative CHANGE_PROPOSALS.md. | None — zero production files touched at that point. | All governance records rewritten from authoritative text (Block 3.3); correction note recorded in APPROVAL_RECORD.md. |
| PD-02 | First draft of NomadMimeTypes contained only 11 of the required 22 union entries. | None — no consumer had been wired yet. | Rewritten as full union with dual-parity API before any consumer refactor (Block 3.5/3.6). |
| PD-03 | `forExtension()` initially trimmed whitespace, diverging from `_guessMime()` parity. Caught during senior review before merge. | None — pre-merge correction. | Trim removed; explicit parity test added; implementation report updated. |
| PD-04 | Block 3.8's amend targeted HEAD (the docs commit) instead of the code commit, so the parity fix landed inside a `docs(NEQ-02)`-labeled commit while `a45a591` remained unchanged. Reverting the "docs" commit would have reverted production code; reports also carried stale counts (486 vs actual 487). | None — branch unmerged; caught in post-block self-review before PR creation. | Branch rebuilt on `a45a591`: parity fix extracted into a dedicated `fix(NEQ-02)` commit; docs commit now documentation-only; test counts and commit references corrected. |
