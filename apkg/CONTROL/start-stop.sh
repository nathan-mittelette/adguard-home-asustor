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

# Vrai si le pid est bien NOTRE binaire. On utilise /proc/<pid>/cmdline (lisible par
# tous les utilisateurs, contrairement à /proc/<pid>/exe qui exige root/propriétaire),
# pour que la détection fonctionne aussi quand le script est lancé en non-root.
proc_is_ours() {
    case "$(tr '\0' ' ' < "/proc/$1/cmdline" 2>/dev/null)" in
        "$BIN"*) return 0 ;;
    esac
    [ "$(readlink "/proc/$1/exe" 2>/dev/null)" = "$BIN" ] && return 0
    return 1
}

# PID du processus AdGuardHome appartenant à CE package uniquement
# (pour ne jamais toucher une autre instance, ex: celle du package Docker officiel).
own_pid() {
    if [ -f "$PID_FILE" ]; then
        p=$(cat "$PID_FILE" 2>/dev/null)
        if [ -n "$p" ] && proc_is_ours "$p"; then
            echo "$p"
            return 0
        fi
    fi
    for p in $(pidof AdGuardHome 2>/dev/null); do
        if proc_is_ours "$p"; then
            echo "$p"
            return 0
        fi
    done
    return 1
}

is_running() {
    own_pid >/dev/null 2>&1
}

# Vrai si le pid existe et n'est pas un zombie (indépendant des permissions : /proc/<pid>
# existe tant que le process existe, même s'il appartient à un autre utilisateur)
proc_alive() {
    [ -d "/proc/$1" ] || return 1
    [ "$(awk '/^State:/{print $2}' "/proc/$1/status" 2>/dev/null)" = "Z" ] && return 1
    return 0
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
    if [ -d "/proc/$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
        echo "Le processus $pid appartient à un autre utilisateur (root) : relancez en root, ex: sudo $0 stop" >&2
        return 1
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
        if proc_is_ours "$p"; then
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
