local mainMod = "SUPER"

-- =============================================================================
-- 1. PROGRAMAS DEL SISTEMA (Quickshell & Scripts)
-- =============================================================================
local sys_prog = {
	qsreload = "qs-reload",
	overview = "qs -c CripertoShell ipc call overview toggle",
	menu = "qs -c CripertoShell ipc call panel launcher",
	generalMenu = "qs-menu",
	clipboard = "qs -c CripertoShell ipc call panel clipboard",
	mixer = "qs -c CripertoShell ipc call mixer open",
	configApp = "qs -c CripertoShell ipc call configApp toggle",
	gameoverlay = "qs -c CripertoShell ipc call gameOverlay toggle",
	wallpaper = "qs -c CripertoShell ipc call wallpaper toggle",
	emojiPicker = "qs -c CripertoShell ipc call panel emoji",
	wlogout = "qs-wlogout",
	powerKey = "qs-wlogout --if-running action shutdown",
	sleepKey = "qs-wlogout --if-running action suspend",
	wallpaperSearcher = "qs -c CripertoShell ipc call panel sidepanelWallpapers",
	screenshot = 'bash "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/screenshot.sh"',
	screenshotcut = 'bash "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/screenshot.sh" --area',
	screenrecord = 'bash "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/record-toggle.sh"',
	screenrecord_region = 'bash "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/record-toggle.sh" --region',
	quickFileManager = "qs -c CripertoShell ipc call panel files",
	lock = "loginctl lock-session",
	config = "qs-menu show_config_hyprland",
	quickTerminal = [[CUSTOM_FORMAT="f" CUSTOM_EXEC_CMD='sh -c "$1 &"' CUSTOM_PLACEHOLDER="Ejecutar..." CUSTOM_ICON="terminal.svg" qs-helper custom-launcher]],
	viewer = "qs-shortcuts",
	sidepanel = "qs -c CripertoShell ipc call panel sidepanelToggle",
}

-- =============================================================================
-- 2. ATAJOS DE TECLADO DEL SISTEMA
-- =============================================================================

--Title: common.categories.system

-- Controles del entorno Quickshell
--Name: "config.shortcuts.launcher"
hl.bind("ALT + space", hl.dsp.exec_cmd(sys_prog.menu))
--Name: "config.shortcuts.general_menu"
hl.bind(mainMod .. " + X", hl.dsp.exec_cmd(sys_prog.generalMenu))
--Name: "config.shortcuts.wallpaper"
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(sys_prog.wallpaper))
--Name: "config.shortcuts.gameoverlay"
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd(sys_prog.gameoverlay))
--Name: "config.shortcuts.sidepanel"
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(sys_prog.sidepanel))
--Name: "config.shortcuts.configapp"
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd(sys_prog.configApp))
--Name: "config.shortcuts.config"
hl.bind(mainMod .. " + SHIFT + I", hl.dsp.exec_cmd(sys_prog.config))
--Name: "config.shortcuts.lock"
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(sys_prog.lock))
--Name: "config.shortcuts.emojipicker"
hl.bind(mainMod .. " + period", hl.dsp.exec_cmd(sys_prog.emojiPicker))
--Name: "config.shortcuts.clipboard"
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(sys_prog.clipboard))
--Name: "config.shortcuts.mixer"
hl.bind(mainMod .. " + CTRL + V", hl.dsp.exec_cmd(sys_prog.mixer))
--Name: "config.shortcuts.qsreload"
hl.bind(mainMod .. " + CTRL + ALT + R", hl.dsp.exec_cmd(sys_prog.qsreload))
--Name: "config.shortcuts.quickterminal"
hl.bind(mainMod .. " + SHIFT + RETURN", hl.dsp.exec_cmd(sys_prog.quickTerminal))
--Name: "config.shortcuts.wlogout"
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd(sys_prog.wlogout))
--Name: "config.shortcuts.power_key"
hl.bind("XF86PowerOff", hl.dsp.exec_cmd(sys_prog.powerKey))
--Name: "config.shortcuts.sleep_key"
hl.bind("XF86Sleep", hl.dsp.exec_cmd(sys_prog.sleepKey))
--Name: "config.shortcuts.suspend_key"
hl.bind("XF86Suspend", hl.dsp.exec_cmd(sys_prog.sleepKey))
--Name: "config.shortcuts.wallpaper_searcher"
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd(sys_prog.wallpaperSearcher))

-- Lanzador del Visor de Atajos (WIN + /)
--Name: "config.shortcuts.viewer"
hl.bind(mainMod .. " + slash", hl.dsp.exec_cmd(sys_prog.viewer))

-- Grabaciones y Capturas
--Name: "config.shortcuts.screenrecord"
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(sys_prog.screenrecord))
--Name: "config.shortcuts.screenrecord_region"
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd(sys_prog.screenrecord_region))
--Name: "config.shortcuts.quickfilemanager"
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd(sys_prog.quickFileManager))
--Name: "config.shortcuts.screenshot"
hl.bind("Print", hl.dsp.exec_cmd(sys_prog.screenshot))
--Name: "config.shortcuts.screenshotcut"
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(sys_prog.screenshotcut))

--Title: common.categories.window_management

-- Gestión de Ventanas en Mosaico / Flotantes
--Name: "config.shortcuts.togglesplit"
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
--Name: "config.shortcuts.pseudo"
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
--Name: "config.shortcuts.close"
hl.bind(mainMod .. " + W", hl.dsp.window.close())
--Name: "config.shortcuts.float"
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
--Name: "config.shortcuts.kill"
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.window.kill())

--Title: common.categories.focus_management

