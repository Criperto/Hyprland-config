hl.on("hyprland.start", function()
    hl.exec_cmd("bash ~/.config/hypr/scripts/check_gamma.sh")
    hl.exec_cmd("quickshell -d")
    hl.exec_cmd("sleep 3 && ! pgrep -x quickshell >/dev/null && awww-daemon")
    -- Fix: pkill evita instancias duplicadas de hypridle que congelan D-Bus y retrasan el inicio de Quickshell
    hl.exec_cmd("pkill -x hypridle; hypridle")
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("hyprsunset")

    -- hl.exec_cmd("~/.config/hypr/scripts/kb_layout_watch.sh")
    -- hl.exec_cmd("~/.config/hypr/scripts/caps_lock_watch.sh")

    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

-- bindrn (release, non-consuming) sobre Alt_L/Alt_R: notifica al singleton
-- TabCycle al soltar Alt para cerrar overview + reset state. El IPC handler
-- es no-op si no hay ciclo activo, así que registrar globalmente es seguro
-- (no afecta uso normal de Alt como modificador).
-- Top-level (fuera de hl.on) → se re-registra en cada `hyprctl reload`.
hl.exec_cmd("hyprctl keyword bindrn ', Alt_L, exec, qs ipc call tabcycle release'")
hl.exec_cmd("hyprctl keyword bindrn ', Alt_R, exec, qs ipc call tabcycle release'")
