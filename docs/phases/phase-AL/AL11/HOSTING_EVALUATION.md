# AL-11 Hosting Evaluation & Provider Selection

> **Sprint**: AL-11 — Independent Operation  
> **Status**: APPROVED  
> **Target Environment (Pilot)**: Google Cloud Platform (GCP) Compute Engine  
> **Secondary Target (Investigation)**: Oracle Cloud Infrastructure (OCI) Always Free  

---

## 1. Executive Summary

Nomad requires an independent, remote Linux build server capable of running:
- OpenJDK 17/21
- Android SDK (API 34, Build Tools 34.0.0+)
- Gradle 8.x / Kotlin Daemon / AAPT2
- FastAPI API daemon + SQLite WAL persistence

This document evaluates hosting providers against technical compatibility, RAM/CPU requirements for Android compilation, storage persistence, and operating costs.

---

## 2. Technical Evaluation Matrix

| Provider / Tier | Architecture | vCPU / RAM | Persistent Storage | Toolchain Risk | Estimated Cost | Decision |
|---|---|---|---|---|---|---|
| **GCP Compute Engine (`e2-standard-2`)** | **x86_64** | **2 vCPU / 8 GB** | Dedicated Persistent SSD (50 GB) | **Zero (Native x86_64)** | $0 (via $300 credit for 90d) → ~$48/mo standard | **APPROVED FOR PILOT** |
| **OCI Always Free (Ampere A1)** | **aarch64 (ARM64)** | 2–4 OCPU / 12–24 GB | 50–200 GB NVMe | **Medium (ARM64 AAPT2 / SDK binaries)** | $0 / mo (Always Free) | **Long-Term Investigation** |
| **Hetzner Cloud (`CPX21`)** | **x86_64** | 3 vCPU / 4 GB | 80 GB NVMe | Low | ~$6.50 – $10 / mo | Strong Production Alternative |
| **DigitalOcean Droplet** | **x86_64** | 2 vCPU / 4 GB | 80 GB SSD | Low | ~$24 / mo | Production Alternative |
| **Render / PaaS (Free Tier)** | Container | 0.5 vCPU / 512 MB | Ephemeral (Lost on reboot) | **Fatal (OOM Crash exit 137)** | $0 | **REJECTED (OOM & Data Loss)** |

---

## 3. Decision Rationale: GCP x86_64 Pilot

### 3.1 Why x86_64 First?
Android build tools (specifically AAPT2, native JNI binaries, and certain Gradle daemon helpers) are compiled primarily for Linux x86_64. Using an x86_64 VM guarantees 100% binary compatibility with the AL-5 worker templates and Gradle wrapper without cross-architecture translation layers.

### 3.2 Sizing Justification (2 vCPU / 8 GB RAM)
- **JVM Heap (Gradle Daemon)**: 2 GB (`-Xmx2048m`)
- **Kotlin Compiler Daemon**: 1.5 GB
- **AAPT2 / DEX / Proguard Peak**: 1.5 GB
- **FastAPI / Uvicorn + OS + SQLite**: 1 GB
- **Headroom**: 2 GB (prevents OOM kills during multi-threaded resource compilation)

### 3.3 ARM64 (OCI) Follow-up Plan
Once the remote build and mobile delivery pipeline is proven on GCP x86_64, a controlled test build will be run on an Ampere A1 (ARM64) instance to verify whether AAPT2 and the Android SDK command-line tools function without emulation or custom binaries.

---

## 4. Cost Model & Governance

- **Pilot Phase (Days 1–90)**: $0 (Funded by GCP Free Trial $300 credit).
- **Post-Pilot Target**: Migrate to a permanent low-cost x86_64 VPS (Hetzner / DO at $6–$15/mo) or OCI Always Free if ARM64 compatibility is proven.
