#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh

FILE="$HOME/Imágenes/Capturas de pantalla/$(date +'%d-%m-%Y_%H:%M:%S').png"
TEMP_SCREENSHOT="${XDG_RUNTIME_DIR:-/run/user/1000}/qs_screengrab.png"

# Asegurar la limpieza del archivo temporal de la RAM al salir
cleanup() {
    rm -f "$TEMP_SCREENSHOT"
}
trap cleanup EXIT INT TERM

# Capturar el frame exacto de forma instantánea antes de abrir la UI
grim "$TEMP_SCREENSHOT"

# Ejecutar el selector QML de Quickshell (solo retorna coordenadas stdout)
SELECTION=$(~/.config/quickshell/scripts/qs-slurp)

# Si se cancela la selección, salir
[ -z "$SELECTION" ] && exit 0

# Crear el directorio de destino
mkdir -p "$(dirname "$FILE")"

# Parsear las coordenadas SELECTION (formato: X,Y WxH)
if [[ "$SELECTION" =~ ^([0-9]+),([0-9]+)[[:space:]]+([0-9]+)x([0-9]+)$ ]]; then
    X="${BASH_REMATCH[1]}"
    Y="${BASH_REMATCH[2]}"
    W="${BASH_REMATCH[3]}"
    H="${BASH_REMATCH[4]}"
    
    # Obtener el offset mínimo de los monitores para corregir las coordenadas del recorte de la imagen
    MIN_X=$(hyprctl monitors -j | jq '[.[] | .x] | min' 2>/dev/null || echo 0)
    MIN_Y=$(hyprctl monitors -j | jq '[.[] | .y] | min' 2>/dev/null || echo 0)
    [ -z "$MIN_X" ] || [ "$MIN_X" = "null" ] && MIN_X=0
    [ -z "$MIN_Y" ] || [ "$MIN_Y" = "null" ] && MIN_Y=0

    X=$(( X - MIN_X ))
    Y=$(( Y - MIN_Y ))

    # Recortar la captura original guardada en RAM y guardarla en la ruta final
    magick "$TEMP_SCREENSHOT" -crop "${W}x${H}+${X}+${Y}" +repage "$FILE"
fi

# Si la captura final se creó con éxito, copiar al portapapeles y notificar
if [ -f "$FILE" ]; then
    wl-copy -t image/png < "$FILE"
    
    APP=$(qs_t "applets.screenshot.app_name")
    TITLE=$(qs_t "applets.screenshot.area_title")
    BODY=$(qs_t "applets.screenshot.area_body")
    (
        ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura de área}" "${BODY:-Imagen guardada en el portapapeles}" \
            -i "$FILE" \
            -t 5000 \
            --action="default=Abrir archivo")
        ACTION=$(echo "$ACTION" | tr -d '[:space:]')
        case "$ACTION" in
            "default"|"0") xdg-open "$FILE" &>/dev/null ;;
        esac
    ) &
fi


