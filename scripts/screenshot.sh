#!/bin/bash
source ~/.config/quickshell/CripertoShell/scripts/i18n.sh 2>/dev/null

SCREENSHOT_DIR="$HOME/Imágenes/Capturas de pantalla"
mkdir -p "$SCREENSHOT_DIR"

DATE_STR=$(date +'%d-%m-%Y_%H:%M:%S')

APP=$(qs_t "applets.screenshot.app_name")
TITLE=$(qs_t "applets.screenshot.saved_title")
BODY=$(qs_t "applets.screenshot.saved_body")

# Obtener lista de monitores y el enfocado
MONITORS=$(hyprctl monitors -j 2>/dev/null | jq -r '.[].name' 2>/dev/null)
FOCUSED_MON=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' 2>/dev/null)
MON_COUNT=$(echo "$MONITORS" | wc -w)

# Función para obtener o cachear el ícono teñido con color1 de Pywal
get_tinted_icon() {
    local icon_name="$1"
    local base_svg="$HOME/.config/quickshell/CripertoShell/icons/$icon_name"
    local runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    local color
    color=$(jq -r '.colors.color1' "$HOME/.cache/wal/colors.json" 2>/dev/null)
    [ -z "$color" ] || [ "$color" = "null" ] && color="#ffffff"
    local hex="${color#\#}"
    local target_svg="$runtime_dir/notif_${hex}_${icon_name}"
    if [ ! -f "$target_svg" ]; then
        sed "s/fill=\"[^\"]*\"/fill=\"$color\"/g" "$base_svg" > "$target_svg" 2>/dev/null
    fi
    echo "$target_svg"
}

if [ "$MON_COUNT" -le 1 ] || [ -z "$MONITORS" ]; then
    # Un solo monitor o fallback
    FILE="$SCREENSHOT_DIR/${DATE_STR}.png"
    if grim "$FILE" && wl-copy -t image/png < "$FILE"; then
        (
            NOTIF_ICON=$(get_tinted_icon "photo.svg")
            ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura guardada}" "${BODY:-Imagen guardada en el portapapeles y disco}" \
                -i "$NOTIF_ICON" \
                -t 5000 \
                --action="default=Abrir archivo")
            ACTION=$(echo "$ACTION" | tr -d '[:space:]')
            case "$ACTION" in
                "default"|"0") xdg-open "$FILE" &>/dev/null ;;
            esac
        ) &
    fi
else
    # Múltiples monitores: capturar cada monitor en paralelo
    for mon in $MONITORS; do
        grim -o "$mon" "$SCREENSHOT_DIR/${DATE_STR}-${mon}.png" &
    done
    wait

    # Determinar archivo del monitor enfocado para el portapapeles y la notificación
    [ -z "$FOCUSED_MON" ] && FOCUSED_MON=$(echo "$MONITORS" | head -n 1)
    FOCUSED_FILE="$SCREENSHOT_DIR/${DATE_STR}-${FOCUSED_MON}.png"

    if [ -f "$FOCUSED_FILE" ]; then
        wl-copy -t image/png < "$FOCUSED_FILE"
        (
            NOTIF_ICON=$(get_tinted_icon "photo.svg")
            ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura guardada}" "${BODY:-Imágenes de $MON_COUNT monitores guardadas. Pantalla actual copiada al portapapeles.}" \
                -i "$NOTIF_ICON" \
                -t 5000 \
                --action="default=Abrir archivo")
            ACTION=$(echo "$ACTION" | tr -d '[:space:]')
            case "$ACTION" in
                "default"|"0") xdg-open "$FOCUSED_FILE" &>/dev/null ;;
            esac
        ) &
    fi
fi
