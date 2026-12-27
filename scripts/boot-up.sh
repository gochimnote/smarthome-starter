#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [ -f .env ]; then
  set -a
  source .env
  set +a
fi

SERVICES=(mosquitto homeassistant)
if [ -n "${TS_AUTHKEY:-}" ] || [ -d tailscale/state ] && [ "$(ls -A tailscale/state 2>/dev/null)" ]; then
  SERVICES+=(tailscale)
fi

docker compose up -d "${SERVICES[@]}"

if [ -z "${ZIGBEE_DEVICE:-}" ] || [ "$ZIGBEE_DEVICE" = "/dev/serial/by-id/YOUR_ZIGBEE_DONGLE" ]; then
  exit 0
fi

for _ in $(seq 1 20); do
  if [ -e "$ZIGBEE_DEVICE" ]; then
    echo "USB_READY: $ZIGBEE_DEVICE -> $(readlink -f "$ZIGBEE_DEVICE")"
    docker compose up -d zigbee2mqtt
    exit 0
  fi
  sleep 1
done

echo "USB_TIMEOUT: $ZIGBEE_DEVICE not found after 20s" >&2
exit 1
