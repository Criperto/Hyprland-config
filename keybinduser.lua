local mainMod = "SUPER"

-- =============================================================================
-- 1. APLICACIONES DE USUARIO GENÉRICAS
-- =============================================================================

--Title: common.categories.apps

--Name: "config.shortcuts.terminal" --CustomName: "Super Term"
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd("kitty -e fish"))
--Name: "config.shortcuts.filemanager" --CustomName: "Abrir explorador de archivos principal."
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("thunar"))
--Name: "config.shortcuts.browser" --CustomName: "Abrir navegador web."
hl.bind(mainMod .. " + Z", hl.dsp.exec_cmd("helium-browser"))
--Name: "config.shortcuts.taskmanager" --CustomName: "administrador de tareas"
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("kitty --title btm btm"))

-- Teclas de hardware / XF86
--Name: "config.shortcuts.calculator"
hl.bind("XF86Calculator", hl.dsp.exec_cmd("gnome-calculator"))
--Name: "config.shortcuts.explorer" --CustomName: "Abrir explorador de archivos en carpeta personal."
hl.bind("XF86EXPLORER", hl.dsp.exec_cmd("thunar ~/"))

--Name: "config.shortcuts.notas" --CustomName: "Notas"
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("criperto.notes"))

-- =============================================================================
-- 2. ATAJOS LOCALES / PERSONALES
-- =============================================================================
-- Carga atajos específicos del usuario (cuentas privadas, servicios propios, etc.)
pcall(require, "keybinduser.local")

--Name: "config.shortcuts.spotify" --CustomName: "Spotify"
hl.bind("XF86TOOLS", hl.dsp.exec_cmd("spotify-launcher"))
