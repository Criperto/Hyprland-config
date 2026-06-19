-- Razer buttons movidos a keybind.lua junto al resto de binds hardware

hl.on("hyprland.start", function()
    hl.exec_cmd("bluetoothctl connect XX:XX:XX:XX:XX:XX")
    hl.exec_cmd("~/.config/hypr/scripts/razercolor.sh")
    hl.exec_cmd("python3 ~/.local/bin/razer-daemon.py")
end)

hl.bind("F23", hl.dsp.exec_cmd("python3 ~/.local/bin/razer-dpi-cycle.py"))
hl.bind("F24", hl.dsp.exec_cmd("python3 ~/.local/bin/razer-scroll-toggle.py"))
