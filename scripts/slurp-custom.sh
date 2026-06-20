
#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh

# Ejecutar el selector QML de Quickshell
SELECTION=$(~/.config/quickshell/scripts/qs-slurp)

[ -z "$SELECTION" ] && exit 0

# Esperar a que el compositor destruya la ventana de Quickshell y quite el overlay
sleep 0.2

FILE=~/Imágenes/Capturas\ de\ pantalla/$(date +'%d-%m-%Y_%H:%M:%S').png
grim -g "$SELECTION" - | tee "$FILE" | wl-copy

APP=$(qs_t "applets.screenshot.app_name")
TITLE=$(qs_t "applets.screenshot.area_title")
BODY=$(qs_t "applets.screenshot.area_body")
notify-send -a "$APP" "$TITLE" "$BODY" -t 3000
