# AL-6 API Contract (Revision 2 - post architecture review)

**Contract version:** v1  
**Base URL (development):** `http://127.0.0.1:8000/api/v1`  
**Content-Type:** `application/json`

---

## 1. POST /builds — submit a build

Request fields (external schema; mapped 1:1 onto the AL-5 worker input by the adapter):

| Field | Type | Required | Rules |
|---|---|---|---|
| `project_name` | string | yes | 1–100 chars |
| `package_name` | string | yes | Java package pattern `a.b.c` |
| `version_code` | integer | yes | >= 1 |
| `version_name` | string | yes | 1–64 chars, non-empty (Android does not require SemVer) |
| `files` | object | no | relative path → content; default `{}` builds the template default project |
| `timeout_seconds` | integer | no | 30–1800, default 300 |
| `clean_workspace` | boolean | no | default true; cleans the scratch source workspace only — artifacts unaffected |

`files` validation: relative paths only (no leading `/`, no drive letters, no `..` segments), <= 500 entries, <= 200 chars per path, <= 10 MB total. The Android manifest and Gradle scaffolding come from the AL-5 template unless overridden via `files`.

**202 Accepted** (build admitted):

```json
{
  "build_id": "bld_9f2c4a1b7e3d5068",
  "status": "ACCEPTED",
  "message": "Build accepted for execution",
  "submitted_at": "2026-12-19T10:30:00+00:00"
}
```

`400` invalid payload · `413` payload too large · `503` capacity reached (includes `Retry-After: 30`). No build record is created on `400`/`413`/`503`.

---

## 2. GET /builds/{build_id} — status

Lifecycle reported honestly: `ACCEPTED` → `RUNNING` → `SUCCEEDED` | `FAILED`. No stage-level progress is advertised — the API cannot observe it.

- **200 (in progress):** `build_id`, `status`, `submitted_at`, `started_at`
- **200 (SUCCEEDED):** + `completed_at`, `duration_seconds`, `artifact` `{filename, size_bytes, sha256, download_url}`, `log_tail` (<= 4000 chars, host paths sanitized). After artifact expiry: `artifact_expired: true`, `artifact` omitted.
- **200 (FAILED):** + `completed_at`, `duration_seconds`, `error`, `error_category`, `log_tail`
- **404:** unknown build ID (also after record eviction, see §5)

---

## 3. GET /builds/{build_id}/artifact — download APK

- **200:** binary APK; `Content-Type: application/vnd.android.package-archive`; `Content-Disposition: attachment`; `X-SHA256: <checksum>`. Streamed — never buffered whole in API memory.
- **404:** unknown build.
- **409:** build is not `SUCCEEDED` (`RUNNING` = not ready; `FAILED` = no artifact was produced).
- **410:** build succeeded but the artifact expired or was removed by the retention policy.

---

## 4. Status Codes

| Code | Meaning |
|---|---|
| `200` | successful GET |
| `202` | build accepted for execution |
| `400` | validation failure (no record created) |
| `404` | unknown/expired build ID |
| `409` | artifact request on a non-succeeded build |
| `410` | artifact existed but expired or was removed |
| `413` | request body exceeds size limit |
| `503` | admission capacity reached (no record created) |

---

## 5. Retention Semantics

| Event | Effect |
|---|---|
| Artifact TTL (default 1h) | APK deleted; downloads → `410`; status shows `artifact_expired: true` |
| Record TTL (default 24h) | record evicted; all endpoints → `404` |
| Record cap (500) | oldest terminal records evicted FIFO |
| Service restart | all state and artifacts lost (swept at startup) |

---

## 6. Error Categories

Responses pass through the AL-5 worker vocabulary unchanged — the API does not define a second taxonomy:

| Category | Origin |
|---|---|
| `KOTLIN_COMPILATION` | worker error classifier |
| `JAVA_COMPILATION` | worker error classifier |
| `RESOURCE_RESOLUTION` | worker error classifier |
| `MANIFEST_MERGE` | worker error classifier |
| `DEPENDENCY_RESOLUTION` | worker error classifier |
| `GRADLE_CONFIGURATION` | worker error classifier |
| `TIMEOUT` | worker timeout / adapter outer timeout |
| `INVALID_INPUT` | worker materialization rejection |
| `UNKNOWN` | unclassified worker or adapter failure |

API-originated conditions (validation `400`, size `413`, admission `503`) never create build records and are reported as HTTP errors, not error categories.

---

## 7. Build IDs

`bld_` + 16 lowercase hex characters, cryptographically random (`secrets.token_hex`). Timestamps are metadata (`submitted_at`), not part of the identifier.

---

## 8. Versioning & Evolution

This contract is versioned independently of the implementation. Within `v1`, changes are backward-compatible additions. Breaking changes introduce `/api/v2` with a documented transition period. No promise of permanent stability is implied.

---

## 9. Example Failure Response (status endpoint)

```json
{
  "build_id": "bld_9f2c4a1b7e3d5068",
  "status": "FAILED",
  "submitted_at": "2026-12-19T10:30:00+00:00",
  "started_at": "2026-12-19T10:30:01+00:00",
  "completed_at": "2026-12-19T10:30:19+00:00",
  "duration_seconds": 18.3,
  "error": "Gradle execution failed with exit code 1",
  "error_category": "KOTLIN_COMPILATION",
  "log_tail": "e: file:<workspace>/bld_.../app/src/main/java/...:15:5 ..."
}
```