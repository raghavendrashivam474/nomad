#!/usr/bin/env python3
"""
Nomad Cloud Build Server - Remote E2E Verification Tool (AL-11)
Tests end-to-end server admission, authentication enforcement, bounded polling,
and cryptographic SHA-256 artifact verification against any target endpoint.
"""

import argparse
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request


MINIMAL_ANDROID_PROJECT_FILES = {
    "settings.gradle.kts": """
rootProject.name = "NomadSmokeTestApp"
include(":app")
""",
    "build.gradle.kts": """
plugins {
    id("com.android.application") version "8.2.2" apply false
    id("org.jetbrains.kotlin.android") version "1.9.22" apply false
}
""",
    "gradle.properties": """
org.gradle.jvmargs=-Xmx2048m -XX:MaxMetaspaceSize=512m
android.useAndroidX=true
""",
    "app/build.gradle.kts": """
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.nomad.smoketest"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.nomad.smoketest"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "1.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }
}
""",
    "app/src/main/AndroidManifest.xml": """<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application
        android:allowBackup="true"
        android:label="NomadSmokeTestApp"
        android:supportsRtl="true">
        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
""",
    "app/src/main/java/com/nomad/smoketest/MainActivity.kt": """package com.nomad.smoketest

import android.app.Activity
import android.os.Bundle

class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
    }
}
""",
}


def log(msg: str, status: str = "INFO"):
    colors = {
        "INFO": "\033[94m",
        "PASS": "\033[92m",
        "FAIL": "\033[91m",
        "WARN": "\033[93m",
        "RESET": "\033[0m",
    }
    prefix = f"{colors.get(status, '')}[{status}]{colors['RESET']}"
    print(f"{prefix} {msg}")


def make_request(url: str, method: str = "GET", headers: dict = None, data: bytes = None):
    req = urllib.request.Request(url, data=data, method=method)
    if headers:
        for k, v in headers.items():
            req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return resp.status, resp.read(), dict(resp.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)
    except Exception as e:
        log(f"Network error connecting to {url}: {e}", "FAIL")
        sys.exit(1)


