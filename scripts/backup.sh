#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -f "${ROOT}/.env" ]; then
  set -a
  source "${ROOT}/.env"
  set +a
fi

BACKUP_DIR="${BACKUP_DIR:-/mnt/c/smarthome-backups}"
STAMP="$(date +%Y%m%d-%H%M%S)"
ARCHIVE="${BACKUP_DIR}/smarthome-${STAMP}.tar.gz"
TMP_ARCHIVE="${ARCHIVE}.tmp"

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  SUDO="sudo"
fi

cleanup() {
  $SUDO rm -f "$TMP_ARCHIVE"
}
trap cleanup EXIT

mkdir -p "$BACKUP_DIR"

ITEMS=()
for path in \
  ".env" \
  "compose.yaml" \
  "Makefile" \
  "mosquitto/config" \
  "homeassistant/configuration.yaml" \
  "homeassistant/automations.yaml" \
  "homeassistant/scripts.yaml" \
  "homeassistant/scenes.yaml" \
  "homeassistant/secrets.yaml" \
  "homeassistant/packages" \
  "homeassistant/.storage" \
  "zigbee2mqtt/data/configuration.yaml" \
  "zigbee2mqtt/data/database.db" \
  "zigbee2mqtt/data/coordinator_backup.json" \
  "zigbee2mqtt/data/state.json" \
  "tailscale/state"; do
  if $SUDO test -e "${ROOT}/${path}"; then
    ITEMS+=("${path}")
  fi
done

$SUDO tar -czf "$TMP_ARCHIVE" -C "$ROOT" "${ITEMS[@]}"
$SUDO tar -tzf "$TMP_ARCHIVE" >/dev/null
$SUDO mv -f "$TMP_ARCHIVE" "$ARCHIVE"
$SUDO find "$BACKUP_DIR" -maxdepth 1 -name "smarthome-*.tar.gz" -mtime +60 -delete

echo "BACKUP_OK: $ARCHIVE ($(du -h "$ARCHIVE" | cut -f1))"
