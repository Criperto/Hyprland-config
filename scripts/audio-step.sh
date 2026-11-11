#!/bin/sh
# audio-step.sh — ajusta volumen del sink default usando scrollStep de audio.conf
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/cripertoshell/audio.conf"
STEP=$(grep -E '^scrollStep' "$CONF" 2>/dev/null | head -1 | sed 's/.*=//; s/[^0-9]//g')
[ -z "$STEP" ] && STEP=5
UNMUTE=$(grep -E '^unmuteOnVolumeChange' "$CONF" 2>/dev/null | head -1 | sed 's/.*=//; s/ //g')

case "$1" in
    up)
        [ "$UNMUTE" = "true" ] && wpctl set-mute @DEFAULT_AUDIO_SINK@ 0
        wpctl set-volume -l 1.00 @DEFAULT_AUDIO_SINK@ "${STEP}%+"
        ;;
    down)
        wpctl set-volume @DEFAULT_AUDIO_SINK@ "${STEP}%-"
        ;;
esac
