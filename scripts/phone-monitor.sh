#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# phone-monitor.sh — Segundo monitor virtual para Celular / Tablet en Hyprland
# ─────────────────────────────────────────────────────────────────────────────
# Uso:
#   ~/.config/hypr/scripts/phone-monitor.sh                      # Iniciar o reiniciar monitor
#   ~/.config/hypr/scripts/phone-monitor.sh 1920x1080 1.25       # Custom escala
#   ~/.config/hypr/scripts/phone-monitor.sh 1920x1080 1.5 0x0    # Custom posición
#   ~/.config/hypr/scripts/phone-monitor.sh --help               # Ver ayuda detallada y ejemplos
#   ~/.config/hypr/scripts/phone-monitor.sh --stop               # Detener monitor activo
# ─────────────────────────────────────────────────────────────────────────────

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_NAME="HEADLESS-1"
PORT=5900
RES="${1:-1920x1080}"
SCALE="${2:-1.5}"
POS="${3:-210x1050}"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
PID_FILE="$RUNTIME_DIR/phone-monitor.pid"

# ── Función para detener instancias previas de forma limpia ───────────────────
stop_existing() {
    local silent="${1:-false}"
    [[ "$silent" != "true" ]] && echo "Deteniendo instancias previas del monitor virtual..."

    # 1. Terminar proceso Python si está registrado en el PID file
    if [[ -f "$PID_FILE" ]]; then
        local pid
        pid=$(cat "$PID_FILE" 2>/dev/null || true)
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill -15 "$pid" 2>/dev/null || true
            for _ in {1..15}; do
                kill -0 "$pid" 2>/dev/null || break
                sleep 0.1
            done
            kill -9 "$pid" 2>/dev/null || true
        fi
        rm -f "$PID_FILE" 2>/dev/null || true
    fi

    # 2. Asegurar que no queden procesos huérfanos de phone-monitor.py o wayvnc
    pkill -15 -f "phone-monitor.py" 2>/dev/null || true
    pkill -9 -f "wayvnc" 2>/dev/null || true
    killall -9 wayvnc 2>/dev/null || true
    rm -f "$RUNTIME_DIR/wayvncctl" "/tmp/wayvncctl" 2>/dev/null || true

    # 3. Remover cualquier monitor virtual/headless residual en Hyprland
    if command -v hyprctl >/dev/null 2>&1; then
        for m in $(hyprctl monitors -j 2>/dev/null | grep -oP '(?<="name": ")[^"]*' | grep -E '^(HEADLESS|VIRTUAL)' || true); do
            hyprctl output remove "$m" >/dev/null 2>&1 || true
        done
        hyprctl output remove "$OUTPUT_NAME" >/dev/null 2>&1 || true
    fi

    # 4. Limpiar túnel ADB si existía
    if command -v adb >/dev/null 2>&1; then
        timeout 1s adb reverse --remove tcp:"$PORT" >/dev/null 2>&1 || true
    fi

    # 5. Limpiar cualquier mención de HEADLESS/VIRTUAL en monitors.lua y workspaces.lua
    local hypr_dir="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
    if [[ -f "$hypr_dir/workspaces.lua" ]]; then
        sed -i '/HEADLESS\|VIRTUAL/d' "$hypr_dir/workspaces.lua" 2>/dev/null || true
    fi
    if [[ -f "$hypr_dir/monitors.lua" ]]; then
        python3 -c '
import re, os
mon_file = os.path.expanduser("~/.config/hypr/monitors.lua")
if os.path.isfile(mon_file):
    with open(mon_file, "r", encoding="utf-8") as f:
        content = f.read()
    pattern = re.compile(r"\bhl\.monitor\s*\(\s*\{[\s\S]*?\}\s*\)\s*", re.DOTALL)
    cleaned = pattern.sub(
        lambda m: "" if ("HEADLESS" in m.group(0) or "VIRTUAL" in m.group(0) or "output" not in m.group(0)) else m.group(0),
        content
    )
    cleaned = re.sub(r"\n{3,}", "\n\n", cleaned.strip()) + "\n"
    with open(mon_file, "w", encoding="utf-8") as f:
        f.write(cleaned)
' 2>/dev/null || true
    fi
    if command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 || true
    fi

    sleep 0.2
}

