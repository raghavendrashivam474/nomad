# AL-6 Sprint Plan — Cloud API & Remote Execution

**Sprint:** AL-6  
**Branch:** feature/AL6-cloud-api-remote-execution  
**Baseline:** 3235b01 (v-AL-5 merge)

---

## 1. Objective

Expose the existing AL-5 cloud build worker through a minimal HTTP API so an external client can submit an Android project, trigger a cloud build, track its execution, and retrieve the verified APK.

**Scope:** AL-6 is the API layer only. The AL-5 worker remains untouched. No Flutter integration, no persistent storage, no distributed infrastructure.

---

## 2. Phased Implementation

### Phase 1: Foundation (Steps 1–4)
- [x] Inspect Git state and verify baseline
- [x] Read Priority 1 files
- [x] Run existing AL-5 tests
- [x] Write BASELINE.md

### Phase 2: API Design (Steps 5–6)
- [ ] Write SPRINT_PLAN.md (this document)
- [ ] Design API architecture (API_ARCHITECTURE.md)
- [ ] Design API contract (API_CONTRACT.md)
- [ ] Write ADR for architectural decisions

### Phase 3: API Implementation (Steps 7–10)
- [ ] Create API module structure
- [ ] Implement build submission endpoint
- [ ] Implement build status endpoint
- [ ] Implement artifact download endpoint

### Phase 4: Testing (Steps 11–13)
- [ ] Write API unit tests
- [ ] Write integration tests
- [ ] End-to-end test with Docker build

### Phase 5: Documentation & Closure (Steps 14–15)
- [ ] Write remaining documentation
- [ ] Write SPRINT_REPORT.md
- [ ] Final verification and merge

---

## 3. Greedy + DP Execution

### Greedy: Next Useful Steps
1. Design the API contract (what endpoints, what payloads)
2. Implement the simplest possible FastAPI server that calls execute_build()
3. Test with a mock build (no Docker needed)
4. Add artifact download
5. Full e2e test in Docker

### DP: Long-Term Consequences
| Decision | AL-7 Impact | AL-8 Impact | AL-9 Impact |
|----------|-------------|-------------|-------------|
| In-memory job state | Need persistence layer | Same | Same |
| FastAPI framework | Keep or migrate | Same | Same |
| Thread pool executor | May need Celery | Same | Same |
| No auth in AL-6 | Add auth | OAuth/JWT | Multi-tenant |
| Artifact in local FS | Move to S3/blob | Same | CDN |

**Principle:** Choose options that don't block future improvements, but don't implement them yet.

---

## 4. Task Breakdown

| ID | Task | Est. | Depends On |
|----|------|------|------------|
| AL-6.1 | API architecture design | 1h | BASELINE.md |
| AL-6.2 | API contract design | 1h | AL-6.1 |
| AL-6.3 | ADR for framework choice | 30m | AL-6.1 |
| AL-6.4 | Create API module skeleton | 30m | AL-6.2 |
| AL-6.5 | Implement POST /builds | 2h | AL-6.4 |
| AL-6.6 | Implement GET /builds/{id} | 1h | AL-6.5 |
| AL-6.7 | Implement GET /builds/{id}/artifact | 1h | AL-6.6 |
| AL-6.8 | Write unit tests | 2h | AL-6.7 |
| AL-6.9 | Write integration tests | 1h | AL-6.8 |
| AL-6.10 | E2E test with Docker | 1h | AL-6.9 |
| AL-6.11 | Write documentation | 2h | AL-6.10 |
| AL-6.12 | Final report and merge | 1h | AL-6.11 |

**Total estimate:** ~14 hours

---

## 5. Risk Register

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Docker build takes too long | Medium | Low | Use mock builds for unit tests |
| Worker timeout not sufficient | Low | Medium | Configurable timeout in API |
| Artifact cleanup edge cases | Medium | Low | Explicit cleanup in finally block |
| API and worker version mismatch | Low | High | Pin worker import path |
| Windows/Linux path issues | Medium | Medium | Test in Docker, use os.path.join |

---

## 6. Success Criteria

From AL-6 brief Section 10:

- [ ] API starts successfully
- [ ] External client can submit project
- [ ] Build ID is generated and returned
- [ ] Build status can be polled
- [ ] Successful build returns verified APK
- [ ] Failed build returns structured error
- [ ] Downloaded APK matches SHA-256
- [ ] Unknown build IDs return 404
- [ ] Malformed requests are rejected
- [ ] Worker timeout remains effective
- [ ] Workspace isolation preserved
- [ ] Existing AL-5 tests still pass

---

*Sprint plan created per AL-6 brief Section 13 Step 5.*
