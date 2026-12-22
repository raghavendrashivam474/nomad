#!/usr/bin/env bash
# =============================================================================
# Nomad Cloud Build Remote Server Provisioning Script (AL-11)
# Target OS: Ubuntu 22.04 / 24.04 LTS x86_64
# Idempotent: Can be safely run multiple times
# =============================================================================
set -euo pipefail

echo "==> [1/7] Updating system packages..."
apt-get update -y && apt-get upgrade -y
apt-get install -y --no-install-recommends \
    curl \
    git \
    unzip \
    sqlite3 \
    python3 \
    python3-venv \
    python3-pip \
    openjdk-17-jdk-headless \
    caddy

echo "==> [2/7] Creating unprivileged nomad system user..."
if ! id -u nomad >/dev/null 2>&1; then
    useradd -r -m -d /opt/nomad -s /bin/bash nomad
fi

echo "==> [3/7] Setting up durable storage directories..."
mkdir -p /data/nomad-cloud/database
mkdir -p /data/nomad-cloud/artifacts
mkdir -p /tmp/nomad-builds
mkdir -p /tmp/nomad-outputs
mkdir -p /etc/nomad
chown -R nomad:nomad /data/nomad-cloud /tmp/nomad-builds /tmp/nomad-outputs
chmod 750 /data/nomad-cloud

echo "==> [4/7] Installing Android SDK Command-Line Tools (API 34)..."
ANDROID_SDK_ROOT="/opt/android-sdk"
mkdir -p "${ANDROID_SDK_ROOT}/cmdline-tools"
if [ ! -d "${ANDROID_SDK_ROOT}/cmdline-tools/latest" ]; then
    echo "Downloading Android Commandline Tools..."
    CMDLINE_ZIP="/tmp/commandlinetools.zip"
    curl -fsSL -o "${CMDLINE_ZIP}" "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
    unzip -q "${CMDLINE_ZIP}" -d "${ANDROID_SDK_ROOT}/cmdline-tools"
    mv "${ANDROID_SDK_ROOT}/cmdline-tools/cmdline-tools" "${ANDROID_SDK_ROOT}/cmdline-tools/latest"
    rm -f "${CMDLINE_ZIP}"
fi

# Accept licenses and install platform tools
export ANDROID_HOME="${ANDROID_SDK_ROOT}"
export PATH="${ANDROID_HOME}/cmdline-tools/latest/bin:${PATH}"
yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager "platform-tools" "platforms;android-34" "build-tools;34.0.0" >/dev/null
chown -R nomad:nomad "${ANDROID_SDK_ROOT}"

echo "==> [5/7] Setting up Python virtual environment..."
if [ ! -d /opt/nomad/venv ]; then
    python3 -m venv /opt/nomad/venv
fi
/opt/nomad/venv/bin/pip install --upgrade pip setuptools wheel
/opt/nomad/venv/bin/pip install -r /opt/nomad/cloud-build-api/requirements.txt

echo "==> [6/7] Installing systemd service..."
cp /opt/nomad/cloud-build-api/deploy/systemd/nomad-cloud-api.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable nomad-cloud-api.service

echo "==> [7/7] Server provisioning complete!"
echo "Next steps:"
echo " 1. Configure /etc/nomad/cloud-build.env with a secure NOMAD_AUTH_TOKEN"
echo " 2. Configure /etc/caddy/Caddyfile with your production domain"
echo " 3. Start services: systemctl start nomad-cloud-api && systemctl restart caddy"
