#!/usr/bin/env python3
# ─────────────────────────────────────────────────────────────────────────────
# phone-monitor.py — Daemon con System Tray para Segundo Monitor Virtual (VNC)
# ─────────────────────────────────────────────────────────────────────────────

import os
import sys
import time
import subprocess
import signal
import socket
import re
import json
import atexit
from PyQt6.QtWidgets import QApplication, QSystemTrayIcon, QMenu
from PyQt6.QtGui import QIcon, QAction
from PyQt6.QtCore import QTimer

OUTPUT_NAME = sys.argv[1] if len(sys.argv) > 1 else "HEADLESS-1"
PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 5900
RES = sys.argv[3] if len(sys.argv) > 3 else "1920x1080"
SCALE = sys.argv[4] if len(sys.argv) > 4 else "1.5"
POS = sys.argv[5] if len(sys.argv) > 5 else "210x1050"
HZ = sys.argv[6] if len(sys.argv) > 6 else "60"

if "@" in RES:
    parts = RES.split("@", 1)
    RES = parts[0]
    if len(sys.argv) <= 6:
        HZ = parts[1]

# ── SVG Embebido de monitor.svg ───────────────────────────────────────────────
SVG_ICON = '''<svg xmlns="http://www.w3.org/2000/svg" height="24px" viewBox="0 -960 960 960" width="24px" fill="#ffffff"><path d="M240-120v-80l40-40H160q-33 0-56.5-23.5T80-320v-440q0-33 23.5-56.5T160-840h640q33 0 56.5 23.5T880-760v440q0 33-23.5 56.5T800-240H680l40 40v80H240Zm-80-200h640v-440H160v440Zm0 0v-440 440Z"/></svg>'''

runtime_dir = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
icon_path = os.path.join(runtime_dir, "phone_monitor_icon.svg")
log_path = os.path.join(runtime_dir, "phone-monitor-wayvnc.log")
pid_path = os.path.join(runtime_dir, "phone-monitor.pid")
socket_path = os.path.join(runtime_dir, "wayvncctl")

try:
    with open(icon_path, "w", encoding="utf-8") as f:
        f.write(SVG_ICON)
except Exception:
    pass

try:
    with open(pid_path, "w", encoding="utf-8") as f:
        f.write(str(os.getpid()))
except Exception:
    pass

def get_local_ip():
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        pass
    try:
        out = subprocess.check_output(["ip", "route", "get", "1.1.1.1"], text=True, timeout=1)
        m = re.search(r"src\s+(\d+\.\d+\.\d+\.\d+)", out)
        if m:
            return m.group(1)
    except Exception:
        pass
    try:
        out = subprocess.check_output(["ip", "-4", "addr", "show"], text=True, timeout=1)
        for line in out.splitlines():
            m = re.search(r"inet (\d+\.\d+\.\d+\.\d+)", line)
            if m and m.group(1) != "127.0.0.1":
                return m.group(1)
    except Exception:
        pass
    return "127.0.0.1"

def get_usb_ip():
    try:
        out = subprocess.check_output(["ip", "-4", "addr", "show"], text=True, timeout=1)
        current_iface = ""
        for line in out.splitlines():
            m_iface = re.match(r"^\d+:\s+(\S+):", line)
            if m_iface:
                current_iface = m_iface.group(1)
            if current_iface and any(current_iface.startswith(p) for p in ("usb", "rndis", "enx", "enp")):
                if "usb" in current_iface or "rndis" in current_iface or "u" in current_iface or current_iface.startswith("enx"):
                    m = re.search(r"inet (\d+\.\d+\.\d+\.\d+)", line)
                    if m:
                        return m.group(1)
    except Exception:
        pass
    return ""

def setup_adb():
    try:
        devs = subprocess.check_output(["adb", "devices"], text=True, timeout=1.5)
        lines = [l for l in devs.strip().splitlines() if "\tdevice" in l or " device" in l]
        if lines:
            subprocess.run(["adb", "reverse", f"tcp:{PORT}", f"tcp:{PORT}"], capture_output=True, timeout=1.5)
            return True
    except Exception:
        pass
    return False

