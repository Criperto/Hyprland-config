#!/bin/bash
# record-toggle.sh — Inicia o detiene record-screen.sh.
# Si hay grabación activa (PID vivo en "${XDG_RUNTIME_DIR:-/dev/shm}/rec-pid") → SIGTERM.
# Si no → arranca record-screen.sh con los args recibidos.

PID_FILE="${XDG_RUNTIME_DIR:-/dev/shm}/rec-pid"
SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
RECORDER="$SCRIPT_DIR/record-screen.sh"

if [ -f "$PID_FILE" ]; then
    PID="$(cat "$PID_FILE" 2>/dev/null)"
    if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
        kill -TERM "$PID"
        exit 0
    fi
    # PID file huérfano
    rm -f "$PID_FILE"
fi

# Si se solicita grabación por región
GEOMETRY=""
if [ "$1" = "--region" ]; then
    # Obtener colores para slurp
    source ~/.cache/wal/colors.sh 2>/dev/null
    bg="${color0//#/}75"
    border="${color4//#/}ff"

    cleanup() {
        if [ -n "$FREEZE_PID" ]; then
            kill "$FREEZE_PID" 2>/dev/null
            wait "$FREEZE_PID" 2>/dev/null
        fi
    }
    trap cleanup EXIT INT TERM

    # Congelar la pantalla y seleccionar región
    wayfreeze --hide-cursor &
    FREEZE_PID=$!
    sleep 0.1

    SELECTION=$(slurp -b "${bg:-00000075}" -c "${border:-ffffff}ff" -w 3)
    sleep 0.2

    if [ -z "$SELECTION" ]; then
        exit 0
    fi

    cleanup
    trap - EXIT INT TERM
    GEOMETRY="$SELECTION"
    shift
fi

# Si se llama sin argumentos (o solo con --region que ya quitamos), cargar la config guardada de quickshell
args=("$@")
if [ ${#args[@]} -eq 0 ]; then
    CONFIG_FILE="$HOME/.config/quickshell/config/recording.conf"
    if [ -f "$CONFIG_FILE" ]; then
        highQuality=$(grep -E '^\s*highQuality\s*=' "$CONFIG_FILE" | cut -d'=' -f2 | tr -d '[:space:]')
        noAudio=$(grep -E '^\s*noAudio\s*=' "$CONFIG_FILE" | cut -d'=' -f2 | tr -d '[:space:]')
        useMic=$(grep -E '^\s*useMic\s*=' "$CONFIG_FILE" | cut -d'=' -f2 | tr -d '[:space:]')

        [ "$highQuality" = "true" ] && args+=("-high")
        [ "$noAudio" = "true" ] && args+=("-na")
        [ "$useMic" = "true" ] && args+=("-mic")
    fi
fi

if [ -n "$GEOMETRY" ]; then
    exec "$RECORDER" -g "$GEOMETRY" "${args[@]}"
else
    exec "$RECORDER" "${args[@]}"
fi
