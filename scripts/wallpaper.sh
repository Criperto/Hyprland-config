#!/bin/bash
# uso: ./wallpaper.sh [-b <backend>] [--cols16 lighten|darken] [-q] /ruta/archivo
# backends pywal: matugen (default), wal, colorthief, colorz, haishoku, etc.
# -q: silencioso (sin progreso)

BACKEND="matugen"
COLS16=""
QUIET=0
TARGET_MON=""
TARGET_ALL=0
THEME_ONLY=0
SYNC_MASK=0
ARGS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        -b) BACKEND="$2"; shift 2 ;;
        --cols16) COLS16="$2"; shift 2 ;;
        -m|--monitor) TARGET_MON="$2"; shift 2 ;;
        --all) TARGET_ALL=1; shift ;;
        --theme-only|--colors-only) THEME_ONLY=1; shift ;;
        --sync-mask) SYNC_MASK=1; shift ;;
        -q|--quiet) QUIET=1; shift ;;
        -h|--help)
            echo "uso: $0 [-m <monitor>|--all|--theme-only] [-b <backend>] [--cols16 lighten|darken] [-q] /ruta/archivo"
            echo "  -m, --monitor <mon>         Aplica el wallpaper solo al monitor especificado (ej. HDMI-A-1)"
            echo "  --all                       Aplica el wallpaper a todas las pantallas conectadas"
            echo "  --theme-only, --colors-only Solo genera la paleta de pywal/tema, sin cambiar el fondo en pantalla"
            echo "  --sync-mask                 Espera a que rembg genere la máscara antes de salir (bloqueante)"
            echo "  backend default:            matugen"
            echo "  -q                          Silencioso"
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

# ── Cancelar ejecuciones previas de wallpaper.sh y rembg_runner.py ───────────
PID_FILE="/dev/shm/qs_wallpaper.pid"
REMBG_PID_FILE="/dev/shm/qs_rembg.pid"
if [[ -f "$PID_FILE" ]]; then
    OLD_PID=$(cat "$PID_FILE" 2>/dev/null)
    if [[ -n "$OLD_PID" && "$OLD_PID" != "$$" && -e "/proc/$OLD_PID" ]]; then
        pkill -P "$OLD_PID" 2>/dev/null || true
        kill -TERM "$OLD_PID" 2>/dev/null || true
    fi
fi
if [[ -f "$REMBG_PID_FILE" ]]; then
    OLD_REMBG=$(cat "$REMBG_PID_FILE" 2>/dev/null)
    if [[ -n "$OLD_REMBG" && -e "/proc/$OLD_REMBG" ]]; then
        pkill -P "$OLD_REMBG" 2>/dev/null || true
        kill -TERM "$OLD_REMBG" 2>/dev/null || true
        rm -f "$REMBG_PID_FILE" 2>/dev/null || true
    fi
fi
echo "$$" > "$PID_FILE"
cleanup_pid() {
    if [[ -f "$PID_FILE" ]] && [[ "$(cat "$PID_FILE" 2>/dev/null)" == "$$" ]]; then
        rm -f "$PID_FILE" 2>/dev/null || true
    fi
}
trap cleanup_pid EXIT

# Si no se especificó monitor ni --all, intentar detectar el monitor enfocado en Hyprland
if [[ -z "$TARGET_MON" && "$TARGET_ALL" -eq 0 ]] && command -v hyprctl >/dev/null 2>&1; then
    FOCUSED_MON=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' 2>/dev/null || echo "")
    if [[ -n "$FOCUSED_MON" ]]; then
        TARGET_MON="$FOCUSED_MON"
    fi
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
THEME_SRC="primary"
THEME_CONF="$HOME/.config/quickshell/config/theme.conf"
if [ -f "$THEME_CONF" ]; then
    VAL=$(grep -E '^useWallpaperColor\s*=\s*' "$THEME_CONF" | cut -d= -f2 | tr -d '[:space:]')
    if [ "$VAL" = "false" ]; then
        USE_WALLPAPER_COLOR="false"
    fi
    SRC=$(grep -E '^wallpaperColorSource\s*=\s*' "$THEME_CONF" | cut -d= -f2 | tr -d '[:space:]')
    if [ -n "$SRC" ]; then
        THEME_SRC="$SRC"
    fi
