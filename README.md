<p align="center"><img src="docs/banner.png" alt="container-notify" width="100%"></p>

<p align="center"><a href="#english">🇬🇧 English</a> · <a href="#russian">🇷🇺 Русский</a></p>

<p align="center">
  <a href="https://github.com/play4cake/container-notify/releases"><img src="https://img.shields.io/github/v/release/play4cake/container-notify?style=flat-square&amp;color=7cc4ff&amp;labelColor=231b4a" alt="Release"></a>
  <a href="https://github.com/play4cake/container-notify/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/play4cake/container-notify/ci.yml?branch=main&amp;label=CI&amp;style=flat-square&amp;labelColor=231b4a" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/play4cake/container-notify?style=flat-square&amp;color=a99be0&amp;labelColor=231b4a" alt="License: MIT"></a>
  <img src="docs/badges/docker-podman.svg" alt="Works with Docker and Podman">
  <img src="docs/badges/telegram.svg" alt="Telegram messages">
  <img src="docs/badges/systemd.svg" alt="systemd service and timer">
  <img src="docs/badges/bash.svg" alt="One bash script, bash 5+">
</p>

<a id="contents"></a>

## 📖 Contents · Содержание

| 🇬🇧 English | 🇷🇺 Русский |
| --- | --- |
| [🔔 container-notify](#english) | [🔔 container-notify](#russian) |
| [✨ What it tells you](#en-what-it-tells) | [✨ О чём пишет](#ru-what-it-tells) |
| [📦 What you need](#en-what-you-need) | [📦 Что нужно](#ru-what-you-need) |
| [🤖 1. Make a bot](#en-make-a-bot) | [🤖 1. Сделать бота](#ru-make-a-bot) |
| [🚀 2. Install](#en-install) | [🚀 2. Установить](#ru-install) |
| [🐳 With Docker](#en-docker) | [🐳 С Docker](#ru-docker) |
| [🦭 With Podman](#en-podman) | [🦭 С Podman](#ru-podman) |
| [⚙️ Settings](#en-settings) | [⚙️ Настройки](#ru-settings) |
| [🛠️ Commands](#en-commands) | [🛠️ Команды](#ru-commands) |
| [🔒 Safety](#en-safety) | [🔒 Безопасность](#ru-safety) |
| [🧹 Update and remove](#en-remove) | [🧹 Обновить и удалить](#ru-remove) |
| [❓ Problems](#en-problems) | [❓ Если что-то не так](#ru-problems) |
| [📄 License](#en-license) | [📄 Лицензия](#ru-license) |

<a id="english"></a>

# 🔔 container-notify

A container crashed at night, and you find out in the morning? This small script writes to your Telegram right away. It also tells you when a newer image is out.

It is one bash script and a systemd service. It works with **Docker** and **Podman**, opens no ports and needs no dashboard.

| | |
|---|---|
| 👀 **Watches** | crashes, restarts, out of memory, health, failed Quadlet units; newer images once a day |
| 🐳 **Engines** | Docker or Podman, one per host, rootful containers |
| ⚙️ **Runs as** | a root systemd service and a daily timer on the host, not in a container |
| 💬 **Writes to** | your Telegram chat, in English or Russian; optionally through your own alert gateway |
| ✋ **Changes** | nothing by itself: Podman images are updated only if you ask for it |

<p align="center"><img src="docs/example-en.png" alt="Example messages" width="70%"></p>

<a id="en-what-it-tells"></a>
## ✨ What it tells you

| Message | Sound |
|---|---|
| ▶️ started · 🔄 restarted · ⏹ stopped | silent |
| 💀 crashed · ♻️ crashed and restarted | 🔊 |
| 🤒 unhealthy for 2 minutes | 🔊 |
| 💚 healthy again for 2 minutes | silent |
| 🧨 out of memory | 🔊 |
| ⚠️ keeps restarting: one message, then 30 minutes of silence about this container, then again if it is still broken | 🔊 |
| ❌ a Quadlet unit failed and systemd gave up (Podman) | 🔊 |
| 🆕 newer images, once a day, only when the list changes | silent |

A healthcheck that fails for a moment stays silent: both health messages come only when the state lasts 2 minutes (`HEALTH_DELAY`).

<p align="center"><img src="docs/messages-problems-en.png" alt="Telegram chat: a container out of memory, a crash without a restart, a container that keeps restarting, a failed Quadlet unit, and a container that is healthy again" width="80%"><br><sub>Problems come with sound (🔊), good news is silent (🔕). Two servers write to one chat. Example data.</sub></p>

Each line tells you more than the event: the image (`nginx:1.27`), what the exit code means (`exit 139 = SIGSEGV`), how many times in a row it happened (`3rd time in 7 min`), how long a container was unhealthy, and a `↳` line with the command to look further (`↳ logs: docker logs --tail 50 web`).

Events within 10 seconds go in one message. A reboot of the host gives you one or two messages and not twenty. Every message is signed `container-notify 1.3.0 · host name`, so one bot can serve all your servers and you see which version wrote it.

<p align="center"><img src="docs/how-it-works.png" alt="How it works: the event stream, the health poll and failed units go through six steps into one message to Telegram or an optional gateway; a daily timer compares image digests; an optional Podman update makes a report" width="100%"></p>

<a id="en-what-you-need"></a>
## 📦 What you need

- Linux with systemd and bash 5
- Docker or Podman (rootful containers)
- `jq` and `curl`: the installer adds them with `apt` or `dnf` if they are missing
- for new image checks with Docker: the `docker buildx` plugin (it usually comes with Docker)

<a id="en-make-a-bot"></a>
## 🤖 1. Make a bot

1. Write `/newbot` to [@BotFather](https://t.me/BotFather) and copy the token.
2. Write anything to your new bot, or add it to a group.
3. Open `https://api.telegram.org/bot<TOKEN>/getUpdates` in a browser. Your chat ID is in `chat.id`. Groups have a negative number.

> 🔑 The token is a password for your bot. Don't post it and don't commit it.

<a id="en-install"></a>
## 🚀 2. Install

```sh
git clone https://github.com/play4cake/container-notify.git
cd container-notify
sudo ./install.sh
```

The installer asks for the token, the chat ID, a name for this host and the language (`en` or `ru`). Then it sends a test message. The settings go to `/etc/container-notify.env`, only root can read it.

<p align="center"><img src="docs/terminal-install.svg" alt="Animated terminal: git clone, the four questions of install.sh, the test message and the daily timer" width="90%"><br><sub>The first install, from <code>git clone</code> to the timer. Example data. A still frame: <a href="docs/terminal-install.png">terminal-install.png</a>.</sub></p>

No questions, for scripts: put the file there first.

```sh
sudo install -m 600 container-notify.env.example /etc/container-notify.env
sudo nano /etc/container-notify.env
sudo ./install.sh
```

<a id="en-docker"></a>
## 🐳 With Docker

It works right after the install. Once a day it compares your running containers with the registry and writes 🆕 if there is something newer. It never updates anything by itself:

```sh
docker compose pull && docker compose up -d
```

Containers pinned by digest and local builds are skipped.

<a id="en-podman"></a>
## 🦭 With Podman

Events work for all rootful containers. New image checks use `podman auto-update`, so they cover containers that run as systemd units and have `AutoUpdate=registry` in the Quadlet file.

```sh
sudo container-notify update
```

This updates the images now and sends a report: ✅ updated, ↩️ rolled back, ❌ failed. The report starts with the totals (`updated 1, rolled back 0, failed 0`) and shows the old and the new digest of each updated container. The 🆕 message shows them too; with Podman the new digest needs `skopeo`, without it the line says `→ new`.

<p align="center"><img src="docs/terminal-update.png" alt="Terminal: check-updates finds two newer images, update runs the hook, updates one container and rolls the other back" width="90%"><br><sub><code>check-updates</code>, then <code>update</code> with a hook: one container is updated, the other one is rolled back by Podman. Example data.</sub></p>

<p align="center"><img src="docs/messages-updates-en.png" alt="Telegram chat: an update report with one rollback, a reminder about an old image, the start of the service, and an update stopped by the hook" width="80%"><br><sub>The same report in Telegram, a reminder after 7 days, the hello after a reboot, and an update that the hook stopped.</sub></p>

Want it every day at 07:00?

```sh
sudo ./install.sh --auto-update
```

Changed your mind? `sudo ./install.sh --no-auto-update` puts it back. Without `--auto-update` the installer does not touch your `podman-auto-update` at all. If you want a backup before each update, set `PRE_UPDATE_HOOK`: when the command fails, the update does not start.

<a id="en-settings"></a>
## ⚙️ Settings

Everything is in `/etc/container-notify.env`. After a change: `sudo systemctl restart container-notify-events`.

| Setting | Default | What it does |
|---|---|---|
| `TG_BOT_TOKEN`, `TG_CHAT_ID` | | your bot and chat |
| `HOST_LABEL` | host name | signature under each message |
| `UI_LANG` | `en` | `en` or `ru` |
| `QUIET_STARTS` | `0` | `1` = only problems, no normal starts and stops |
| `IGNORE_REGEX` | | containers to ignore, for example `'^(test-\|tmp-)'` |
| `BATCH_SECONDS` | `10` | events within this time go in one message |
| `DEFER_SECONDS` | `30` | how long to wait for a restart before "stopped" |
| `HEALTH_DELAY` | `120` | how long a container must be unhealthy (or healthy again) before a message, `0` = at once |
| `HEALTH_POLL` | `30` | how often to check the health of all containers, in addition to events |
| `FLAP_MAX`, `FLAP_WINDOW`, `FLAP_MUTE` | `5`, `600`, `1800` | more than 5 restarts in 10 minutes = 30 minutes of silence |
| `REMIND_DAYS` | `7` | repeat the same list of new images after this many days |
| `TG_THREAD_ID` | | topic in a group with topics |
| `TG_API_URL` | Telegram | your own Bot API server |
| `ENGINE` | chosen by the installer | `docker` or `podman`, one per host |
| `PRE_UPDATE_HOOK` | | command before `container-notify update` |

**Optional alert gateway.** If `/usr/local/sbin/tv-send` and a non-empty `/etc/telegram-visord.env` exist, messages go through that client instead (`tv-send -s "container-notify 1.3.0" -l warn|info`, HTML text on stdin): your gateway queues them and adds its own footer. If `tv-send` fails, the message goes straight to Telegram as usual. Without these files messages go straight to Telegram.

<a id="en-commands"></a>
## 🛠️ Commands

```sh
sudo container-notify test
sudo container-notify check-updates
sudo container-notify update
container-notify --version
systemctl list-timers container-notify-updates
journalctl -u container-notify-events -f
```

- `test`: send a test message.
- `check-updates`: look for new images now.
- `update`: update the images now, Podman only.
- `--version`: print the version, no root needed.
- `systemctl list-timers`: when the next daily check runs.
- `journalctl`: follow the log of the service.

<a id="en-safety"></a>
## 🔒 Safety

- **It runs as root.** It has to: the events of rootful containers and `podman auto-update` need it. That is why it is a short script you can read in a few minutes.
- **No open ports, no Docker socket given to a container.** A container with the socket is the same root, only harder to see.
- The settings file has mode `600`. The token goes to `curl` through stdin, so it is not in the process list.
- Messages have container names, image names and the host name. They go only to your Telegram chat (or to your own alert gateway, if you have one).
- The settings file is read by bash as code, so never let other users write to it.

<a id="en-remove"></a>
## 🧹 Update and remove

Update. Your settings stay:

```sh
git pull && sudo ./install.sh
```

Remove. Only `/etc/container-notify.env` stays:

```sh
sudo ./install.sh --uninstall
```

<a id="en-problems"></a>
## ❓ Problems

- 📭 **No messages.** Run `sudo container-notify test`. The error shows why: `HTTP 401` is a wrong token, `400` is a wrong chat ID, `000` is no connection to Telegram. You must write to the bot first, bots can't start a chat.
- 🔁 **The engine is wrong.** With both Docker and Podman on one host only one is watched, Docker if it runs. Set `ENGINE=podman` to change it.
- 🆕 **No messages about new images.** With Podman check `AutoUpdate=registry`. With Docker check that `docker buildx version` works.
- 🤫 **Too many messages.** Set `QUIET_STARTS=1` or add names to `IGNORE_REGEX`.

Found a bug? Open an [issue](https://github.com/play4cake/container-notify/issues), but remove tokens and private names from the logs.

<a id="en-license"></a>
## 📄 License

[MIT](LICENSE).

<p align="right"><a href="#contents">⬆️ Contents</a></p>

---

<a id="russian"></a>

# 🔔 container-notify

Контейнер упал ночью, а вы узнали об этом утром? Этот маленький скрипт сразу пишет вам в Telegram. Ещё он сообщает, когда выходит новый образ.

Это один bash-скрипт и служба systemd. Он работает с **Docker** и **Podman**, не открывает портов, и панель управления ему не нужна.

| | |
|---|---|
| 👀 **Следит** | падения, перезапуски, нехватка памяти, здоровье, упавшие Quadlet-юниты; раз в день новые образы |
| 🐳 **Движок** | Docker или Podman, один на хост, контейнеры от root |
| ⚙️ **Работает как** | служба systemd от root и ежедневный таймер на хосте, не в контейнере |
| 💬 **Пишет** | в ваш чат Telegram, по-русски или по-английски; по желанию через ваш шлюз алертов |
| ✋ **Меняет** | сам ничего: образы Podman обновляются, только если вы об этом попросите |

<p align="center"><img src="docs/example-ru.png" alt="Пример сообщений" width="70%"></p>

<a id="ru-what-it-tells"></a>
## ✨ О чём пишет

| Сообщение | Звук |
|---|---|
| ▶️ запущен · 🔄 перезапущен · ⏹ остановлен | тихо |
| 💀 упал · ♻️ упал и перезапущен | 🔊 |
| 🤒 unhealthy уже 2 минуты | 🔊 |
| 💚 снова healthy уже 2 минуты | тихо |
| 🧨 закончилась память (OOM) | 🔊 |
| ⚠️ постоянно перезапускается: одно сообщение, потом 30 минут тишины об этом контейнере, и снова, если он так и не ожил | 🔊 |
| ❌ Quadlet-юнит упал, и systemd бросил попытки (Podman) | 🔊 |
| 🆕 новые образы, раз в день и только если список изменился | тихо |

Если healthcheck сбоит на минуту, бот молчит: оба сообщения о здоровье приходят, только когда состояние держится 2 минуты (`HEALTH_DELAY`).

<p align="center"><img src="docs/messages-problems-ru.png" alt="Чат Telegram: контейнеру не хватило памяти, контейнер упал и не поднялся, контейнер постоянно перезапускается, упал Quadlet-юнит, контейнер снова healthy" width="80%"><br><sub>Проблемы приходят со звуком (🔊), хорошие новости тихо (🔕). Два сервера пишут в один чат. Данные вымышленные.</sub></p>

В каждой строке больше, чем само событие: образ (`nginx:1.27`), что значит код выхода (`exit 139 = SIGSEGV`), какой раз подряд (`3-й раз за 7 мин`), сколько контейнер был unhealthy, и строка `↳` с командой, куда смотреть дальше (`↳ логи: docker logs --tail 50 web`).

События за 10 секунд приходят одним сообщением. Перезагрузка хоста даст одно-два сообщения, а не двадцать. Каждое сообщение подписано `container-notify 1.3.0 · имя хоста`, поэтому одного бота хватит на все серверы, и видно, какая версия написала.

<p align="center"><img src="docs/how-it-works.png" alt="Как работает: поток событий, опрос здоровья и упавшие юниты проходят шесть шагов и становятся одним сообщением в Telegram или в необязательный шлюз; раз в день таймер сравнивает digest образов; обновление Podman по желанию присылает отчёт" width="100%"><br><sub>Схема (подписи на английском)</sub></p>

<a id="ru-what-you-need"></a>
## 📦 Что нужно

- Linux с systemd и bash 5
- Docker или Podman (контейнеры от root)
- `jq` и `curl`: установщик сам поставит их через `apt` или `dnf`, если их нет
- для проверки новых образов в Docker: плагин `docker buildx` (обычно идёт вместе с Docker)

<a id="ru-make-a-bot"></a>
## 🤖 1. Сделать бота

1. Напишите `/newbot` боту [@BotFather](https://t.me/BotFather) и скопируйте токен.
2. Напишите что угодно своему новому боту или добавьте его в группу.
3. Откройте в браузере `https://api.telegram.org/bot<TOKEN>/getUpdates`. ID чата лежит в `chat.id`. У групп это отрицательное число.

> 🔑 Токен это пароль от вашего бота. Никуда его не выкладывайте и не коммитьте.

<a id="ru-install"></a>
## 🚀 2. Установить

```sh
git clone https://github.com/play4cake/container-notify.git
cd container-notify
sudo ./install.sh
```

Установщик спросит токен, ID чата, имя этого хоста и язык (`en` или `ru`), а потом отправит тестовое сообщение. Настройки лягут в `/etc/container-notify.env`, прочитать его сможет только root.

<p align="center"><img src="docs/terminal-install.svg" alt="Анимированный терминал: git clone, четыре вопроса install.sh, тестовое сообщение и ежедневный таймер" width="90%"><br><sub>Первая установка, от <code>git clone</code> до таймера. Данные вымышленные. Статичный кадр: <a href="docs/terminal-install.png">terminal-install.png</a>.</sub></p>

Без вопросов, для скриптов: сначала положите файл на место.

```sh
sudo install -m 600 container-notify.env.example /etc/container-notify.env
sudo nano /etc/container-notify.env
sudo ./install.sh
```

<a id="ru-docker"></a>
## 🐳 С Docker

Работает сразу после установки. Раз в день скрипт сравнивает запущенные контейнеры с реестром и пишет 🆕, если есть что-то новее. Сам он ничего не обновляет:

```sh
docker compose pull && docker compose up -d
```

Контейнеры с закреплённым digest и локальные сборки пропускаются.

<a id="ru-podman"></a>
## 🦭 С Podman

События приходят по всем контейнерам root. Новые образы проверяет `podman auto-update`, поэтому они видны для контейнеров, которые запущены как юниты systemd и имеют `AutoUpdate=registry` в Quadlet-файле.

```sh
sudo container-notify update
```

Команда обновляет образы сейчас и присылает отчёт: ✅ обновлён, ↩️ откат, ❌ ошибка. Отчёт начинается с итога (`обновлено 1, откатов 0, ошибок 0`), у каждого обновлённого контейнера есть старый и новый digest. В сообщении 🆕 они тоже есть; с Podman для нового digest нужен `skopeo`, без него в строке будет `→ новый`.

<p align="center"><img src="docs/terminal-update.png" alt="Терминал: check-updates находит два новых образа, update запускает хук, обновляет один контейнер и откатывает другой" width="90%"><br><sub><code>check-updates</code>, потом <code>update</code> с хуком: один контейнер обновлён, второй Podman откатил (<code>UI_LANG=en</code>). Данные вымышленные.</sub></p>

<p align="center"><img src="docs/messages-updates-ru.png" alt="Чат Telegram: отчёт об обновлении с одним откатом, напоминание о старом образе, запуск наблюдения и обновление, которое остановил хук" width="80%"><br><sub>Такой же отчёт в Telegram, напоминание через 7 дней, сообщение о запуске после перезагрузки и обновление, которое остановил хук.</sub></p>

Хотите каждый день в 07:00?

```sh
sudo ./install.sh --auto-update
```

Передумали? `sudo ./install.sh --no-auto-update` вернёт как было. Без `--auto-update` установщик вообще не трогает ваш `podman-auto-update`. Если перед обновлением нужен бэкап, задайте `PRE_UPDATE_HOOK`: если команда упадёт, обновление не начнётся.

<a id="ru-settings"></a>
## ⚙️ Настройки

Всё лежит в `/etc/container-notify.env`. После правки: `sudo systemctl restart container-notify-events`.

| Настройка | По умолчанию | Что делает |
|---|---|---|
| `TG_BOT_TOKEN`, `TG_CHAT_ID` | | ваш бот и чат |
| `HOST_LABEL` | имя хоста | подпись под каждым сообщением |
| `UI_LANG` | `en` | `en` или `ru` |
| `QUIET_STARTS` | `0` | `1` = только проблемы, без обычных запусков и остановок |
| `IGNORE_REGEX` | | о каких контейнерах молчать, например `'^(test-\|tmp-)'` |
| `BATCH_SECONDS` | `10` | события за это время идут одним сообщением |
| `DEFER_SECONDS` | `30` | сколько ждать перезапуска, прежде чем написать «остановлен» |
| `HEALTH_DELAY` | `120` | сколько секунд контейнер должен быть unhealthy (или снова healthy), чтобы пришло сообщение, `0` = сразу |
| `HEALTH_POLL` | `30` | как часто проверять здоровье всех контейнеров, в дополнение к событиям |
| `FLAP_MAX`, `FLAP_WINDOW`, `FLAP_MUTE` | `5`, `600`, `1800` | больше 5 перезапусков за 10 минут = 30 минут тишины |
| `REMIND_DAYS` | `7` | через сколько дней повторить тот же список образов |
| `TG_THREAD_ID` | | тема в группе с темами |
| `TG_API_URL` | Telegram | свой сервер Bot API |
| `ENGINE` | выбирает установщик | `docker` или `podman`, один на хост |
| `PRE_UPDATE_HOOK` | | команда перед `container-notify update` |

**Шлюз алертов, по желанию.** Если есть `/usr/local/sbin/tv-send` и непустой `/etc/telegram-visord.env`, сообщения уходят через этот клиент (`tv-send -s "container-notify 1.3.0" -l warn|info`, HTML на stdin): очередь и подпись берёт на себя ваш шлюз. Если `tv-send` не справился, сообщение уходит напрямую в Telegram, как обычно. Без этих файлов сообщения уходят сразу в Telegram.

<a id="ru-commands"></a>
## 🛠️ Команды

```sh
sudo container-notify test
sudo container-notify check-updates
sudo container-notify update
container-notify --version
systemctl list-timers container-notify-updates
journalctl -u container-notify-events -f
```

- `test`: отправить тестовое сообщение.
- `check-updates`: проверить новые образы сейчас.
- `update`: обновить образы сейчас, только для Podman.
- `--version`: показать версию, root не нужен.
- `systemctl list-timers`: когда будет следующая ежедневная проверка.
- `journalctl`: следить за журналом службы.

<a id="ru-safety"></a>
## 🔒 Безопасность

- **Скрипт работает от root.** Иначе никак: это нужно для событий контейнеров root и для `podman auto-update`. Поэтому он короткий, его можно прочитать за несколько минут.
- **Нет открытых портов, и сокет Docker не отдаётся контейнеру.** Контейнер с сокетом это тот же root, только менее заметный.
- У файла настроек права `600`. Токен передаётся в `curl` через stdin, в списке процессов его не видно.
- В сообщениях есть имена контейнеров, образов и хоста. Они уходят только в ваш чат Telegram (или в ваш шлюз алертов, если он есть).
- Bash читает файл настроек как код, поэтому не давайте другим пользователям права на запись в него.

<a id="ru-remove"></a>
## 🧹 Обновить и удалить

Обновить. Настройки останутся:

```sh
git pull && sudo ./install.sh
```

Удалить. Останется только `/etc/container-notify.env`:

```sh
sudo ./install.sh --uninstall
```

<a id="ru-problems"></a>
## ❓ Если что-то не так

- 📭 **Нет сообщений.** Запустите `sudo container-notify test`. Ошибка подскажет причину: `HTTP 401` это неверный токен, `400` неверный ID чата, `000` нет связи с Telegram. Первым боту должны написать вы, сам он чат начать не может.
- 🔁 **Выбран не тот движок.** Если на хосте есть и Docker, и Podman, скрипт следит только за одним, за Docker, если он запущен. Поменять: `ENGINE=podman`.
- 🆕 **Нет сообщений о новых образах.** С Podman проверьте `AutoUpdate=registry`. С Docker проверьте, что работает `docker buildx version`.
- 🤫 **Слишком много сообщений.** Поставьте `QUIET_STARTS=1` или добавьте имена в `IGNORE_REGEX`.

Нашли ошибку? Откройте [issue](https://github.com/play4cake/container-notify/issues), но уберите из логов токены и личные имена.

<a id="ru-license"></a>
## 📄 Лицензия

[MIT](LICENSE).

<p align="right"><a href="#contents">⬆️ К содержанию</a></p>
