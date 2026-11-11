#!/bin/bash
export QS_CONFIG_NAME="${QS_CONFIG_NAME:-CripertoShell}"
export QML_IMPORT_PATH="${HOME}/.config/quickshell:${HOME}/.config${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
source ~/.config/quickshell/CripertoShell/scripts/i18n.sh 2>/dev/null

FILE="$HOME/Imágenes/Capturas de pantalla/$(date +'%d-%m-%Y_%H:%M:%S').png"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

MONITORS=$(hyprctl monitors -j 2>/dev/null | jq -r '.[].name' 2>/dev/null)

# Asegurar la limpieza de los archivos temporales de la RAM al salir
cleanup() {
    for mon in $MONITORS; do
        rm -f "$RUNTIME_DIR/qs_screengrab_${mon}.png"
    done
    rm -f "$RUNTIME_DIR/qs_screengrab.png"
}
trap cleanup EXIT INT TERM

# Capturar cada monitor en paralelo de forma instantánea antes de abrir la UI
for mon in $MONITORS; do
    grim -o "$mon" "$RUNTIME_DIR/qs_screengrab_${mon}.png" &
done
wait

# Ejecutar el selector QML de Quickshell (retorna monitor y coordenadas stdout)
SELECTION=$(~/.config/quickshell/CripertoShell/scripts/qs-slurp)

# Si se cancela la selección, salir
[ -z "$SELECTION" ] && exit 0

# Crear el directorio de destino
mkdir -p "$(dirname "$FILE")"

TARGET_IMG=""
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
    [ -z "$MONITOR" ] && MONITOR=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name' 2>/dev/null)
    TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"
    
    # Restar el offset del monitor a las coordenadas absolutas de la ventana
    MON_X=$(hyprctl monitors -j | jq -r ".[] | select(.name == \"$MONITOR\") | .x" 2>/dev/null || echo 0)
    MON_Y=$(hyprctl monitors -j | jq -r ".[] | select(.name == \"$MONITOR\") | .y" 2>/dev/null || echo 0)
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
    MONITOR=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name' 2>/dev/null)
    TARGET_IMG="$RUNTIME_DIR/qs_screengrab_${MONITOR}.png"
fi

if [ -f "$TARGET_IMG" ] && [ -n "$W" ] && [ -n "$H" ]; then
    # Obtener la escala del monitor para convertir coordenadas lógicas a píxeles físicos
    MON_SCALE=$(hyprctl monitors -j 2>/dev/null | jq -r ".[] | select(.name == \"$MONITOR\") | .scale" 2>/dev/null || echo 1)
    [ -z "$MON_SCALE" ] || [ "$MON_SCALE" = "null" ] && MON_SCALE=1

    # Escalar coordenadas y dimensiones al tamaño físico real del frame
    X=$(awk "BEGIN {printf \"%.0f\", $X * $MON_SCALE}")
    Y=$(awk "BEGIN {printf \"%.0f\", $Y * $MON_SCALE}")
    W=$(awk "BEGIN {printf \"%.0f\", $W * $MON_SCALE}")
    H=$(awk "BEGIN {printf \"%.0f\", $H * $MON_SCALE}")

    # Recortar la captura del monitor específico guardada en RAM y guardarla en la ruta final
    magick "$TARGET_IMG" -crop "${W}x${H}+${X}+${Y}" +repage "$FILE"
fi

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

# Si la captura final se creó con éxito, copiar al portapapeles y notificar
if [ -f "$FILE" ]; then
    wl-copy -t image/png < "$FILE"
    
    APP=$(qs_t "applets.screenshot.app_name")
    TITLE=$(qs_t "applets.screenshot.area_title")
    BODY=$(qs_t "applets.screenshot.area_body")
    (
        NOTIF_ICON=$(get_tinted_icon "photo.svg")
        ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura de área}" "${BODY:-Imagen guardada en el portapapeles}" \
            -i "$NOTIF_ICON" \
            -t 5000 \
            --action="default=Abrir archivo")
        ACTION=$(echo "$ACTION" | tr -d '[:space:]')
        case "$ACTION" in
            "default"|"0") xdg-open "$FILE" &>/dev/null ;;
        esac
    ) &
fi
