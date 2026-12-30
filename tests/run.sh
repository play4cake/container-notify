#!/usr/bin/env bash
# EN: All messages against a fake engine and a fake Bot API. Nothing is sent to the real Telegram.
# RU: Все сообщения с поддельным движком и поддельным Bot API. В настоящий Telegram ничего не уходит.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); port=8098
python3 tests/mock_bot_api.py "$port" "$tmp/tg.log" & mock=$!
trap 'kill "$mock" 2>/dev/null; rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
for b in docker podman skopeo tv-send; do cp tests/fake-engine.sh "$tmp/bin/$b"; done
chmod +x "$tmp"/bin/*; export PATH="$tmp/bin:$PATH"
export CONTAINER_NOTIFY_ENV="$tmp/settings" CONTAINER_NOTIFY_STATE="$tmp/state"
# EN: no alert gateway, unless a test turns it on
# RU: шлюза алертов нет, пока тест его не включит
export CONTAINER_NOTIFY_TV_SEND="$tmp/no-tv-send" CONTAINER_NOTIFY_TV_ENV="$tmp/gateway.env" FAKE_TV_LOG="$tmp/tv.log"
V=$(sed -n 's/^VERSION="\(.*\)"$/\1/p' container-notify)
[[ -n "$V" ]] || { echo "FAIL: no VERSION in the script"; exit 1; }
sleep 1

has()  { grep -qF -- "$1" "$tmp/tg.log" || { echo "FAIL ($engine, $lang): no \"$1\""; cat "$tmp/tg.log"; exit 1; }; }
hasnt() { ! grep -qF -- "$1" "$tmp/tg.log" || { echo "FAIL ($engine, $lang): unexpected \"$1\""; cat "$tmp/tg.log"; exit 1; }; }
in_file() { grep -qF -- "$2" "$1" || { echo "FAIL ($engine, $lang): no \"$2\" in $(basename "$1")"; cat "$1"; exit 1; }; }
eq() { [[ "$2" == "$3" ]] || { echo "FAIL: $1: \"$2\", expected \"$3\""; exit 1; }; }
# EN: the footer is the last line of every message, after an empty line
# RU: подпись - последняя строка каждого сообщения, после пустой строки
footer() {
  local f="<i>container-notify $V · $1</i>"
  awk -v f="$f" '/^===$/ { if (n) bad++; n = 1; next } { if ($0 == f) { if (prev != "") bad++; n = 0 } prev = $0 }
    END { exit (bad || n) }' "$tmp/tg.log" || { echo "FAIL ($engine, $lang): not every message ends with \"$f\""; cat "$tmp/tg.log"; exit 1; }
}

engine=- lang=-
out=$(CONTAINER_NOTIFY_ENV=/nonexistent ./container-notify --version); eq "--version" "$out" "container-notify $V"
out=$(CONTAINER_NOTIFY_ENV=/nonexistent ./container-notify version); eq "version" "$out" "container-notify $V"
rc=0; CONTAINER_NOTIFY_ENV=/nonexistent ./container-notify nope 2>/dev/null || rc=$?; eq "unknown command" "$rc" 2
echo "ok: --version without settings"

for engine in docker podman; do
  for lang in en ru; do
    rm -rf "$tmp/state"; : > "$tmp/tg.log"
    cat > "$tmp/settings" <<CFG
TG_BOT_TOKEN=1:test
TG_CHAT_ID=1
HOST_LABEL='a <b> & c'
UI_LANG=$lang
TG_API_URL=http://127.0.0.1:$port
ENGINE=$engine
BATCH_SECONDS=1
DEFER_SECONDS=3
HEALTH_DELAY=3
HEALTH_POLL=2
FLAP_MAX=3
IGNORE_REGEX='^ignored-'
CFG
    # EN: ends when the fake event stream ends
    # RU: завершается, когда заканчивается поддельный поток событий
    ./container-notify events 2>"$tmp/err" || true
    eq "the first log line" "$(head -n 1 "$tmp/err")" \
      "container-notify $V: events - watching container events (crashes, restarts, unhealthy, OOM, failed units)"
    if [[ $lang == en ]]; then
      has "🔔 watching ($engine): 2 of 3 containers running, "
      has "web — started (demo:1)"; has "api — restarted (demo:1)"; has "job — crashed (exit 1) and restarted (demo:1)"
      has "↳ logs: $engine logs --tail 50 job"
      has "db — crashed (exit 2) and did not come back in 3 s (demo:1)"
      has "seg — crashed (exit 139 = SIGSEGV) and did not come back"
      has "cache — out of memory, killed (demo:1)"; has "↳ memory: $engine stats --no-stream cache"
      has "shop — unhealthy for "; has "(the healthcheck fails) (demo:1)"
      has "shop — healthy again, was unhealthy for "
      has "loop — crashed (exit 1) and restarted (demo:1), 3rd time in "
      has "loop — keeps restarting: 4 times in "; has ", silent about it for 30 min (until "
    else
      has "🔔 наблюдение запущено ($engine): работает 2 из 3 контейнеров, "
      has "web — запущен (demo:1)"; has "api — перезапущен (demo:1)"; has "job — упал (exit 1) и перезапущен (demo:1)"
      has "↳ логи: $engine logs --tail 50 job"
      has "db — упал (exit 2) и не поднялся за 3 с (demo:1)"; has "seg — упал (exit 139 = SIGSEGV) и не поднялся"
      has "cache — OOM, убит по памяти (demo:1)"; has "↳ память: $engine stats --no-stream cache"
      has "shop — unhealthy уже "; has "shop — снова healthy, был unhealthy "
      has "loop — упал (exit 1) и перезапущен (demo:1), 3-й раз за "
      has "loop — флапает: 4"; has ", молчу о нём 30 мин (до "
    fi
    hasnt ignored-one; hasnt "blip — "; hasnt "🖥"; footer "a &lt;b&gt; &amp; c"

    : > "$tmp/tg.log"
    ./container-notify check-updates >"$tmp/out" 2>"$tmp/err"
    eq "the first log line" "$(head -n 1 "$tmp/err")" "container-notify $V: check-updates - looking for newer images in the registries"
    has 🆕; has "web  demo:1  aaaaaaaaaaaa → bbbbbbbbbbbb"; footer "a &lt;b&gt; &amp; c"
    in_file "$tmp/out" "web  demo:1  aaaaaaaaaaaa → bbbbbbbbbbbb"
    if [[ $lang == en ]]; then has "🆕 new images: 1 ($engine)"; has "↳ I will say it again when the list changes, or in 7 days"
    else has "🆕 есть новые образы: 1 ($engine)"; has "↳ повторю, если список изменится, или через 7 дн"; fi
    eq "updates.last has no digests" "$(cat "$tmp/state/updates.last")" "web  demo:1"
    : > "$tmp/tg.log"
    # EN: the same list is not repeated
    # RU: тот же список не повторяется
    ./container-notify check-updates >/dev/null 2>&1; hasnt 🆕
    echo 0 > "$tmp/state/updates.sent"
    FAKE=noskopeo ./container-notify check-updates >/dev/null 2>&1          # a reminder · напоминание
    if [[ $lang == en ]]; then has "🆕 still not updated: 1 ($engine), a reminder every 7 days"
    else has "🆕 всё ещё не обновлены: 1 ($engine), напоминаю раз в 7 дн"; fi
    if [[ $engine == podman ]]; then
      if [[ $lang == en ]]; then has "web  demo:1  aaaaaaaaaaaa → new"; else has "web  demo:1  aaaaaaaaaaaa → новый"; fi
    fi
    : > "$tmp/tg.log"
    ! FAKE=noregistry ./container-notify check-updates >/dev/null 2>&1 || exit 1
    # EN: a registry failure does not forget the list
    # RU: сбой реестра не заставляет забыть список
    ./container-notify check-updates >/dev/null 2>&1; hasnt 🆕

    if [[ $engine == podman ]]; then
      : > "$tmp/tg.log"; rm -f "$tmp/state/fake-updated"
      ./container-notify update >"$tmp/out" 2>"$tmp/err" || exit 1
      eq "the first log line" "$(head -n 1 "$tmp/err")" "container-notify $V: update - [PRE_UPDATE_HOOK] -> podman auto-update -> report"
      has "✅ web"; has "↩️ db"; has "❌ x — failed  (demo:1)"; has "↳ "; footer "a &lt;b&gt; &amp; c"
      if [[ $lang == en ]]; then
        has "⬆️ image update: updated 1, rolled back 1, failed 1 (of 3 with auto-update)"
        has "✅ web — updated  (demo:1)  aaaaaaaaaaaa → bbbbbbbbbbbb"
        has "↩️ db — the new image did not start, rolled back  (demo:1)  still on aaaaaaaaaaaa"
        has "↳ why: journalctl -u db.service -n 50"
      else
        has "⬆️ обновление образов: обновлено 1, откатов 1, ошибок 1 (с автообновлением 3)"
        has "✅ web — обновлён  (demo:1)  aaaaaaaaaaaa → bbbbbbbbbbbb"
        has "↳ почему: journalctl -u x.service -n 50"
      fi
      eq "stdout: one line per container" "$(grep -cE '^(✅|↩️|❌) ' "$tmp/out")" 3
      eq "stdout: no marks in the hints" "$(grep '^↳' "$tmp/out" | grep -cE '✅|↩️|❌' || true)" 0
      : > "$tmp/tg.log"
      FAKE=uptodate ./container-notify update >"$tmp/out" 2>/dev/null || exit 1
      has "✔️"; hasnt "✅"; eq "stdout: nothing to update" "$(grep -cE '✅|↩️|❌' "$tmp/out" || true)" 0
      if [[ $lang == en ]]; then has "nothing to update: all 1 are on the latest images"; fi
      : > "$tmp/tg.log"
      rc=0; FAKE=broken ./container-notify update >/dev/null 2>&1 || rc=$?
      eq "update: the exit code of podman" "$rc" 125; has "(125): Error: something went wrong"
      : > "$tmp/tg.log"; echo "PRE_UPDATE_HOOK=false" >> "$tmp/settings"
      ! ./container-notify update >/dev/null 2>&1 || exit 1
      has "PRE_UPDATE_HOOK"; hasnt "✅ web"
      if [[ $lang == en ]]; then has "PRE_UPDATE_HOOK failed (exit 1)"; else has "PRE_UPDATE_HOOK упал (код 1)"; fi
    fi

    : > "$tmp/tg.log"
    ./container-notify test >/dev/null 2>"$tmp/err"
    eq "the first log line" "$(head -n 1 "$tmp/err")" "container-notify $V: test - test message"
    if [[ $lang == en ]]; then has "🧪 container-notify $V test ($engine, containers running: 2)"
    else has "🧪 тест container-notify $V ($engine, работает контейнеров: 2)"; fi
    footer "a &lt;b&gt; &amp; c"
    echo "ok: $engine, $lang"
  done
done

engine=docker lang=en
settings() { printf 'TG_BOT_TOKEN=1:test\nTG_CHAT_ID=1\nTG_API_URL=http://127.0.0.1:%s\nENGINE=docker\nBATCH_SECONDS=1\nDEFER_SECONDS=2\nFLAP_MAX=2\nHEALTH_DELAY=4\nHEALTH_POLL=1\n' "$port" > "$tmp/settings"; rm -rf "$tmp/state"; : > "$tmp/tg.log"; : > "$tmp/tv.log"; }
times() { [[ "$(grep -cF -- "$1" "$tmp/tg.log")" == "$2" ]] || { echo "FAIL: expected $2 x \"$1\""; cat "$tmp/tg.log"; exit 1; }; }

settings; FAKE=slowloop ./container-notify events 2>/dev/null || true
# EN: then silence: no more messages about it
# RU: дальше молчание: сообщений о нём больше нет
times "keeps restarting" 1; times "did not come back" 2; times "slow — started" 3
echo "ok: slow crash loop"

settings; FAKE=poll ./container-notify events 2>/dev/null || true
times "shop — unhealthy" 1; times "shop — healthy again" 1; hasnt "blip — "
echo "ok: health without events, a short failure is silent"

settings; FAKE=sick ./container-notify events 2>/dev/null || true
FAKE=sick ./container-notify events 2>/dev/null || true
times "shop — unhealthy" 1
FAKE=well ./container-notify events 2>/dev/null || true
# EN: the start time is kept on disk
# RU: время начала хранится на диске
times "shop — healthy again, was unhealthy for " 1; hasnt "at least"
echo "ok: a restart of the service does not repeat or lose health messages"

# EN: the state file of version 1.1.0
# RU: файл состояния версии 1.1.0
settings; mkdir -p "$tmp/state"; echo shop > "$tmp/state/sick"
FAKE=well ./container-notify events 2>/dev/null || true
times "shop — healthy again, was unhealthy for at least " 1
echo "ok: the state file of 1.1.0 is read"

settings; for _ in 1 2 3; do FAKE=dead ./container-notify events 2>/dev/null || true; done
times "does not answer" 1; times 🔔 0
settings; for _ in 1 2 3; do FAKE=nostream ./container-notify events 2>/dev/null || true; done
times "gives no events" 1; times 🔔 1
echo "ok: no message storm"

settings; FAKE=labels ./container-notify events 2>/dev/null || true; hasnt "bank — "; hasnt "💀"
echo "ok: labels can't make up events"

# EN: the optional alert gateway: it gets the HTML text without our footer; if it fails, Telegram gets the message
# RU: необязательный шлюз алертов: он получает текст HTML без нашей подписи; если он не сработал, сообщение идёт в Telegram
settings; echo "TV_URL=x" > "$tmp/gateway.env"
CONTAINER_NOTIFY_TV_SEND="$tmp/bin/tv-send" ./container-notify test >/dev/null 2>&1
in_file "$tmp/tv.log" "=== tv -s container-notify $V -l info conf=$tmp/gateway.env"
in_file "$tmp/tv.log" "🧪 container-notify $V test (docker"
times "🧪" 0
settings; echo "PRE_UPDATE_HOOK=false" >> "$tmp/settings"; echo "TV_URL=x" > "$tmp/gateway.env"
! CONTAINER_NOTIFY_TV_SEND="$tmp/bin/tv-send" ./container-notify update >/dev/null 2>&1 || exit 1
in_file "$tmp/tv.log" "-l warn"
settings; echo "TV_URL=x" > "$tmp/gateway.env"; printf 'HOST_LABEL="x & y"\n' >> "$tmp/settings"
CONTAINER_NOTIFY_TV_SEND="$tmp/bin/tv-send" FAKE_TV_RC=2 ./container-notify test >/dev/null 2>"$tmp/err"
in_file "$tmp/tv.log" "=== tv -s container-notify $V"
in_file "$tmp/err" "the alert gateway did not take the message (tv-send exit 2), sending it straight to Telegram"
times "🧪" 1; footer "x &amp; y"
settings; : > "$tmp/gateway.env"      # an empty settings file = no gateway · пустой файл настроек = шлюза нет
CONTAINER_NOTIFY_TV_SEND="$tmp/bin/tv-send" ./container-notify test >/dev/null 2>&1
eq "an empty gateway file is ignored" "$(wc -c < "$tmp/tv.log")" 0; times "🧪" 1
echo "ok: the alert gateway and the fallback to Telegram"

settings; sed -i 's/127.0.0.1:[0-9]*/127.0.0.1:1/' "$tmp/settings"
( FAKE=slowloop ./container-notify events 2>"$tmp/err" & pid=$!; sleep 4; kill -TERM $pid; wait $pid || true )
grep -q 'HTTP 000' "$tmp/err"; ! grep -q '1:test' "$tmp/err" || exit 1
echo "ok: Telegram is down, the token is not in the log"
