#!/usr/bin/env bash
set -euo pipefail

# ── Timestamp & naming ────────────────────────────────────────────────────────

TIMESTAMP="$(date +%Y%m%d%H%M)"
DUMP_NAME="dump-${PROJECT_NAME}-${TIMESTAMP}"
LOCAL_DUMP_DIR="/tmp/${DUMP_NAME}"
REMOTE_PATH="yadisk:${YADISK_REMOTE_DIR}/${DUMP_NAME}"

log() {
    echo "[backup] $(date '+%Y-%m-%d %H:%M:%S') $*"
}

log "===== Starting backup: ${DUMP_NAME} ====="

# ── Phase 1: pg_dump ──────────────────────────────────────────────────────────

log "Running pg_dump to ${LOCAL_DUMP_DIR} ..."

pg_dump \
    --host="${PGHOST}" \
    --port="${PGPORT:-5432}" \
    --username="${PGUSER}" \
    --dbname="${PGDATABASE}" \
    --format=directory \
    --compress=1 \
    --jobs="${PG_JOBS:-2}" \
    --file="${LOCAL_DUMP_DIR}"

log "pg_dump completed. Size: $(du -sh "${LOCAL_DUMP_DIR}" | cut -f1)"

# ── Phase 2: Upload to Yandex Disk ───────────────────────────────────────────

log "Uploading to ${REMOTE_PATH} ..."

rclone copy \
    "${LOCAL_DUMP_DIR}" \
    "${REMOTE_PATH}" \
    --transfers=4 \
    --retries=3 \
    --low-level-retries=10 \
    --stats=30s \
    --log-level=INFO

log "Upload complete."

# ── Phase 3: Cleanup local temp ───────────────────────────────────────────────

rm -rf "${LOCAL_DUMP_DIR}"
log "Local temp dump removed."

# ── Phase 4: Remote retention cleanup ────────────────────────────────────────

RETENTION_DAYS="${RETENTION_DAYS:-7}"
CUTOFF_EPOCH=$(( $(date +%s) - RETENTION_DAYS * 86400 ))

log "Removing remote backups older than ${RETENTION_DAYS} days ..."

while IFS=$'\t' read -r modtime entry_path; do
    entry_epoch="$(date -d "${modtime}" +%s 2>/dev/null || echo 0)"

    if [[ "${entry_epoch}" -gt 0 && "${entry_epoch}" -lt "${CUTOFF_EPOCH}" ]]; then
        if [[ "${entry_path}" == dump-${PROJECT_NAME}-* ]]; then
            log "Deleting old backup: ${entry_path} (modified: ${modtime})"
            rclone purge "yadisk:${YADISK_REMOTE_DIR}/${entry_path}" --log-level=INFO
        fi
    fi
done < <(
    rclone lsf \
        "yadisk:${YADISK_REMOTE_DIR}" \
        --dirs-only \
        --format "tp" \
        --separator $'\t' \
        2>/dev/null || true
)

log "===== Backup finished: ${DUMP_NAME} ====="
