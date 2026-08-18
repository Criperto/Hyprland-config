#!/usr/bin/env python3
# ─────────────────────────────────────────────────────────────────────────────
# phone-monitor.py — Daemon con System Tray para Segundo Monitor Virtual (VNC)
# ─────────────────────────────────────────────────────────────────────────────

import os
import sys
import subprocess
import signal
import socket
import re
from PyQt6.QtWidgets import QApplication, QSystemTrayIcon, QMenu
from PyQt6.QtGui import QIcon, QAction
from PyQt6.QtCore import QTimer

OUTPUT_NAME = sys.argv[1] if len(sys.argv) > 1 else "HEADLESS-1"
PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 5900
RES = sys.argv[3] if len(sys.argv) > 3 else "1920x1080"
SCALE = sys.argv[4] if len(sys.argv) > 4 else "1.5"
POS = sys.argv[5] if len(sys.argv) > 5 else "210x1050"
HZ = "60"

# ── SVG Embebido de monitor.svg ───────────────────────────────────────────────
SVG_ICON = '''<svg xmlns="http://www.w3.org/2000/svg" height="24px" viewBox="0 -960 960 960" width="24px" fill="#ffffff"><path d="M240-120v-80l40-40H160q-33 0-56.5-23.5T80-320v-440q0-33 23.5-56.5T160-840h640q33 0 56.5 23.5T880-760v440q0 33-23.5 56.5T800-240H680l40 40v80H240Zm-80-200h640v-440H160v440Zm0 0v-440 440Z"/></svg>'''

runtime_dir = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
icon_path = os.path.join(runtime_dir, "phone_monitor_icon.svg")
with open(icon_path, "w", encoding="utf-8") as f:
    f.write(SVG_ICON)

def get_local_ip():
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"

def get_usb_ip():
    try:
        out = subprocess.check_output(["ip", "-4", "addr", "show"], text=True)
        for line in out.splitlines():
            if "usb0" in line or "rndis0" in line:
                m = re.search(r"inet (\d+\.\d+\.\d+\.\d+)", line)
                if m: return m.group(1)
    except Exception:
        pass
    return ""

def setup_adb():
    try:
        devs = subprocess.check_output(["adb", "devices"], text=True, timeout=1)
        if "device\n" in devs or "\tdevice" in devs:
            subprocess.run(["adb", "reverse", f"tcp:{PORT}", f"tcp:{PORT}"], timeout=1, capture_output=True)
            return True
    except Exception:
        pass
    return False

local_ip = get_local_ip()
usb_ip = get_usb_ip()
has_adb = setup_adb()

# ── Limpieza preventiva y creación en Hyprland ─────────────────────────────────
subprocess.run(["killall", "-9", "wayvnc"], capture_output=True)
subprocess.run(["hyprctl", "output", "remove", OUTPUT_NAME], capture_output=True)

subprocess.run(["hyprctl", "output", "create", "headless", OUTPUT_NAME], capture_output=True)
subprocess.run(["hyprctl", "keyword", "monitor", f"{OUTPUT_NAME},{RES}@{HZ},{POS},{SCALE}"], capture_output=True)

# Iniciar wayvnc
wayvnc_proc = subprocess.Popen([
    "wayvnc", "--max-fps=60", f"--output={OUTPUT_NAME}", "0.0.0.0", str(PORT)
], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

# Notificación de inicio
notif_body = f"Wi-Fi: {local_ip}:{PORT}"
if has_adb:
    notif_body += f"\nCable USB (ADB): 127.0.0.1:{PORT}"
elif usb_ip:
    notif_body += f"\nAnclaje USB: {usb_ip}:{PORT}"
notif_body += "\nControlable desde la bandeja del sistema."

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
tray.setToolTip(f"📱 Monitor Virtual ({OUTPUT_NAME})\n{RES} ({SCALE}x)\nWi-Fi: {local_ip}:{PORT}")

menu = QMenu()

header_action = QAction(f"📱 Monitor Virtual ({OUTPUT_NAME})", menu)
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
    if cleaned_up: return
    cleaned_up = True
    try:
        if wayvnc_proc.poll() is None:
            wayvnc_proc.terminate()
            try:
                wayvnc_proc.wait(timeout=1)
            except Exception:
                wayvnc_proc.kill()
    except Exception:
        pass
    subprocess.run(["hyprctl", "output", "remove", OUTPUT_NAME], capture_output=True)
    try:
        if os.path.exists(icon_path):
            os.remove(icon_path)
    except Exception:
        pass
    subprocess.Popen([
        "notify-send", "-a", "Monitor Virtual",
        "Monitor Virtual Desconectado", f"El monitor {OUTPUT_NAME} ha sido cerrado."
    ])
    app.quit()

quit_action = QAction("🛑 Desconectar y Cerrar Monitor", menu)
quit_action.triggered.connect(cleanup)
menu.addAction(quit_action)

tray.setContextMenu(menu)
tray.show()

signal.signal(signal.SIGINT, lambda s, f: cleanup())
signal.signal(signal.SIGTERM, lambda s, f: cleanup())
signal.signal(signal.SIGHUP, lambda s, f: cleanup())

def check_wayvnc():
    if wayvnc_proc.poll() is not None:
        cleanup()

timer = QTimer()
timer.timeout.connect(check_wayvnc)
timer.start(1000)

sys.exit(app.exec())
