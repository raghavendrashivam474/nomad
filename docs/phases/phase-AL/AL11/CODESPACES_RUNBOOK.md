# GitHub Codespaces Zero-Cost Pilot Runbook — AL-11

This runbook documents the exact, verified steps to deploy and run the Nomad Cloud Build Server inside a free GitHub Codespace.

---

## 1. Free Tier Specifications

- **Cost**: $0.00 / month (100% free, no credit card required).
- **Quota**: 120 core-hours/month, 15 GB-month storage on personal GitHub accounts.
- **Machine**: 2 vCPU, 8 GB RAM, 32 GB disk, Ubuntu Linux x86_64.
- **Idle Timeout**: Automatically suspends after 30 minutes of inactivity to preserve core-hours.

---

## 2. Launching the Codespace

1. Navigate to the Nomad repository on GitHub: `https://github.com/raghavendrashivam474/nomad`
2. Ensure you are on branch `feature/AL11-independent-operation`.
3. Click **Code** -> **Codespaces** -> **Create codespace on feature/AL11-independent-operation**.
4. Wait for the terminal to initialize.

---

## 3. Provisioning Android SDK

Inside the Codespace terminal, run the following commands:

```bash
# 1. Create directory structure
mkdir -p /home/codespace/android-sdk/cmdline-tools

# 2. Download and unpack Command-Line Tools
cd /tmp
wget -q [https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip](https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip) -O cmdline-tools.zip
unzip -q cmdline-tools.zip -d /home/codespace/android-sdk/cmdline-tools
mv /home/codespace/android-sdk/cmdline-tools/cmdline-tools /home/codespace/android-sdk/cmdline-tools/latest
rm -f /tmp/cmdline-tools.zip

# 3. Configure environment variables in ~/.bashrc
export ANDROID_HOME=/home/codespace/android-sdk
export ANDROID_SDK_ROOT=/home/codespace/android-sdk
export PATH=$PATH:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools

echo "export ANDROID_HOME=/home/codespace/android-sdk" >> /home/codespace/.bashrc
echo "export ANDROID_SDK_ROOT=/home/codespace/android-sdk" >> /home/codespace/.bashrc
echo "export PATH=\$PATH:\$ANDROID_HOME/cmdline-tools/latest/bin:\$ANDROID_HOME/platform-tools" >> /home/codespace/.bashrc

# 4. Accept licenses and install platform 35 & build-tools
yes | /home/codespace/android-sdk/cmdline-tools/latest/bin/sdkmanager --licenses
/home/codespace/android-sdk/cmdline-tools/latest/bin/sdkmanager "platform-tools" "platforms;android-35" "build-tools;35.0.0"

```

---

## 4. Starting the Server

```bash
cd /workspaces/nomad/cloud-build-api
export NOMAD_AUTH_TOKEN="2c08b47f2bf0b1b13d0212d2c8e82b5c2663b070a52facf90d95cf0d71526981"
export ANDROID_HOME=/home/codespace/android-sdk
export ANDROID_SDK_ROOT=/home/codespace/android-sdk
python3 -m uvicorn src.main:app --host 0.0.0.0 --port 8000

```

---

## 5. Exposing Port 8000 as Public HTTPS

1. Click the **PORTS** tab at the bottom of the VS Code window.
2. Locate Port **8000**.
3. Right-click the port -> **Port Visibility** -> Select **Public**.
4. Copy the public forwarded URL (e.g., `https://<codespace-id>-8000.app.github.dev`).

---

## 6. Verification from Client

Run from your local workstation:

```powershell
python scripts/verify_remote_build_server.py --url "<codespace-url>" --token "<token>"

```