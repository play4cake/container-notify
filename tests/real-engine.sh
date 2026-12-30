#!/usr/bin/env bash
# EN: install.sh + a real Docker or Podman + a fake Bot API. For CI: it installs the service on this host!
#   Usage: sudo tests/real-engine.sh docker|podman
# RU: install.sh + настоящий Docker или Podman + поддельный Bot API. Для CI: ставит сервис на этот хост!
#   Запуск: sudo tests/real-engine.sh docker|podman
set -euo pipefail
cd "$(dirname "$0")/.."
engine="$1"
[[ "${CI:-}" == true || "${FORCE:-}" == 1 ]] || { echo "this test is for CI, set FORCE=1 to run it here" >&2; exit 1; }
log=$(mktemp); python3 tests/mock_bot_api.py 8097 "$log" & mock=$!
trap 'kill "$mock" 2>/dev/null || true' EXIT
image=docker.io/library/alpine:3.22
has() { grep -qF -- "$1" "$log" || { echo "FAIL: no \"$1\""; cat "$log"; journalctl -u container-notify-events --no-pager | tail -20; exit 1; }; }

cat > /etc/container-notify.env <<CFG
TG_BOT_TOKEN=1:test
TG_CHAT_ID=1
HOST_LABEL=ci
TG_API_URL=http://127.0.0.1:8097
ENGINE=$engine
BATCH_SECONDS=2
DEFER_SECONDS=5
HEALTH_DELAY=5
HEALTH_POLL=5
CFG
timer_before=$(systemctl is-enabled podman-auto-update.timer 2>/dev/null || true)
./install.sh
test "$(stat -c '%a %U' /etc/container-notify.env)" = "600 root"
test "$(systemctl is-enabled podman-auto-update.timer 2>/dev/null || true)" = "$timer_before"
v=$(container-notify --version)
has "🧪 ${v} test ($engine"
has "<i>${v} · ci</i>"
"$engine" pull -q "$image"
sleep 5
"$engine" run -d --name cn-good "$image" sleep 300
"$engine" run --name cn-bad "$image" sh -c 'exit 3' || true
"$engine" run -d --name cn-sick --health-cmd 'test -e /tmp/ok' --health-interval 1s --health-retries 1 "$image" sleep 300
sleep 35
has "cn-good — started"
has "cn-bad — crashed (exit 3) and did not come back in 5 s"
has "↳ logs: $engine logs --tail 50 cn-bad"
has "cn-sick — unhealthy"
"$engine" exec cn-sick touch /tmp/ok
"$engine" restart -t 1 cn-good
sleep 30
has "cn-good — restarted"
has "cn-sick — healthy again"
container-notify check-updates
"$engine" rm -f cn-good cn-bad cn-sick
./install.sh --uninstall
test ! -e /usr/local/sbin/container-notify
test ! -e /etc/systemd/system/container-notify-events.service
cat "$log"
echo "ok: $engine"
