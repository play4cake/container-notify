#!/usr/bin/env bash
# All messages against a fake engine and a fake Bot API. Nothing is sent to the real Telegram.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); port=8098
python3 tests/mock_bot_api.py "$port" "$tmp/tg.log" & mock=$!
trap 'kill "$mock" 2>/dev/null; rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"; cp tests/fake-engine.sh "$tmp/bin/docker"; cp tests/fake-engine.sh "$tmp/bin/podman"
chmod +x "$tmp"/bin/*; export PATH="$tmp/bin:$PATH"
export CONTAINER_NOTIFY_ENV="$tmp/settings" CONTAINER_NOTIFY_STATE="$tmp/state"
sleep 1

has()  { grep -qF -- "$1" "$tmp/tg.log" || { echo "FAIL ($engine, $lang): no \"$1\""; cat "$tmp/tg.log"; exit 1; }; }
hasnt() { ! grep -qF -- "$1" "$tmp/tg.log" || { echo "FAIL ($engine, $lang): unexpected \"$1\""; cat "$tmp/tg.log"; exit 1; }; }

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
    ./container-notify events 2>/dev/null || true      # ends when the fake event stream ends
    if [[ $lang == en ]]; then
      has "web — started"; has "api — restarted"; has "job — crashed (exit 1) and restarted"
      has "db — crashed (exit 2) and did not come back"; has "cache — out of memory"; has "shop — unhealthy"
      has "shop — healthy again"; has "loop — keeps restarting: 4"
    else
      has "web — запущен"; has "api — перезапущен"; has "job — упал (exit 1) и перезапущен"
      has "db — упал (exit 2) и не поднялся"; has "cache — OOM"; has "shop — снова healthy"; has "loop — флапает: 4"
    fi
    hasnt ignored-one; hasnt "blip — "; has "a &lt;b&gt; &amp; c · $engine"

    : > "$tmp/tg.log"
    ./container-notify check-updates >/dev/null; has 🆕; has "web  demo:1"
    : > "$tmp/tg.log"
    ./container-notify check-updates >/dev/null; hasnt 🆕          # the same list is not repeated
    : > "$tmp/tg.log"
    ! FAKE=noregistry ./container-notify check-updates >/dev/null 2>&1 || exit 1
    ./container-notify check-updates >/dev/null; hasnt 🆕          # a registry failure does not forget the list
    if [[ $engine == podman ]]; then
      ./container-notify update >/dev/null; has "✅ web"; has "↩️ db"
      : > "$tmp/tg.log"; echo "PRE_UPDATE_HOOK=false" >> "$tmp/settings"
      ! ./container-notify update >/dev/null || exit 1
      has "PRE_UPDATE_HOOK"; hasnt "✅ web"
    fi
    echo "ok: $engine, $lang"
  done
done

engine=docker lang=en
settings() { printf 'TG_BOT_TOKEN=1:test\nTG_CHAT_ID=1\nTG_API_URL=http://127.0.0.1:%s\nENGINE=docker\nBATCH_SECONDS=1\nDEFER_SECONDS=2\nFLAP_MAX=2\nHEALTH_DELAY=4\nHEALTH_POLL=1\n' "$port" > "$tmp/settings"; rm -rf "$tmp/state"; : > "$tmp/tg.log"; }
times() { [[ "$(grep -cF -- "$1" "$tmp/tg.log")" == "$2" ]] || { echo "FAIL: expected $2 x \"$1\""; cat "$tmp/tg.log"; exit 1; }; }

settings; FAKE=slowloop ./container-notify events 2>/dev/null || true
times "keeps restarting" 1; times "did not come back" 2; times "slow — started" 3          # then silence
echo "ok: slow crash loop"

settings; FAKE=poll ./container-notify events 2>/dev/null || true
times "shop — unhealthy" 1; times "shop — healthy again" 1; hasnt "blip — "
echo "ok: health without events, a short failure is silent"

settings; FAKE=sick ./container-notify events 2>/dev/null || true
FAKE=sick ./container-notify events 2>/dev/null || true
times "shop — unhealthy" 1
FAKE=well ./container-notify events 2>/dev/null || true
times "shop — healthy again" 1
echo "ok: a restart of the service does not repeat or lose health messages"

settings; for _ in 1 2 3; do FAKE=dead ./container-notify events 2>/dev/null || true; done
times "does not answer" 1; times 🔔 0
settings; for _ in 1 2 3; do FAKE=nostream ./container-notify events 2>/dev/null || true; done
times "gives no events" 1; times 🔔 1
echo "ok: no message storm"

settings; FAKE=labels ./container-notify events 2>/dev/null || true; hasnt "bank — "; hasnt "💀"
echo "ok: labels can't make up events"

settings; sed -i 's/127.0.0.1:[0-9]*/127.0.0.1:1/' "$tmp/settings"
( FAKE=slowloop ./container-notify events 2>"$tmp/err" & pid=$!; sleep 4; kill -TERM $pid; wait $pid || true )
grep -q 'HTTP 000' "$tmp/err"; ! grep -q '1:test' "$tmp/err" || exit 1
echo "ok: Telegram is down, the token is not in the log"
