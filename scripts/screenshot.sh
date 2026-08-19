#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh 2>/dev/null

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

if [ "$MON_COUNT" -le 1 ] || [ -z "$MONITORS" ]; then
    # Un solo monitor o fallback
    FILE="$SCREENSHOT_DIR/${DATE_STR}.png"
    if grim "$FILE" && wl-copy -t image/png < "$FILE"; then
        (
            ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura guardada}" "${BODY:-Imagen guardada en el portapapeles y disco}" \
                -i "$HOME/.config/quickshell/icons/photo.svg" \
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
            ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura guardada}" "${BODY:-Imágenes de $MON_COUNT monitores guardadas. Pantalla actual copiada al portapapeles.}" \
                -i "$HOME/.config/quickshell/icons/photo.svg" \
                -t 5000 \
                --action="default=Abrir archivo")
            ACTION=$(echo "$ACTION" | tr -d '[:space:]')
            case "$ACTION" in
                "default"|"0") xdg-open "$FOCUSED_FILE" &>/dev/null ;;
            esac
        ) &
    fi
fi
