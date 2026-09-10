#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# phone-monitor.sh — Segundo monitor virtual para Celular / Tablet en Hyprland
# ─────────────────────────────────────────────────────────────────────────────
# Uso:
#   ~/.config/hypr/scripts/phone-monitor.sh                      # Iniciar o reiniciar monitor
#   ~/.config/hypr/scripts/phone-monitor.sh 1920x1080 1.25       # Custom escala
#   ~/.config/hypr/scripts/phone-monitor.sh 1920x1080 1.5 0x0    # Custom posición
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

# ── Manejo de bandera --stop ──────────────────────────────────────────────────
if [[ "${1:-}" == "--stop" || "${1:-}" == "stop" ]]; then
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
