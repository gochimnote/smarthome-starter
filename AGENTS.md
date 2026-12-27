# AGENTS.md

Operating guide for AI coding agents assisting with this smart home starter repository.

## Core principles

- Keep everything in a single WSL2 repository (`~/smarthome/`).
- Separate Git-tracked configuration from backed-up runtime secrets and pairing databases (`.env`, `secrets.yaml`, `mosquitto/config/passwd`, `homeassistant/.storage/`, `zigbee2mqtt/data/configuration.yaml`, `database.db`, `tailscale/state/`).
- Mount `./zigbee2mqtt/data:/app/data` as a directory (never a single file bind mount).
- Never enable Home Assistant ZHA while Zigbee2MQTT owns the USB dongle.
- Keep `homeassistant/packages/homekit.yaml` as an explicit `include_entities` whitelist.
- Put cohesive domain helpers, scripts, and automations inside `homeassistant/packages/<domain>.yaml` using modern HA syntax (`triggers:`, `conditions:`, `actions:`, `action:`).
- Always run `make validate` after edits and inspect `git diff --cached` before committing so secrets never enter Git.