def get_hypr_monitors():
    try:
        out = subprocess.check_output(["hyprctl", "-j", "monitors"], text=True, timeout=2)
        return [m["name"] for m in json.loads(out)]
    except Exception:
        return []

def cleanup_headless_monitors():
    for m in get_hypr_monitors():
        if m.startswith("HEADLESS") or m.startswith("VIRTUAL"):
            subprocess.run(["hyprctl", "output", "remove", m], capture_output=True, timeout=2)

local_ip = get_local_ip()
usb_ip = get_usb_ip()
has_adb = setup_adb()

# ── Limpieza preventiva y creación en Hyprland ─────────────────────────────────
# Eliminar sockets y monitores huérfanos anteriores
for s in [socket_path, "/tmp/wayvncctl"]:
    try:
        if os.path.exists(s):
            os.remove(s)
    except Exception:
        pass

cleanup_headless_monitors()
time.sleep(0.15)

monitors_before = get_hypr_monitors()

# Intentar crear headless con el nombre deseado
create_res = subprocess.run(["hyprctl", "output", "create", "headless", OUTPUT_NAME], capture_output=True, text=True, timeout=2)
if create_res.returncode != 0 or "already taken" in (create_res.stdout + create_res.stderr).lower():
    # Fallback sin nombre explícito (Hyprland asigna HEADLESS-N automáticamente)
    subprocess.run(["hyprctl", "output", "create", "headless"], capture_output=True, timeout=2)

time.sleep(0.2)
monitors_after = get_hypr_monitors()
new_monitors = [m for m in monitors_after if m not in monitors_before]

if new_monitors:
    actual_output = new_monitors[0]
elif OUTPUT_NAME in monitors_after:
    actual_output = OUTPUT_NAME
else:
    actual_output = OUTPUT_NAME

# Configurar resolución, posición y escala (compatible con Hyprland Lua y legacy)
lua_code = f'hl.monitor({{ output = "{actual_output}", mode = "{RES}@{HZ}", position = "{POS}", scale = {SCALE} }})'
subprocess.run(["hyprctl", "eval", lua_code], capture_output=True, timeout=2)
subprocess.run(["hyprctl", "keyword", "monitor", f"{actual_output},{RES}@{HZ},{POS},{SCALE}"], capture_output=True, timeout=2)

# Asignar automáticamente 10 workspaces (11 al 20) al nuevo monitor
hypr_dir = os.path.expanduser("~/.config/hypr")
ws_path = os.path.join(hypr_dir, "workspaces.lua")
mon_path = os.path.join(hypr_dir, "monitors.lua")

# 1. Registrar monitor en monitors.lua (limpiando previos o malformados)
if os.path.exists(mon_path):
    with open(mon_path, "r", encoding="utf-8") as f:
        existing_mon = f.read()
    pattern = re.compile(r"\bhl\.monitor\s*\(\s*\{[\s\S]*?\}\s*\)\s*", re.DOTALL)
    existing_mon = pattern.sub(
        lambda m: "" if ("HEADLESS" in m.group(0) or "VIRTUAL" in m.group(0) or "output" not in m.group(0)) else m.group(0),
        existing_mon
    )
    existing_mon = re.sub(r"\n{3,}", "\n\n", existing_mon.strip()) + "\n"
else:
    existing_mon = ""

new_mon_block = f'\nhl.monitor({{\n    output    = "{actual_output}",\n    mode      = "{RES}@{HZ}",\n    position  = "{POS}",\n    scale     = {SCALE},\n}})\n'
try:
    with open(mon_path, "w", encoding="utf-8") as f:
        f.write(existing_mon.rstrip() + "\n" + new_mon_block)
except Exception:
    pass

# 2. Registrar 10 workspaces (11..20) en workspaces.lua y aplicar en vivo
if os.path.exists(ws_path):
    with open(ws_path, "r", encoding="utf-8") as f:
        existing_ws_lines = f.readlines()
    existing_ws = "".join([l for l in existing_ws_lines if "HEADLESS" not in l and "VIRTUAL" not in l])
