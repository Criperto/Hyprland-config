#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh

FILE=~/Imágenes/Capturas\ de\ pantalla/$(date +'%d-%m-%Y_%H:%M:%S').png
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

show_in_file_manager() {
    local target_file="$1"
    [ -f "$target_file" ] || return 1
    local abs_path
    abs_path="$(realpath "$target_file")"
    
    # 1. Estándar DBus org.freedesktop.FileManager1 (Nautilus, Dolphin, Thunar, PCManFM-Qt, Nemo)
    if dbus-send --session --dest=org.freedesktop.FileManager1 /org/freedesktop/FileManager1 \
        org.freedesktop.FileManager1.ShowItems array:string:"file://$abs_path" string:"" &>/dev/null; then
        return 0
    fi

    # 2. Fallbacks CLI para exploradores específicos
    local fm
    fm="$(xdg-mime query default inode/directory 2>/dev/null)"
    case "$fm" in
        *nautilus*) nautilus --select "$abs_path" &>/dev/null & return 0 ;;
        *dolphin*)  dolphin --select "$abs_path" &>/dev/null & return 0 ;;
        *nemo*)     nemo --select "$abs_path" &>/dev/null & return 0 ;;
        *thunar*)   thunar "$abs_path" &>/dev/null & return 0 ;;
        *pcmanfm*)  pcmanfm-qt "$abs_path" &>/dev/null & return 0 ;;
    esac

    # 3. Último fallback: abrir directorio contenedor
    xdg-open "$(dirname "$abs_path")" &>/dev/null &
}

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
            --action="open=Abrir ubicación" \
            --action="view=Abrir archivo")
        case "$ACTION" in
            "open") show_in_file_manager "$FILE" ;;
            "view") xdg-open "$FILE" &>/dev/null & ;;
        esac
    ) &
fi

