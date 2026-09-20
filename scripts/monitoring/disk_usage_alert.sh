#!/usr/bin/env bash
#
# disk_usage_alert.sh
# ----------------------------------------------------------------------------
# Purpose : Check disk usage across mounted filesystems and alert when usage
#           crosses a threshold. Designed to run via cron and integrate
#           with basic notification methods (log, email, or webhook).
#
# Usage   : ./disk_usage_alert.sh [--threshold 80] [--webhook <url>]
#
# Notes   : - Excludes pseudo filesystems (tmpfs, devtmpfs, overlay, etc.)
#           - Default threshold: 80%
#           - Exits non-zero if any filesystem breaches threshold, so it
#             plays nicely with cron/monitoring systems.
# ----------------------------------------------------------------------------

set -euo pipefail

THRESHOLD=80
WEBHOOK_URL=""
LOG_FILE="/var/log/disk_usage_alert.log"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

usage() {
    echo "Usage: $0 [--threshold <percent>] [--webhook <url>]"
    exit 1
}

# ---- Argument parsing -------------------------------------------------------
while [[ $# -gt 0 ]]; do
    case "$1" in
        --threshold)
            THRESHOLD="${2:-}"
            if ! [[ "$THRESHOLD" =~ ^[0-9]+$ ]] || (( THRESHOLD < 1 || THRESHOLD > 100 )); then
                echo "Error: --threshold must be an integer between 1 and 100." >&2
                exit 1
            fi
            shift 2
            ;;
        --webhook)
            WEBHOOK_URL="${2:-}"
            shift 2
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            ;;
    esac
done

# ---- Check disk usage --------------------------------------------------------
log "Starting disk usage check (threshold: ${THRESHOLD}%)"

ALERT_TRIGGERED=false
ALERT_MESSAGES=()

# df output: Filesystem Size Used Avail Use% Mounted-on
# -P forces POSIX output format (stable column layout across systems)
# excludes common pseudo/virtual filesystems that aren't meaningful to alert on
while read -r filesystem size used avail use_pct mount; do
    # strip the trailing % from use_pct (e.g. "87%" -> "87")
    pct="${use_pct%\%}"

    if (( pct >= THRESHOLD )); then
        ALERT_TRIGGERED=true
        message="ALERT: ${mount} (${filesystem}) is at ${pct}% (used: ${used}, avail: ${avail})"
        ALERT_MESSAGES+=("$message")
        log "$message"
    else
        log "OK: ${mount} at ${pct}%"
    fi
done < <(df -P -x tmpfs -x devtmpfs -x overlay -x squashfs | tail -n +2)

# ---- Send alerts if triggered ------------------------------------------------
if [[ "$ALERT_TRIGGERED" == true ]]; then
    FULL_MESSAGE=$(printf '%s\n' "${ALERT_MESSAGES[@]}")

    if [[ -n "$WEBHOOK_URL" ]]; then
        # Generic webhook POST — works with Slack/Discord-style incoming webhooks
        curl -s -X POST -H "Content-Type: application/json" \
            -d "{\"text\": \"Disk usage alert on $(hostname):\n${FULL_MESSAGE}\"}" \
            "$WEBHOOK_URL" || log "Warning: failed to send webhook notification"
    fi

    log "Disk usage check completed with alerts triggered"
    exit 1
else
    log "Disk usage check completed — all filesystems below ${THRESHOLD}%"
    exit 0
fi
