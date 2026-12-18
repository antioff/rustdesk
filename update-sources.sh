#!/bin/sh -eu
# Обновить rustdesk до последнего релиза с сайта RustDesk.
#
# Правило пакета: если в Sisyphus лежит та же версия, что последняя на
# сайте (github.com/rustdesk/rustdesk/releases), брать сборку ALT (форк gear
# Sisyphus, как rustdesk-server); если на сайте новее: перепаковка
# официального rpm (этот репозиторий).
#
# Что делает скрипт:
#  1) узнаёт последний релиз на сайте (GitHub API) и версию в Sisyphus
#     (rdb.altlinux.org); если они равны, сообщает, что пора переходить на
#     сборку ALT (README.md, «Переход на сборку ALT»), и ничего не меняет;
#  2) если релиз равен upver в spec: «already up to date»;
#  3) иначе скачивает rustdesk-<версия>-0.x86_64.rpm, кладёт в
#     files/rustdesk.x86_64.rpm, пишет sha256, ставит upver/uprel,
#     Release alt1, changelog, пересобирает блок Requires (как -r);
#  4) -r: только пересобрать блок Requires из readelf NEEDED текущего rpm
#     (без внутренних библиотек программы);
#  5) -c: ещё gear-commit, gear-create-tag, сборка и выкладка.
#
# Запуск: ./update-sources.sh [-c] | -r
COMMIT=0; ONLYREQ=0
for a in "$@"; do case "$a" in -c) COMMIT=1 ;; -r) ONLYREQ=1 ;; *) echo "usage: $0 [-c] | -r" >&2; exit 2 ;; esac; done
G="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
SPEC="$G/rustdesk.spec"
RPM="files/rustdesk.x86_64.rpm"
cd "$G"

# блок Requires: системные библиотеки из NEEDED всех ELF в rpm, кроме тех,
# что лежат в самом пакете (плагины Flutter, libdrmtap)
regen_requires()
{
	T="$(mktemp -d "${TMPDIR:-/tmp}/rustdesk.XXXXXX")"
	(cd "$T" && rpm2cpio "$G/$RPM" | cpio -idm --quiet)
	own="$(find "$T" -name '*.so*' -printf '%f\n' | sort -u)"
	find "$T" -type f | while read -r f; do
		readelf -d "$f" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'
	done | sort -u | grep -vxF "$own" | grep -v '^ld-linux' |
		sed 's/^\(.*\)$/Requires: \1()(64bit)/' > "$T/req"
	awk -v f="$T/req" '
		/^# BEGIN auto requires/ { print; while ((getline l < f) > 0) print l; skip=1; next }
		/^# END auto requires/ { skip=0 }
		!skip { print }' "$SPEC" > "$T/spec"
	cat "$T/spec" > "$SPEC"
	echo "requires: $(grep -c '^Requires: lib' "$SPEC")"
	rm -rf "$T"
}

if [ "$ONLYREQ" = 1 ]; then regen_requires; exit 0; fi
if [ "$COMMIT" = 1 ] && [ -n "$(git status --porcelain)" ]; then
	echo "uncommitted changes in $G, commit them first" >&2
	exit 1
fi

SITE="$(curl -fsS https://api.github.com/repos/rustdesk/rustdesk/releases/latest | sed -n 's/^  "tag_name": "\(.*\)",$/\1/p')"
SIS="$(curl -fsS 'https://rdb.altlinux.org/api/site/package_versions?name=rustdesk' | python3 -c 'import sys,json;print(([v["version"] for v in json.load(sys.stdin)["versions"] if v["branch"]=="sisyphus"]+[""])[0])')"
CUR="$(sed -n 's/^%define upver //p' "$SPEC")"
echo "site: $SITE, sisyphus: $SIS, spec: $CUR"
[ -n "$SITE" ] || { echo "cannot read latest release" >&2; exit 1; }
if [ "$SITE" = "$SIS" ]; then
	echo "Sisyphus has the latest release $SIS: switch to the ALT build (README.md)"
	exit 0
fi
if [ "$SITE" = "$CUR" ]; then
	echo "already up to date"
	exit 0
fi
URL="https://github.com/rustdesk/rustdesk/releases/download/$SITE/rustdesk-$SITE-0.x86_64.rpm"
echo "downloading $URL"
curl -fL --progress-bar -o "$RPM.part" "$URL"
mv -f "$RPM.part" "$RPM"
(cd files && sha256sum rustdesk.x86_64.rpm > rustdesk.x86_64.rpm.sha256)
sed -i "s/^%define upver .*/%define upver $SITE/; s/^Release: .*/Release: alt1/" "$SPEC"
add_changelog -e "- Official RustDesk $SITE rpm repacked." "$SPEC"
regen_requires
echo "updated to $SITE"

if [ "$COMMIT" = 1 ]; then
	git add -A
	gear-commit --no-edit
	gear-create-tag
	"$G/../build-gear.sh" rustdesk
else
	echo "next: git add -A && gear-commit && gear-create-tag && ../build-gear.sh rustdesk"
fi
