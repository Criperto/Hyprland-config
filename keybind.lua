local prog    = require("programs")
local mainMod = "SUPER"

--- Apps / Launchers
hl.bind("ALT + SPACE",                  hl.dsp.exec_cmd(prog.menu))
hl.bind(mainMod .. " + B",              hl.dsp.exec_cmd(prog.wallpaper))
hl.bind(mainMod .. " + E",              hl.dsp.exec_cmd(prog.fileManager))
--hl.bind(mainMod .. " + F",              hl.dsp.exec_cmd(prog.togglewindows))
hl.bind(mainMod .. " + G",              hl.dsp.exec_cmd(prog.gameoverlay))
hl.bind(mainMod .. " + I",              hl.dsp.exec_cmd(prog.configApp))
hl.bind(mainMod .. " + SHIFT + I",      hl.dsp.exec_cmd(prog.config))
hl.bind(mainMod .. " + L",              hl.dsp.exec_cmd(prog.lock))
hl.bind(mainMod .. " + period",         hl.dsp.exec_cmd(prog.emojiPicker))
hl.bind(mainMod .. " + R",              hl.dsp.exec_cmd(prog.screenrecord))
hl.bind(mainMod .. " + SHIFT + R",      hl.dsp.exec_cmd(prog.screenrecord_region))
hl.bind(mainMod .. " + RETURN",         hl.dsp.exec_cmd(prog.terminal))
hl.bind(mainMod .. " + V",              hl.dsp.exec_cmd(prog.clipboard))
hl.bind(mainMod .. " + Z",             hl.dsp.exec_cmd(prog.browser))
hl.bind(mainMod .. " + CTRL + V",      hl.dsp.exec_cmd(prog.mixer))
hl.bind(mainMod .. " + SHIFT + E",     hl.dsp.exec_cmd(prog.quickFileManager))
hl.bind(mainMod .. " + CTRL + ALT + R",     hl.dsp.exec_cmd(prog.qsreload))
hl.bind(mainMod .. " + SHIFT + RETURN", hl.dsp.exec_cmd(prog.quickTerminal))
hl.bind("CTRL + ALT + Delete",          hl.dsp.exec_cmd(prog.wlogout))
hl.bind(mainMod .. " + A",            hl.dsp.exec_cmd(prog.anime))

-- TEST
--hl.bind(mainMod .. " + T",              hl.dsp.exec_cmd(prog.test))

--- Hardware / XF86
hl.bind("XF86Calculator", hl.dsp.exec_cmd(prog.calculator))
hl.bind("XF86Explorer",   hl.dsp.exec_cmd(prog.fileManager .. " ~/"))
-- hl.bind("XF86HomePage", hl.dsp.exec_cmd(prog.homePage))  -- no definido
hl.bind("XF86Mail",       hl.dsp.exec_cmd(prog.mail))
hl.bind("XF86Tools",      hl.dsp.exec_cmd(prog.tools))

--- Window management
hl.bind(mainMod .. " + J",         hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + P",         hl.dsp.window.pseudo())
hl.bind(mainMod .. " + W",         hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.window.kill())

--- Move focus
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))

--- Move/resize with mouse
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

--- Workspaces
hl.bind(mainMod .. " + Tab",         hl.dsp.exec_cmd(prog.overview))
hl.bind(mainMod .. " + CTRL + Tab",  hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "e-1" }))

-- Alt+Tab estilo Windows: lógica en singleton TabCycle (background siempre).
-- Cada Tab despacha focus INMEDIATO (sin esperar al overview a cargar).
-- Tras tabCycleShowDelay ms sin nuevos Tab y con Alt mantenido, abre el
-- overview para visualizar el resto del ciclo. La liberación de Alt se
-- detecta vía bindrn registrado en autostart.lua (qs ipc call tabcycle release).
hl.bind("ALT + Tab",         hl.dsp.exec_cmd("qs ipc call tabcycle next"))
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("qs ipc call tabcycle prev"))

-- Switch workspaces + move window (loop 1–10)
for i = 1, 10 do
    local key = tostring(i % 10)
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scroll through workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e+1" }))

--- Screenshots
hl.bind("Print",                    hl.dsp.exec_cmd(prog.screenshot))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(prog.screenshotcut))

--- Audio / Media
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/audio-step.sh down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),                     { locked = true, repeating = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/audio-step.sh up"),   { locked = true, repeating = true })
hl.bind("XF86AudioStop",        hl.dsp.exec_cmd("playerctl stop"))

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),        { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"),  { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"),  { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),    { locked = true })


