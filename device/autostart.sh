#!/bin/sh
# Only handle the hook in this project's original CGS2 startup script.
set -eu
start=/oem/bin/start.sh
backup="$start.qp-before"
begin='# BEGIN QP-MATTER managed hook'
end='# END QP-MATTER managed hook'
[ -f "$start" ] && [ ! -L "$start" ] && [ -w "$start" ] || exit 1
case "${1:-}" in
enable)
    [ -f /data/bin/qp-matter/service.sh ] || exit 1
    if grep -Fqx "$begin" "$start"; then
        grep -Fqx "$end" "$start" || exit 1
        echo 'Hook already present'
        exit 0
    fi
    if [ -e "$backup" ]; then
        cmp -s "$backup" "$start" || { echo 'Backup differs. Review startup script first.'; exit 1; }
    else
        cp -p "$start" "$backup"
    fi
    ;;
disable)
    grep -Fqx "$begin" "$start" || exit 0
    [ -f "$backup" ] || exit 1
    ;;
*) echo 'Usage: sh autostart.sh enable|disable'; exit 1;;
esac
tmp="$start.qp-tmp"
[ ! -e "$tmp" ] || exit 1
trap 'rm -f "$tmp"' EXIT
cp -p "$backup" "$tmp"
cat >> "$tmp" <<'HOOK'

# BEGIN QP-MATTER managed hook
if [ -f /data/bin/qp-matter/service.sh ]; then
    sh /data/bin/qp-matter/service.sh start
fi
# END QP-MATTER managed hook
HOOK
if [ "$1" = disable ]; then
    cmp -s "$tmp" "$start" || { echo 'Startup changed. Review manually.'; exit 1; }
    cp -p "$backup" "$tmp"
fi
sh -n "$tmp"
mv "$tmp" "$start"
sync
