# Nomad Cloud Build Server - Deployment Runbook (GCP Compute Engine)

## Target Platform Specification
- **Provider**: Google Cloud Platform (GCP) Compute Engine
- **Region**: `us-central1` (or nearest low-latency region)
- **Machine Type**: `e2-standard-2` (2 vCPU, 8 GB RAM)
- **Boot Disk**: 50 GB Balanced Persistent Disk (`pd-balanced`), Ubuntu 22.04 LTS (x86_64)
- **Network**: Static External IP or Cloudflare Tunnel (recommended for zero-open-ingress)
- **Firewall Rules**: TCP 80, 443 (if using direct Caddy with public IP) or outgoing only (if using Cloudflare Tunnel)

---

## Step 1: Provision VM Instance

### Option A: Using Google Cloud Console (GUI)
1. Navigate to **Compute Engine > VM instances**.
2. Click **Create Instance**:
   - **Name**: `nomad-cloud-build-prod-01`
   - **Region**: `us-central1` / **Zone**: `us-central1-a`
   - **Machine Configuration**: General-purpose > E2 > `e2-standard-2` (2 vCPU, 8 GB memory)
   - **Boot Disk**: Switch to Ubuntu 22.04 LTS x86_64, 50 GB Balanced Persistent Disk.
   - **Firewall**: Check "Allow HTTP traffic" and "Allow HTTPS traffic".
   - **Advanced > Security**: Add your public SSH key.
3. Click **Create**.

### Option B: Using gcloud CLI
```bash
gcloud compute instances create nomad-cloud-build-prod-01 \
    --project="<YOUR_PROJECT_ID>" \
    --zone="us-central1-a" \
    --machine-type="e2-standard-2" \
    --network-interface="network-tier=PREMIUM,subnet=default" \
    --maintenance-policy="MIGRATE" \
    --provisioning-model="STANDARD" \
    --service-account="<YOUR_SERVICE_ACCOUNT>" \
    --scopes="[https://www.googleapis.com/auth/cloud-platform](https://www.googleapis.com/auth/cloud-platform)" \
    --tags="http-server,https-server" \
    --create-disk="auto-delete=yes,boot=yes,device-name=nomad-cloud-build-prod-01,image=projects/ubuntu-os-cloud/global/images/family/ubuntu-2204-lts,mode=rw,size=50,type=projects/<YOUR_PROJECT_ID>/zones/us-central1-a/diskTypes/pd-balanced"

```

---

## Step 2: Initial Server Access and Repository Cloning

Connect to the VM via SSH:

```bash
ssh -i ~/.ssh/id_rsa <username>@<VM_EXTERNAL_IP>

```

Update system packages and install git:

```bash
sudo apt-get update && sudo apt-get upgrade -y
sudo apt-get install -y git curl ufw

```

Configure Firewall (if exposing direct HTTP/HTTPS):

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow http
sudo ufw allow https
sudo ufw --force enable

