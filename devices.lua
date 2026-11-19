-- =============================================================================
-- DISPOSITIVOS Y PERIFÉRICOS BASE
-- =============================================================================
-- Las configuraciones específicas de cada máquina (dispositivos Bluetooth
-- personales, ratones con botones propietarios, scripts locales, etc.)
-- deben definirse en 'devices.local.lua' (ignorado por Git).

-- Cargar configuración local del equipo si existe
do
	local xdg = os.getenv("XDG_CONFIG_HOME")
	local local_path = (xdg and xdg ~= "" and xdg or (os.getenv("HOME") .. "/.config")) .. "/hypr/devices.local.lua"
	local chunk = loadfile(local_path)
	if chunk then
		chunk()
	end
end
