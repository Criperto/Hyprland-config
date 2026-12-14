local home = os.getenv("HOME") or ""
local xdg_cfg = os.getenv("XDG_CONFIG_HOME")
if not xdg_cfg or xdg_cfg == "" then
	xdg_cfg = home .. "/.config"
end

local function _file_exists(path)
	local f = io.open(path, "r")
	if f then
		f:close()
		return true
	end
	return false
end

local function _any_exists(paths)
	for _, p in ipairs(paths) do
		if _file_exists(p) then
			return true
		end
	end
	return false
end

local function _merge_env_list(cur, prefix_entries, fallback_entries)
	local seen = {}
	local out = {}
	local function add(e)
		if e and e ~= "" and not seen[e] then
			seen[e] = true
			out[#out + 1] = e
		end
	end
	for _, e in ipairs(prefix_entries or {}) do
		add(e)
	end
	if cur and cur ~= "" then
		for part in cur:gmatch("[^:]+") do
			add(part)
		end
	end
	for _, e in ipairs(fallback_entries or {}) do
		add(e)
	end
	return table.concat(out, ":")
end

-- Terminal por defecto (mantener literal simple para compatibilidad con WelcomeAppsPage)
hl.env("TERMINAL", "kitty")

-- Cursores (mantener literales simples para compatibilidad con apply-cursor-theme.sh / IconThemeState)
local xdg_data = os.getenv("XDG_DATA_HOME")
if not xdg_data or xdg_data == "" then
	xdg_data = home .. "/.local/share"
end
local cursor_theme = _any_exists({
	home .. "/.icons/WinSur-dark-cursors/index.theme",
	home .. "/.icons/WinSur-dark-cursors",
	xdg_data .. "/icons/WinSur-dark-cursors/index.theme",
	xdg_data .. "/icons/WinSur-dark-cursors",
	"/usr/share/icons/WinSur-dark-cursors/index.theme",
	"/usr/share/icons/WinSur-dark-cursors",
}) and "WinSur-dark-cursors" or "Adwaita"
hl.env("XCURSOR_THEME",    cursor_theme)
hl.env("XCURSOR_SIZE",     "24")
hl.env("HYPRCURSOR_THEME", cursor_theme)
hl.env("HYPRCURSOR_SIZE",  "24")

-- Tema Qt
if _file_exists("/usr/lib/qt6/plugins/styles/libkvantum.so") or _file_exists("/usr/bin/kvantummanager") then
	hl.env("QT_STYLE_OVERRIDE", "Kvantum")
end
if _file_exists("/usr/lib/qt6/plugins/platformthemes/libqt6ct.so") or _file_exists("/usr/bin/qt6ct") then
	hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
end
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")

-- Detección dinámica de GPU (DRM card0..9) y Vulkan ICD por hardware (evita Vulkan en VM o sin driver)
local function detect_gpus()
	local g = { amd = false, intel = false, nvidia = false }
	for i = 0, 9 do
		local f = io.open("/sys/class/drm/card" .. i .. "/device/vendor", "r")
		if f then
			local raw = f:read("*a")
			f:close()
			local v = raw and raw:match("0x%x+")
			if v then
				v = v:lower()
				if v == "0x1002" then g.amd = true end
				if v == "0x8086" then g.intel = true end
				if v == "0x10de" then g.nvidia = true end
			end
		end
	end
	return g
end

local gpu = detect_gpus()
local has_amd_vulkan = gpu.amd and _any_exists({
	"/usr/share/vulkan/icd.d/radeon_icd.json",
	"/usr/share/vulkan/icd.d/radeon_icd.x86_64.json",
	"/usr/share/vulkan/icd.d/amd_icd64.json",
	"/etc/vulkan/icd.d/radeon_icd.json",
	"/etc/vulkan/icd.d/radeon_icd.x86_64.json",
})
local has_intel_vulkan = gpu.intel and _any_exists({
	"/usr/share/vulkan/icd.d/intel_icd.json",
	"/usr/share/vulkan/icd.d/intel_icd.x86_64.json",
	"/usr/share/vulkan/icd.d/intel_hasvk_icd.json",
	"/usr/share/vulkan/icd.d/intel_hasvk_icd.x86_64.json",
	"/etc/vulkan/icd.d/intel_icd.json",
	"/etc/vulkan/icd.d/intel_icd.x86_64.json",
})
local has_nvidia_vulkan = gpu.nvidia and _any_exists({
	"/usr/share/vulkan/icd.d/nvidia_icd.json",
	"/usr/share/vulkan/icd.d/nvidia_icd.x86_64.json",
	"/etc/vulkan/icd.d/nvidia_icd.json",
	"/etc/vulkan/icd.d/nvidia_icd.x86_64.json",
})

local use_vulkan = has_amd_vulkan or has_intel_vulkan or (has_nvidia_vulkan and not gpu.amd and not gpu.intel)
hl.env("QSG_RHI_BACKEND", use_vulkan and "vulkan" or "opengl")

-- Aceleración y compatibilidad Wayland específica para NVIDIA (solo GPU única/primaria;
-- en laptops híbridas Optimus AMD/Intel + NVIDIA evita romper la iGPU)
if gpu.nvidia and not gpu.amd and not gpu.intel then
	hl.env("LIBVA_DRIVER_NAME", "nvidia")
	hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
	hl.env("NVD_BACKEND", "direct")
	hl.env("GBM_BACKEND", "nvidia-drm")
end

-- Backends de aplicaciones (con fallback a XWayland cuando corresponde)
hl.env("CLUTTER_BACKEND",              "wayland,x11")
hl.env("SDL_VIDEODRIVER",              "wayland,x11")
hl.env("GDK_BACKEND",                  "wayland,x11")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("MOZ_ENABLE_WAYLAND",           "1")

-- Sesión XDG
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE",    "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
if _file_exists("/etc/xdg/menus/arch-applications.menu") then
	hl.env("XDG_MENU_PREFIX", "arch-")
end
hl.env("GTK_USE_PORTAL", "1")

-- Integración CripertoShell / Quickshell
hl.env("SUDO_ASKPASS", home .. "/.local/bin/qs-asksudo")
hl.env("QML_IMPORT_PATH", _merge_env_list(os.getenv("QML_IMPORT_PATH"), {
	xdg_cfg .. "/quickshell",
	xdg_cfg,
}))

-- Preservar PATH heredado anteponiendo ~/.local/bin y garantizando rutas estándar de Arch
hl.env("PATH", _merge_env_list(os.getenv("PATH"), {
	home .. "/.local/bin",
}, {
	"/usr/local/bin",
	"/usr/bin",
	"/usr/bin/site_perl",
	"/usr/bin/vendor_perl",
	"/usr/bin/core_perl",
}))