# ── Función de Ayuda (--help / -h) ─────────────────────────────────────────────
show_help() {
    cat << 'EOF'
[0;32m[1m══════════════════════════════════════════════════════════════════════════════[0m
[0;32m[1m  📱 phone-monitor.sh — Monitor virtual para Celular / Tablet en Hyprland     [0m
[0;32m[1m══════════════════════════════════════════════════════════════════════════════[0m

Crea una pantalla virtual headless en Hyprland y la transmite en tiempo real
mediante VNC (wayvnc) para usar un celular o tablet como segundo monitor.

[1mUSO:[0m
  ~/.config/hypr/scripts/phone-monitor.sh [OPCIONES]
  ~/.config/hypr/scripts/phone-monitor.sh [RESOLUCIÓN] [ESCALA] [POSICIÓN]

[1mBANDERAS Y COMANDOS:[0m
  [0;36m-h, --help, help[0m           Muestra esta ayuda detallada y ejemplos de uso.
  [0;31m-s, --stop, stop[0m           Detiene el monitor virtual activo y limpia
                             procesos, túneles y configuraciones en Hyprland.

[1mPARÁMETROS POSICIONALES:[0m
  [1m1. RESOLUCIÓN[0m   (Por defecto: [0;32m1920x1080[0m)
     Resolución en formato [3mANCHOxALTO[0m.
     Ajusta este valor a la resolución de tu dispositivo para que ocupe
     la pantalla completa sin bandas negras ni deformaciones.

  [1m2. ESCALA[0m       (Por defecto: [0;32m1.5[0m)
     Factor de escala UI de Hyprland (ej. 1, 1.25, 1.5, 1.75, 2).
     En paneles pequeños de alta densidad (FHD+, 2K) un valor entre 1.5x
     y 1.75x permite leer texto y pulsar botones cómodamente.

  [1m3. POSICIÓN[0m     (Por defecto: [0;32m210x1050[0m)
     Coordenadas relativas en el lienzo de monitores ([3mXxY[0m).
     • [0;32m210x1050[0m : Abajo centrado de una pantalla de 1680x1050.
     • [0;32m1680x0[0m   : A la derecha del monitor principal HDMI (1680x1050).
     • [0;32mauto[0m     : Ubicación automática asignada por Hyprland.
     • [0;32m0x0[0m      : En el origen superior izquierdo.

[1mEJEMPLOS COMUNES:[0m
  [2m# Iniciar con valores por defecto (1080p abajo centrado, escala 1.5x):[0m
  [0;36m~/.config/hypr/scripts/phone-monitor.sh[0m

  [2m# Motorola Moto G42 (2400x1080 horizontal, 20:9 pantalla completa):[0m
  [0;36m~/.config/hypr/scripts/phone-monitor.sh 2400x1080 1.5[0m

  [2m# Moto G42 a la derecha del monitor principal HDMI:[0m
  [0;36m~/.config/hypr/scripts/phone-monitor.sh 2400x1080 1.5 1680x0[0m

  [2m# Moto G42 en modo vertical (lectura de código, chats, redes):[0m
  [0;36m~/.config/hypr/scripts/phone-monitor.sh 1080x2400 1.75[0m

  [2m# Tablet 2K (ej. 2000x1200):[0m
  [0;36m~/.config/hypr/scripts/phone-monitor.sh 2000x1200 1.33[0m

  [2m# Detener el monitor virtual y liberar recursos:[0m
  [0;31m~/.config/hypr/scripts/phone-monitor.sh --stop[0m

[1mMÉTODOS DE CONEXIÓN EN TU DISPOSITIVO (Cliente VNC):[0m
  Recomendado en Android: [1mAVNC[0m (código abierto, disponible en F-Droid/Play Store).

  [1m1. Wi-Fi (Ambos en la misma red):[0m
     Conecta a la IP local mostrada en el banner (ej. [0;32m192.168.1.50:5900[0m).
     Sin contraseña.

  [1m2. Cable USB con Tethering (Compartir Internet por USB):[0m
     Activa 'Compartir conexión por USB' en los ajustes de Android.
     Conecta a la IP USB mostrada (ej. [0;36m192.168.42.x:5900[0m). Menor latencia.

  [1m3. Cable USB con Depuración ADB (Máximo rendimiento - 60 FPS):[0m
     Activa 'Depuración USB' en opciones de desarrollador de Android.
     El script creará un túnel inverso automáticamente.
     En tu cliente VNC ingresa: [0;36mlocalhost:5900[0m  o  [0;36m127.0.0.1:5900[0m

[1mTIP PARA PANTALLA COMPLETA SIN BORDES NEGROS:[0m
  En los ajustes de la conexión de tu cliente VNC (AVNC/bVNC):
  • Configura el modo de escalado en [1m"1:1"[0m o [1m"Fill screen / Llenar pantalla"[0m.
  • Al coincidir la resolución con el panel físico del móvil, ocupará el 100%.

[1mBANDEJA DEL SISTEMA (System Tray):[0m
  Al iniciar se agrega un icono en la barra de estado con opciones para
  copiar las direcciones IP al portapapeles y un botón de desconexión rápida.
[0;32m[1m──────────────────────────────────────────────────────────────────────────────[0m
EOF
}

# ── Manejo de ayuda (--help / -h) ──────────────────────────────────────────────
if [[ "${1:-}" == "--help" || "${1:-}" == "-h" || "${1:-}" == "help" ]]; then
    show_help
    exit 0
fi

# ── Manejo de bandera --stop ──────────────────────────────────────────────────
if [[ "${1:-}" == "--stop" || "${1:-}" == "stop" || "${1:-}" == "-s" ]]; then
    stop_existing false
    echo -e "\033[0;32m✓ Monitor virtual detenido correctamente.\033[0m"
    exit 0
fi

# ── Validar dependencias ──────────────────────────────────────────────────────
if ! command -v wayvnc >/dev/null 2>&1; then
    echo -e "\033[0;31m\033[1m✗ Error: 'wayvnc' no está instalado.\033[0m"
    echo -e "\033[2m  Instalalo con: sudo pacman -S wayvnc\033[0m"
    exit 1
fi

if ! command -v hyprctl >/dev/null 2>&1; then
    echo -e "\033[0;31m\033[1m✗ Error: No se encontró 'hyprctl'. Este script requiere Hyprland.\033[0m"
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
    echo -e "\033[0;31m\033[1m✗ Error: No se encontró 'python3'.\033[0m"
    exit 1
fi

# ── Limpieza antes de iniciar ─────────────────────────────────────────────────
stop_existing true

# ── Obtener IP Local y estado de USB ──────────────────────────────────────────
LOCAL_IP=$(ip route get 1.1.1.1 2>/dev/null | grep -oP '(?<=src\s)\d+(\.\d+){3}' || \
           ip -4 addr show 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | grep -v '127.0.0.1' | head -n 1 || \
           echo "127.0.0.1")

USB_IP=$(ip -4 addr show 2>/dev/null | awk '
    /^[0-9]+: (usb|rndis|enx|enp[0-9]+.*u)/ { in_usb=1; next }
    /^[0-9]+: / { in_usb=0 }
    in_usb && /inet / { print $2; exit }
' | cut -d/ -f1 || true)
[[ -z "$USB_IP" ]] && USB_IP=$(ip -4 addr show usb0 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1 || true)
[[ -z "$USB_IP" ]] && USB_IP=$(ip -4 addr show rndis0 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1 || true)

HAS_ADB=false
if command -v adb >/dev/null 2>&1; then
    if timeout 1.5s adb devices 2>/dev/null | grep -qE "\bdevice\b"; then
        timeout 1.5s adb reverse tcp:"$PORT" tcp:"$PORT" >/dev/null 2>&1 && HAS_ADB=true || true
    fi
fi

# ── Despertar tablas ARP en la red local (evita 'No route to host' por Wi-Fi) ─
(
    SUBNET_BASE="${LOCAL_IP%.*}"
    ping -c 1 -W 1 "${SUBNET_BASE}.1" >/dev/null 2>&1 || true
    ping -b -c 1 -W 1 "${SUBNET_BASE}.255" >/dev/null 2>&1 || true
) &

# ── Lanzar daemon en segundo plano desacoplado ────────────────────────────────
rm -f /tmp/phone-monitor.log 2>/dev/null || true
( setsid python3 "$SCRIPT_DIR/phone-monitor.py" "$OUTPUT_NAME" "$PORT" "$RES" "$SCALE" "$POS" </dev/null >/tmp/phone-monitor.log 2>&1 ) &

# Esperar a que el daemon arranque e inicialice wayvnc
sleep 0.6

# Verificar si el proceso Python y wayvnc arrancaron correctamente
if ! pgrep -f "phone-monitor.py" >/dev/null 2>&1; then
    echo -e "\033[0;31m\033[1m✗ Error al iniciar el daemon del monitor virtual.\033[0m"
    if [[ -s /tmp/phone-monitor.log ]]; then
        echo -e "\033[2mDetalle del error:\033[0m"
        cat /tmp/phone-monitor.log
    fi
    exit 1
fi

# Obtener nombre real del monitor activo en Hyprland
ACTUAL_MONITOR=$(hyprctl monitors -j 2>/dev/null | grep -oP '(?<="name": ")[^"]*' | grep -E '^(HEADLESS|VIRTUAL)' | head -n 1 || echo "$OUTPUT_NAME")

# ── Banner informativo en terminal ────────────────────────────────────────────
echo ""
echo -e "\033[0;32m\033[1m══════════════════════════════════════════════════════════════════════\033[0m"
echo -e "\033[0;32m\033[1m  📱 SEGUNDO MONITOR VIRTUAL INICIADO CON ÉXITO                     \033[0m"
echo -e "\033[0;32m\033[1m══════════════════════════════════════════════════════════════════════\033[0m"
echo -e "  Monitor:     \033[1m${ACTUAL_MONITOR}\033[0m (${RES}@60Hz)"
echo -e "  Posición:    \033[2mAbajo centrado (${POS}), Escala: ${SCALE}x\033[0m"
echo ""
echo -e "  👉 \033[1mOpción 1: Por Wi-Fi (ambos en la misma red Wi-Fi):\033[0m"
echo -e "     Dirección:  \033[0;32m\033[1m${LOCAL_IP}:${PORT}\033[0m   \033[2m(sin contraseña)\033[0m"
echo ""
if [[ -n "$USB_IP" ]]; then
    echo -e "  ⚡ \033[1mOpción 2: Por Anclaje USB (USB Tethering):\033[0m"
    echo -e "     Dirección:  \033[0;36m\033[1m${USB_IP}:${PORT}\033[0m"
    echo ""
elif [[ "$HAS_ADB" == "true" ]]; then
    echo -e "  ⚡ \033[1mOpción 2: Por Cable USB (Túnel ADB Activo):\033[0m"
    echo -e "     Dirección:  \033[0;36m\033[1m127.0.0.1:${PORT}\033[0m o \033[0;36m\033[1mlocalhost:${PORT}\033[0m"
    echo ""
else
    echo -e "  ⚡ \033[1mOpción 2: Por Cable USB:\033[0m"
    echo -e "     \033[2mActiva 'Compartir internet por USB' o 'Depuración USB' para 0 lag.\033[0m"
    echo ""
fi

echo -e "  📌 \033[1mControl disponible en la bandeja del sistema (System Tray).\033[0m"
echo -e "     \033[2mPara detenerlo manualmente: ~/.config/hypr/scripts/phone-monitor.sh --stop\033[0m"
echo -e "\033[0;32m\033[1m──────────────────────────────────────────────────────────────────────\033[0m"
echo ""
