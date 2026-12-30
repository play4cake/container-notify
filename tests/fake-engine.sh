#!/usr/bin/env bash
# EN: Fake docker / podman for tests: the same JSON as the real engines, no containers needed.
#   The name of the link (docker or podman) decides which one it plays. As "skopeo" it plays skopeo,
#   as "tv-send" the alert gateway client (it writes what it gets to $FAKE_TV_LOG and exits with $FAKE_TV_RC).
# RU: Поддельный docker / podman для тестов: тот же JSON, что у настоящих движков, контейнеры не нужны.
#   Имя ссылки (docker или podman) решает, кого он изображает. Как "skopeo" он изображает skopeo,
#   как "tv-send" - клиент шлюза алертов (пишет полученное в $FAKE_TV_LOG и завершается с кодом $FAKE_TV_RC).
me=$(basename "$0")
# EN: what "ps" shows: one file per container
# RU: что показывает "ps": по файлу на контейнер
health="$CONTAINER_NOTIFY_STATE/fake-health"
OLD_D=sha256:aaaaaaaaaaaa1111111111111111111111111111111111111111111111111111
NEW_D=sha256:bbbbbbbbbbbb2222222222222222222222222222222222222222222222222222
put() { mkdir -p "$health"; if [[ -n "$2" ]]; then echo "$2" > "$health/$1"; else rm -f "$health/$1"; fi; }
ev() {   # ACTION NAME [EXIT_CODE] [HEALTH] · ДЕЙСТВИЕ ИМЯ [КОД_ВЫХОДА] [ЗДОРОВЬЕ]
  [[ "$1" == health_status ]] && put "$2" "$4"
  if [[ "$me" == docker ]]; then
    local a="$1"; [[ "$a" == health_status ]] && a="health_status: $4"
    printf '{"Type":"container","Action":"%s","from":"demo:1","Actor":{"Attributes":{"name":"%s","image":"demo:1","exitCode":"%s"}}}\n' "$a" "$2" "${3:-}"
  else
    local a="$1"; [[ "$a" == die ]] && a=died
    printf '{"Type":"container","Status":"%s","Name":"%s","Image":"demo:1","ContainerExitCode":%s,"health_status":"%s"}\n' "$a" "$2" "${3:-0}" "${4:-}"
  fi
}
case "$me" in
  tv-send)
    printf '=== tv %s conf=%s\n%s\n' "$*" "${TV_CONF:-}" "$(cat)" >> "$FAKE_TV_LOG"
    exit "${FAKE_TV_RC:-0}" ;;
  # EN: skopeo inspect --no-tags --format '{{.Digest}}' docker://IMAGE
  # RU: skopeo inspect --no-tags --format '{{.Digest}}' docker://ОБРАЗ
  skopeo)
    [[ "${FAKE:-}" == noskopeo ]] && exit 1
    echo "$NEW_D"; exit 0 ;;
esac
[[ "${FAKE:-}" == dead ]] && exit 1
case "$1 ${2:-}" in
  "events "*)
    case "${FAKE:-}" in
      nostream) exit 0 ;;
      # EN: comes back later than DEFER_SECONDS, like Docker with its growing restart delay
      # RU: возвращается позже DEFER_SECONDS, как Docker с его растущей задержкой перезапуска
      slowloop)
        sleep 1; for _ in 1 2 3 4; do ev start slow; sleep 1; ev die slow 1; sleep 8; done; exit 0 ;;
      # EN: a label named exitCode with a whole fake event inside
      # RU: метка с именем exitCode, внутри которой целое поддельное событие
      labels)
        sleep 1; printf '{"Type":"container","Action":"die","from":"x","Actor":{"Attributes":{"name":"evil","image":"x","exitCode":"0\\noom\\u001fbank\\u001fx"}}}\n'; sleep 6; exit 0 ;;
      poll)          # no health events at all, only "ps" knows · событий о здоровье нет совсем, знает только "ps"
        sleep 1; put shop unhealthy; put blip unhealthy; sleep 2; put blip healthy; sleep 12; put shop healthy; sleep 14; exit 0 ;;
      sick)          # stays unhealthy · остаётся unhealthy
        sleep 2; put shop unhealthy; sleep 14; exit 0 ;;
      well)          # was unhealthy before, healthy now · раньше был unhealthy, теперь healthy
        put shop healthy; sleep 14; exit 0 ;;
    esac ;;&
  "events "*)
    sleep 2
    ev start web; ev die api 0; ev start api; ev die job 1; ev start job
    ev die db 2; ev die seg 139; if [[ "$me" == docker ]]; then ev oom cache; fi; ev die cache 137
    ev health_status shop "" unhealthy
    ev health_status blip "" unhealthy; ev health_status blip "" healthy
    ev start ignored-one
    for _ in 1 2 3 4; do ev die loop 1; ev start loop; done
    sleep 8; ev health_status shop "" healthy
    sleep 12 ;;
  "ps -q") printf 'a\nb\n' ;;
  "ps -aq") printf 'a\nb\nc\n' ;;
  # EN: command: ps -a --format '{{.Names}}'
  # RU: команда: ps -a --format '{{.Names}}'
  "ps -a") printf 'web\ndb\n' ;;
  "ps --format")
    if [[ "$3" != *Status* ]]; then echo web; exit 0; fi
    echo "web|Up 2 minutes|demo:1"
    for f in "$health"/*; do if [[ -f "$f" ]]; then echo "$(basename "$f")|Up 2 minutes ($(<"$f"))|demo:1"; fi; done ;;
  "ps "*) ;;
  # EN: podman container inspect --format '{{.ImageDigest}}' NAME | '{{.Name}}|{{.ImageDigest}}' NAMES
  # RU: podman container inspect --format '{{.ImageDigest}}' ИМЯ | '{{.Name}}|{{.ImageDigest}}' ИМЕНА
  "container inspect")
    fmt="$4"; shift 4
    for n in "$@"; do
      d=$OLD_D; [[ "$n" == web && -e "$CONTAINER_NOTIFY_STATE/fake-updated" ]] && d=$NEW_D
      if [[ "$fmt" == *Name* ]]; then echo "$n|$d"; else echo "$d"; fi
    done ;;
  "inspect "*) if [[ "$*" == *OOMKilled* ]]; then [[ "${*: -1}" == cache ]] && echo true || echo false; else echo "demo:1|sha256:local"; fi ;;
  "buildx "*) [[ "${FAKE:-}" == noregistry ]] && exit 1; echo "{\"digest\":\"$NEW_D\"}" ;;
  "image "*) echo "demo@$OLD_D" ;;
  "auto-update --dry-run") [[ "${FAKE:-}" == noregistry ]] && exit 125; echo '[{"Unit":"web.service","ContainerName":"web","Image":"demo:1","Updated":"pending"},{"Unit":"api.service","ContainerName":"api","Image":"demo:1","Updated":"false"}]' ;;
  "auto-update "*)
    : > "$CONTAINER_NOTIFY_STATE/fake-updated"
    case "${FAKE:-}" in
      uptodate) echo '[{"Unit":"web.service","ContainerName":"web","Image":"demo:1","Updated":"false"}]' ;;
      broken)   echo 'Error: something went wrong' >&2; exit 125 ;;
      *)        echo '[{"Unit":"web.service","ContainerName":"web","Image":"demo:1","Updated":"true"},{"Unit":"db.service","ContainerName":"db","Image":"docker.io/library/demo:1","Updated":"rolled back"},{"Unit":"x.service","ContainerName":"x","Image":"demo:1","Updated":"failed"}]' ;;
    esac ;;
esac
