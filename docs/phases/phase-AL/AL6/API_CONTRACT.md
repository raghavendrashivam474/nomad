# AL-6 API Contract

- **Version:** 1.0
- **Base URL:** `http://localhost:8000/api/v1`
- **Content-Type:** `application/json`

---

## 1. Endpoints

### 1.1 Submit Build
`POST /builds`

Submit an Android project for cloud build.

#### Request Body
```json
{
  "project_name": "MyApp",
  "package_name": "com.example.myapp",
  "version_code": 1,
  "version_name": "1.0.0",
  "files": {
    "java/com/example/myapp/MainActivity.kt": "package com.example.myapp\n...",
    "res/layout/activity_main.xml": "<?xml version=\"1.0\"...",
    "AndroidManifest.xml": "<?xml version=\"1.0\"..."
  },
  "timeout_seconds": 300,
  "clean_workspace": true
}
```

#### Request Schema
| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `project_name` | `string` | Yes | Human-readable project name |
| `package_name` | `string` | Yes | Android package name (e.g., `com.example.app`) |
| `version_code` | `integer` | Yes | Android version code |
| `version_name` | `string` | Yes | Android version name (e.g., `"1.0.0"`) |
| `files` | `object` | Yes | Map of relative file paths to content |
| `timeout_seconds` | `integer` | No | Build timeout (default: `300`) |
| `clean_workspace` | `boolean` | No | Clean workspace after build (default: `true`) |

#### Validation Rules
- `project_name`: 1–100 characters, alphanumeric + spaces/dashes
- `package_name`: Valid Java package name format
- `version_code`: Positive integer
- `version_name`: Semantic version format (`x.y.z`)
- `files`:
  - Keys must be relative paths (no `../`, no absolute paths)
  - Keys must use forward slashes
  - Total size limit: 10MB (configurable)
  - At least one `.kt` or `.java` file required
  - `AndroidManifest.xml` required

#### Response: `202 Accepted`
```json
{
  "build_id": "bld_abc123def456",
  "status": "ACCEPTED",
  "message": "Build accepted and queued",
  "submitted_at": "2025-01-15T10:30:00Z"
}
```

#### Response: `400 Bad Request`
```json
{
  "error": "Validation failed",
  "details": [
    {"field": "files", "message": "Path traversal detected: ../etc/passwd"},
    {"field": "package_name", "message": "Invalid package name format"}
  ]
}
```

#### Response: `413 Payload Too Large`
```json
{
  "error": "Request entity too large",
  "max_size_bytes": 10485760,
  "received_bytes": 15728640
}
```

---

### 1.2 Get Build Status
`GET /builds/{build_id}`

Retrieve the current status of a build.

#### Path Parameters
| Parameter | Type | Description |
|-----------|------|-------------|
| `build_id` | `string` | Unique build identifier |

#### Response: `200 OK` (In Progress)
```json
{
  "build_id": "bld_abc123def456",
  "status": "BUILDING",
  "submitted_at": "2025-01-15T10:30:00Z",
  "started_at": "2025-01-15T10:30:05Z",
  "progress": {
    "current_stage": "BUILDING",
    "stages_completed": ["ACCEPTED", "PREPARING"]
  }
}
```

#### Response: `200 OK` (Succeeded)
```json
{
  "build_id": "bld_abc123def456",
  "status": "SUCCEEDED",
  "submitted_at": "2025-01-15T10:30:00Z",
  "started_at": "2025-01-15T10:30:05Z",
  "completed_at": "2025-01-15T10:30:45Z",
  "duration_seconds": 40.2,
  "artifact": {
    "filename": "app-debug.apk",
    "size_bytes": 813289,
    "sha256": "ecdb86afb71783ebe8404d07331b4301ab1695382d612f1e4ff649b3838f669d",
    "download_url": "/api/v1/builds/bld_abc123def456/artifact"
  },
  "log_tail": "BUILD SUCCESSFUL in 38s\n..."
}
```

