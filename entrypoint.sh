#!/usr/bin/env bash
set -euo pipefail

# ── Validate required environment variables ───────────────────────────────────

required_vars=(
    PGHOST
    PGUSER
    PGPASSWORD
    PGDATABASE
    PROJECT_NAME
    YADISK_USER
    YADISK_APP_PASSWORD
    YADISK_REMOTE_DIR
    BACKUP_SCHEDULE
)

for var in "${required_vars[@]}"; do
    if [[ -z "${!var:-}" ]]; then
        echo "[entrypoint] ERROR: Required environment variable '$var' is not set." >&2
        exit 1
    fi
done

# ── Defaults ──────────────────────────────────────────────────────────────────

export RETENTION_DAYS="${RETENTION_DAYS:-7}"
export PGPORT="${PGPORT:-5432}"
export PG_JOBS="${PG_JOBS:-2}"
export TZ="${TZ:-UTC}"

# ── Generate rclone config ────────────────────────────────────────────────────

RCLONE_CONFIG_DIR="/root/.config/rclone"
RCLONE_CONFIG_FILE="${RCLONE_CONFIG_DIR}/rclone.conf"

mkdir -p "${RCLONE_CONFIG_DIR}"

OBSCURED_PASSWORD="$(rclone obscure "${YADISK_APP_PASSWORD}")"

cat > "${RCLONE_CONFIG_FILE}" <<EOF
[yadisk]
type = webdav
url = https://webdav.yandex.ru
vendor = yandex
user = ${YADISK_USER}
pass = ${OBSCURED_PASSWORD}
EOF

chmod 600 "${RCLONE_CONFIG_FILE}"

echo "[entrypoint] rclone config written."

# ── Generate crontab for supercronic ─────────────────────────────────────────

CRONTAB_FILE="/etc/supercronic-crontab"

cat > "${CRONTAB_FILE}" <<EOF
${BACKUP_SCHEDULE} /backup.sh
EOF

echo "[entrypoint] Schedule: '${BACKUP_SCHEDULE}'"
echo "[entrypoint] Starting supercronic..."

exec /usr/local/bin/supercronic "${CRONTAB_FILE}"
