#!/bin/bash
# record-toggle.sh — Inicia o detiene record-screen.sh.
# Si hay grabación activa (PID vivo en "${XDG_RUNTIME_DIR:-/dev/shm}/rec-pid") → SIGTERM.
# Si no → arranca record-screen.sh con los args recibidos.

unset QS_CONFIG_NAME
export QML_IMPORT_PATH="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell:${XDG_CONFIG_HOME:-$HOME/.config}${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"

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
    # Obtener la selección mediante qs-slurp
    SELECTION=$("${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/CripertoShell/scripts/cli/qs-slurp")

    if [ -z "$SELECTION" ]; then
        exit 0
    fi

    GEOMETRY="$SELECTION"
    shift
fi

# Si se llama sin argumentos (o solo con --region que ya quitamos), cargar la config guardada de quickshell
args=("$@")
if [ ${#args[@]} -eq 0 ]; then
    CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/cripertoshell/recording.conf"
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
