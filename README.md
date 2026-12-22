# rustdesk: клиент удалённого доступа RustDesk для ALT Linux p11 (AltLinux)

Официальная сборка RustDesk (интерфейс Flutter) с
https://github.com/rustdesk/rustdesk/releases, перепакованная под ALT.
Сейчас 1.5.5 (в p11 есть 1.4.8, в Sisyphus 1.5.3).

**Правило выбора источника.** Если в Sisyphus лежит та же версия, что
последняя на сайте, брать сборку ALT (форк gear Sisyphus с веткой
`afalina`, как `rustdesk-server`); если на сайте новее, перепаковывать
официальный rpm (этот репозиторий). `./update-sources.sh` проверяет оба
источника и говорит, какой случай сейчас.

## Описание программы

### Что это и для чего

RustDesk показывает экран другого компьютера и даёт управлять им через интернет
или локальную сеть. Замена TeamViewer и AnyDesk, может работать через свой сервер
(`rustdesk-server`). Умеет передавать файлы, пробрасывать порты TCP, вести чат.

### Установка

От root, на оба компьютера:

```bash
apt-get update && apt-get install rustdesk
```

Служба `rustdesk` включается сама: она нужна, чтобы подключаться к компьютеру без
участия человека.

### Настройка

| Что | Где |
|---|---|
| свой сервер | Настройки → Сеть → ID/Ретранслятор: адрес сервера ID, ретранслятор, ключ |
| постоянный пароль | Настройки → Безопасность |
| запрет или разрешение функций | Настройки → Безопасность → Разрешения |
| файл настроек | `~/.config/rustdesk/RustDesk2.toml` |

Ключ своего сервера это содержимое файла `id_ed25519.pub` на сервере. Без него
клиент подключится к серверу, но соединение не будет проверено.

### Как пользоваться

1. На удалённом компьютере открыть RustDesk и сообщить ID и одноразовый пароль.
2. На своём ввести ID, нажать «Подключиться», ввести пароль.
3. В панели сверху: полный экран, качество, передача файлов, Ctrl+Alt+Del.

Для постоянного доступа задайте длинный постоянный пароль и включите
двухфакторную проверку. Сообщать ID и пароль тем, кто звонит «из банка», нельзя.

Под Wayland система каждый раз спрашивает разрешение показать экран. Для доступа
без человека выбирайте сеанс X11.

### Примеры

Подключиться по ссылке (её понимает ярлык программы):

```bash
xdg-open "rustdesk://ID_КОМПЬЮТЕРА"
```

Подключить клиента к своему серверу: в «ID/Ретранслятор» указать адрес сервера,
в поле «Ключ» вставить строку из `id_ed25519.pub`, поле ретранслятора можно
оставить пустым.

### Быстрые команды

| Задача | Команда |
|---|---|
| версия | `rustdesk --version` |
| работает ли служба | `systemctl status rustdesk` |
| перезапустить службу (от root) | `systemctl restart rustdesk` |
| запретить доступ без человека (от root) | `systemctl disable --now rustdesk` |
| журнал службы | `journalctl -u rustdesk -e` |
| доступен ли сервер | `nc -vz СЕРВЕР 21116` |

### Что проверено

Служба, ссылки `rustdesk://` и файл настроек сверены с пакетом, команда версии
выполнена. Подключение между компьютерами при подготовке описания не
проверялось, названия пунктов меню могут отличаться.

## Что внутри

| Путь | Что это |
|---|---|
| `files/rustdesk.x86_64.rpm` | официальный rpm `rustdesk-<версия>-0.x86_64.rpm` как есть (на GitHub не выкладывается, см. `.github-exclude`) |
| `files/rustdesk.x86_64.rpm.sha256` | его sha256 (по ней `fetch-sources.sh` проверяет скачанное) |
| `rustdesk.spec` | перепаковка: программа как есть, служба и .desktop файлами пакета, Requires по sonames |
| `update-sources.sh` | новая версия с сайта (`-c`: коммит, тег, сборка); `-r`: пересобрать Requires |
| `fetch-sources.sh` | докачивает rpm в клоне с GitHub (вызывает build-gear.sh) |

Что меняется против официального rpm:

- Requires: у официального имена пакетов RHEL (`gtk3`, `alsa-lib`,
  `gstreamer1-plugins-base`) и требования к собственным плагинам Flutter,
  которых rpm не предоставляет. Здесь `AutoReqProv: no` и список sonames
  системных библиотек из `readelf` (блок `BEGIN/END auto requires`, его
  пишет `./update-sources.sh -r`).
