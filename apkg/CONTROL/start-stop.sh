#!/bin/sh
# Cycle de vie d'AdGuard Home (natif) pour ADM.
# Appelé automatiquement par App Central (start au boot, stop à l'arrêt),
# et utilisable manuellement en SSH :
#   /usr/local/AppCentral/adguardhome-native/CONTROL/start-stop.sh {start|stop|status|restart}

APP_ID="adguardhome-native"
APP_DIR="${ADGUARDHOME_APP_DIR:-/usr/local/AppCentral/$APP_ID}"
BIN="$APP_DIR/bin/AdGuardHome"
DATA_DIR="${ADGUARDHOME_DATA_DIR:-/usr/local/AppData/$APP_ID}"
CONF_FILE="$DATA_DIR/AdGuardHome.yaml"
PID_FILE="$DATA_DIR/adguardhome.pid"
LOG_FILE="$DATA_DIR/adguardhome.log"

# PID du processus AdGuardHome appartenant à CE package uniquement
# (vérifié via /proc/<pid>/exe, pour ne jamais toucher une autre instance,
#  par exemple celle du package Docker officiel).
own_pid() {
    if [ -f "$PID_FILE" ]; then
        p=$(cat "$PID_FILE" 2>/dev/null)
        if [ -n "$p" ] && [ "$(readlink "/proc/$p/exe" 2>/dev/null)" = "$BIN" ]; then
            echo "$p"
            return 0
        fi
    fi
    for p in $(pidof AdGuardHome 2>/dev/null); do
        if [ "$(readlink "/proc/$p/exe" 2>/dev/null)" = "$BIN" ]; then
            echo "$p"
            return 0
        fi
    done
    return 1
}

is_running() {
    own_pid >/dev/null 2>&1
}

# ADM réserve le port 53 à l'enregistrement des ports d'app (l'installation est
# refusée avec 53). On migre donc dns.port 53 -> 5300 dans la configuration
# avant le lancement, uniquement si la valeur est exactement 53 sous la clé dns:.
migrate_dns_port() {
    [ -f "$CONF_FILE" ] || return 0
    if grep -q -E '^  port: 53$' "$CONF_FILE"; then
        awk '
            /^[a-zA-Z]/ { in_dns = ($1 == "dns:") }
            in_dns && /^  port: 53$/ { sub(/53$/, "5300") }
            { print }
        ' "$CONF_FILE" > "$CONF_FILE.tmp" && mv "$CONF_FILE.tmp" "$CONF_FILE"
        echo "dns.port migré de 53 vers 5300 dans $CONF_FILE (port 53 réservé par ADM)."
    fi
    return 0
}

# Vrai si le pid existe ET est encore notre binaire (un zombie n'a plus de /proc/<pid>/exe)
proc_alive() {
    kill -0 "$1" 2>/dev/null || return 1
    [ "$(readlink "/proc/$1/exe" 2>/dev/null)" = "$BIN" ]
}

start_app() {
    if is_running; then
        echo "AdGuard Home is already running (pid $(own_pid))."
        return 0
    fi
    if [ ! -x "$BIN" ]; then
        echo "Binary missing or not executable: $BIN" >&2
        return 1
    fi
    mkdir -p "$DATA_DIR"
    migrate_dns_port
    rm -f "$PID_FILE"
    # --no-check-update : les mises à jour passent par le package APKG, pas par AdGuard Home
    nohup "$BIN" --no-check-update --work-dir "$DATA_DIR" --config "$CONF_FILE" >>"$LOG_FILE" 2>&1 &
    pid=$!
    echo "$pid" > "$PID_FILE"
    sleep 1
    i=0
    while [ "$i" -lt 10 ]; do
        if ! proc_alive "$pid"; then
            echo "AdGuard Home failed to start; last log lines ($LOG_FILE):" >&2
            tail -n 20 "$LOG_FILE" >&2 2>/dev/null
            rm -f "$PID_FILE"
            return 1
        fi
        i=$((i + 1))
        if [ "$i" -ge 3 ]; then
            break
        fi
        sleep 1
    done
    echo "AdGuard Home started (pid $pid). Web UI / first-run setup: http://<NAS_IP>:3000"
    return 0
}

stop_app() {
    pid=$(own_pid 2>/dev/null)
    if [ -z "$pid" ]; then
        echo "AdGuard Home is not running."
        rm -f "$PID_FILE"
        return 0
    fi
    kill -TERM "$pid" 2>/dev/null
    i=0
    while [ "$i" -lt 10 ] && proc_alive "$pid"; do
        sleep 1
        i=$((i + 1))
    done
    if proc_alive "$pid"; then
        echo "SIGTERM ineffective, sending SIGKILL to $pid."
        kill -KILL "$pid" 2>/dev/null
        sleep 1
    fi
    # Balayage final : aucun processus orphelin de ce package ne doit rester
    for p in $(pidof AdGuardHome 2>/dev/null); do
        if [ "$(readlink "/proc/$p/exe" 2>/dev/null)" = "$BIN" ]; then
            kill -KILL "$p" 2>/dev/null
        fi
    done
    if proc_alive "$pid"; then
        echo "Failed to stop AdGuard Home (pid $pid)." >&2
        return 1
    fi
    rm -f "$PID_FILE"
    echo "AdGuard Home stopped."
    return 0
}

status_app() {
    pid=$(own_pid 2>/dev/null)
    if [ -n "$pid" ]; then
        echo "AdGuard Home is running (pid $pid)."
        return 0
    fi
    echo "AdGuard Home is not running."
    return 3
}

case "$1" in
    start)
        start_app
        ;;
    stop)
        stop_app
        ;;
    restart)
        stop_app
        start_app
        ;;
    status)
        status_app
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status}"
        exit 1
        ;;
esac
