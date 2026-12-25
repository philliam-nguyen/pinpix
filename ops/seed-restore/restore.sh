#!/usr/bin/env bash
# The PinPix demo's scheduled seed restore, ported from recipe_site/ops/seed-restore (the pattern
# source). Truncates the demo database and loads the seed back into it every six hours:
# `flask seed all` with FLASK_ENV=production is a full undo+reseed.
#
# This is a security control and not housekeeping: the restore clears whatever an attacker stored
# as well as whatever a visitor accumulated. Lengthening the interval is a security change.
#
# Divergence from the recipe: that repo sources its ops/backup alert channel (ntfy). This repo has
# no ops/backup, so alerting is a small optional hook here instead - put ALERT_NTFY_URL (a full
# ntfy topic URL) in ops/seed-restore/alert.env to get push alerts; without it, failures still log
# loudly to the journal and the timer's unit status goes red.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="${REPO_DIR:-$(cd -- "$SCRIPT_DIR/../.." && pwd)}"
COMPOSE_FILE="${COMPOSE_FILE:-$REPO_DIR/compose.demo.yaml}"
ENV_FILE="${ENV_FILE:-$REPO_DIR/.env.pinpix-demo}"
LOG_TAG='pinpix-seed-restore'

log() {
  local msg="$*"
  echo "$(date -Iseconds) $msg"
  if command -v logger >/dev/null 2>&1; then
    logger -t "$LOG_TAG" -- "$msg"
  fi
}

ALERT_CONFIG="$SCRIPT_DIR/alert.env"
[[ -f "$ALERT_CONFIG" ]] && source "$ALERT_CONFIG"
alert() {
  local title="$1" body="$2"
  if [[ -n "${ALERT_NTFY_URL:-}" ]]; then
    curl -fsS -m 10 -H "Title: $title" -d "$body" "$ALERT_NTFY_URL" >/dev/null \
      || log "WARN: alert delivery to ntfy failed"
  else
    log "ALERT (no channel configured): $title - $body"
  fi
}

# The restore runs even with no alert channel: it is the control bounding how long anything an
# attacker stored survives, and declining to run because ntfy is unset would trade a real control
# for a reporting one.

for required in "$COMPOSE_FILE" "$ENV_FILE"; do
  if [[ ! -f "$required" ]]; then
    log "FATAL: $required not found; the restore cannot run"
    alert "pinpix demo seed restore cannot run" \
      "$required is missing on $(hostname), so the six-hourly restore exits immediately. The demo is not being reset."
    exit 1
  fi
done

log "restoring the seed into the PinPix demo"

# --rm because this runs every six hours forever and stopped containers are not a log.
if docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" run --rm seed; then
  log "restore finished"
else
  status=$?
  log "FATAL: restore failed with status $status"
  alert "pinpix demo seed restore failed" \
    "The six-hourly restore exited $status on $(hostname). The demo is holding whatever accumulated since the last good run. Check: journalctl -u pinpix-seed-restore -n 50"
  exit "$status"
fi