else:
    existing_ws = ""

new_ws_lines = []
for ws in range(11, 21):
    def_flag = ", default = true" if ws == 11 else ""
    new_ws_lines.append(f'hl.workspace_rule({{ workspace = "{ws}", monitor = "{actual_output}"{def_flag} }})\n')
    def_kw = ",default:true" if ws == 11 else ""
    subprocess.run(["hyprctl", "keyword", "workspace", f"{ws},monitor:{actual_output}{def_kw}"], capture_output=True, timeout=1)

try:
    with open(ws_path, "w", encoding="utf-8") as f:
        f.write(existing_ws.rstrip() + "\n" + "".join(new_ws_lines))
except Exception:
    pass

# Recargar Hyprland para sincronizar los workspaces en Quickshell y el compositor
subprocess.run(["hyprctl", "reload"], capture_output=True, timeout=2)

# Breve espera para que el compositor exponga el wl_output global
time.sleep(0.3)

# Iniciar wayvnc con aceleración por GPU y redirección de logs
wayvnc_log = open(log_path, "w", encoding="utf-8")
wayvnc_proc = subprocess.Popen([
    "wayvnc", "--gpu", f"--max-fps={HZ}", f"-S={socket_path}", f"--output={actual_output}", f"0.0.0.0:{PORT}"
], stdout=wayvnc_log, stderr=wayvnc_log)

# Verificar si wayvnc falló al arrancar
time.sleep(0.4)
if wayvnc_proc.poll() is not None:
    wayvnc_log.close()
    err_msg = ""
    try:
        with open(log_path, "r", encoding="utf-8") as f:
            err_msg = f.read().strip()
    except Exception:
        pass
    subprocess.run(["hyprctl", "output", "remove", actual_output], capture_output=True, timeout=2)
    subprocess.Popen([
        "notify-send", "-a", "Monitor Virtual", "-u", "critical",
        "Error al iniciar wayvnc", f"No se pudo iniciar wayvnc en {actual_output}:\n{err_msg[:200]}"
    ])
    try:
        if os.path.exists(pid_path):
            os.remove(pid_path)
    except Exception:
        pass
    sys.exit(1)

# Notificación de inicio
notif_body = f"Wi-Fi: {local_ip}:{PORT}"
if has_adb:
    notif_body += f"\nCable USB (ADB): 127.0.0.1:{PORT}"
elif usb_ip:
    notif_body += f"\nAnclaje USB: {usb_ip}:{PORT}"
notif_body += f"\nMonitor: {actual_output} ({RES}@{HZ}Hz @ {SCALE}x)"

subprocess.Popen([
    "notify-send", "-a", "Monitor Virtual", "-i", icon_path,
    "📱 Monitor Virtual Conectado", notif_body
])

def copy_to_clipboard(text):
    try:
        p = subprocess.Popen(["wl-copy"], stdin=subprocess.PIPE)
        p.communicate(input=text.encode("utf-8"))
        subprocess.Popen([
            "notify-send", "-a", "Monitor Virtual", "-i", icon_path,
            "Copiado al portapapeles", text
        ])
    except Exception:
        pass

# ── Aplicación Qt & System Tray Icon ──────────────────────────────────────────
app = QApplication(sys.argv)
app.setQuitOnLastWindowClosed(False)

tray = QSystemTrayIcon(QIcon(icon_path))
tray.setToolTip(f"📱 Monitor Virtual ({actual_output})\n{RES}@{HZ}Hz ({SCALE}x)\nWi-Fi: {local_ip}:{PORT}")

menu = QMenu()

header_action = QAction(f"📱 Monitor Virtual ({actual_output})", menu)
header_action.setEnabled(False)
menu.addAction(header_action)

res_action = QAction(f"📐 {RES} @ {HZ}Hz (Escala: {SCALE}x)", menu)
res_action.setEnabled(False)
menu.addAction(res_action)

menu.addSeparator()

wifi_action = QAction(f"🌐 Wi-Fi: {local_ip}:{PORT} (Copiar)", menu)
wifi_action.triggered.connect(lambda: copy_to_clipboard(f"{local_ip}:{PORT}"))
menu.addAction(wifi_action)

