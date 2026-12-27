#!/bin/sh
umask 077
BASE=/data/bin/qp-matter
STATE=/data/matter
PID=/run/qp-matter-supervisor.pid
LOG=/tmp/qp-matter.log
case "$1" in
start)
    [ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null && exit 0
    mkdir -p "$STATE"
    chmod -R u+rwX,go-rwx "$STATE"
    chmod 755 "$BASE" "$BASE/node"
    chmod 600 "$BASE/config.env"
    [ -d "$BASE/.matter-ctl" ] && chmod -R u+rwX,go-rwx "$BASE/.matter-ctl"
    setsid sh "$BASE/service.sh" run </dev/null >/tmp/qp-supervisor.log 2>&1 &
    echo $! > "$PID"
    ;;
run)
        trap 'exit 0' TERM INT
        i=0
        while ! ip addr show wlan0 | grep -q 'inet '; do
            sleep 2; i=$((i+1)); [ "$i" -ge 60 ] && break
        done
        # Stock dhcpcd leaves addr_gen_mode=1 (no IPv6 link-local address).
        # Matter requires local IPv6; no router/WAN configuration is changed.
        echo 0 > /proc/sys/net/ipv6/conf/wlan0/addr_gen_mode
        sleep 2
        while :; do
            [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 1048576 ] && mv "$LOG" "$LOG.1"
            set -a
            . "$BASE/config.env"
            set +a
            export QP_STORAGE_PATH="$STATE" QP_POLL_MS=5000 QP_STALE_AFTER_S=120
            export MATTER_LOG_LEVEL=info MATTER_LOG_FORMAT=plain
            "$BASE/node" --max-old-space-size=96 "$BASE/qp-air-quality.mjs" >> "$LOG" 2>&1 &
            CHILD=$!
            (
                while kill -0 "$CHILD" 2>/dev/null; do
                    sleep 30
                    if [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 1048576 ]; then
                        cp "$LOG" "$LOG.1"
                        : > "$LOG"
                    fi
                done
            ) </dev/null >/dev/null 2>&1 &
            ROTATOR=$!
            trap 'kill "$CHILD" "$ROTATOR" 2>/dev/null; exit 0' TERM INT
            wait "$CHILD"
            kill "$ROTATOR" 2>/dev/null
            sleep 15
        done
    ;;
stop)
    [ -f "$PID" ] && kill "$(cat "$PID")" 2>/dev/null
    rm -f "$PID"
    ;;
status)
    if [ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null; then echo running; else echo stopped; fi
    ;;
*) echo 'Usage: sh service.sh start|stop|status'; exit 1;;
esac
