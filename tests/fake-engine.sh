#!/usr/bin/env bash
# Fake docker / podman for tests: the same JSON as the real engines, no containers needed.
# The name of the link (docker or podman) decides which one it plays.
me=$(basename "$0")
ev() {   # ACTION NAME [EXIT_CODE] [HEALTH]
  if [[ "$me" == docker ]]; then
    local a="$1"; [[ "$a" == health_status ]] && a="health_status: $4"
    printf '{"Type":"container","Action":"%s","from":"demo:1","Actor":{"Attributes":{"name":"%s","image":"demo:1","exitCode":"%s"}}}\n' "$a" "$2" "${3:-}"
  else
    local a="$1"; [[ "$a" == die ]] && a=died
    printf '{"Type":"container","Status":"%s","Name":"%s","Image":"demo:1","ContainerExitCode":%s,"health_status":"%s"}\n' "$a" "$2" "${3:-0}" "${4:-}"
  fi
}
[[ "${FAKE:-}" == dead ]] && exit 1
case "$1 ${2:-}" in
  "events "*)
    case "${FAKE:-}" in
      nostream) exit 0 ;;
      slowloop)      # comes back later than DEFER_SECONDS, like Docker with its growing restart delay
        sleep 1; for _ in 1 2 3 4; do ev start slow; sleep 1; ev die slow 1; sleep 8; done; exit 0 ;;
      labels)        # a label named exitCode with a whole fake event inside
        sleep 1; printf '{"Type":"container","Action":"die","from":"x","Actor":{"Attributes":{"name":"evil","image":"x","exitCode":"0\\noom\\u001fbank\\u001fx"}}}\n'; sleep 6; exit 0 ;;
    esac ;;&
  "events "*)
    sleep 2
    ev start web; ev die api 0; ev start api; ev die job 1; ev start job
    ev die db 2; if [[ "$me" == docker ]]; then ev oom cache; fi; ev die cache 137; ev health_status shop "" unhealthy; ev health_status shop "" healthy
    ev start ignored-one
    for _ in 1 2 3 4; do ev die loop 1; ev start loop; done
    sleep 12 ;;
  "ps -q") printf 'a\nb\n' ;;
  "ps --format") echo web ;;
  "ps "*) ;;
  "inspect "*) if [[ "$*" == *OOMKilled* ]]; then [[ "${*: -1}" == cache ]] && echo true || echo false; else echo "demo:1|sha256:local"; fi ;;
  "buildx "*) [[ "${FAKE:-}" == noregistry ]] && exit 1; echo '{"digest":"sha256:new"}' ;;
  "image "*) echo "demo@sha256:old" ;;
  "auto-update --dry-run") [[ "${FAKE:-}" == noregistry ]] && exit 125; echo '[{"ContainerName":"web","Image":"demo:1","Updated":"pending"},{"ContainerName":"api","Image":"demo:1","Updated":"false"}]' ;;
  "auto-update "*) echo '[{"ContainerName":"web","Image":"demo:1","Updated":"true"},{"ContainerName":"db","Image":"demo:1","Updated":"rolled back"}]' ;;
esac
