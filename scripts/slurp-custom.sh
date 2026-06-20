#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh

FILE=~/Imágenes/Capturas\ de\ pantalla/$(date +'%d-%m-%Y_%H:%M:%S').png

# Crear el directorio de capturas si no existe
mkdir -p "$(dirname "$FILE")"

# Ejecutar el selector QML de Quickshell indicando la ruta del archivo de salida
SELECTION=$(SLURP_OUTPUT_FILE="$FILE" ~/.config/quickshell/scripts/qs-slurp)

# Si la selección fue cancelada o el archivo no se generó
if [ -z "$SELECTION" ] || [ ! -f "$FILE" ]; then
    exit 0
fi

# Copiar la captura de pantalla guardada al portapapeles como imagen
wl-copy -t image/png < "$FILE"

APP=$(qs_t "applets.screenshot.app_name")
TITLE=$(qs_t "applets.screenshot.area_title")
BODY=$(qs_t "applets.screenshot.area_body")
notify-send -a "$APP" "$TITLE" "$BODY" -t 3000
