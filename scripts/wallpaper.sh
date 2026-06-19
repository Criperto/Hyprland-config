#!/bin/bash
# uso: ./wallpaper.sh [-b <backend>] [--cols16 lighten|darken] [-q] /ruta/archivo
# backends pywal: matugen (default), wal, colorthief, colorz, haishoku, etc.
# -q: silencioso (sin progreso)

BACKEND="matugen"
COLS16=""
QUIET=0
ARGS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        -b) BACKEND="$2"; shift 2 ;;
        --cols16) COLS16="$2"; shift 2 ;;
        -q|--quiet) QUIET=1; shift ;;
        -h|--help)
            echo "uso: $0 [-b <backend>] [--cols16 lighten|darken] [-q] /ruta/archivo"
            echo "backend default: matugen"
            echo "--cols16 omitido = sin cols16 (paleta cruda backend)"
            echo "-q = silencioso"
            exit 0
            ;;
        *) ARGS+=("$1"); shift ;;
    esac
done
set -- "${ARGS[@]}"

if [ -z "$1" ]; then
    echo "Ingrese una ruta valida a un archivo."
    exit 1
fi

# ── Progreso ────────────────────────────────────────────────────────────────
C_RST=$'\033[0m'
C_DIM=$'\033[2m'
C_BLU=$'\033[1;34m'
C_GRN=$'\033[1;32m'
C_YLW=$'\033[1;33m'

step() {
    [[ "$QUIET" -eq 1 ]] && return
    local pct="$1"; shift
    printf "${C_BLU}[%3d%%]${C_RST} %s\n" "$pct" "$*"
}
info() {
    [[ "$QUIET" -eq 1 ]] && return
    printf "       ${C_DIM}%s${C_RST}\n" "$*"
}
done_msg() {
    [[ "$QUIET" -eq 1 ]] && return
    printf "${C_GRN}[100%%]${C_RST} %s\n" "$*"
}

# ── Setup ───────────────────────────────────────────────────────────────────
step 5 "Validando entrada"
CACHE_DIR="$HOME/.cache/qs-wallpaper"
mkdir -p "$CACHE_DIR/thumbs"
info "archivo: $1"
info "backend: $BACKEND${COLS16:+  cols16=$COLS16}"

step 10 "Detectando tipo MIME"
MIME=$(file --mime-type -b "$1")
info "mime: $MIME"

# ── Frame extraction ────────────────────────────────────────────────────────
if [[ "$MIME" == "image/gif" ]]; then
    step 20 "Extrayendo frame de GIF"
    ffmpeg -y -i "$1" -vframes 1 /dev/shm/qs_wal_frame.png -loglevel quiet
    WAL_SRC=/dev/shm/qs_wal_frame.png
else
    WAL_SRC="$1"
fi

# ── Mono detection ──────────────────────────────────────────────────────────
step 30 "Analizando saturación (detección monocroma)"
SAT_MEAN=$(magick "$WAL_SRC" -colorspace HSL -channel G -separate +channel -format "%[fx:mean]" info:)
MONO=$(awk -v m="$SAT_MEAN" 'BEGIN { print (m < 0.12) ? 1 : 0 }')
info "mean sat: $SAT_MEAN  →  $([ "$MONO" = "1" ] && echo "monocroma" || echo "color")"

# ── Check Theme Config ──────────────────────────────────────────────────────
USE_WALLPAPER_COLOR="true"
if [ "$FORCE_WALLPAPER_COLOR" != "true" ]; then
    THEME_CONF="$HOME/.config/quickshell/config/theme.conf"
    if [ -f "$THEME_CONF" ]; then
        VAL=$(grep -E '^useWallpaperColor\s*=\s*' "$THEME_CONF" | cut -d= -f2 | tr -d '[:space:]')
        if [ "$VAL" = "false" ]; then
            USE_WALLPAPER_COLOR="false"
        fi
    fi
fi

