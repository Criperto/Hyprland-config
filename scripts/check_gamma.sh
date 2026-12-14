#!/usr/bin/env bash

CONF_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprsunset.conf"

if [ -f "$CONF_FILE" ]; then
    # Usar awk para revisar los valores de gamma.
    # Si algún valor es menor a 0.20 (20%), lo corrige a 1.00 (100%).
    temp_file=$(mktemp "${CONF_FILE}.XXXXXX")
    awk '
    /gamma[[:space:]]*=[[:space:]]*[0-9.]+/ {
        match($0, /[0-9.]+/)
        val = substr($0, RSTART, RLENGTH)
        if (val < 0.20) {
            sub(/[0-9.]+/, "1.00")
        }
    }
    { print }
    ' "$CONF_FILE" > "$temp_file"
    
    # Reemplazar sólo si hubo cambios
    if ! cmp -s "$CONF_FILE" "$temp_file"; then
        mv "$temp_file" "$CONF_FILE"
    else
        rm -f "$temp_file"
    fi
fi