fi

# Decidir si este monitor debe generar la paleta
SHOULD_GENERATE_PALETTE=1
if [ "$FORCE_WALLPAPER_COLOR" != "true" ] && [ -n "$TARGET_MON" ]; then
    if [ "$THEME_SRC" = "primary" ]; then
        PRIMARY_MON=$(hyprctl monitors -j 2>/dev/null | jq -r '.[0].name' 2>/dev/null || echo "")
        if [[ -n "$PRIMARY_MON" && "$TARGET_MON" != "$PRIMARY_MON" ]]; then
            SHOULD_GENERATE_PALETTE=0
            info "Monitor $TARGET_MON no es la fuente de color ($THEME_SRC); omitiendo pywal"
        fi
    elif [ "$THEME_SRC" = "focused" ]; then
        FOCUSED_MON=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' 2>/dev/null || echo "")
        if [[ -n "$FOCUSED_MON" && "$TARGET_MON" != "$FOCUSED_MON" ]]; then
            SHOULD_GENERATE_PALETTE=0
            info "Monitor $TARGET_MON no es el enfocado; omitiendo pywal"
        fi
    else
        # Monitor específico (ej. "HDMI-A-1")
        if [ "$TARGET_MON" != "$THEME_SRC" ]; then
            SHOULD_GENERATE_PALETTE=0
            info "Monitor $TARGET_MON no coincide con la fuente configurada ($THEME_SRC); omitiendo pywal"
        fi
    fi
fi

# ── Wal palette ─────────────────────────────────────────────────────────────
WAL_FLAGS=(-q --backend "$BACKEND")
[[ -n "$COLS16" ]] && WAL_FLAGS+=(--cols16 "$COLS16")

if [ "$USE_WALLPAPER_COLOR" = "true" ] && [ "$SHOULD_GENERATE_PALETTE" = "1" ]; then
    if [ "$MONO" = "1" ]; then
        step 45 "Generando paleta (mono → backend wal forzado)"
        magick "$WAL_SRC" -modulate 100,0 /dev/shm/qs_wal_gray.png
        wal -i /dev/shm/qs_wal_gray.png -q --saturate 0 --backend wal -b 0a0a0a
    else
        step 45 "Generando paleta (backend $BACKEND)"
        wal -i "$WAL_SRC" "${WAL_FLAGS[@]}" 2>&1 | grep -v "^Error: open /dev/tty" || true
    fi
    info "color1: $(sed -n '2p' ~/.cache/wal/colors 2>/dev/null || echo "")"
else
    step 45 "Omitiendo generación de paleta (tema fijo o monitor no seleccionado como fuente)"
fi