# ── Wal palette ─────────────────────────────────────────────────────────────
WAL_FLAGS=(-q --backend "$BACKEND")
[[ -n "$COLS16" ]] && WAL_FLAGS+=(--cols16 "$COLS16")

if [ "$USE_WALLPAPER_COLOR" = "true" ]; then
    if [ "$MONO" = "1" ]; then
        step 45 "Generando paleta (mono → backend wal forzado)"
        magick "$WAL_SRC" -modulate 100,0 /dev/shm/qs_wal_gray.png
        wal -i /dev/shm/qs_wal_gray.png -q --saturate 0 --backend wal -b 0a0a0a
    else
        step 45 "Generando paleta (backend $BACKEND)"
        wal -i "$WAL_SRC" "${WAL_FLAGS[@]}" 2>&1 | grep -v "^Error: open /dev/tty" || true
    fi
    info "color1: $(sed -n '2p' ~/.cache/wal/colors)"
else
    step 45 "Omitiendo generación de paleta (tema personalizado activo)"
fi

# ── Persist state ───────────────────────────────────────────────────────────
step 55 "Guardando estado en cache"
echo "$1" > "$CACHE_DIR/current"

# ── Update wallpaper.conf recents ───────────────────────────────────────────
step 60 "Actualizando recientes en wallpaper.conf"
WALL_CONF="$HOME/.config/quickshell/config/wallpaper.conf"
if [[ -f "$WALL_CONF" ]]; then
    ABS_WALL_PATH=$(realpath "$1" 2>/dev/null || echo "$1")
    CURRENT_RECENTS=$(grep -E '^recents\s*=' "$WALL_CONF" | cut -d= -f2- | xargs)
    IFS='|' read -ra RECENTS_ARR <<< "$CURRENT_RECENTS"
    NEW_RECENTS=("$ABS_WALL_PATH")
    for r in "${RECENTS_ARR[@]}"; do
        r=$(echo "$r" | xargs)
        if [[ -z "$r" || "$r" == "$ABS_WALL_PATH" ]]; then
            continue
        fi
        if [[ "${#NEW_RECENTS[@]}" -ge 10 ]]; then
            break
        fi
        NEW_RECENTS+=("$r")
    done
    NEW_RECENTS_STR=$(IFS='|'; echo "${NEW_RECENTS[*]}")
    CONF_FILE="$WALL_CONF" NEW_VAL="$NEW_RECENTS_STR" python3 -c '
import os, sys, re
conf = os.environ.get("CONF_FILE")
val = os.environ.get("NEW_VAL")
if not conf or not os.path.exists(conf):
    sys.exit(0)
try:
    with open(conf, "r", encoding="utf-8") as f:
        content = f.read()
    if re.search(r"^recents\s*=", content, re.M):
        content = re.sub(r"^recents\s*=.*$", f"recents = {val}", content, flags=re.M)
    else:
        content = content.rstrip() + f"\n\nrecents = {val}\n"
    with open(conf, "w", encoding="utf-8") as f:
        f.write(content)
except Exception as e:
    sys.exit(1)
'
fi

# ── Wallpaper backend ───────────────────────────────────────────────────────
# Sin transición: el Background.qml del shell pinta una capa encima con
# parallax/zoom, así que la transición de awww no sería visible. Aplicar
# al instante ahorra CPU/GPU del compositor.
step 65 "Aplicando wallpaper (awww)"
pgrep -x awww-daemon >/dev/null && awww img "$1" || true

# ── Scripts Postrun ─────────────────────────────────────────────────────────
POSTRUN_DIR="$HOME/.config/wal/postrun"
if [[ -d "$POSTRUN_DIR" ]]; then
    step 75 "Ejecutando scripts postrun dinámicos"
    for script in "$POSTRUN_DIR"/*; do
        if [[ -f "$script" && -x "$script" ]]; then
            info "ejecutando $(basename "$script")"
            "$script" 2>&1 | sed 's/^/       /'
        fi
    done
fi

done_msg "Listo"

hyprctl reload
