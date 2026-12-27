.PHONY: init-mqtt up-core up-zigbee up-remote up down restart logs status check validate mqtt-test backup install-backup-timer

FORBIDDEN_TRACKED := (^|/)\.env$$|^homeassistant/(secrets\.yaml$$|\.storage/)|^mosquitto/config/passwd$$|^zigbee2mqtt/data/(configuration\.yaml$$|database\.db|coordinator_backup\.json$$)|^tailscale/state/

init-mqtt:
	@test -f .env || (echo "ERROR: copy .env.example to .env first" >&2 && exit 1)
	@set -a && . ./.env && set +a && \
	docker run --rm -v "$(CURDIR)/mosquitto/config:/mosquitto/config" eclipse-mosquitto:2 \
		sh -c "touch /mosquitto/config/passwd && mosquitto_passwd -b /mosquitto/config/passwd '$$MQTT_USER' '$$MQTT_PASSWORD' && chown 1883:1883 /mosquitto/config/passwd && chmod 0700 /mosquitto/config/passwd" && \
	sudo chown -R 1883:1883 mosquitto/data && \
	echo "MQTT_PASSWD_READY"

up-core:
	docker compose up -d mosquitto homeassistant

up-zigbee:
	docker compose up -d zigbee2mqtt

up-remote:
	docker compose up -d tailscale

up:
	./scripts/boot-up.sh

down:
	docker compose down

restart:
	docker compose restart

logs:
	docker compose logs -f --tail=100

status:
	docker compose ps

check:
	docker compose exec -T homeassistant python -m homeassistant --config /config --script check_config

validate:
	docker compose --env-file .env.example config -q
	bash -n scripts/*.sh
	@if git ls-files | grep -qE '$(FORBIDDEN_TRACKED)'; then \
		echo "ERROR: forbidden secret or runtime file is tracked in git" >&2; \
		git ls-files | grep -E '$(FORBIDDEN_TRACKED)' >&2; \
		exit 1; \
	fi
	@if docker compose ps --status running --services 2>/dev/null | grep -q '^homeassistant$$'; then \
		$(MAKE) check; \
	fi
	@echo "ALL_CHECKS_PASSED"

mqtt-test:
	@set -a && . ./.env && set +a && \
	mosquitto_pub -h 127.0.0.1 -p 1883 -u "$$MQTT_USER" -P "$$MQTT_PASSWORD" -t "smarthome/health/ping" -m "ok" && \
	echo "MQTT publish succeeded"

backup:
	./scripts/backup.sh

install-backup-timer:
	sed "s|__REPO_DIR__|$(CURDIR)|g" scripts/systemd/smarthome-backup.service | sudo tee /etc/systemd/system/smarthome-backup.service >/dev/null
	sudo chmod 0644 /etc/systemd/system/smarthome-backup.service
	sudo install -m 0644 scripts/systemd/smarthome-backup.timer /etc/systemd/system/smarthome-backup.timer
	sudo systemctl daemon-reload
	sudo systemctl enable --now smarthome-backup.timer
	systemctl list-timers smarthome-backup.timer --no-pager