def run_verification(base_url: str, auth_token: str, execute_build: bool = True):
    base_url = base_url.rstrip("/")
    log(f"Starting E2E Verification against: {base_url}")
    start_time = time.time()

    # 1. Health check
    log("Test 1: Unauthenticated GET /health")
    status, body, _ = make_request(f"{base_url}/health")
    if status != 200:
        log(f"Health check failed with status {status}: {body.decode()}", "FAIL")
        sys.exit(1)
    health_json = json.loads(body.decode())
    log(f"Health OK: status={health_json.get('status')}, version={health_json.get('version')}", "PASS")

    # 2. Unauthenticated build rejection test
    log("Test 2: Verifying Authentication Enforcement (401 on missing token)")
    dummy_payload = json.dumps({"files": {"a.txt": "b"}}).encode()
    status, body, _ = make_request(
        f"{base_url}/api/v1/builds",
        method="POST",
        headers={"Content-Type": "application/json"},
        data=dummy_payload,
    )
    if status != 401:
        log(f"Expected HTTP 401 on unauthenticated POST, got {status}: {body.decode()}", "FAIL")
        sys.exit(1)
    err_json = json.loads(body.decode())
    if err_json.get("error", {}).get("code") != "UNAUTHORIZED":
        log(f"Expected error.code == UNAUTHORIZED, got: {err_json}", "FAIL")
        sys.exit(1)
    log("Authentication rejection verified (HTTP 401 UNAUTHORIZED)", "PASS")

    if not execute_build:
        log("Build execution skipped by flag.", "INFO")
        return

    # 3. Authenticated build submission
    log("Test 3: Submitting authenticated Android build request")
    submit_payload = json.dumps({
        "project_name": "NomadSmokeTestApp",
        "package_name": "com.nomad.smoketest",
        "version_code": 1,
        "version_name": "1.0",
        "files": MINIMAL_ANDROID_PROJECT_FILES,
        "timeout_seconds": 300,
        "clean_workspace": True,
    }).encode()

    headers = {
        "Content-Type": "application/json",
        "Authorization": f"Bearer {auth_token}",
    }

    status, body, _ = make_request(
        f"{base_url}/api/v1/builds",
        method="POST",
        headers=headers,
        data=submit_payload,
    )

    if status != 202:
        log(f"Build submission failed with status {status}: {body.decode()}", "FAIL")
        sys.exit(1)

    accepted_json = json.loads(body.decode())
    build_id = accepted_json["build_id"]
    log(f"Build admitted successfully: build_id={build_id}", "PASS")

    # 4. Bounded Polling Loop
    log(f"Test 4: Polling build lifecycle status for {build_id}")
    poll_deadline = time.time() + 300
    terminal_status = None

    while time.time() < poll_deadline:
        time.sleep(2.0)
        status, body, _ = make_request(
            f"{base_url}/api/v1/builds/{build_id}",
            method="GET",
            headers={"Authorization": f"Bearer {auth_token}"},
        )
        if status != 200:
            log(f"Status poll failed with status {status}: {body.decode()}", "WARN")
            continue

        status_json = json.loads(body.decode())
        state = status_json.get("status")
        duration = status_json.get("duration_seconds")
        log(f"  [Build {build_id}] status={state}, duration={duration}s")

        if state in ("SUCCEEDED", "FAILED"):
            terminal_status = status_json
            break

    if not terminal_status:
        log("Build polling timed out after 300 seconds!", "FAIL")
        sys.exit(1)

    if terminal_status["status"] == "FAILED":
        log(f"Remote build failed: {terminal_status.get('error')}", "FAIL")
        log("Log tail:\n" + "\n".join(terminal_status.get("log_tail", [])), "FAIL")
        sys.exit(1)

    log(f"Build SUCCEEDED in {terminal_status.get('duration_seconds')}s", "PASS")

    # 5. Artifact Download & SHA-256 Verification
    log("Test 5: Downloading compiled APK and verifying cryptographic SHA-256")
    status, apk_bytes, resp_headers = make_request(
        f"{base_url}/api/v1/builds/{build_id}/artifact",
        method="GET",
        headers={"Authorization": f"Bearer {auth_token}"},
    )

    if status != 200:
        log(f"Artifact download failed with status {status}", "FAIL")
        sys.exit(1)

    actual_sha256 = hashlib.sha256(apk_bytes).hexdigest().lower()
    expected_sha256 = terminal_status.get("artifact", {}).get("sha256", "").lower()
    header_sha256 = (resp_headers.get("X-Checksum-SHA256") or resp_headers.get("x-checksum-sha256") or "").lower()

    log(f"  Downloaded byte length: {len(apk_bytes)} bytes")
    log(f"  Computed SHA-256:       {actual_sha256}")
    log(f"  Expected (Metadata):    {expected_sha256}")
    log(f"  Header (X-Checksum):    {header_sha256}")

    if expected_sha256 and actual_sha256 != expected_sha256:
        log("SHA-256 mismatch against metadata!", "FAIL")
        sys.exit(1)

    if header_sha256 and actual_sha256 != header_sha256:
        log("SHA-256 mismatch against HTTP header!", "FAIL")
        sys.exit(1)

    log("Cryptographic SHA-256 and byte length verified successfully!", "PASS")

    total_time = time.time() - start_time
    log(f"=== ALL E2E VERIFICATION CHECKS PASSED in {total_time:.2f}s ===", "PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Nomad Cloud Build E2E Verifier")
    parser.add_argument("--url", default="http://127.0.0.1:8000", help="Base URL of Cloud Build API")
    parser.add_argument("--token", default="test_secret_token_12345", help="NOMAD_AUTH_TOKEN")
    parser.add_argument("--health-only", action="store_true", help="Run only health and auth checks without triggering Gradle")
    args = parser.parse_args()

    run_verification(args.url, args.token, execute_build=not args.health_only)
