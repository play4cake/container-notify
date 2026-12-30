# CHANGELOG

## Unreleased

- README: a short overview, new pictures (chats, terminals, a diagram) and one row of badges.
- README: the English and Russian parts now say the same, explanations moved out of the code blocks; documentation only.

## 1.3.0 — 2026-12-28

You can see the version, and every message says more.

- `container-notify --version` (and `version`) prints `container-notify 1.3.0` and exits with 0, with no settings file
  and no root.
- The first log line of every run is `container-notify 1.3.0: <command> - <what it does>`.
- The footer of every message is `container-notify 1.3.0 · <HOST_LABEL>`, after an empty line (it was
  `🖥 <HOST_LABEL> · <engine>`). The engine is now named in 🔔 and in 🧪.
- Events: the image of the container (`(nginx:1.27)`, without `docker.io/library/`); exit codes with their meaning
  (`exit 139 = SIGSEGV`, `137 = SIGKILL`, `143 = SIGTERM`, `125`–`127`); `3rd time in 7 min` when a container stops
  again within `FLAP_WINDOW`; 💀 says how long it waited (`did not come back in 30 s`); ⚠️ says until when it is
  silent (`until 14:05`); crashes and unhealthy come with a hint line `↳ logs: docker logs --tail 50 <name>`, OOM with
  `↳ memory: docker stats --no-stream <name>`, failed Quadlet units with `↳ why: journalctl -u <unit> -n 50`.
- Health: 🤒 `unhealthy for 2 min`, 💚 `healthy again, was unhealthy for 14 min`. The start time is kept in the state
  file, so a restart of the service does not lose it; the 1.1.0 state file is read too.
- 🔔 `watching (podman): 12 of 14 containers running, 8 with a healthcheck`, with the number of unhealthy and failed.
- 🧪 the test message names the version, the engine and how many containers run.
- 🆕 new images: each line has the digest it runs on and the new one, 12 characters each
  (`web  nginx:1.27  0123456789ab → ba9876543210`; with Podman the new digest needs `skopeo`, without it the line
  says `→ new`). A reminder looks different from the first message, and the message says when it will be repeated.
  Only `container  image` is compared with the last run, as before, so the state file stays compatible.
- ⬆️ `update`: `updated N, rolled back N, failed N (of N with auto-update)`; updated containers show the old and the
  new digest, rolled back ones the digest they stay on, rollbacks and errors a `↳ why: journalctl -u <unit> -n 50`
  line; a failed `PRE_UPDATE_HOOK` shows its exit code. The stdout report still has one ✅ / ↩️ / ❌ line per
  container, and the `↳` hint lines never have these marks, so scripts can keep counting them.
- Tests: version, first log lines, footers, the new texts, the gateway and its fallback, the 1.1.0 state file.

## 1.2.0 — 2026-12-28

Not released on its own: it comes with 1.3.0.

- Optional alert gateway client. If `/usr/local/sbin/tv-send` and a non-empty `/etc/telegram-visord.env` exist, the
  message goes to `tv-send -s "container-notify X.Y.Z" -l warn|info` (HTML on stdin, without our footer): the gateway
  queues it and adds its own footer. Loud messages are `warn`, silent ones `info`. If `tv-send` fails, the message
  goes straight to Telegram as before. Without these files nothing changes.
- Test-only overrides: `CONTAINER_NOTIFY_TV_SEND`, `CONTAINER_NOTIFY_TV_ENV` (and the older `CONTAINER_NOTIFY_ENV`,
  `CONTAINER_NOTIFY_STATE`).

## 1.1.0 — 2026-12-16

- 🤒 unhealthy and 💚 healthy again only when the state lasts `HEALTH_DELAY` seconds (120); a short failure stays
  silent. The health of all running containers is also polled every `HEALTH_POLL` seconds (30), so it works when
  health events are late, missing or switched off.
- "Unhealthy" is kept on disk, so a restart of the service neither repeats it nor loses "healthy again".
- The installer uses a plain `if`.

## 1.0.0 — 2026-12-15

First public version: container events (start, restart, stop, crash, unhealthy, OOM, crash loops, failed Quadlet
units) and new images to Telegram, for Docker and Podman; `container-notify update` for Podman with a report;
English and Russian messages; `install.sh` with systemd units.
