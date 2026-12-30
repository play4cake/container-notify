#!/usr/bin/env bash
# EN: Installs or updates container-notify on this host (root):
#     container-notify  -> /usr/local/sbin/container-notify
#     systemd/*         -> /etc/systemd/system/
#     settings          -> /etc/container-notify.env (600, created once and never overwritten)
#
#     sudo ./install.sh                 install or update; asks for the bot token on the first run
#     sudo ./install.sh --auto-update   Podman: also update images every day at 07:00, with a report
#     sudo ./install.sh --no-auto-update   undo --auto-update
#     sudo ./install.sh --uninstall     remove everything except /etc/container-notify.env
# RU: Ставит или обновляет container-notify на этом хосте (root):
#     container-notify  -> /usr/local/sbin/container-notify
#     systemd/*         -> /etc/systemd/system/
#     настройки         -> /etc/container-notify.env (600, создаётся один раз и никогда не перезаписывается)
#
#     sudo ./install.sh                 установить или обновить; при первом запуске спросит токен бота
#     sudo ./install.sh --auto-update   Podman: ещё и обновлять образы каждый день в 07:00, с отчётом
#     sudo ./install.sh --no-auto-update   отменить --auto-update
#     sudo ./install.sh --uninstall     удалить всё, кроме /etc/container-notify.env
set -Eeuo pipefail

ENV_FILE="/etc/container-notify.env"
BIN="/usr/local/sbin/container-notify"
STATE_DIR="/var/lib/container-notify"
UNITS="/etc/systemd/system"
DROPIN="10-container-notify.conf"

# EN: sudo on RHEL-like systems does not look into /usr/local/sbin
# RU: sudo в системах вроде RHEL не ищет в /usr/local/sbin
LINK="/usr/sbin/container-notify"
# EN: was podman-auto-update.timer on before us?
# RU: был ли podman-auto-update.timer включён до нас?
WAS="$STATE_DIR/auto-update.was"

AUTO_UPDATE=0 UNINSTALL=0 NO_AUTO=0
for arg in "$@"; do
  case "$arg" in
    --auto-update) AUTO_UPDATE=1 ;;
    --no-auto-update) NO_AUTO=1 ;;
    --uninstall)   UNINSTALL=1 ;;
    -h|--help)
      case ${LC_ALL:-${LC_MESSAGES:-${LANG:-}}} in ru*) l=RU ;; *) l=EN ;; esac
      awk -v l="$l:" 'NR > 1 && !/^#/ {exit} /^# (EN|RU): / {on = $2 == l; sub(/(EN|RU): /, "")} on {sub(/^# ?/, ""); print}' "$0"
      exit 0 ;;
    *)             echo "unknown option: $arg (see --help)" >&2; exit 2 ;;
  esac
done
[[ $EUID -eq 0 ]] || { echo "run it as root: sudo ./install.sh" >&2; exit 1; }
command -v systemctl >/dev/null || { echo "systemd is needed" >&2; exit 1; }

cd "$(dirname "$0")"

# EN: back to how podman-auto-update was before --auto-update
# RU: вернуть podman-auto-update к тому, как было до --auto-update
auto_update_off() {
  [[ -f "$UNITS/podman-auto-update.service.d/$DROPIN" ]] || return 0
  rm -f "$UNITS"/podman-auto-update.{service,timer}.d/"$DROPIN"
  rmdir "$UNITS"/podman-auto-update.{service,timer}.d 2>/dev/null || true
  systemctl daemon-reload
  if [[ "$(cat "$WAS" 2>/dev/null || true)" == enabled ]]; then
    systemctl restart podman-auto-update.timer || true
    echo "podman-auto-update.timer is on with its own schedule, as before"
  else
    systemctl disable --now podman-auto-update.timer 2>/dev/null || true
    echo "podman-auto-update.timer is off, as before"
  fi
  rm -f "$WAS"
}

if (( NO_AUTO )); then auto_update_off; exit 0; fi
if (( UNINSTALL )); then
  systemctl disable --now container-notify-events.service container-notify-updates.timer 2>/dev/null || true
  rm -f "$UNITS"/container-notify-{events.service,updates.service,updates.timer}
  auto_update_off
  [[ -L "$LINK" ]] && rm -f "$LINK"
  rm -f "$BIN"; rm -rf "$STATE_DIR"
  systemctl daemon-reload
  echo "Removed. Your settings are still in $ENV_FILE, delete the file if you don't need it."
  exit 0
fi

command -v docker >/dev/null || command -v podman >/dev/null || { echo "no docker and no podman here" >&2; exit 1; }
(( BASH_VERSINFO[0] >= 5 )) || { echo "bash 5 is needed" >&2; exit 1; }

