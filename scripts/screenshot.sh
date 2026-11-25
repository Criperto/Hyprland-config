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
            echo "  -a, --area        Abre selector de región/ventana (qs-slurp)"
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
printf -v DATE_STR '%(%d-%m-%Y_%H:%M:%S)T' -1

_I18N_LOADED=0
_load_i18n() {
    [ "$_I18N_LOADED" -eq 1 ] && return 0
    _I18N_LOADED=1
    local i18n_script="$XDG_CFG/quickshell/CripertoShell/scripts/i18n.sh"
    if [ -f "$i18n_script" ]; then
        # shellcheck disable=SC1090
        source "$i18n_script" 2>/dev/null || true
    fi
    if ! declare -f qs_t >/dev/null 2>&1; then
        qs_t() { :; }
    fi
}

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

# Obtener JSON normalizado de monitores: [{name, x, y, scale, focused, hardwareCursorsInUse?}]
# Primario: Hyprland; fallbacks: wlr-randr, swaymsg, niri.
_query_monitors_json() {
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
        local out
        out=$(hyprctl monitors -j 2>/dev/null || true)
        if [ -n "$out" ] && [ "${out:0:1}" = "[" ]; then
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

# ── Cursor por hardware temporal ───────────────────────────────────────────
# Con cursor por software (cursor:no_hardware_cursors = 1) Hyprland
# compone el cursor en el framebuffer y grim lo incrusta en la captura.
# Se fuerza cursor por hardware solo durante grim y se restaura directo sin reload.
_CURSOR_RELOAD_PENDING=0
_CURSOR_ORIG_NHC=""
_CURSOR_RESTORE_PID=""

_cursor_supported() {
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1
}

_cursor_hardware_active() {
    hyprctl monitors -j 2>/dev/null | jq -e 'length > 0 and (map(.hardwareCursorsInUse) | all)' >/dev/null 2>&1
}

_cursor_force_hardware() {
    _CURSOR_RELOAD_PENDING=0
    _CURSOR_ORIG_NHC=""
    _cursor_supported || return 0
    [ "${ALL_HW_CURSORS:-0}" = "1" ] && return 0
    command -v jq >/dev/null 2>&1 || return 0

    local opt_json
    opt_json=$(hyprctl getoption cursor:no_hardware_cursors -j 2>/dev/null || true)
    if [[ "$opt_json" =~ \"int\"[[:space:]]*:[[:space:]]*([0-9]+) ]]; then
        _CURSOR_ORIG_NHC="${BASH_REMATCH[1]}"
        if [ "$_CURSOR_ORIG_NHC" = "0" ]; then
            _CURSOR_ORIG_NHC=""
            return 0
        fi
    fi

    hyprctl eval 'hl.config({ cursor = { no_hardware_cursors = 0 } })' >/dev/null 2>&1 || return 0
    _CURSOR_RELOAD_PENDING=1

    local i
    for i in $(seq 1 12); do
        _cursor_hardware_active && return 0
        sleep 0.005
    done
}

_cursor_restore_now() {
    if [ -n "${_CURSOR_ORIG_NHC:-}" ]; then
        hyprctl eval "hl.config({ cursor = { no_hardware_cursors = ${_CURSOR_ORIG_NHC} } })" >/dev/null 2>&1 || \
            hyprctl reload config-only >/dev/null 2>&1 || hyprctl reload >/dev/null 2>&1 || true
    else
        hyprctl reload config-only >/dev/null 2>&1 || hyprctl reload >/dev/null 2>&1 || true
    fi
}

_cursor_restore() {
    if [ -n "${_CURSOR_RESTORE_PID:-}" ]; then
        wait "$_CURSOR_RESTORE_PID" 2>/dev/null || true
        _CURSOR_RESTORE_PID=""
    fi
    [ "${_CURSOR_RELOAD_PENDING:-0}" -eq 1 ] || return 0
    _CURSOR_RELOAD_PENDING=0
    _cursor_supported || return 0
    _cursor_restore_now
}

_cursor_restore_async() {
    [ "${_CURSOR_RELOAD_PENDING:-0}" -eq 1 ] || return 0
    _CURSOR_RELOAD_PENDING=0
    _cursor_supported || return 0
    _cursor_restore_now &
    _CURSOR_RESTORE_PID=$!
}

# Obtener o cachear ícono teñido con color1 de la paleta (con fallback estándar)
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
    local display_path="$target_file"
    case "$display_path" in
        "$HOME"/*) display_path="~/${display_path#"$HOME"/}" ;;
    esac
    if [[ "$body" == *"%1"* ]]; then
        body="${body//%1/$display_path}"
    else
        body="$body ($display_path)"
    fi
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

MONITORS_JSON=$(_query_monitors_json)
IFS=$'\t' read -r MONITORS_CSV FOCUSED_MON ALL_HW_CURSORS < <(
    printf '%s' "$MONITORS_JSON" | jq -r '
        if type == "array" and length > 0 then
            [
                ([.[].name] | join(",")),
                (([.[] | select(.focused) | .name] | .[0]) // .[0].name // ""),
                (if ([.[] | .hardwareCursorsInUse == true] | all) then "1" else "0" end)
            ] | @tsv
        else
            ["", "", "0"] | @tsv
        end
    ' 2>/dev/null || printf '\t\t0\n'
)
MONITORS="${MONITORS_CSV//,/$'\n'}"

if [ "$MODE" = "area" ]; then
    RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    QS_SLURP="$XDG_CFG/quickshell/CripertoShell/scripts/qs-slurp"

    if [ -x "$QS_SLURP" ] && command -v magick >/dev/null 2>&1 && [ -n "$MONITORS" ]; then
        cleanup_area() {
            for mon in $MONITORS; do
                rm -f "$RUNTIME_DIR/qs_screengrab_${mon}.png"
            done
            rm -f "$RUNTIME_DIR/qs_screengrab.png"
        }
        trap 'cleanup_area; _cursor_restore' EXIT INT TERM

        _cursor_force_hardware
        for mon in $MONITORS; do
            grim -l 0 -o "$mon" "$RUNTIME_DIR/qs_screengrab_${mon}.png" &
        done
        wait
        _cursor_restore_async

        SELECTION=$(QS_SLURP_MONITORS="$MONITORS" "$QS_SLURP")
        [ -z "$SELECTION" ] && exit 0

        TARGET_IMG=""
        MONITOR=""
        X="" Y="" W="" H=""
        NEED_MON_OFFSET=0

        # Caso 1: Arrastre manual en monitor específico: "HDMI-A-1 100,200 400x300"
        if [[ "$SELECTION" =~ ^([a-zA-Z0-9_.-]+)[[:space:]]+([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
            MONITOR="${BASH_REMATCH[1]}"
            X="${BASH_REMATCH[2]}"
            Y="${BASH_REMATCH[3]}"
            W="${BASH_REMATCH[4]}"
            H="${BASH_REMATCH[5]}"
            TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"

        # Caso 2: Clic en ventana activa: "WIN:HDMI-A-1 100,200 400x300" o "WIN: 100,200 400x300"
        elif [[ "$SELECTION" =~ ^WIN:([a-zA-Z0-9_.-]*)[[:space:]]*([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
            MONITOR="${BASH_REMATCH[1]}"
            X="${BASH_REMATCH[2]}"
            Y="${BASH_REMATCH[3]}"
            W="${BASH_REMATCH[4]}"
            H="${BASH_REMATCH[5]}"
            [ -z "$MONITOR" ] && MONITOR="$FOCUSED_MON"
            [ -z "$MONITOR" ] && MONITOR=$(printf '%s\n' "$MONITORS" | head -n 1)
            TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"
            NEED_MON_OFFSET=1

        # Caso 3: Fallback antiguo: "100,200 400x300"
        elif [[ "$SELECTION" =~ ^([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
            X="${BASH_REMATCH[1]}"
            Y="${BASH_REMATCH[2]}"
            W="${BASH_REMATCH[3]}"
            H="${BASH_REMATCH[4]}"
            MONITOR="${FOCUSED_MON:-$(printf '%s\n' "$MONITORS" | head -n 1)}"
            TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"
        fi

        if [ -f "$TARGET_IMG" ] && [ -n "$W" ] && [ -n "$H" ]; then
            IFS=$'\t' read -r MON_X MON_Y MON_SCALE < <(
                printf '%s' "$MONITORS_JSON" | jq -r --arg m "$MONITOR" '
                    ([.[] | select(.name == $m)] | .[0]) as $mon |
                    [($mon.x // 0), ($mon.y // 0), ($mon.scale // 1)] | @tsv
                ' 2>/dev/null || printf '0\t0\t1\n'
            )
            [ -z "$MON_X" ] || [ "$MON_X" = "null" ] && MON_X=0
            [ -z "$MON_Y" ] || [ "$MON_Y" = "null" ] && MON_Y=0
            [ -z "$MON_SCALE" ] || [ "$MON_SCALE" = "null" ] && MON_SCALE=1

            if [ "$NEED_MON_OFFSET" -eq 1 ]; then
                X=$(( X - MON_X ))
                Y=$(( Y - MON_Y ))
            fi

            if [ "$MON_SCALE" != "1" ] && [ "$MON_SCALE" != "1.0" ] && [ "$MON_SCALE" != "1.00" ]; then
                X=$(awk "BEGIN {printf \"%.0f\", $X * $MON_SCALE}")
                Y=$(awk "BEGIN {printf \"%.0f\", $Y * $MON_SCALE}")
                W=$(awk "BEGIN {printf \"%.0f\", $W * $MON_SCALE}")
                H=$(awk "BEGIN {printf \"%.0f\", $H * $MON_SCALE}")
            fi

            SCREENSHOT_DIR=$(_resolve_screenshot_dir)
            mkdir -p "$SCREENSHOT_DIR"
            FILE="$SCREENSHOT_DIR/${DATE_STR}.png"
            magick "$TARGET_IMG" -crop "${W}x${H}+${X}+${Y}" +repage "$FILE"
        fi
    else
        echo "ERROR: No se encontró qs-slurp o magick para captura de área." >&2
        exit 1
    fi

    if [ -n "${FILE:-}" ] && [ -f "$FILE" ]; then
        command -v wl-copy >/dev/null 2>&1 && wl-copy -t image/png < "$FILE"
        _load_i18n
        TITLE=$(qs_t "applets.screenshot.area_title")
        BODY=$(qs_t "applets.screenshot.area_body")
        notify_saved "$FILE" "${TITLE:-Captura de área}" "${BODY:-Selección guardada en %1}"
    fi
    exit 0
fi

# ── Modo pantalla completa ──────────────────────────────────────────────────
trap '_cursor_restore' EXIT INT TERM
SCREENSHOT_DIR=$(_resolve_screenshot_dir)
mkdir -p "$SCREENSHOT_DIR"
_load_i18n
TITLE=$(qs_t "applets.screenshot.saved_title")
BODY=$(qs_t "applets.screenshot.saved_body")
MON_COUNT=$(wc -w <<< "$MONITORS")

if [ "$MON_COUNT" -le 1 ] || [ -z "$MONITORS" ]; then
    FILE="$SCREENSHOT_DIR/${DATE_STR}.png"
    _cursor_force_hardware
    if grim "$FILE"; then
        _cursor_restore_async
        command -v wl-copy >/dev/null 2>&1 && wl-copy -t image/png < "$FILE"
        notify_saved "$FILE" "${TITLE:-Captura guardada}" "${BODY:-Captura de pantalla guardada en %1}"
    fi
    _cursor_restore
else
    _cursor_force_hardware
    for mon in $MONITORS; do
        grim -o "$mon" "$SCREENSHOT_DIR/${DATE_STR}-${mon}.png" &
    done
    wait
    _cursor_restore_async

    [ -z "$FOCUSED_MON" ] && FOCUSED_MON=$(printf '%s\n' "$MONITORS" | head -n 1)
    FOCUSED_FILE="$SCREENSHOT_DIR/${DATE_STR}-${FOCUSED_MON}.png"

    if [ -f "$FOCUSED_FILE" ]; then
        command -v wl-copy >/dev/null 2>&1 && wl-copy -t image/png < "$FOCUSED_FILE"
        notify_saved "$FOCUSED_FILE" "${TITLE:-Captura guardada}" "${BODY:-Captura de pantalla guardada en %1}"
    fi
    _cursor_restore
fi
