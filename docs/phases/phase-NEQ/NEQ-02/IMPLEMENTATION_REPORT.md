# NEQ-02 — Implementation Report

## CP-003: Centralize File Extension and MIME-Type Resolution in nomad_core

- **Finding:** RD-002 (Duplicated MIME-Type & File Extension Mapping — Low / Confirmed)
- **Approval:** APPROVAL_RECORD.md, 2026-12-30 (Engineering Owner)
- **Branch:** feature/NEQ-02-CP-003
- **Code commit:** a45a591 + parity-fix commit 8169b16
- **Status:** Implemented and verified; pending owner review.

### 1. Original problem
Extension-to-MIME lookup tables existed in two independent places in `nomad_mobile`, risking out-of-sync content types when new file types are added (NEQ-01, RD-002).

### 2. Approved change
Create a canonical `NomadMimeTypes` utility in `packages/nomad_core`, export it, and refactor consumers. Condition: fallback must remain `application/octet-stream`; zero behavioral change.

### 3. Scope verification and corrections (audit drift documented)
- The audit cited `apps/nomad_mobile/lib/server/local_web_server.dart` — this file does not exist at v-NEQ-01. The actual server consumer is `project_file_server.dart` (single call site, line 121/122).
- The audit cited "editor syntax badge helpers" as the second duplicate. Inspection shows editor files map extensions to `SourceLanguage` (syntax-highlight classification), a different concern with no MIME strings. **Excluded** from CP-003.
- The actual second duplicate is `CommandDispatcher._guessMime` (14-entry map, bare-extension contract).
- `project_file_server.dart:87` hardcodes the content type for the fixed ADR-0010 virtual route (`/_nomad/transport.js`). This is a single-site literal for one immutable route, not a table lookup — retained unchanged.

### 4. Files changed
| File | Change |
|---|---|
| `packages/nomad_core/lib/src/utils/mime_types.dart` | NEW — canonical 22-entry table, dual entry points |
| `packages/nomad_core/lib/nomad_core.dart` | +1 export line |
| `packages/nomad_core/test/mime_types_test.dart` | NEW — 11 unit tests (10 + 1 whitespace-parity lock) |
| `apps/nomad_mobile/lib/server/project_file_server.dart` | call-site swap; import removed |
| `apps/nomad_mobile/lib/terminal/command_dispatcher.dart` | call-site swap; `_guessMime` removed |
| `apps/nomad_mobile/lib/server/mime_type_resolver.dart` | DELETED (duplicate) |
| `apps/nomad_mobile/test/server/mime_type_resolver_test.dart` | DELETED (migrated) |
| `apps/nomad_mobile/test/server/mime_types_test.dart` | NEW — migrated, assertions unchanged |

### 5. Design decisions
- **Two entry points instead of one**, because the replaced implementations had different input contracts. A single method would have silently changed behavior for extension-less names (`resolve('png')` would have flipped from fallback to `image/png` at the server). Parity table:
  - `resolve(path)` — filename/path, dot required — replaces `MimeTypeResolver.resolve` exactly.
  - `forExtension(ext)` — bare, dot-free extension — replaces `_guessMime` exactly.
- **Union table, 22 entries.** Overlapping keys had identical values in both prior sources, so the union is behavior-preserving for every previously mapped extension.
- **No ADR required** (judgment per brief 7.1): additive utility, no existing public contract modified, no boundary, ownership, or data-flow change. The new export extends the nomad_core barrel additively.
- **Whitespace parity correction (senior review):** The initial `forExtension()` implementation trimmed whitespace before lookup, which differed from the original `_guessMime()` (pure map lookup, no trim). Per the approved scope's zero-behavioral-change condition, the trim was removed. `resolve()` retains its trim because the original `MimeTypeResolver.resolve()` also trimmed its input. An explicit test locks the no-trim contract for `forExtension()`.
- **Test migration, not test deletion:** all 24 mobile MIME test assertions were kept byte-identical; only the import and subject class changed. Green migration is the parity proof for server-side semantics.

### 6. Behavior preserved
- Fallback `application/octet-stream` for unknown/empty/missing extensions — unchanged.
- Case-insensitive matching — unchanged.
- Server: extension taken from final dot segment of filename — unchanged.
- Terminal: caller-supplied already-lowercased bare extension — unchanged.
- ADR-0010 transport route content type — untouched.

### 7. Tests
- Core: 11 new unit tests (10 + 1 whitespace-parity lock) (both entry points, case-insensitivity, path extraction, all fallback edge cases, full union coverage).
- Mobile: 24 migrated tests, assertions unchanged.
- Focused suites: `test/server/` 37/37 (includes proposal-required `mf4_hardening_test.dart`), `test/terminal/` 57/57.
- Full suites: core 31/31, mobile 456/456.

### 8. Known limitations
- The rewrite of `project_file_server.dart` dropped its UTF-8 BOM (visible as a one-line diff artifact on line 1). Cosmetic only; no functional effect.
- No new file types were added (correctly out of scope; the utility now makes that a one-line future change).

### 9. Rollback
`git revert a45a591 and the parity-fix commit` — or restore `mime_type_resolver.dart`, `_guessMime`, and the old test file from tag `v-NEQ-01`.