if [[ "$THEME_ONLY" -eq 0 ]]; then
    # ── Persist state ───────────────────────────────────────────────────────────
    step 55 "Guardando estado en cache"
    ABS_WALL_PATH=$(realpath "$1" 2>/dev/null || echo "$1")

    if [[ -n "$TARGET_MON" ]]; then
        info "Guardando wallpaper para monitor: $TARGET_MON"
        echo "$1" > "$CACHE_DIR/current_$TARGET_MON"
        FOCUSED_MON=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' 2>/dev/null || echo "")
        if [[ "$TARGET_MON" == "$FOCUSED_MON" || ! -f "$CACHE_DIR/current" || -z "$FOCUSED_MON" ]]; then
            echo "$1" > "$CACHE_DIR/current"
        fi
    else
        info "Guardando wallpaper global para todos los monitores"
        echo "$1" > "$CACHE_DIR/current"
        # Actualizar también los caches individuales de cada monitor activo
        if command -v hyprctl >/dev/null 2>&1; then
            MON_LIST=$(hyprctl monitors -j 2>/dev/null | jq -r '.[].name' 2>/dev/null || echo "")
            for m in $MON_LIST; do
                [[ -n "$m" ]] && echo "$1" > "$CACHE_DIR/current_$m"
            done
        fi
    fi

    # ── Generar y asociar máscara de recorte de fondo por monitor ───────────────
    step 60 "Generando / verificando máscara de recorte de profundidad (rembg)"
    REMBG_SCRIPT="$HOME/.config/quickshell/scripts/rembg/rembg_runner.py"
    ABS_MASK_PATH=""
    if [[ -f "$REMBG_SCRIPT" ]]; then
        # 1. Determinar modelo preferido para este wallpaper específico
        REMBG_MODEL=""
        REMBG_CHOKE="1.5"
        ACTIVE_PRESET="$HOME/.config/quickshell/presets/lockscreens/active.json"
        MASK_INDEX="$HOME/.cache/qs-wallpaper/masks/index.json"

        # A) Buscar en index.json (wallpaperModels o caché previa)
        if [[ -f "$MASK_INDEX" ]] && command -v jq >/dev/null 2>&1; then
            _wm=$(jq -r --arg wp "$ABS_WALL_PATH" '(.wallpaperModels // {})[$wp] // empty' "$MASK_INDEX" 2>/dev/null || echo "")
            if [[ -n "$_wm" ]]; then
                REMBG_MODEL="$_wm"
            else
                _cm=$(jq -r --arg wp "$ABS_WALL_PATH" '(.cache // {}) | keys[] | select(startswith($wp + ":")) | split(":")[1]' "$MASK_INDEX" 2>/dev/null | head -n1 || echo "")
                [[ -n "$_cm" ]] && REMBG_MODEL="$_cm"
            fi
        fi

        # B) Auto-detección por palabras clave en ruta/nombre del wallpaper si aún no tiene modelo
        if [[ -z "$REMBG_MODEL" ]]; then
            _lower_path=$(echo "$ABS_WALL_PATH" | tr '[:upper:]' '[:lower:]')
            if [[ "$_lower_path" =~ (anime|konachan|yande\.re|danbooru|pixiv|manga|draw|illustration) ]]; then
                REMBG_MODEL="isnet-anime"
            fi
        fi

        # C) Leer modelo y choke del preset activo de lockscreen como fallback
        if [[ -f "$ACTIVE_PRESET" ]] && command -v jq >/dev/null 2>&1; then
            _pm=$(jq -r '[.objects[] | select(.type == "wallpaper_mask") | .maskModelName // empty] | last // empty' "$ACTIVE_PRESET" 2>/dev/null || echo "")
            _pc=$(jq -r '[.objects[] | select(.type == "wallpaper_mask") | .maskChoke // empty] | last // empty' "$ACTIVE_PRESET" 2>/dev/null || echo "")
            [[ -z "$REMBG_MODEL" && -n "$_pm" ]] && REMBG_MODEL="$_pm"
            [[ -n "$_pc" ]] && REMBG_CHOKE="$_pc"
        fi

        [[ -z "$REMBG_MODEL" ]] && REMBG_MODEL="birefnet-general"

        info "Usando modelo rembg: $REMBG_MODEL, choke: $REMBG_CHOKE"

        apply_mask_to_caches() {
            local m_file="$1"
            [[ -z "$m_file" || ! -f "$m_file" ]] && return
            info "Máscara lista: $(basename "$m_file")"
            if [[ -n "$TARGET_MON" ]]; then
                echo "$m_file" > "$CACHE_DIR/current_mask_$TARGET_MON"
            fi
            FOCUSED_MON=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' 2>/dev/null || echo "")
            if [[ "$TARGET_MON" == "$FOCUSED_MON" || ! -f "$CACHE_DIR/current_mask" || -z "$TARGET_MON" ]]; then
                echo "$m_file" > "$CACHE_DIR/current_mask"
            fi
            if [[ -z "$TARGET_MON" && -n "$MON_LIST" ]]; then
                for m in $MON_LIST; do
                    [[ -n "$m" ]] && echo "$m_file" > "$CACHE_DIR/current_mask_$m"
                done
            fi
        }

        # 1. Comprobación instantánea en index.json (0ms, sin lanzar Python)
        CACHE_KEY="${ABS_WALL_PATH}:${REMBG_MODEL}:0:${REMBG_CHOKE}"
        if [[ -f "$MASK_INDEX" ]] && command -v jq >/dev/null 2>&1; then
            _cached_file=$(jq -r --arg k "$CACHE_KEY" '(.cache // {})[$k] // empty' "$MASK_INDEX" 2>/dev/null || echo "")
            if [[ -n "$_cached_file" && -f "$_cached_file" ]]; then
                ABS_MASK_PATH="$_cached_file"
                info "Máscara encontrada en caché (0ms): $(basename "$ABS_MASK_PATH")"
            fi
        fi

        if [[ -n "$ABS_MASK_PATH" ]]; then
            apply_mask_to_caches "$ABS_MASK_PATH"
        else
            # 2. No está en caché: generar en segundo plano con nice 19 (o síncrono si --sync-mask)
            info "Máscara no está en caché: ejecutando rembg en segundo plano (nice 19)..."
            run_bg_rembg() {
                local out_json
                out_json=$(nice -n 19 python3 "$REMBG_SCRIPT" --image "$ABS_WALL_PATH" --model "$REMBG_MODEL" --choke "$REMBG_CHOKE" 2>>"$CACHE_DIR/rembg.log" || echo "{}")
                local bg_mask
                bg_mask=$(echo "$out_json" | jq -r '.mask_path // empty' 2>/dev/null || echo "")
                if [[ -n "$bg_mask" && -f "$bg_mask" ]]; then
                    apply_mask_to_caches "$bg_mask"
                    # Actualizar wallpaper.conf con la máscara recién generada
                    local w_conf="$HOME/.config/quickshell/config/wallpaper.conf"
                    if [[ -f "$w_conf" ]]; then
                        CONF_FILE="$w_conf" T_MON="$TARGET_MON" T_ALL="$TARGET_ALL" M_LIST="$MON_LIST" M_PATH="$bg_mask" python3 -c '
import os, sys, re
conf = os.environ.get("CONF_FILE")
t_mon = os.environ.get("T_MON")
t_all = os.environ.get("T_ALL") == "1"
m_list = os.environ.get("M_LIST")
m_path = os.environ.get("M_PATH")
if conf and os.path.exists(conf) and m_path:
    try:
        with open(conf, "r", encoding="utf-8") as f: content = f.read()
        if t_mon:
            k = f"monitor.{t_mon}.mask"
            p = rf"^{re.escape(k)}\s*=.*$"
            content = re.sub(p, f"{k} = {m_path}", content, flags=re.M) if re.search(p, content, re.M) else content.rstrip() + f"\n{k} = {m_path}\n"
        elif t_all:
            content = re.sub(r"^(monitor\.[^.]+\.mask)\s*=.*$", rf"\1 = {m_path}", content, flags=re.M)
            if m_list:
                for mon in m_list.split():
                    if not re.search(rf"^monitor\.{re.escape(mon)}\.mask\s*=.*$", content, re.M):
                        content = content.rstrip() + f"\nmonitor.{mon}.mask = {m_path}\n"
        with open(conf, "w", encoding="utf-8") as f: f.write(content)
    except Exception: pass
'
                    fi
                fi
                rm -f "/dev/shm/qs_rembg.pid" 2>/dev/null || true
            }

            if [[ "$SYNC_MASK" -eq 1 ]]; then
                run_bg_rembg
            else
                run_bg_rembg &
                echo $! > "/dev/shm/qs_rembg.pid"
            fi
        fi
    fi

    # ── Update wallpaper.conf recents y monitor config ──────────────────────────
    step 65 "Actualizando recientes y configuración en wallpaper.conf"
    WALL_CONF="$HOME/.config/quickshell/config/wallpaper.conf"
    if [[ -f "$WALL_CONF" ]]; then
        CURRENT_RECENTS=$(grep -E '^recents\s*=' "$WALL_CONF" | cut -d= -f2- | xargs)
        IFS='|' read -ra RECENTS_ARR <<< "$CURRENT_RECENTS"
        NEW_RECENTS=("$ABS_WALL_PATH")
        for r in "${RECENTS_ARR[@]}"; do
            r=$(echo "$r" | xargs)
            if [[ -z "$r" || "$r" == "$ABS_WALL_PATH" ]]; then
                continue
            fi
            if [[ "${#NEW_RECENTS[@]}" -ge 15 ]]; then
                break
            fi
            NEW_RECENTS+=("$r")
        done
        NEW_RECENTS_STR=$(IFS='|'; echo "${NEW_RECENTS[*]}")
        CONF_FILE="$WALL_CONF" NEW_VAL="$NEW_RECENTS_STR" T_MON="$TARGET_MON" T_ALL="$TARGET_ALL" M_LIST="$MON_LIST" W_PATH="$ABS_WALL_PATH" M_PATH="$ABS_MASK_PATH" python3 -c '
