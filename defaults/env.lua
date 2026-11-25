--terminal por defecto
hl.env("TERMINAL",    "kitty")


--cursores
hl.env("XCURSOR_THEME",    "WinSur-dark-cursors")
hl.env("XCURSOR_SIZE",     "24")
hl.env("HYPRCURSOR_THEME", "WinSur-dark-cursors")
hl.env("HYPRCURSOR_SIZE",  "24")

--tema
hl.env("QT_STYLE_OVERRIDE",              "Kvantum")
hl.env("QT_QPA_PLATFORMTHEME",           "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_QPA_PLATFORM",               "wayland")
local function has_hw_gpu()
	local hw_vendors = { ["0x1002"] = true, ["0x8086"] = true, ["0x10de"] = true }
	for i = 0, 3 do
		local f = io.open("/sys/class/drm/card" .. i .. "/device/vendor", "r")
		if f then
			local v = f:read("*a"):match("0x%x+")
			f:close()
			if v and hw_vendors[v:lower()] then
				return true
			end
		end
	end
	return false
end

hl.env("QSG_RHI_BACKEND",               has_hw_gpu() and "vulkan" or "opengl")

--variables de entorno
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("SDL_VIDEODRIVER",  "wayland")
hl.env("GDK_BACKEND",      "wayland,x11")
hl.env("WLR_DRM_NO_MODIFIERS", "1")

--sesion xdg
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE",    "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("XDG_MENU_PREFIX",     "arch-")
hl.env("GTK_USE_PORTAL",      "1")

hl.env("SUDO_ASKPASS", os.getenv("HOME") .. "/.config/quickshell/CripertoShell/modules/polkit/asksudo")
hl.env("QML_IMPORT_PATH", os.getenv("HOME") .. "/.config/quickshell:" .. os.getenv("HOME") .. "/.config")
-- hl.env("QSG_NO_VSYNC", "1")

-- hl.env() no expande variables, por eso PATH es el valor completo explícito
hl.env("PATH", os.getenv("HOME") .. "/.local/bin:/usr/local/bin:/usr/bin:/usr/bin/site_perl:/usr/bin/vendor_perl:/usr/bin/core_perl")
