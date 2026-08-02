#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh 2>/dev/null

SCREENSHOT_DIR="$HOME/Imágenes/Capturas de pantalla"
mkdir -p "$SCREENSHOT_DIR"
FILE="$SCREENSHOT_DIR/$(date +'%d-%m-%Y_%H:%M:%S').png"

APP=$(qs_t "applets.screenshot.app_name")
TITLE=$(qs_t "applets.screenshot.saved_title")
BODY=$(qs_t "applets.screenshot.saved_body")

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

if grim "$FILE" && wl-copy -t image/png < "$FILE"; then
    (
        ACTION=$(notify-send -a "${APP:-Captura}" "${TITLE:-Captura guardada}" "${BODY:-Imagen guardada en el portapapeles y disco}" \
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

