#!/bin/bash
source ~/.config/quickshell/scripts/i18n.sh

APP=$(qs_t "applets.screenshot.app_name")
TITLE=$(qs_t "applets.screenshot.saved_title")
BODY=$(qs_t "applets.screenshot.saved_body")

grim - | tee ~/Imágenes/Capturas\ de\ pantalla/$(date +'%d-%m-%Y_%H:%M:%S').png | wl-copy \
  && notify-send -a "$APP" "$TITLE" "$BODY" -t 3000
