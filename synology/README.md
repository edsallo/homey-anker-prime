# Anker Prime — Synology dashboard

Installed LAN address: **http://anker.synology.local**

Responsive Russian interface for the Anker Prime A2345. Synology hosts the web server; Homey supplies the existing Anker connection and the same energy counters. Homey and the Anker cloud connection must be available. This does not add direct local Wi-Fi control of the charger.

## Functions

- All six ports: live output watts, volts and amps; shared USB-A controls clearly grouped.
- Five charging modes and five power switches (C1–C4, A1+A2).
- USB-C limits in 5 W increments, C1 5–140 W and C2–C4 15–100 W. USB-A: 0/15/24 W.
- Budget preview before applying. Other USB-C allocations decrease automatically when necessary, through the same authoritative Homey algorithm; total at most 250 W. Changing a limit activates custom mode. A saved off-step value from Anker remains visible without silently rewriting it.
- Output energy since reset, shared with Homey, reset date and explicit reset confirmation. No estimation during missing samples. A port must exist in Homey for its counter.
- Per-group shutdown timer (5-minute increments), start and stop schedules with weekdays.
- Screen brightness, all nine supported screensavers, screen timeout; encoder direction; port priority; 12/24-hour clock, holiday display and clock schedule; port names.
- Polling every 3 seconds; unavailable/stale controls disabled. Homey Flow automation and Insights history remain in Homey.

## Deployment

The dashboard runs in Synology Container Manager with Node.js 22 and `restart: unless-stopped`. The container is named `anker-homey-dashboard`. The Compose project uses `/volume1/docker/anker-web` and runs as the DSM `nobody` account (UID/GID 99 on the tested NAS). Check these IDs with `id nobody` on your NAS before starting it. Only the history directory is mounted read-write. Host networking preserves the existing loopback nginx upstream and mDNS advertisement.

- Backend binds `127.0.0.1:8787` only.
- `/etc/nginx/conf.d/http.anker.conf` routes the requested hostname on port 80. Access restricted to `10.0.1.0/24` and loopback.
- mDNS advertises only `anker.synology.local` → `10.0.1.20` on the NAS LAN interface, independently of Synology Avahi. No router changes.
- `/usr/local/etc/rc.d/S99anker-web.sh` restores the nginx include on boot if DSM regenerates it. Docker starts the container. Templates are in `deploy/`.
- `config.json` is private, mode 0600, owned by the service account; never place it in public/ or Git. Homey personal access token has `homey.app.control` scope. Homey does not support a per-app PAT scope on this firmware.
- Browser receives no Anker password or Homey token. Protected Homey app endpoints `/api/app/com.ed.anker-prime/web` and `/web/control` require Homey authentication. HTTP UI is intended for the trusted home LAN, without an additional login. No WAN forwarding or public domain was configured.
- Requests enforce an exact Host/Origin allowlist and a custom header for JSON writes, without cross-origin access. Only three static assets are exposed; no arbitrary proxy paths.

Config shape (use a real token only in the private NAS file):
```json
{"homey":"http://10.0.1.50","token":"PRIVATE_HOMEY_PAT","bind":"127.0.0.1","port":8787,"origins":["http://anker.synology.local"],"mdnsAddress":"10.0.1.20"}
```

### Install or migrate on DSM

Copy the application and deployment files to `/volume1/docker/anker-web`. Keep the existing `config.json` and `data/`. Install dependencies with `npm ci --omit=dev` in that directory. Ensure the configured container user can read the config and write the history directory, keeping both private.

The commands below assume a root shell on DSM. For an existing native deployment, save the installed `S99anker-web.sh`, systemd unit and nginx include before switching. Pull the container image before stopping the old service.

```sh
export PATH="/var/packages/ContainerManager/target/usr/bin:$PATH"
cd /volume1/docker/anker-web
docker-compose config --quiet
docker-compose pull
# Existing native deployment only.
systemctl disable anker-web.service
systemctl stop anker-web.service
# Fresh installations also need the nginx include.
install -m 644 deploy/http.anker.conf /etc/nginx/conf.d/http.anker.conf
nginx -t && nginx -s reload
docker-compose -p anker-web up -d
docker inspect -f '{{.State.Health.Status}} {{.HostConfig.RestartPolicy.Name}}' anker-homey-dashboard
```

For a fresh installation, skip the two `systemctl` commands. Once the container is healthy, verify the page, `/api/overview` and `/api/history/devices` from the LAN. Then install `deploy/S99anker-web.sh` at `/usr/local/etc/rc.d/S99anker-web.sh` with mode `0755` so DSM can restore the nginx include at boot. Container Manager must start at boot for Docker's restart policy to take effect.

To roll back a migration, stop the Compose project, restore the saved boot script, and re-enable and start the native systemd service. Both deployments use the same history files.

To update the application, copy the new files, run `npm ci --omit=dev` if dependencies changed, and restart the Compose service. To uninstall, run `docker-compose -p anker-web down`, remove the boot script and nginx include, reload nginx, and revoke the dashboard's Homey token. Keep the Homey port devices to preserve their energy counters.