-- Movimiento de Foco Direccional
--Name: "config.shortcuts.focus_down"
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))
--Name: "config.shortcuts.focus_left"
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
--Name: "config.shortcuts.focus_right"
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
--Name: "config.shortcuts.focus_up"
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))

-- Arrastrar y redimensionar con mouse
--Name: "config.shortcuts.drag"
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
--Name: "config.shortcuts.resize"
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

--Title: common.categories.workspace_management

-- Gestión de Escritorios (Workspaces)
--Name: "config.shortcuts.overview"
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd(sys_prog.overview))
--Name: "config.shortcuts.workspace_next"
hl.bind(mainMod .. " + CTRL + Tab", hl.dsp.focus({ workspace = "e+1" }))
--Name: "config.shortcuts.workspace_prev"
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "e-1" }))

-- Alt+Tab estilo Windows (TabCycle)
--Name: "config.shortcuts.tabcycle_next"
hl.bind("ALT + Tab", hl.dsp.exec_cmd("qs -c CripertoShell ipc call tabcycle next"))
--Name: "config.shortcuts.tabcycle_prev"
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("qs -c CripertoShell ipc call tabcycle prev"))

-- Bucle dinámico para los workspaces 1-10
for i = 1, 10 do
	local key = tostring(i % 10)
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Bucle dinámico para los workspaces 11-20 (Monitor Secundario / Virtual)
for i = 1, 10 do
	local ws = i + 10
	local key = tostring(i % 10)
	hl.bind(mainMod .. " + CTRL + " .. key, hl.dsp.focus({ workspace = ws }))
	hl.bind(mainMod .. " + CTRL + SHIFT + " .. key, hl.dsp.window.move({ workspace = ws }))
end

-- Scroll de workspaces con el mouse
--Name: "config.shortcuts.workspace_prev"
--hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e-1" }))
--Name: "config.shortcuts.workspace_next"
--hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e+1" }))

-- =============================================================================
-- CONTROLES MULTIMEDIA & AUDIO
-- =============================================================================

--Title: common.categories.media

local _xdg_cfg = os.getenv("XDG_CONFIG_HOME")
local _hypr_scripts = ((_xdg_cfg and _xdg_cfg ~= "") and _xdg_cfg or ((os.getenv("HOME") or "") .. "/.config")) .. "/hypr/scripts"

--Name: "config.shortcuts.audio_lower"
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd('"' .. _hypr_scripts .. '/audio-step.sh" down'),
	{ locked = true, repeating = true }
)
--Name: "config.shortcuts.audio_mute"
hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	{ locked = true, repeating = true }
)
--Name: "config.shortcuts.audio_raise"
hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd('"' .. _hypr_scripts .. '/audio-step.sh" up'),
	{ locked = true, repeating = true }
)
--Name: "config.shortcuts.audio_stop"
hl.bind("XF86AudioStop", hl.dsp.exec_cmd("playerctl stop"))

--Name: "config.shortcuts.audio_next"
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
--Name: "config.shortcuts.audio_pause"
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
--Name: "config.shortcuts.audio_play"
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
--Name: "config.shortcuts.audio_prev"
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Submapa de seguridad para la grabación de atajos
hl.define_submap("disabled_binds", function()
	hl.bind("Escape", hl.dsp.submap("reset"))
end)

-- Alt release (liberación) sobre Alt_L/Alt_R: notifica al singleton TabCycle
-- para cerrar overview + reset state. Al estar a nivel raíz se re-registra en cada reload.
hl.bind("Alt_L", hl.dsp.exec_cmd("qs -c CripertoShell ipc call tabcycle release"), { release = true, non_consuming = true })
hl.bind("Alt_R", hl.dsp.exec_cmd("qs -c CripertoShell ipc call tabcycle release"), { release = true, non_consuming = true })

-- CapsLock release: notifica a OsdManager para leer LED de CapsLock sin polling continuo.
hl.bind("CAPS + Caps_Lock", hl.dsp.exec_cmd("qs -c CripertoShell ipc call osd checkCapsLock"), { release = true, non_consuming = true, locked = true })

-- Super press/release: notifica a Quickshell para mostrar números de workspaces al mantener SUPER
-- Usa echo (builtin, ~1ms) → $XDG_RUNTIME_DIR (fallback /dev/shm por usuario) en vez de qs ipc call (~44ms).
-- Quickshell detecta el cambio vía FileView+inotify (cero subprocesos).
local _runtime_dir = os.getenv("XDG_RUNTIME_DIR")
local _super_state_file
if _runtime_dir and _runtime_dir ~= "" then
	_super_state_file = _runtime_dir .. "/qs_super_state"
else
	_super_state_file = "/dev/shm/qs_super_state_" .. (os.getenv("USER") or "user")
end
local _super_state_q = "'" .. _super_state_file:gsub("'", "'\\''") .. "'"

hl.bind("Super_L", hl.dsp.exec_cmd("echo 1 > " .. _super_state_q), { non_consuming = true })
hl.bind("Super_L", hl.dsp.exec_cmd("echo 0 > " .. _super_state_q), { release = true, non_consuming = true })
hl.bind(
	"SUPER + Super_L",
	hl.dsp.exec_cmd("echo 0 > " .. _super_state_q),
	{ release = true, non_consuming = true }
)
hl.bind("Super_R", hl.dsp.exec_cmd("echo 1 > " .. _super_state_q), { non_consuming = true })
hl.bind("Super_R", hl.dsp.exec_cmd("echo 0 > " .. _super_state_q), { release = true, non_consuming = true })
hl.bind(
	"SUPER + Super_R",
	hl.dsp.exec_cmd("echo 0 > " .. _super_state_q),
	{ release = true, non_consuming = true }
)
