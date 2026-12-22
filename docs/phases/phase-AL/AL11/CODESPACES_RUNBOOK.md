# Nomad Cloud Build Server - GitHub Codespaces Runbook (Zero-Cost Pilot)

## Overview
This runbook provides step-by-step instructions for running the Nomad Cloud Build Server inside a free GitHub Codespace (2 vCPU, 8 GB RAM, 32 GB SSD) with instant public HTTPS port forwarding and Bearer token authentication.

---

## 1. Create Codespace
1. Navigate to your repository on GitHub: `https://github.com/<your-username>/nomad`.
2. Click the green **Code** button > **Codespaces** tab.
3. Click **... (Options)** > **New with options...**:
   - **Branch**: `feature/AL11-independent-operation`
   - **Machine type**: `2-core, 8 GB RAM, 32 GB storage`
4. Click **Create codespace**.

---

## 2. Server Provisioning & Startup
Inside the VS Code browser terminal:

1. Run the server setup script:
   ```bash
   cd /workspaces/nomad/cloud-build-api/deploy
   chmod +x setup_server.sh
   sudo ./setup_server.sh

```

2. Generate a secure token and configure `.env`:
```bash
cd /workspaces/nomad/cloud-build-api
TOKEN=$(openssl rand -hex 32)
echo "NOMAD_AUTH_TOKEN=$TOKEN" >> .env
echo "NOMAD_DATA_DIR=/tmp/nomad-cloud" >> .env
echo "Your Auth Token is: $TOKEN"

```


3. Start the FastAPI server:
```bash
source venv/bin/activate
uvicorn src.main:app --host 0.0.0.0 --port 8000

```



---

## 3. Public HTTPS Port Forwarding

1. In the bottom panel of VS Code, click the **PORTS** tab.
2. Locate Port **8000**.
3. Right-click Port **8000** > **Port Visibility** > Change from **Private** to **Public**.
4. Copy the **Forwarded Address** (e.g., `https://<codespace-id>-8000.app.github.dev`).

---

## 4. Mobile Client Connection

1. Open Project Nomad on your physical Android device.
2. Open the **Build Diagnostics** sheet.
3. Paste the **Forwarded Address** and **Auth Token**.
4. Tap **Connect** — verify green checkmark and healthy status.
5. Tap **Build APK** — your phone now compiles remotely in the cloud!