#!/usr/bin/env bash
# The cap on the demo Postgres volume's size, ported from recipe_site/ops/demo-volume (the pattern
# source; see its header for the full reasoning). Compose's local volume driver cannot express a
# size, so the cap is host state: a fixed-size loopback ext4 image, mounted by /etc/fstab before
# docker.service, with the demo's `database` volume bind-backed by a directory inside it. Writes
# stop at the image's edge instead of at the end of the host's disk.
#
# 2G against a seed measured in kilobytes: a fresh Postgres 17 cluster is ~40M and default
# max_wal_size lets WAL alone approach 1G. The cap bounds a bug or an unbounded log, not a visitor.
#
# Run with sudo from the repository root. Idempotent: every step checks before it acts, and the
# volume swap is skipped when the volume is already bind-backed. The swap discards the demo
# database, which costs exactly one seed restore, run at the end.
#
# Failure mode if the mount is absent at boot: the bind source disappears, the db container
# refuses to start. The mountpoint is immutable while unmounted so nothing writes to the unbacked
# directory underneath.

set -euo pipefail

SIZE="${SIZE:-2G}"
BASE=/var/lib/pinpix-demo
IMG="$BASE/pgdata.img"
MNT="$BASE/pgdata"
DATA="$MNT/data"
# Loop mounts get fsck pass 0: systemd-fsck would otherwise run before the loop device exists.
# nofail keeps a broken image from holding the whole boot; the demo failing loudly is the designed
# response.
FSTAB_LINE="$IMG $MNT ext4 loop,nofail,x-systemd.before=docker.service 0 0"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="${REPO_DIR:-$(cd -- "$SCRIPT_DIR/../.." && pwd)}"
COMPOSE_FILE="$REPO_DIR/compose.demo.yaml"
ENV_FILE="$REPO_DIR/.env.pinpix-demo"

log() { echo "$(date -Iseconds) $*"; }

[[ $EUID -eq 0 ]] || { log "FATAL: run with sudo"; exit 1; }

# --- the image ---
mkdir -p "$BASE"
if [[ ! -f "$IMG" ]]; then
  log "creating $SIZE image at $IMG"
  truncate -s "$SIZE" "$IMG"
  chmod 600 "$IMG"
  mkfs.ext4 -q -L pinpix-demo-pg "$IMG"
else
  log "$IMG already exists, leaving it alone"
fi

# --- the mount ---
if ! grep -qF "$IMG $MNT " /etc/fstab; then
  log "adding fstab entry"
  echo "$FSTAB_LINE" >> /etc/fstab
  systemctl daemon-reload
else
  log "fstab entry already present"
fi

mkdir -p "$MNT"
if ! findmnt -rn "$MNT" >/dev/null; then
  # Immutable while unmounted, so a missing mount means loud container failure rather than silent
  # uncapped writes to the directory underneath. Mounting over an immutable directory is allowed.
  chattr +i "$MNT"
  log "mounting $MNT"
  mount "$MNT"
else
  log "$MNT already mounted"
fi
mkdir -p "$DATA"

findmnt "$MNT"
df -h "$MNT"

# --- the volume swap ---
current_device="$(docker volume inspect pinpix-demo_database --format '{{index .Options "device"}}' 2>/dev/null || true)"
if [[ "$current_device" == "$DATA" ]]; then
  log "volume already bind-backed by $DATA, nothing to swap"
else
  log "swapping pinpix-demo_database onto the capped filesystem (the data is the seed; this costs one restore)"
  docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" down
  docker volume rm -f pinpix-demo_database
  docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" up -d
  systemctl start pinpix-seed-restore.service
fi

# --- verification, loud ---
actual_device="$(docker volume inspect pinpix-demo_database --format '{{index .Options "device"}}')"
if [[ "$actual_device" != "$DATA" ]]; then
  log "FATAL: volume device is '$actual_device', expected $DATA"
  exit 1
fi

for _ in $(seq 30); do
  state="$(docker inspect pinpix-demo-api-1 --format '{{.State.Health.Status}}' 2>/dev/null || echo absent)"
  [[ "$state" == healthy ]] && break
  sleep 2
done
if [[ "${state:-}" != healthy ]]; then
  log "FATAL: demo API is '$state', not healthy, after the swap"
  exit 1
fi

log "PASS: demo Postgres writes into $DATA, capped at $SIZE, API healthy, seed restored"
