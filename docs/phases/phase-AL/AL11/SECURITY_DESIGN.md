# AL-11 Security Design & Authentication Specification

> **Sprint**: AL-11 — Independent Operation  
> **Status**: APPROVED & IMPLEMENTED

---

## 1. Threat Model & Security Boundaries

When transitioning from local LAN development to internet-facing infrastructure:

1. **Unauthenticated Public Exposure**: Prevent unauthorized compute consumption and resource starvation.
2. **Artifact Snooping**: Prevent unauthorized parties from downloading proprietary generated APK binaries by guessing 16-character build IDs.
3. **In-Transit Eavesdropping / Tampering**: Prevent plaintext transmission of source code, credentials, and binary artifacts over public networks.
4. **Denial of Service**: Enforce request size limits, in-flight concurrency caps, and compilation timeouts.

---

## 2. Authentication & Authorization Contract

### 2.1 Credential Mechanism

- **Shared Server Secret**: `NOMAD_AUTH_TOKEN` (Minimum 256-bit cryptographically secure hex token).
- **Client Transmission**:
  - Primary: `Authorization: Bearer <token>`
  - Secondary fallback: `X-API-Key: <token>`
- **Validation**: Python standard library `secrets.compare_digest(provided_token, auth_token)` to prevent timing-attack side channels.

### 2.2 Endpoint Authorization Matrix

| Endpoint | HTTP Method | Access Level | Description |
| :--- | :--- | :--- | :--- |
| `/health` | `GET` | **Public** | Operational probe returning `healthy` status and queue counts. Exposes no sensitive paths or secrets. |
| `/api/v1/builds` | `POST` | **Protected (401)** | Adopts and enqueues Android build requests. Requires valid token. |
| `/api/v1/builds/{id}` | `GET` | **Protected (401)** | Returns build status, duration, and log tail. Requires valid token. |
| `/api/v1/builds/{id}/artifact` | `GET` | **Protected (401)** | Streams verified APK binary. Requires valid token. |

### 2.3 Standardized 401 Unauthorized Error Envelope

When credentials are missing or invalid, the API returns `HTTP 401 Unauthorized` with:

```json
{
  "error": {
    "code": "UNAUTHORIZED",
    "message": "Valid authentication token required in 'Authorization: Bearer <token>' or 'X-API-Key' header."
  }
}

```

* **Header**: `WWW-Authenticate: Bearer`

---

## 3. Transport Security (HTTPS)

* Production communication strictly enforces HTTPS (TLS 1.2 / 1.3).
* HTTP traffic is redirected to HTTPS at the Caddy ingress layer.
* Android Network Security Config enforces TLS on production endpoints.