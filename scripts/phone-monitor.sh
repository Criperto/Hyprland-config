#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# phone-monitor.sh — Segundo monitor virtual para Celular / Tablet en Hyprland
# ─────────────────────────────────────────────────────────────────────────────
# Uso:
#   ~/.config/hypr/scripts/phone-monitor.sh             # Resolución 1920x1080
#   ~/.config/hypr/scripts/phone-monitor.sh 1280x720   # Resolución custom
# ─────────────────────────────────────────────────────────────────────────────

set -euo pipefail

OUTPUT_NAME="HEADLESS-1"
PORT=5900
RES="${1:-1920x1080}"
HZ="60"
SCALE="1"

# ── Colores ───────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
DIM='\033[2m'
RESET='\033[0m'

# ── Validar dependencias ──────────────────────────────────────────────────────
if ! command -v wayvnc >/dev/null 2>&1; then
    echo -e "${RED}${BOLD}✗ Error: 'wayvnc' no está instalado.${RESET}"
    echo -e "${DIM}  Instalalo con: sudo pacman -S wayvnc${RESET}"
    exit 1
fi

if ! command -v hyprctl >/dev/null 2>&1; then
    echo -e "${RED}${BOLD}✗ Error: No se encontró 'hyprctl'. Este script requiere Hyprland.${RESET}"
    exit 1
fi

# ── Obtener geometría del monitor actual para ubicar el nuevo a la derecha ────
MAIN_MON_WIDTH=1680
if command -v jq >/dev/null 2>&1; then
    MON_INFO=$(hyprctl monitors -j 2>/dev/null || true)
    if [[ -n "$MON_INFO" && "$MON_INFO" != "[]" ]]; then
        PRIMARY_W=$(echo "$MON_INFO" | jq '.[0].width // 1680' 2>/dev/null || echo "1680")
        PRIMARY_X=$(echo "$MON_INFO" | jq '.[0].x // 0' 2>/dev/null || echo "0")
        MAIN_MON_WIDTH=$((PRIMARY_X + PRIMARY_W))
    fi
fi

# ── Limpieza preventiva de instancias previas ─────────────────────────────────
killall -9 wayvnc 2>/dev/null || true
hyprctl output remove "$OUTPUT_NAME" 2>/dev/null || true

# ── Función de limpieza al salir ──────────────────────────────────────────────
cleanup() {
    echo ""
    echo -e "${YELLOW}${BOLD}⟳ Desconectando y limpiando monitor virtual...${RESET}"
    
    if [[ -n "${WAYVNC_PID:-}" ]] && kill -0 "$WAYVNC_PID" 2>/dev/null; then
        kill "$WAYVNC_PID" 2>/dev/null || true
    fi

    hyprctl output remove "$OUTPUT_NAME" 2>/dev/null || true
    echo -e "${GREEN}${BOLD}✓ Monitor virtual '$OUTPUT_NAME' removido exitosamente.${RESET}"
}

trap cleanup EXIT INT TERM HUP

# ── Crear salida headless en Hyprland ─────────────────────────────────────────
echo -e "${CYAN}${BOLD}Creando monitor virtual ${OUTPUT_NAME}...${RESET}"
hyprctl output create headless "$OUTPUT_NAME" >/dev/null

# Configurar resolución y posición (a la derecha de la pantalla principal)
hyprctl keyword monitor "${OUTPUT_NAME},${RES}@${HZ},${MAIN_MON_WIDTH}x0,${SCALE}" >/dev/null

# ── Obtener IP Local de la PC ─────────────────────────────────────────────────
LOCAL_IP=$(ip -4 addr show | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | grep -v '127.0.0.1' | head -n 1 || echo "127.0.0.1")

# Detectar IP por USB Tethering si está activo (usb0 / rndis0)
USB_IP=$(ip -4 addr show usb0 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1 || true)
if [[ -z "$USB_IP" ]]; then
    USB_IP=$(ip -4 addr show rndis0 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1 || true)
fi

# ── Configurar túnel ADB por USB si hay un dispositivo conectado ───────────────
HAS_ADB=false
if command -v adb >/dev/null 2>&1; then
    if timeout 1s adb devices 2>/dev/null | grep -qE "\bdevice\b"; then
        if timeout 1s adb reverse tcp:"$PORT" tcp:"$PORT" >/dev/null 2>&1; then
            HAS_ADB=true
        fi
    fi
fi

# ── Banner de información de conexión ─────────────────────────────────────────
echo ""
echo -e "${GREEN}${BOLD}══════════════════════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}${BOLD}  📱 SEGUNDO MONITOR VIRTUAL ACTIVO — CONEXIÓN DESDE CELULAR/TABLET   ${RESET}"
echo -e "${GREEN}${BOLD}══════════════════════════════════════════════════════════════════════${RESET}"
echo -e "  Monitor:     ${BOLD}${OUTPUT_NAME}${RESET} (${RES}@${HZ}Hz)"
echo -e "  Posición:    ${DIM}A la derecha de tu pantalla (${MAIN_MON_WIDTH}x0)${RESET}"
echo ""
echo -e "  👉 ${BOLD}Opción 1: Por Wi-Fi (ambos en la misma red Wi-Fi):${RESET}"
echo -e "     Dirección:  ${GREEN}${BOLD}${LOCAL_IP}:${PORT}${RESET}   ${DIM}(sin contraseña)${RESET}"
echo ""
if [[ -n "$USB_IP" ]]; then
echo -e "  ⚡ ${BOLD}Opción 2: Por Anclaje USB (USB Tethering):${RESET}"
echo -e "     Dirección:  ${CYAN}${BOLD}${USB_IP}:${PORT}${RESET}"
echo ""
elif [[ "$HAS_ADB" == "true" ]]; then
echo -e "  ⚡ ${BOLD}Opción 2: Por Cable USB (Túnel ADB Activo):${RESET}"
echo -e "     Dirección:  ${CYAN}${BOLD}127.0.0.1:${PORT}${RESET} o ${CYAN}${BOLD}localhost:${PORT}${RESET}"
echo ""
else
echo -e "  ⚡ ${BOLD}Opción 2: Por Cable USB:${RESET}"
echo -e "     ${DIM}Activa 'Compartir internet por USB' o 'Depuración USB' para 0 lag.${RESET}"
echo ""
fi
echo -e "  ${DIM}Presioná ${BOLD}Ctrl + C${RESET}${DIM} en esta terminal para desconectar y limpiar.${RESET}"
echo -e "${GREEN}${BOLD}──────────────────────────────────────────────────────────────────────${RESET}"
echo ""

# ── Iniciar wayvnc (sin render-cursor para evitar fallos en monitores headless) 
wayvnc --max-fps=60 --output="$OUTPUT_NAME" 0.0.0.0 "$PORT" &
WAYVNC_PID=$!

wait "$WAYVNC_PID"