import os, sys, re
conf = os.environ.get("CONF_FILE")
val = os.environ.get("NEW_VAL")
t_mon = os.environ.get("T_MON")
t_all = os.environ.get("T_ALL") == "1"
m_list = os.environ.get("M_LIST")
w_path = os.environ.get("W_PATH")
m_path = os.environ.get("M_PATH")
if not conf or not os.path.exists(conf):
    sys.exit(0)
try:
    with open(conf, "r", encoding="utf-8") as f:
        content = f.read()
    if re.search(r"^recents\s*=", content, re.M):
        content = re.sub(r"^recents\s*=.*$", f"recents = {val}", content, flags=re.M)
    else:
        content = content.rstrip() + f"\n\nrecents = {val}\n"
    if t_mon:
        key_wp = f"monitor.{t_mon}.wallpaper"
        pat_wp = rf"^{re.escape(key_wp)}\s*=.*$"
        if re.search(pat_wp, content, re.M):
            content = re.sub(pat_wp, f"{key_wp} = {w_path}", content, flags=re.M)
        else:
            content = content.rstrip() + f"\n{key_wp} = {w_path}\n"
        if m_path:
            key_mk = f"monitor.{t_mon}.mask"
            pat_mk = rf"^{re.escape(key_mk)}\s*=.*$"
            if re.search(pat_mk, content, re.M):
                content = re.sub(pat_mk, f"{key_mk} = {m_path}", content, flags=re.M)
            else:
                content = content.rstrip() + f"\n{key_mk} = {m_path}\n"
    elif t_all:
        content = re.sub(r"^(monitor\.[^.]+\.wallpaper)\s*=.*$", rf"\1 = {w_path}", content, flags=re.M)
        if m_path:
            content = re.sub(r"^(monitor\.[^.]+\.mask)\s*=.*$", rf"\1 = {m_path}", content, flags=re.M)
        if m_list:
            for mon in m_list.split():
                if not re.search(rf"^monitor\.{re.escape(mon)}\.wallpaper\s*=.*$", content, re.M):
                    content = content.rstrip() + f"\nmonitor.{mon}.wallpaper = {w_path}\n"
                if m_path and not re.search(rf"^monitor\.{re.escape(mon)}\.mask\s*=.*$", content, re.M):
                    content = content.rstrip() + f"\nmonitor.{mon}.mask = {m_path}\n"
    with open(conf, "w", encoding="utf-8") as f:
        f.write(content)
except Exception as e:
    sys.exit(1)
'
    fi
else
    info "Modo theme-only activo: omitiendo persistencia de wallpaper"
fi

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
