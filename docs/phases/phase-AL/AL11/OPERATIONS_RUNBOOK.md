# Nomad Cloud Build Server - Operations Runbook

## Service Management

### Service Control
```bash
# Check service status
sudo systemctl status nomad-cloud-api

# Start service
sudo systemctl start nomad-cloud-api

# Stop service (gracefully finishes active request or workers)
sudo systemctl stop nomad-cloud-api

# Restart service
sudo systemctl restart nomad-cloud-api

# Reload systemd configuration after unit modifications
sudo systemctl daemon-reload

```

### Log Inspection

```bash
# Stream real-time logs from API service
sudo journalctl -u nomad-cloud-api -f

# View recent 100 log lines
sudo journalctl -u nomad-cloud-api -n 100 --no-pager

# View logs for a specific build ID
sudo journalctl -u nomad-cloud-api | grep "<BUILD_ID>"

# Inspect reverse proxy logs
sudo journalctl -u caddy -f

```

### Secret and Token Rotation

To rotate the `NOMAD_AUTH_TOKEN`:

1. Generate a new secure 32-byte hex token:
```bash
NEW_TOKEN=$(openssl rand -hex 32)
echo "New token: $NEW_TOKEN"

```


2. Update `/etc/nomad-cloud/api.env`:
```bash
sudo sed -i "s/^NOMAD_AUTH_TOKEN=.*/NOMAD_AUTH_TOKEN=$NEW_TOKEN/" /etc/nomad-cloud/api.env

```


3. Restart the API service:
```bash
sudo systemctl restart nomad-cloud-api

```


4. Update the mobile client configuration with the new token.
5. Verify authentication with new token:
```bash
curl -s -o /dev/null -w "%{http_code}\n" -H "Authorization: Bearer $NEW_TOKEN" https://<YOUR_DOMAIN>/builds

```


Expected response: `200`

---

## Storage Management & Maintenance

### Directory Layout

* `/data/nomad-cloud/state/builds.db`: SQLite database with WAL and SHM files
* `/data/nomad-cloud/artifacts/`: Permanent retained artifacts (APKs, metadata JSON, sha256)
* `/data/nomad-cloud/workspaces/`: Ephemeral build compilation directories
* `/data/nomad-cloud/logs/`: Detailed per-build execution logs

### Disk Usage Inspection

```bash
df -h /data/nomad-cloud
du -sh /data/nomad-cloud/*

```

### Artifact Cleanup Policy

Artifacts are automatically preserved up to `NOMAD_ARTIFACT_TTL_SECONDS` (default: `604,800s` / 7 days).

To manually prune artifacts older than 14 days:

```bash
find /data/nomad-cloud/artifacts -type d -mtime +14 -exec rm -rf {} +
find /data/nomad-cloud/logs -type f -name "*.log" -mtime +14 -delete

```

### Ephemeral Workspace Cleanup

Workspaces that were left behind due to hard host crashes can be purged:

```bash
find /data/nomad-cloud/workspaces -maxdepth 1 -mindepth 1 -type d -mtime +1 -exec rm -rf {} +

```

---

## Database Backup and Recovery

### Hot Backup using SQLite Online Backup API

Because SQLite is operating in WAL mode (`PRAGMA journal_mode=WAL;`), use `sqlite3 .backup` to take consistent hot snapshots:

```bash
BACKUP_DIR="/data/nomad-cloud/backups"
sudo -u nomad mkdir -p "$BACKUP_DIR"
BACKUP_FILE="$BACKUP_DIR/builds_$(date +%Y%m%d_%H%M%S).db"

sudo -u nomad sqlite3 /data/nomad-cloud/state/builds.db ".backup '$BACKUP_FILE'"
gzip "$BACKUP_FILE"

echo "Backup created at: ${BACKUP_FILE}.gz"

```

### Database Integrity Verification

```bash
sudo -u nomad sqlite3 /data/nomad-cloud/state/builds.db "PRAGMA integrity_check;"

```

Expected response: `ok`

### Database Restore Procedure

1. Stop the API service:
```bash
sudo systemctl stop nomad-cloud-api

```


2. Move corrupted database aside:
```bash
sudo mv /data/nomad-cloud/state/builds.db /data/nomad-cloud/state/builds.db.corrupt
sudo rm -f /data/nomad-cloud/state/builds.db-wal /data/nomad-cloud/state/builds.db-shm

```


3. Restore from backup:
```bash
gunzip -c "$BACKUP_DIR/builds_YYYYMMDD_HHMMSS.db.gz" | sudo -u nomad tee /data/nomad-cloud/state/builds.db > /dev/null
sudo chmod 640 /data/nomad-cloud/state/builds.db
sudo chown nomad:nomad /data/nomad-cloud/state/builds.db

```


4. Start service:
```bash
sudo systemctl start nomad-cloud-api

```



---

## Troubleshooting Guide

| Symptom | Probable Cause | Diagnostic Command | Remediation |
| --- | --- | --- | --- |
| HTTP 401 Unauthorized | Missing or incorrect token | `journalctl -u nomad-cloud-api -n 20` | Verify client Bearer / X-API-Key token matches `/etc/nomad-cloud/api.env` |
| HTTP 502 Bad Gateway | `nomad-cloud-api` is not running | `systemctl status nomad-cloud-api` | Check systemd logs for Python traceback or missing env vars |
| Build fails with exit 137 | OOM (Out Of Memory) killer triggered | `dmesg -T | grep -i oom` | Ensure JVM max heap `-Xmx2048m` in `gradle.properties` or upgrade VM RAM |
| Gradle build hangs | Daemon lock contention or network stall | `ps aux | grep gradle` | Clean gradle lockfiles in workspace or run `pkill -f gradle` |
| APK download HTTP 404 | Artifact expired or workspace cleaned | Check `/data/nomad-cloud/artifacts/<build_id>/` | Re-trigger build; verify disk retention policy |