```

Clone the Project Nomad repository to `/opt/nomad`:

```bash
sudo git clone [https://github.com/your-org/nomad.git](https://github.com/your-org/nomad.git) /opt/nomad
sudo chown -R $USER:$USER /opt/nomad
cd /opt/nomad
git checkout feature/AL11-independent-operation

```

---

## Step 3: Automated Environment Provisioning

Run the idempotent server setup script:

```bash
cd /opt/nomad/cloud-build-api/deploy
chmod +x setup_server.sh
sudo ./setup_server.sh

```

This script provisions OpenJDK 17, Android CLI Tools, Android Platform 34, Build Tools 34.0.0, Caddy, SQLite3, the `/data/nomad-cloud` storage tree, the `nomad` system user, Python virtualenv with all dependencies, and installs systemd units.

Verify Java and Android SDK installations:

```bash
java -version
/opt/android-sdk/cmdline-tools/latest/bin/sdkmanager --list_installed

```

---

## Step 4: Configure Production Secrets and Environment

Generate a cryptographically secure authentication token:

```bash
openssl rand -hex 32

```

Create the production environment file at `/etc/nomad-cloud/api.env`:

```bash
sudo mkdir -p /etc/nomad-cloud
sudo cp /opt/nomad/cloud-build-api/.env.production.example /etc/nomad-cloud/api.env
sudo nano /etc/nomad-cloud/api.env

```

Ensure the following values are configured:

```ini
NOMAD_ENV=production
NOMAD_PORT=8000
NOMAD_HOST=127.0.0.1
NOMAD_AUTH_TOKEN=<GENERATED_HEX_32_TOKEN_HERE>
NOMAD_DATA_DIR=/data/nomad-cloud
NOMAD_DB_PATH=/data/nomad-cloud/state/builds.db
NOMAD_ARTIFACT_DIR=/data/nomad-cloud/artifacts
NOMAD_WORKSPACE_DIR=/data/nomad-cloud/workspaces
NOMAD_LOGS_DIR=/data/nomad-cloud/logs
ANDROID_HOME=/opt/android-sdk
ANDROID_SDK_ROOT=/opt/android-sdk
JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools

```

Lock down file permissions:

```bash
sudo chown root:nomad /etc/nomad-cloud/api.env
sudo chmod 640 /etc/nomad-cloud/api.env
sudo chown -R nomad:nomad /data/nomad-cloud

```

---

## Step 5: Configure Reverse Proxy (Caddy)

### Option A: Public Domain Name with Let's Encrypt TLS

Point your domain (e.g., `build.nomad.yourdomain.com`) to the VM's static IP via an A record.

Edit `/etc/caddy/Caddyfile`:

```caddy
build.nomad.yourdomain.com {
    encode gzip zstd
    request_body {
        max_size 25MB
    }
    header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "no-referrer"
    }
    reverse_proxy 127.0.0.1:8000 {
        header_up Host {host}
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
    }
}

```

Restart Caddy:

```bash
sudo systemctl restart caddy

```

### Option B: Cloudflare Tunnel (Zero-Trust Ingress)

Install `cloudflared`:

```bash
curl -L --output cloudflared.deb [https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb](https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb)
sudo dpkg -i cloudflared.deb

```

Authenticate and create a tunnel:

```bash
cloudflared tunnel login
cloudflared tunnel create nomad-cloud-build

```

Configure ingress in `~/.cloudflared/config.yml` routing to `http://localhost:8000`.

Install and start as a system service:

```bash
sudo cloudflared service install
sudo systemctl start cloudflared

```

---

## Step 6: Start and Enable Services

Reload systemd daemon:

```bash
sudo systemctl daemon-reload

```

Enable and start `nomad-cloud-api`:

```bash
sudo systemctl enable nomad-cloud-api
sudo systemctl start nomad-cloud-api

```

Verify service status:

```bash
sudo systemctl status nomad-cloud-api

```

---

## Step 7: Smoke Test and Validation

Test unauthenticated health check:

```bash
curl -s -i https://<YOUR_DOMAIN>/health

```

Expected response: `HTTP 200` with `{"status":"healthy","version":"1.0.0-AL6"}`.

Test protected endpoint without token (must be rejected):

```bash
curl -s -i https://<YOUR_DOMAIN>/builds

```

Expected response: `HTTP 401 Unauthorized` with `{"error":{"code":"UNAUTHORIZED",...}}`.

Test protected endpoint with token:

```bash
curl -s -i -H "Authorization: Bearer <YOUR_TOKEN>" https://<YOUR_DOMAIN>/builds

```

Expected response: `HTTP 200` with `{"builds":[],"total":0}`.

Run Pytest suite locally on server:

```bash
cd /opt/nomad/cloud-build-api
sudo -u nomad /opt/nomad/cloud-build-api/venv/bin/pytest tests/ -v

```

Expected result: `42 passed in < 5 seconds`.