# NEQ-02 — Test & Regression Report

## CP-003 — v-NEQ-01 baseline vs post-change

### Baseline (BASELINE_VERIFICATION.md, commit 853566f)
| Component | Tests | Analyzer |
|---|---|---|
| nomad_core | 20/20 | clean |
| nomad_mobile | 456/456 | clean |
| **Total** | **476/476** | |

### Post-change (feature/NEQ-02-CP-003)
| Component | Tests | Analyzer | Exit |
|---|---|---|---|
| nomad_core | 31/31 (20 baseline + 11 new) | clean | 0 |
| nomad_mobile (full suite) | 456/456 | clean | 0 |
| **Total** | **487/487** | | |

### Focused suites (run after implementation, before full regression)
- `apps/nomad_mobile/test/server/` — 37/37, includes CP-003's proposal-required `mf4_hardening_test.dart` and the 24 migrated MIME tests.
- `apps/nomad_mobile/test/terminal/` — 57/57, covers the `NomadMimeTypes.forExtension` call path (binary file detection).

### Test-count policy
476 -> 487. No test was deleted or weakened: the 24 mobile MIME assertions were migrated unchanged, and 11 new core tests (10 + 1 whitespace-parity lock) were added. This complies with the brief: the 476 count is a baseline reference, and adding tests is encouraged.

### Regression workflow coverage (brief 8.3)
| Protected workflow | Coverage |
|---|---|
| Web project preview content types | mf4_hardening_test + migrated MIME tests (server resolution path) |
| Terminal binary file detection | test/terminal suite |
| Archive/portability, build providers, starter templates | Untouched by CP-003; full-suite green confirms no side effects |

### Known console noise (pre-existing)
The live-activity integration test prints `WebView resource error: ...` lines. These also appear in the v-NEQ-01 baseline run and are expected test stimulus, not failures.

### Release APK analysis
Not applicable — CP-003 makes no footprint or efficiency claim.
### Post-review verification (parity correction)
- nomad_core re-run after the parity fix: 31/31, analyzer clean.
- nomad_mobile: production and test content byte-identical to the verified full-suite run (empty `git diff` on `packages/` + `apps/` against the pre-restructure tip).