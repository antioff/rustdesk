#!/bin/sh -eu
# Докачать официальный rpm, если его нет (клон с GitHub: rpm туда не
# выкладывается, см. .github-exclude). Версия из spec, сумма из
# files/rustdesk.x86_64.rpm.sha256. Скачанный файл кладётся в индекс git
# (код 10): build-gear.sh тогда собирает с gear --commit и потом убирает
# его из индекса. Файл уже есть: код 0.
G="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cd "$G"
DST="files/rustdesk.x86_64.rpm"
[ -s "$DST" ] && exit 0
V="$(sed -n 's/^%define upver //p' rustdesk.spec)"
R="$(sed -n 's/^%define uprel //p' rustdesk.spec)"
SUM="$(cut -d' ' -f1 "$DST.sha256")"
URL="https://github.com/rustdesk/rustdesk/releases/download/$V/rustdesk-$V-$R.x86_64.rpm"
echo "fetch-sources: $URL"
curl -fL --progress-bar -o "$DST.part" "$URL"
[ "$(sha256sum "$DST.part" | cut -d' ' -f1)" = "$SUM" ] ||
	{ rm -f "$DST.part"; echo "fetch-sources: sha256 mismatch" >&2; exit 1; }
mv -f "$DST.part" "$DST"
git add -f "$DST"
exit 10