- Служба `rustdesk.service`, `rustdesk.desktop`, `rustdesk-link.desktop` и
  `/usr/bin/rustdesk` ставятся файлами пакета (официальный копирует их
  скриптом в `/etc/systemd/system` и `/usr/share/applications`).
- Служба включается при первой установке (как у upstream), обновление
  перезапускает её (`post_service`).
- Epoch 100: выше пакета p11 и перепаковок `epm repack` (100:1.4.8-epm1).

## Сборка и выкладка

```bash
~/aflinux/git/RPM/build-gear.sh rustdesk
```

Собирает закоммиченное состояние в hasher `~/hasher_p11`, кладёт rpm в
`~/aflinux/repo/x86_64/RPMS.aflinux`, src.rpm в
`~/aflinux/repo/srpm`, пересобирает индексы, пушит на GitHub.
Вручную:

```bash
cd ~/aflinux/git/RPM/rustdesk
gear --hasher -- hsh --apt-config=$HOME/apt/apt.conf.p11.x86_64 --no-sisyphus-check ~/hasher_p11
cp ~/hasher_p11/repo/x86_64/RPMS.hasher/rustdesk-1*.rpm ~/aflinux/repo/x86_64/RPMS.aflinux/
cp ~/hasher_p11/repo/SRPMS.hasher/rustdesk-*.src.rpm ~/aflinux/repo/srpm/
genbasedir --bloat --topdir=$HOME/aflinux/repo x86_64 aflinux
```

Установка (от root): `apt-get update && apt-get install rustdesk`.

## Обновление пакета

### A. Скриптом

```bash
cd ~/aflinux/git/RPM/rustdesk
./update-sources.sh        # сверить сайт, Sisyphus и spec; скачать новый rpm
./update-sources.sh -c     # то же + коммит, тег, сборка и выкладка
```

Скрипт берёт последний релиз через GitHub API и версию Sisyphus через
rdb.altlinux.org. Версии сайта и Sisyphus равны: печатает, что пора
переходить на сборку ALT, и ничего не меняет. Релиз равен нашему: `already
up to date`. Иначе скачивает `rustdesk-<версия>-0.x86_64.rpm`, ставит
`upver`, `Release: alt1`, changelog и заново считает Requires.

После обновления проверить `%files` (новые каталоги в rpm:
`rpm -qlp files/rustdesk.x86_64.rpm`) и запуск.

### A'. Вручную

1. Скачать с https://github.com/rustdesk/rustdesk/releases
   `rustdesk-<версия>-0.x86_64.rpm` в `files/rustdesk.x86_64.rpm`,
   `cd files && sha256sum rustdesk.x86_64.rpm > rustdesk.x86_64.rpm.sha256`.
2. В spec `upver`, `Release: alt1`,
   `add_changelog -e "- Official RustDesk <версия> rpm repacked." rustdesk.spec`.
3. `./update-sources.sh -r` (Requires).
4. `git add -A && gear-commit && gear-create-tag`
5. `~/aflinux/git/RPM/build-gear.sh rustdesk`

### B. Переход на сборку ALT

Когда Sisyphus догонит сайт: склонировать
`https://git.altlinux.org/gears/r/rustdesk.git` в этот каталог (прежний
сохранить как `rustdesk.repack`), сделать ветку `afalina` от тега ALT и
оформить как `rustdesk-server` (README-AFALINA.md, `update-sources.sh` на
`../update-alt-fork.sh`). Epoch 100 у нашего пакета тогда сохранить в spec
ALT, иначе apt не заменит перепаковку.

## Что встроено и почему

| В пакете | Почему не системное |
|---|---|
| движок Flutter (`libflutter_linux_gtk.so`), плагины, `libapp.so`, `librustdesk.so` | часть программы, в ALT их нет |
| `libdrmtap.so.0` | библиотека RustDesk для захвата экрана через DRM |

GTK, GStreamer, PulseAudio, X11/Wayland, libva (подгружается при
аппаратном кодировании) берутся системные.

## Зеркало на GitHub

Репозиторий https://github.com/antioff/rustdesk (публичный: AGPL, только
упаковка; официальный rpm не выкладывается, клон скачивает его через
`fetch-sources.sh`), remote `github`. Пуш идёт сам в конце каждой
`build-gear.sh rustdesk`; после коммита без сборки:
`~/aflinux/git/RPM/push-github.sh rustdesk`.