if has_adb:
    adb_action = QAction(f"⚡ USB (ADB): 127.0.0.1:{PORT} (Copiar)", menu)
    adb_action.triggered.connect(lambda: copy_to_clipboard(f"127.0.0.1:{PORT}"))
    menu.addAction(adb_action)
elif usb_ip:
    usb_action = QAction(f"⚡ Anclaje USB: {usb_ip}:{PORT} (Copiar)", menu)
    usb_action.triggered.connect(lambda: copy_to_clipboard(f"{usb_ip}:{PORT}"))
    menu.addAction(usb_action)

menu.addSeparator()

cleaned_up = False
def cleanup():
    global cleaned_up
    if cleaned_up:
        return
    cleaned_up = True
    
    try:
        if wayvnc_proc and wayvnc_proc.poll() is None:
            wayvnc_proc.terminate()
            try:
                wayvnc_proc.wait(timeout=1)
            except Exception:
                wayvnc_proc.kill()
    except Exception:
        pass

    try:
        wayvnc_log.close()
    except Exception:
        pass

    try:
        subprocess.run(["hyprctl", "output", "remove", actual_output], capture_output=True, timeout=2)
    except Exception:
        pass

    if has_adb:
        try:
            subprocess.run(["adb", "reverse", "--remove", f"tcp:{PORT}"], capture_output=True, timeout=1)
        except Exception:
            pass

    # Limpiar cualquier referencia a HEADLESS o VIRTUAL en monitors.lua y workspaces.lua
    try:
        hypr_dir = os.path.expanduser("~/.config/hypr")
        mon_path = os.path.join(hypr_dir, "monitors.lua")
        if os.path.exists(mon_path):
            with open(mon_path, "r", encoding="utf-8") as f:
                content = f.read()
            pattern = re.compile(r"\bhl\.monitor\s*\(\s*\{[\s\S]*?\}\s*\)\s*", re.DOTALL)
            cleaned = pattern.sub(
                lambda m: "" if ("HEADLESS" in m.group(0) or "VIRTUAL" in m.group(0) or "output" not in m.group(0)) else m.group(0),
                content
            )
            cleaned = re.sub(r"\n{3,}", "\n\n", cleaned.strip()) + "\n"
            with open(mon_path, "w", encoding="utf-8") as f:
                f.write(cleaned)

        ws_path = os.path.join(hypr_dir, "workspaces.lua")
        if os.path.exists(ws_path):
            with open(ws_path, "r", encoding="utf-8") as f:
                lines = f.readlines()
            filtered_lines = [l for l in lines if "HEADLESS" not in l and "VIRTUAL" not in l]
            with open(ws_path, "w", encoding="utf-8") as f:
                f.writelines(filtered_lines)
    except Exception:
        pass

    try:
        subprocess.run(["hyprctl", "reload"], capture_output=True, timeout=2)
    except Exception:
        pass

    for p in (icon_path, pid_path, socket_path):
        try:
            if os.path.exists(p):
                os.remove(p)
        except Exception:
            pass

    try:
        subprocess.Popen([
            "notify-send", "-a", "Monitor Virtual",
            "Monitor Virtual Desconectado", f"El monitor {actual_output} ha sido cerrado."
        ])
    except Exception:
        pass

    try:
        app.quit()
    except Exception:
        pass

quit_action = QAction("🛑 Desconectar y Cerrar Monitor", menu)
quit_action.triggered.connect(cleanup)
menu.addAction(quit_action)

tray.setContextMenu(menu)
tray.show()

signal.signal(signal.SIGINT, lambda s, f: cleanup())
signal.signal(signal.SIGTERM, lambda s, f: cleanup())
signal.signal(signal.SIGHUP, lambda s, f: cleanup())
atexit.register(cleanup)

def check_wayvnc():
    if not cleaned_up and wayvnc_proc.poll() is not None:
        cleanup()

timer = QTimer()
timer.timeout.connect(check_wayvnc)
timer.start(1000)

sys.exit(app.exec())
