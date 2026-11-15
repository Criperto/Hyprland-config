#!/bin/bash
# screenshot.sh — Captura de pantalla completa o por región/ventana (Wayland).
# Uso: screenshot.sh [--full | --area | --region | --slurp] [-h|--help]

MODE="full"
while [[ $# -gt 0 ]]; do
    case "$1" in
        -a|--area|-r|--region|-s|--slurp)
            MODE="area"
            shift
            ;;
        -f|--full)
            MODE="full"
            shift
            ;;
        -h|--help)
            echo "Uso: $(basename "$0") [--full | --area]"
            echo "  --full            Captura pantalla completa / todos los monitores (defecto)"
            echo "  -a, --area        Abre selector de región/ventana (qs-slurp o slurp)"
            exit 0
            ;;
        *)
            shift
            ;;
    esac
done

unset QS_CONFIG_NAME
export QML_IMPORT_PATH="${HOME}/.config/quickshell:${HOME}/.config${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"

XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
I18N_SCRIPT="$XDG_CFG/quickshell/CripertoShell/scripts/i18n.sh"
if [ -f "$I18N_SCRIPT" ]; then
    # shellcheck disable=SC1090
    source "$I18N_SCRIPT" 2>/dev/null || true
fi
if ! declare -f qs_t >/dev/null 2>&1; then
    qs_t() { :; }
fi