#### Response: `200 OK` (Failed)
```json
{
  "build_id": "bld_abc123def456",
  "status": "FAILED",
  "submitted_at": "2025-01-15T10:30:00Z",
  "started_at": "2025-01-15T10:30:05Z",
  "completed_at": "2025-01-15T10:30:15Z",
  "duration_seconds": 10.5,
  "error": "Gradle execution failed with exit code 1",
  "error_category": "KOTLIN_ERROR",
  "log_tail": "e: file:///workspace/app/src/main/java/com/example/myapp/MainActivity.kt:15:5 Expecting member declaration\n..."
}
```

#### Response: `404 Not Found`
```json
{
  "error": "Build not found",
  "build_id": "bld_nonexistent"
}
```

---

### 1.3 Download Artifact
`GET /builds/{build_id}/artifact`

Download the built APK file.

#### Path Parameters
| Parameter | Type | Description |
|-----------|------|-------------|
| `build_id` | `string` | Unique build identifier |

#### Response: `200 OK`
```text
Content-Type: application/vnd.android.package-archive
Content-Disposition: attachment; filename="app-debug.apk"
Content-Length: {size_bytes}
X-SHA256: {sha256_hash}
```
Binary APK content.

#### Response: `404 Not Found`
```json
{
  "error": "Build not found",
  "build_id": "bld_nonexistent"
}
```

#### Response: `409 Conflict` (Build Not Complete)
```json
{
  "error": "Artifact not ready",
  "build_id": "bld_abc123def456",
  "status": "BUILDING",
  "message": "Build is still in progress"
}
```

#### Response: `410 Gone` (Build Failed)
```json
{
  "error": "Artifact not available",
  "build_id": "bld_abc123def456",
  "status": "FAILED",
  "error_category": "KOTLIN_ERROR",
  "message": "Build failed; no artifact produced"
}
```

---

## 2. Common Response Codes
| Code | Meaning | When |
|------|---------|------|
| `200` | Success | `GET` requests completed |
| `202` | Accepted | Build submitted, processing |
| `400` | Bad Request | Validation failed |
| `404` | Not Found | Build ID doesn't exist |
| `409` | Conflict | Artifact not ready |
| `410` | Gone | Build failed, no artifact |
| `413` | Payload Too Large | Request exceeds size limit |
| `500` | Internal Error | Server error |
| `503` | Service Unavailable | Build queue full |

---

## 3. Data Models

### `BuildStatus` (enum)
```text
ACCEPTED
PREPARING
BUILDING
VERIFYING
SUCCEEDED
FAILED
```

### `ErrorCategory` (enum)
```text
KOTLIN_ERROR
JAVA_ERROR
MANIFEST_ERROR
RESOURCE_ERROR
TIMEOUT
INVALID_INPUT
UNKNOWN
```

### `BuildRecord` (internal)
```python
{
  "build_id": "bld_abc123",
  "status": "BUILDING",
  "request": { ... },  # Original request
  "result": { ... },   # Worker result (when complete)
  "submitted_at": "2025-01-15T10:30:00Z",
  "started_at": "2025-01-15T10:30:05Z",
  "completed_at": null,
  "future": <Future>   # Reference to executor future
}
```

---

## 4. Build ID Format
Build IDs are generated as: `bld_{timestamp}_{random}`

Example: `bld_20250115_abc123def456`

- `bld_`: Prefix for identification
- `{timestamp}`: `YYYYMMDD_HHMMSS` (UTC)
- `{random}`: 12-character random alphanumeric

---

## 5. Rate Limits
AL-6: No rate limiting implemented (single-instance, trusted network assumption)

Future (AL-7+):
- 10 builds per minute per client
- 100 builds per day per client
- Configurable via environment variables

---

## 6. Versioning
API version is in the URL path: `/api/v1/...`

Current version: `v1`

Breaking changes will increment the version: `/api/v2/...`

API contract defined per AL-6 brief Section 3 (AL-6.3).