need=()
command -v jq   >/dev/null || need+=(jq)
command -v curl >/dev/null || need+=(curl)
if (( ${#need[@]} )); then
  echo "==> installing: ${need[*]}"
  if   command -v dnf     >/dev/null; then dnf install -y "${need[@]}"
  elif command -v apt-get >/dev/null; then apt-get update -qq || true; apt-get install -y "${need[@]}"
  fi
  for tool in "${need[@]}"; do command -v "$tool" >/dev/null || { echo "please install: $tool" >&2; exit 1; }; done
fi

# --- settings · настройки ---
if [[ ! -f "$ENV_FILE" ]]; then
  if [[ -t 0 ]]; then
    [[ -n "${TG_BOT_TOKEN:-}" ]] || { read -rsp "Telegram bot token (not shown): " TG_BOT_TOKEN; echo; }
    [[ -n "${TG_CHAT_ID:-}" ]]   || read -rp "Telegram chat ID: " TG_CHAT_ID
    [[ -n "${HOST_LABEL:-}" ]]   || read -rp "Name of this host in messages [$(uname -n)]: " HOST_LABEL
    [[ -n "${UI_LANG:-}" ]]      || read -rp "Language, en or ru [en]: " UI_LANG
  fi
  [[ -n "${TG_BOT_TOKEN:-}" && -n "${TG_CHAT_ID:-}" ]] || { echo "no $ENV_FILE: copy container-notify.env.example there and fill it in" >&2; exit 1; }
  [[ "$TG_BOT_TOKEN" =~ ^[0-9]+:[A-Za-z0-9_-]+$ ]] || { echo "this does not look like a bot token" >&2; exit 1; }
  [[ "$TG_CHAT_ID" =~ ^(-?[0-9]+|@[A-Za-z0-9_]+)$ ]] || { echo "this does not look like a chat ID" >&2; exit 1; }
  (
    umask 077
    {
      echo "# container-notify settings, all options: container-notify.env.example"
      # EN: with both engines on one host Docker wins, if it runs
      # RU: если на хосте оба движка, берётся Docker, когда он работает
      engine=podman
      if command -v docker >/dev/null && { ! command -v podman >/dev/null || systemctl is-active --quiet docker.service; }; then engine=docker; fi
      printf 'ENGINE=%q\n' "${ENGINE:-$engine}"
      printf 'TG_BOT_TOKEN=%q\nTG_CHAT_ID=%q\nHOST_LABEL=%q\nUI_LANG=%q\n' \
        "$TG_BOT_TOKEN" "$TG_CHAT_ID" "${HOST_LABEL:-$(uname -n)}" "${UI_LANG:-en}"
    } > "$ENV_FILE"
  )
  echo "==> settings saved to $ENV_FILE"
else
  echo "==> $ENV_FILE is already there, not touching it"
fi
chown root:root "$ENV_FILE"; chmod 600 "$ENV_FILE"
install -d -m 700 "$STATE_DIR"

# --- script and units · скрипт и юниты ---
bash -n container-notify
install -m 755 -o root -g root container-notify "$BIN"
[[ -e "$LINK" ]] || ln -s "$BIN" "$LINK" 2>/dev/null || true
install -m 644 -o root -g root systemd/container-notify-{events.service,updates.service,updates.timer} "$UNITS/"

# EN: Image auto-update is yours to decide: without --auto-update podman-auto-update stays as it is.
# RU: Автообновление образов решаете вы: без --auto-update podman-auto-update остаётся как есть.
installed=0; [[ -f "$UNITS/podman-auto-update.service.d/$DROPIN" ]] && installed=1
if (( AUTO_UPDATE || installed )); then
  if ! command -v podman >/dev/null || ! systemctl cat podman-auto-update.service >/dev/null 2>&1; then
    echo "--auto-update needs Podman with podman-auto-update.service" >&2; exit 1
  fi
  (( installed )) || { systemctl is-enabled podman-auto-update.timer 2>/dev/null || true; } > "$WAS"
  for kind in service timer; do
    install -d "$UNITS/podman-auto-update.$kind.d"
    install -m 644 "systemd/podman-auto-update.$kind.d/$DROPIN" "$UNITS/podman-auto-update.$kind.d/"
  done
fi

systemctl daemon-reload
systemctl enable container-notify-events.service container-notify-updates.timer
systemctl restart container-notify-events.service
systemctl start container-notify-updates.timer
if (( AUTO_UPDATE )); then systemctl enable podman-auto-update.timer; systemctl restart podman-auto-update.timer; fi

"$BIN" test || echo "The test message was not sent: check the token and the chat ID in $ENV_FILE" >&2
echo "Done. Logs: journalctl -u container-notify-events -f"