## Verification

`npm test` checks server-side token handling, host/origin checks and static-file isolation. Homey app tests cover the new API command allowlist and shared energy routing in addition to existing protocol, power distribution and energy tests. Live verification confirmed overview, non-mutating limit preview, invalid-limit rejection, and acknowledged writing the existing brightness setting without changing power limits, switch states or reset timestamps. Desktop and 390 px mobile layouts checked in browser.

## Port history (added 2026-10-04)

`/history` has six port tabs and power/voltage/current charts. Ranges: 1/6/24 hours and 7/30 days. Summary: integrated output Wh, peak W, charging time, and duration covered by measurements. USB-A ports are measured independently here (Homey reset counters remain shared).

The NAS samples the existing Homey app every 10 seconds independently of browser sessions. Daily JSONL files and a device catalog live in `data/`, mode0700 directory, owned by nobody. Records older than30days are purged daily. No previous Homey Insights data is imported. Queries average into up to600buckets and preserve min/max bands; short history uses the available time range. Missing samples >30s are excluded from energy/time integration; no extrapolation over outages. Historical data remains accessible if Homey is unavailable. Energy is an estimate from sampled USB output, distinct from a calibrated meter and independent of Homey counter resets.

Back up `data/` to preserve history. Do not overwrite it when deploying. Tests verify persistence, duplicate/stale sample handling, energy integration over gaps, and separate A1/A2 readings.

## Native Anker profiles and shared settings (2026-10-06)

The Synology site now uses the autonomous Docker dashboard's visual interface, while retaining the existing Homey bridge and NAS history. Homey app 0.1.14 exposes cached experimental metadata and authenticated commands for refreshing settings, toggling Maximum Compatibility/custom mode/device identification, and creating/updating/applying/deleting cloud profiles. Anker credentials remain in Homey; the site has no separate cloud-account login.

Use **Profiles Anker** beside the charging mode to manage four cloud profiles. The editor changes name, auto exit and C1–C4/shared A power budgets independently of active charging. USB-C uses 5 W steps, USB-A 0/15/24 W, total up to 250 W. Existing protocol flags are preserved. Saving does not activate a profile; use Apply. Delete has a separate confirmation panel. **Settings → Test features** contains the three shared Anker switches. Recognized model names are still unavailable through the decoded API.

Validation: 23 automatic tests passed. Live NAS→Homey→Anker verification created a temporary profile, changed C1 from 20 to 25 W and auto exit, then deleted it. Active charging mode and stored current limits remained unchanged. History queries passed. Browser verification covered the profile list/editor and experimental settings. Only public assets were replaced on NAS; existing config and history were preserved.

Disconnected ports (inactive, zero voltage and zero power) display dashes for voltage/current. Raw telemetry and energy calculations remain unchanged.

### Hybrid device identification

Homey app 0.1.15 supplies A2345 BD/BE identity fields to the bridge. USB-C cards display manufacturer and model/series from the bundled Anker table, tested VID/PID mappings, or local user entries. **Уточнить / Указать модель** saves an entry for a valid VID/PID, shared across this charger's USB-C ports. Personal port names remain under Settings → Названия. Disconnected or stale devices do not display retained model names.

Local model entries persist in `identity-models-user.json` in the configured history/data directory. Keep that file when upgrading. The NAS and autonomous dashboard databases are independent; edits are not synchronized or published. VID/PID identifies a product rather than an individual device.

## Interface / Интерфейс

Светлая тема Anker по умолчанию, компактные карточки портов и пять цветовых тем. Русский и английский язык выбираются по языку браузера; ручной выбор находится в настройках. Тема и язык сохраняются в этом браузере. Вт·ч и мА·ч имеют отдельные подсказки. Значки сайта включают PNG 32×32 и вариант для закреплённых вкладок Safari.

Anker light is the default, with compact port cards and five color themes. Russian/English follows the browser language and can be overridden in Settings. Language and theme are saved per browser. Wh and mAh have separate tooltips. Site icons include a 32×32 PNG and a Safari pinned-tab variant.

### Масштаб графиков и перегрев

Периоды графиков включают 3 и 12 часов. Выделите мышью произвольный участок, вращайте колесо или используйте pinch на трекпаде. Горизонтальный жест сдвигает увеличенный интервал. Графики и статистика синхронно переключаются на выбранный интервал с загрузкой подробных измерений. Доступны кнопки +, − и сброс масштаба.

Индикатор перегрева использует бит 0x01 поля A3 сообщения 0a00 A2345. Данные старше 45 секунд или отсутствующее поле отображаются как неизвестные. Это флаг защиты, а не числовая температура. Расшифровка основана на неофициальной карте anker-solix-api; реальный перегрев искусственно не вызывался.

Charts support arbitrary selection, wheel/pinch zoom, trackpad panning, zoom buttons and reset. All charts and statistics reload detailed measurements for the selected range. The overheat indicator reads the A2345 protection flag; missing or stale telemetry is unknown, not a confirmed safe temperature.
