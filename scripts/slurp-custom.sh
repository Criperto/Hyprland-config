
#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh
source ~/.cache/wal/colors.sh

bg="${color0//#/}75"
border="${color4//#/}ff"

cleanup() {
    if [ -n "$FREEZE_PID" ]; then
        kill "$FREEZE_PID" 2>/dev/null
        wait "$FREEZE_PID" 2>/dev/null
    fi
}
trap cleanup EXIT INT TERM

wayfreeze --hide-cursor &
FREEZE_PID=$!
sleep 0.1  # Tiempo para que tome la pantalla

SELECTION=$(slurp -b "$bg" -c "$border" -w 3)
sleep 0.2  # Esperar que el compositor quite el overlay de slurp

[ -z "$SELECTION" ] && exit 0

FILE=~/Imágenes/Capturas\ de\ pantalla/$(date +'%d-%m-%Y_%H:%M:%S').png
grim -g "$SELECTION" - | tee "$FILE" | wl-copy

APP=$(qs_t "applets.screenshot.app_name")
TITLE=$(qs_t "applets.screenshot.area_title")
BODY=$(qs_t "applets.screenshot.area_body")
notify-send -a "$APP" "$TITLE" "$BODY" -t 3000
