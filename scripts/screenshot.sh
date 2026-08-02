#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh 2>/dev/null

SCREENSHOT_DIR="$HOME/Imágenes/Capturas de pantalla"
mkdir -p "$SCREENSHOT_DIR"
FILE="$SCREENSHOT_DIR/$(date +'%d-%m-%Y_%H:%M:%S').png"

APP=$(qs_t "applets.screenshot.app_name")
TITLE=$(qs_t "applets.screenshot.saved_title")
BODY=$(qs_t "applets.screenshot.saved_body")

if grim "$FILE" && wl-copy -t image/png < "$FILE"; then
    (
        ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura guardada}" "${BODY:-Imagen guardada en el portapapeles y disco}" \
            -i "$FILE" \
            -t 5000 \
            --action="open=Abrir archivo")
        case "$ACTION" in
            "open") xdg-open "$FILE" &>/dev/null & ;;
        esac
    ) &
fi


