#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# phone-monitor.sh — Segundo monitor virtual para Celular / Tablet en Hyprland
# ─────────────────────────────────────────────────────────────────────────────
# Uso:
#   ~/.config/hypr/scripts/phone-monitor.sh                      # 1920x1080, escala 1.5, pos 210x1050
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

# ── Manejo de bandera --stop ──────────────────────────────────────────────────
if [[ "${1:-}" == "--stop" || "${1:-}" == "stop" ]]; then
    echo "Deteniendo monitor virtual..."
    pkill -f "phone-monitor.py" 2>/dev/null || true
    killall -9 wayvnc 2>/dev/null || true
    
    # Remover cualquier monitor virtual que haya quedado activo
    if command -v hyprctl >/dev/null 2>&1; then
        for m in $(hyprctl monitors -j 2>/dev/null | grep -oP '(?<="name": ")[^"]*' | grep -E '^(HEADLESS|VIRTUAL)'); do
            hyprctl output remove "$m" 2>/dev/null || true
        done
        hyprctl output remove "$OUTPUT_NAME" 2>/dev/null || true
    fi

    if command -v adb >/dev/null 2>&1; then
        adb reverse --remove tcp:"$PORT" 2>/dev/null || true
    fi

    echo "✓ Monitor virtual detenido."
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

# ── Obtener IP Local y estado de USB ──────────────────────────────────────────
LOCAL_IP=$(ip -4 addr show 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | grep -v '127.0.0.1' | head -n 1 || echo "127.0.0.1")
USB_IP=$(ip -4 addr show usb0 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1 || true)
[[ -z "$USB_IP" ]] && USB_IP=$(ip -4 addr show rndis0 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1 || true)

HAS_ADB=false
if command -v adb >/dev/null 2>&1; then
    if timeout 1s adb devices 2>/dev/null | grep -qE "\bdevice\b"; then
        timeout 1s adb reverse tcp:"$PORT" tcp:"$PORT" >/dev/null 2>&1 && HAS_ADB=true || true
    fi
fi

# ── Lanzar daemon en segundo plano desacoplado ────────────────────────────────
( setsid python3 "$SCRIPT_DIR/phone-monitor.py" "$OUTPUT_NAME" "$PORT" "$RES" "$SCALE" "$POS" </dev/null >/tmp/phone-monitor.log 2>&1 ) &

# ── Banner informativo en terminal ────────────────────────────────────────────
echo ""
echo -e "\033[0;32m\033[1m══════════════════════════════════════════════════════════════════════\033[0m"
echo -e "\033[0;32m\033[1m  📱 SEGUNDO MONITOR VIRTUAL INICIADO EN SEGUNDO PLANO               \033[0m"
echo -e "\033[0;32m\033[1m══════════════════════════════════════════════════════════════════════\033[0m"
echo -e "  Monitor:     \033[1m${OUTPUT_NAME}\033[0m (${RES}@60Hz)"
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

if systemctl is-active --quiet ufw 2>/dev/null; then
    echo -e "  🛡️ \033[1;33mFirewall UFW activo:\033[0m Si el celular dice 'No route to host', permití el puerto:"
    echo -e "     \033[1;36msudo ufw allow 5900/tcp comment 'WayVNC'\033[0m"
    echo ""
elif systemctl is-active --quiet firewalld 2>/dev/null; then
    echo -e "  🛡️ \033[1;33mFirewall activo:\033[0m Si el celular dice 'No route to host', permití el puerto:"
    echo -e "     \033[1;36msudo firewall-cmd --add-port=5900/tcp --permanent && sudo firewall-cmd --reload\033[0m"
    echo ""
fi

echo -e "  📌 \033[1mControl disponible en la bandeja del sistema (System Tray).\033[0m"
echo -e "     \033[2mPodés hacer clic en el ícono de monitor para ver las IPs o desconectar.\033[0m"
echo -e "\033[0;32m\033[1m──────────────────────────────────────────────────────────────────────\033[0m"
echo ""
