# MS-AL13.1 — Local Windows Build Server Setup Guide

## Overview
This guide provides step-by-step instructions for running the Nomad Build Server on a Windows development workstation and connecting Nomad Mobile (running on an Android tablet or phone) over Wi-Fi.

---

## Network Architecture & Address Distinction

| Address | Meaning & Reachability |
|---|---|
| `127.0.0.1` | Loopback address of the Windows machine itself. **Inaccessible from the tablet.** |
| `localhost` | Resolves to the client device itself. **Inaccessible from the tablet.** |
| `0.0.0.0` | **Server bind address only.** Means "listen on all local network interfaces." Never enter `0.0.0.0` into the tablet client. |
| `172.16.x.x` / `192.168.x.x` / `10.x.x.x` | **Reachable LAN IP of the Windows host.** This is the address Nomad Mobile must use. |

### Example Configuration
- Windows Host LAN IP: `172.16.36.230`
- Server Port: `8000`
- Base URL to enter in Nomad Mobile: `http://172.16.36.230:8000`

---

## Quick Start (Automated PowerShell Launcher)

Run the automated launcher from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\windows\start_local_build_server.ps1

```

The script will automatically:

1. Initialize a Python virtual environment at `cloud-build-api\.venv`.
2. Install dependencies from `requirements.txt`.
3. Generate a secure, high-entropy `NOMAD_AUTH_TOKEN` in `cloud-build-api\.env.local` (untracked by git).
4. Prompt or add an inbound Windows Firewall rule for TCP port `8000`.
5. Launch `uvicorn` bound to `0.0.0.0:8000`.
6. Verify loopback health, LAN health, and token authentication.
7. Print the exact URL and token to enter into Nomad Mobile.

---

## Manual Verification & Diagnostic Commands

### 1. Discover Reachable Windows LAN IPv4 Address

```powershell
Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike "127.*" -and $_.AddressState -eq "Preferred" } |
    Select-Object InterfaceAlias, IPAddress

```

### 2. Verify Port 8000 is Listening

```powershell
Get-NetTCPConnection -LocalPort 8000 -State Listen

```

### 3. Verify Local Health Endpoint from Windows

```powershell
Invoke-WebRequest -Uri "[http://127.0.0.1:8000/health](http://127.0.0.1:8000/health)" -UseBasicParsing

```

### 4. Verify LAN Health Endpoint from Windows

```powershell
# Replace with your actual LAN IP discovered in Step 1
Invoke-WebRequest -Uri "[http://172.16.36.230:8000/health](http://172.16.36.230:8000/health)" -UseBasicParsing

```

### 5. Verify Inbound Firewall Rule

```powershell
Get-NetFirewallRule -DisplayName "*Nomad*"

```

If manual creation is required (run in elevated PowerShell):

```powershell
New-NetFirewallRule -DisplayName "Nomad Local Build Server (TCP 8000)" `
    -Direction Inbound -Action Allow -Protocol TCP -LocalPort 8000 -Profile Private,Public

```

---

## Connecting Nomad Mobile

1. Connect the Android tablet to the same Wi-Fi network as your Windows machine.
2. Open **Nomad Mobile**.
3. Open **Build Diagnostics Sheet**.
4. In the **Local Windows Server** configuration section:
* Enter **Server URL**: `http://<YOUR_WINDOWS_LAN_IP>:8000`
* Enter **Auth Token**: *(token from `cloud-build-api\.env.local`)*


5. Tap **Test Connection**.
6. Verify all 5 diagnostics indicators show green checkmarks:
* **Configuration:** Valid
* **Network:** Reachable
* **Server Health:** Healthy
* **Authentication:** Accepted
* **Build Capability:** Available


7. Tap **Save Configuration**.

---

## Troubleshooting Guide

| Symptom | Probable Cause | Action |
| --- | --- | --- |
| Network connection fails / Timeout | Windows Firewall blocking port 8000 | Ensure inbound rule allows port 8000 on active profile (Private or Public). |
| Network connection fails / Timeout | Devices on different networks | Ensure tablet and PC are on the same Wi-Fi subnet or AP isolation is disabled. |
| Server Health: Unreachable | Server bound to `127.0.0.1` instead of `0.0.0.0` | Start server with `--host 0.0.0.0` using `start_local_build_server.ps1`. |
| Authentication: Rejected (401) | Token mismatch | Check `cloud-build-api\.env.local` and re-enter token in Nomad Mobile. |
| Insecure Endpoint Error | Entered non-LAN HTTP address | Use LAN private IP (`10.x`, `172.16-31.x`, `192.168.x`). Public addresses require HTTPS. |