COLOR=$(sed -n '3p' ~/.cache/wal/colors)
RAZER_HEX=$(python -c "
import colorsys
c = '${COLOR}'.lstrip('#')
r, g, b = (int(c[i:i+2], 16)/255 for i in (0, 2, 4))
h, _, _ = colorsys.rgb_to_hsv(r, g, b)
r, g, b = colorsys.hsv_to_rgb(h, 1.0, 1.0)
print(f'{int(r*255):02X}{int(g*255):02X}{int(b*255):02X}')
")
info "razer hex: $RAZER_HEX (hue de $COLOR)"
razer-cli -c "$RAZER_HEX" >/dev/null 2>&1 || info "razer-cli falló (skip)"
