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
RES="1920x1080"
SCALE="1.5"
POS="210x1050"
FPS="60"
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
    echo -e "
\033[0;32m\033[1m══════════════════════════════════════════════════════════════════════════════\033[0m
\033[0;32m\033[1m  📱 phone-monitor.sh — Monitor virtual para Celular / Tablet en Hyprland     \033[0m
\033[0;32m\033[1m══════════════════════════════════════════════════════════════════════════════\033[0m

Crea una pantalla virtual headless en Hyprland y la transmite en tiempo real
mediante VNC (wayvnc) para usar un celular o tablet como segundo monitor.

\033[1mUSO:\033[0m
  phone-monitor.sh [OPCIONES]
  phone-monitor.sh [RESOLUCIÓN] [ESCALA] [POSICIÓN] [FPS]
  phone-monitor.sh [RESOLUCIÓN] [ESCALA] [FPS]

\033[1mBANDERAS Y COMANDOS:\033[0m
  \033[0;36m-h, --help, help\033[0m              Muestra esta ayuda detallada y ejemplos de uso.
  \033[0;31m-s, --stop, stop\033[0m              Detiene el monitor virtual activo y limpia
                                procesos, túneles y configuraciones en Hyprland.
  \033[0;33m-f, --fps <N>, --fps=<N>\033[0m      Ajusta la tasa de refresco en FPS/Hz (ej. 30, 45, 60).
  \033[0;33m--res=<WxH>\033[0m                   Ajusta la resolución (ej. 2400x1080 o 1600x720).
  \033[0;33m--scale=<N>\033[0m                   Ajusta el factor de escala UI (ej. 1.0, 1.5).
  \033[0;33m--pos=<XxY>\033[0m                   Ajusta la posición (ej. 1680x0 o 210x1050).

\033[1mPARÁMETROS POSICIONALES:\033[0m
  \033[1m1. RESOLUCIÓN\033[0m   (Por defecto: \033[0;32m1920x1080\033[0m)
     Formato \033[3mANCHOxALTO\033[0m (o \033[3mANCHOxALTO@FPS\033[0m, ej. 2400x1080@60).
     Ajusta este valor al aspect ratio de tu pantalla para evitar barras negras.

  \033[1m2. ESCALA\033[0m       (Por defecto: \033[0;32m1.5\033[0m)
     Factor de escala UI de Hyprland (ej. 1.0, 1.25, 1.5, 1.75, 2.0).
     Para resoluciones nativas densas (FHD+) se recomienda 1.5x o 1.75x.
     Para resoluciones escaladas (ej. 720p) se recomienda 1.0x.

  \033[1m3. POSICIÓN\033[0m     (Por defecto: \033[0;32m210x1050\033[0m)
     Coordenadas relativas en el layout de monitores (\033[3mXxY\033[0m) o palabra clave:
     • \033[0;32m210x1050\033[0m : Abajo centrado del monitor principal de 1680x1050.
     • \033[0;32m1680x0\033[0m   : A la derecha del monitor principal HDMI (1680x1050).
     • \033[0;32mauto\033[0m     : Ubicación automática asignada por Hyprland.
     • Si en el 3er argumento se pasa un número (ej. \033[0;32m60\033[0m), se detecta como FPS.

  \033[1m4. FPS / HZ\033[0m      (Por defecto: \033[0;32m60\033[0m)
     Tasa de refresco sincrónica configurada tanto en Hyprland (@FPS)
     como en wayvnc (--max-fps=FPS). Valores sugeridos: 30, 45, 60, 90, 120.

\033[1m⚡ ¿POR QUÉ SE VE TRABADO A 60 FPS EN CELULAR POR ADB Y CÓMO ARREGLARLO?\033[0m
  \033[1m1. Capacidad de decodificación en CPU del teléfono (Snapdragon 680):\033[0m
      • A \033[1m2400x1080 a 60 FPS\033[0m, el cliente VNC debe descomprimir más de \033[1m155 millones\033[0m
        de píxeles por segundo por software en el teléfono. En procesadores gama
        media/baja como el Snapdragon 680 del Moto G42, esto satura la CPU y causa
        tirones (\"stuttering\" o saltos de cuadros).
      • \033[0;32m\033[1mSolución recomendada para 60 FPS 100% fluidos:\033[0m
        Usa resolución \033[0;36m1600x720 1.0 60\033[0m. Es exactamente la misma relación 20:9 del Moto G42
        (llena toda la pantalla sin bordes negros), pero exige menos de la mitad de
        procesamiento, logrando 60 FPS perfectos y sin esfuerzo para el teléfono.
      • Si deseas mantener 2400x1080: en los ajustes de AVNC cambia el
        Formato de color a \033[1m16-bit (RGB 565)\033[0m o reduce la tasa a 45 o 30 FPS.

  \033[1m2. Cuello de botella en buffers de ADB vs Anclaje USB (Tethering):\033[0m
      • El túnel 'adb reverse' funciona mediante un proceso intermediario en espacio
        de usuario ('adbd' en Android), con buffers de socket reducidos. Bajo alto
        flujo de video VNC, los buffers se llenan y provocan microcortes periódicos.
      • \033[0;32m\033[1mPara máxima velocidad por cable:\033[0m Activa \033[1m'Compartir internet por USB'\033[0m (Anclaje USB).
        Usa el driver de red nativo del kernel Linux con DMA y sin pérdidas de paquetes.

  \033[1m3. Sincronización Hyprland + wayvnc y eliminación de sobrecarga del cursor:\033[0m
      • Anteriormente había un desfase (Hyprland a 60Hz y wayvnc a 120Hz) que causaba
        jitter. Ahora ambos están sincronizados a los FPS exactos que indiques.
      • Se desactivó '--render-cursor' forzado del servidor: ahora el cliente VNC dibuja
        el cursor localmente por hardware sin generar cuadros de video innecesarios.

\033[1mEJEMPLOS PRÁCTICOS:\033[0m
  \033[2m# 1. Modo ultra-fluido 60 FPS para Moto G42 (100% pantalla completa 20:9, 0 lag):\033[0m
  \033[0;36mphone-monitor.sh 1600x720 1.0 60\033[0m

  \033[2m# 2. Resolución nativa Moto G42 (FHD+ 2400x1080, escala 1.5x, 60 FPS):\033[0m
  \033[0;36mphone-monitor.sh 2400x1080 1.5 60\033[0m

  \033[2m# 3. Moto G42 ubicado a la derecha de la pantalla principal a 60 FPS:\033[0m
  \033[0;36mphone-monitor.sh 2400x1080 1.5 1680x0 60\033[0m

  \033[2m# 4. Modo vertical (ideal lectura de código, chats):\033[0m
  \033[0;36mphone-monitor.sh 1080x2400 1.75 60\033[0m

  \033[2m# 5. Modo bajo consumo / 30 FPS:\033[0m
  \033[0;36mphone-monitor.sh --fps 30 1920x1080 1.5\033[0m

  \033[2m# 6. Detener el monitor virtual y liberar recursos:\033[0m
  \033[0;31mphone-monitor.sh --stop\033[0m

\033[1mBANDEJA DEL SISTEMA (System Tray):\033[0m
  Al iniciar se muestra un icono en la barra de estado para copiar las direcciones
  IP o desconectar el monitor virtual con un clic.
\033[0;32m\033[1m──────────────────────────────────────────────────────────────────────────────\033[0m
"
}


# ── Procesamiento de banderas y argumentos posicionales ────────────────────────
pos_args=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help|help)
            show_help
            exit 0
            ;;
        -s|--stop|stop)
            stop_existing false
            echo -e "\033[0;32m✓ Monitor virtual detenido correctamente.\033[0m"
            exit 0
            ;;
        --fps=*)
            FPS="${1#*=}"
            shift
            ;;
        --fps|-f)
            FPS="${2:-60}"
            shift 2
            ;;
        --res=*)
            RES="${1#*=}"
            shift
            ;;
        --scale=*)
            SCALE="${1#*=}"
            shift
            ;;
        --pos=*)
            POS="${1#*=}"
            shift
            ;;
        *)
            pos_args+=("$1")
            shift
            ;;
    esac
done

# Asignar argumentos posicionales
if [[ ${#pos_args[@]} -ge 1 ]]; then
    RES="${pos_args[0]}"
fi
if [[ ${#pos_args[@]} -ge 2 ]]; then
    SCALE="${pos_args[1]}"
fi
if [[ ${#pos_args[@]} -ge 3 ]]; then
    # Si el 3er argumento es puramente numérico (ej. 60, 30, 90, 120), es FPS
    if [[ "${pos_args[2]}" =~ ^[0-9]+$ ]]; then
        FPS="${pos_args[2]}"
    else
        POS="${pos_args[2]}"
    fi
fi
if [[ ${#pos_args[@]} -ge 4 ]]; then
    FPS="${pos_args[3]}"
fi

# Si la resolución incluye @FPS (ej. 2400x1080@60 o 1600x720@60), extraerlo
if [[ "$RES" =~ ^([0-9]+x[0-9]+)@([0-9]+)$ ]]; then
    RES="${BASH_REMATCH[1]}"
    FPS="${BASH_REMATCH[2]}"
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
( setsid python3 "$SCRIPT_DIR/phone-monitor.py" "$OUTPUT_NAME" "$PORT" "$RES" "$SCALE" "$POS" "$FPS" </dev/null >/tmp/phone-monitor.log 2>&1 ) &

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
echo -e "  Monitor:     \033[1m${ACTUAL_MONITOR}\033[0m (${RES}@${FPS}Hz)"
echo -e "  Posición:    \033[2mAbajo centrado (${POS}), Escala: ${SCALE}x, Tasa: ${FPS} FPS\033[0m"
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
