# Cloud Build Worker Input / Output Contract — AL-5

## 1. Input Contract (JSON)

The worker accepts JSON input via `--input <path>` or inline defaults.

```json
{
  "build_id": "req-20250101-001",
  "project_name": "SampleApp",
  "package_name": "com.nomad.sampleapp",
  "version_code": 1,
  "version_name": "1.0.0",
  "files": {
    "java/com/nomad/sampleapp/MainActivity.kt": "package com.nomad.sampleapp\n..."
  },
  "timeout_seconds": 300,
  "clean_workspace": true
}

```

---

## 2. Output Contract (JSON)

```json
{
  "build_id": "req-20250101-001",
  "status": "SUCCEEDED",
  "duration_seconds": 32.4,
  "artifact": {
    "filename": "app-debug.apk",
    "size_bytes": 813289,
    "sha256": "ecdb86afb71783ebe8404d07331b4301ab1695382d612f1e4ff649b3838f669d",
    "path": "/tmp/nomad-outputs/req-20250101-001/app-debug.apk"
  },
  "error": null,
  "error_category": null,
  "log_tail": "... Gradle build output ..."
}

```

### Build Status Lifecycle

```text
QUEUED → PREPARING → BUILDING → VERIFYING → SUCCEEDED / FAILED

```