# Resolver directorio de destino desde cripertoshell/general.conf (default: $XDG_PICTURES_DIR/screenshots)
_resolve_screenshot_dir() {
    local conf="$XDG_CFG/cripertoshell/general.conf"
    local raw=""
    if [ -f "$conf" ]; then
        raw=$(grep -E '^[[:space:]]*screenshotDir[[:space:]]*=' "$conf" 2>/dev/null | head -n1 | cut -d'=' -f2- | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/^["'\'']//' -e 's/["'\'']$//')
    fi
    [ -z "$raw" ] && raw='$XDG_PICTURES_DIR/screenshots'

    local pics_dir=""
    if command -v xdg-user-dir >/dev/null 2>&1; then
        pics_dir=$(xdg-user-dir PICTURES 2>/dev/null || true)
    fi
    [ -z "$pics_dir" ] && pics_dir="$HOME/Pictures"

    raw="${raw//\$\{XDG_PICTURES_DIR\}/$pics_dir}"
    raw="${raw//\$XDG_PICTURES_DIR/$pics_dir}"
    raw="${raw//\$\{HOME\}/$HOME}"
    raw="${raw//\$HOME/$HOME}"
    if [ "$raw" = "~" ]; then
        raw="$HOME"
    elif [[ "$raw" == "~/"* ]]; then
        raw="$HOME/${raw#\~/}"
    fi
    printf '%s' "$raw"
}

# Obtener JSON normalizado de monitores: [{name, x, y, scale, focused}]
# Primario: Hyprland; fallbacks: wlr-randr, swaymsg, niri.
_query_monitors_json() {
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
        local out
        out=$(hyprctl monitors -j 2>/dev/null || true)
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "array"' >/dev/null 2>&1; then
            printf '%s' "$out"
            return 0
        fi
    fi

    if command -v wlr-randr >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        local out
        out=$(wlr-randr --json 2>/dev/null || true)
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "array"' >/dev/null 2>&1; then
            echo "$out" | jq '[.[] | select(.enabled != false) | {
                name: .name,
                x: (.position.x // 0),
                y: (.position.y // 0),
                scale: (.scale // 1),
                focused: false
            }] | if length > 0 then .[0].focused = true else . end'
            return 0
        fi
    fi

    if [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        local out
        out=$(swaymsg -t get_outputs 2>/dev/null || true)
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "array"' >/dev/null 2>&1; then
            echo "$out" | jq '[.[] | select(.active == true) | {
                name: .name,
                x: (.rect.x // 0),
                y: (.rect.y // 0),
                scale: (.scale // 1),
                focused: (.focused // false)
            }]'
            return 0
        fi
    fi

    if [ -n "${NIRI_SOCKET:-}" ] && command -v niri >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        local out
        out=$(niri msg -j outputs 2>/dev/null || true)
        if [ -n "$out" ] && echo "$out" | jq -e 'type == "object"' >/dev/null 2>&1; then
            echo "$out" | jq '[to_entries[] | {
                name: .key,
                x: (.value.logical.x // 0),
                y: (.value.logical.y // 0),
                scale: (.value.logical.scale // 1),
                focused: false
            }] | if length > 0 then .[0].focused = true else . end'
            return 0
        fi
    fi

    printf '[]'
}

# Obtener o cachear ícono teñido con color1 de Pywal (con fallback estándar)
get_tinted_icon() {
    local icon_name="$1"
    local base_svg="$XDG_CFG/quickshell/CripertoShell/icons/$icon_name"
    if [ ! -f "$base_svg" ]; then
        echo "camera-photo"
        return 0
    fi
    local runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    local color=""
    if [ -f "$HOME/.cache/wal/colors.json" ] && command -v jq >/dev/null 2>&1; then
        color=$(jq -r '.colors.color1 // empty' "$HOME/.cache/wal/colors.json" 2>/dev/null || true)
    fi
    [ -z "$color" ] || [ "$color" = "null" ] && color="#ffffff"
    local hex="${color#\#}"
    local target_svg="$runtime_dir/notif_${hex}_${icon_name}"
    if [ ! -f "$target_svg" ]; then
        sed "s/fill=\"[^\"]*\"/fill=\"$color\"/g" "$base_svg" > "$target_svg" 2>/dev/null || { echo "camera-photo"; return 0; }
    fi
    echo "$target_svg"
}

notify_saved() {
    local target_file="$1"
    local title="$2"
    local body="$3"
    local app
    app=$(qs_t "applets.screenshot.app_name")
    command -v notify-send >/dev/null 2>&1 || return 0
    (
        local notif_icon action
        notif_icon=$(get_tinted_icon "photo.svg")
        action=$(notify-send -a "${app:-Captura}" "$title" "$body" \
            -i "$notif_icon" \
            -t 5000 \
            --action="default=Abrir archivo" 2>/dev/null || true)
        action=$(echo "$action" | tr -d '[:space:]')
        case "$action" in
            "default"|"0") xdg-open "$target_file" &>/dev/null ;;
        esac
    ) &
}

SCREENSHOT_DIR=$(_resolve_screenshot_dir)
mkdir -p "$SCREENSHOT_DIR"
DATE_STR=$(date +'%d-%m-%Y_%H:%M:%S')
MONITORS_JSON=$(_query_monitors_json)
MONITORS=$(echo "$MONITORS_JSON" | jq -r '.[].name' 2>/dev/null || true)
FOCUSED_MON=$(echo "$MONITORS_JSON" | jq -r '.[] | select(.focused) | .name' 2>/dev/null | head -n1 || true)

if [ "$MODE" = "area" ]; then
    FILE="$SCREENSHOT_DIR/${DATE_STR}.png"
    RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    QS_SLURP="$XDG_CFG/quickshell/CripertoShell/scripts/qs-slurp"

    if [ -x "$QS_SLURP" ] && command -v magick >/dev/null 2>&1 && [ -n "$MONITORS" ]; then
        cleanup_area() {
            for mon in $MONITORS; do
                rm -f "$RUNTIME_DIR/qs_screengrab_${mon}.png"
            done
            rm -f "$RUNTIME_DIR/qs_screengrab.png"
        }
        trap cleanup_area EXIT INT TERM

        for mon in $MONITORS; do
            grim -o "$mon" "$RUNTIME_DIR/qs_screengrab_${mon}.png" &
        done
        wait

        SELECTION=$("$QS_SLURP")
        [ -z "$SELECTION" ] && exit 0

        TARGET_IMG=""
        MONITOR=""
        X="" Y="" W="" H=""

        # Caso 1: Arrastre manual en monitor específico: "HDMI-A-1 100,200 400x300"
        if [[ "$SELECTION" =~ ^([a-zA-Z0-9_-]+)[[:space:]]+([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
            MONITOR="${BASH_REMATCH[1]}"
            X="${BASH_REMATCH[2]}"
            Y="${BASH_REMATCH[3]}"
            W="${BASH_REMATCH[4]}"
            H="${BASH_REMATCH[5]}"
            TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"

        # Caso 2: Clic en ventana activa: "WIN:HDMI-A-1 100,200 400x300" o "WIN: 100,200 400x300"
        elif [[ "$SELECTION" =~ ^WIN:([a-zA-Z0-9_-]*)[[:space:]]*([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
            MONITOR="${BASH_REMATCH[1]}"
            X="${BASH_REMATCH[2]}"
            Y="${BASH_REMATCH[3]}"
            W="${BASH_REMATCH[4]}"
            H="${BASH_REMATCH[5]}"
            [ -z "$MONITOR" ] && MONITOR="$FOCUSED_MON"
            [ -z "$MONITOR" ] && MONITOR=$(echo "$MONITORS" | head -n 1)
            TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"

            MON_X=$(echo "$MONITORS_JSON" | jq -r ".[] | select(.name == \"$MONITOR\") | .x" 2>/dev/null || echo 0)
            MON_Y=$(echo "$MONITORS_JSON" | jq -r ".[] | select(.name == \"$MONITOR\") | .y" 2>/dev/null || echo 0)
            [ -z "$MON_X" ] || [ "$MON_X" = "null" ] && MON_X=0
            [ -z "$MON_Y" ] || [ "$MON_Y" = "null" ] && MON_Y=0
            X=$(( X - MON_X ))
            Y=$(( Y - MON_Y ))

        # Caso 3: Fallback antiguo: "100,200 400x300"
        elif [[ "$SELECTION" =~ ^([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
            X="${BASH_REMATCH[1]}"
            Y="${BASH_REMATCH[2]}"
            W="${BASH_REMATCH[3]}"
            H="${BASH_REMATCH[4]}"
            MONITOR="${FOCUSED_MON:-$(echo "$MONITORS" | head -n 1)}"
            TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"
        fi

        if [ -f "$TARGET_IMG" ] && [ -n "$W" ] && [ -n "$H" ]; then
            MON_SCALE=$(echo "$MONITORS_JSON" | jq -r ".[] | select(.name == \"$MONITOR\") | .scale" 2>/dev/null || echo 1)
            [ -z "$MON_SCALE" ] || [ "$MON_SCALE" = "null" ] && MON_SCALE=1

            X=$(awk "BEGIN {printf \"%.0f\", $X * $MON_SCALE}")
            Y=$(awk "BEGIN {printf \"%.0f\", $Y * $MON_SCALE}")
            W=$(awk "BEGIN {printf \"%.0f\", $W * $MON_SCALE}")
            H=$(awk "BEGIN {printf \"%.0f\", $H * $MON_SCALE}")

            magick "$TARGET_IMG" -crop "${W}x${H}+${X}+${Y}" +repage "$FILE"
        fi
    elif command -v slurp >/dev/null 2>&1; then
        # Fallback universal Wayland sin qs-slurp ni magick
        GEO=$(slurp 2>/dev/null || true)
        [ -z "$GEO" ] && exit 0
        grim -g "$GEO" "$FILE"
    else
        echo "ERROR: No se encontró qs-slurp/magick ni slurp para captura de área." >&2
        exit 1
    fi

    if [ -f "$FILE" ]; then
        command -v wl-copy >/dev/null 2>&1 && wl-copy -t image/png < "$FILE"
        TITLE=$(qs_t "applets.screenshot.area_title")
        BODY=$(qs_t "applets.screenshot.area_body")
        notify_saved "$FILE" "${TITLE:-Captura de área}" "${BODY:-Imagen guardada en el portapapeles}"
    fi
    exit 0
fi

# ── Modo pantalla completa ──────────────────────────────────────────────────
TITLE=$(qs_t "applets.screenshot.saved_title")
BODY=$(qs_t "applets.screenshot.saved_body")
MON_COUNT=$(echo "$MONITORS" | wc -w)

if [ "$MON_COUNT" -le 1 ] || [ -z "$MONITORS" ]; then
    FILE="$SCREENSHOT_DIR/${DATE_STR}.png"
    if grim "$FILE"; then
        command -v wl-copy >/dev/null 2>&1 && wl-copy -t image/png < "$FILE"
        notify_saved "$FILE" "${TITLE:-Captura guardada}" "${BODY:-Imagen guardada en el portapapeles y disco}"
    fi
else
    for mon in $MONITORS; do
        grim -o "$mon" "$SCREENSHOT_DIR/${DATE_STR}-${mon}.png" &
    done
    wait

    [ -z "$FOCUSED_MON" ] && FOCUSED_MON=$(echo "$MONITORS" | head -n 1)
    FOCUSED_FILE="$SCREENSHOT_DIR/${DATE_STR}-${FOCUSED_MON}.png"

    if [ -f "$FOCUSED_FILE" ]; then
        command -v wl-copy >/dev/null 2>&1 && wl-copy -t image/png < "$FOCUSED_FILE"
        notify_saved "$FOCUSED_FILE" "${TITLE:-Captura guardada}" "${BODY:-Imágenes de $MON_COUNT monitores guardadas. Pantalla actual copiada al portapapeles.}"
    fi
fi
