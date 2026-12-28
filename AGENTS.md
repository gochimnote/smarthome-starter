# AGENTS.md

Operating guide for AI coding agents assisting with this smart home starter repository.

## Core principles

- Keep everything in a single WSL2 repository (`~/smarthome/`).
- Separate Git-tracked configuration from backed-up runtime secrets and pairing databases (`.env`, `secrets.yaml`, `mosquitto/config/passwd`, `homeassistant/.storage/`, `zigbee2mqtt/data/configuration.yaml`, `database.db`, `tailscale/state/`).
- Mount `./zigbee2mqtt/data:/app/data` as a directory (never a single file bind mount).
- Never enable Home Assistant ZHA while Zigbee2MQTT owns the USB dongle.
- Keep `homeassistant/packages/homekit.yaml` as an explicit `include_entities` whitelist; if a second bridge (e.g. port `21064` for a family iPhone without an Apple Home Hub) is enabled, also allow that TCP port in the Windows Hyper-V firewall rule.
- Put cohesive domain helpers, scripts, and automations inside `homeassistant/packages/<domain>.yaml` using modern HA syntax (`triggers:`, `conditions:`, `actions:`, `action:`).
- For nightly S4 Hibernate (`ops/windows/sleep-smarthome.ps1`), always stop containers, detach the Zigbee USB dongle, and run `wsl --shutdown` before entering Hibernate so Hyper-V `vpcivsp` does not veto the transition; keep the weekly backup timer (`Sunday 07:30`) outside the `00:00-07:00` quiet window.
- Always run `make validate` after edits and inspect `git diff --cached` before committing so secrets never enter Git.
