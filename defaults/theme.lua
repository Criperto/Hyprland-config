-- Carga colores generados por matugen (~/.cache/wal/colors-hyprland.conf) — regenerar con: hyprctl reload tras aplicar tema
local function load_wal()
	local c = {}
	local home = os.getenv("HOME") or ""
	local xdg_cache = os.getenv("XDG_CACHE_HOME")
	if not xdg_cache or xdg_cache == "" then
		xdg_cache = home .. "/.cache"
	end
	local f = io.open(xdg_cache .. "/wal/colors-hyprland.conf", "r")
	if not f then
		return c
	end
	for line in f:lines() do
		local k, v = line:match("^%$(%w+)%s*=%s*(.-)%s*$")
		if k then
			c[k] = v
		end
	end
	f:close()
	return c
end
local wal = load_wal()
local active_c1 = (wal.color1 and wal.color1 ~= "") and wal.color1 or "rgb(8881FF)"
local active_c2 = (wal.color2 and wal.color2 ~= "") and wal.color2 or "rgb(9B7FEB)"
local inactive_bg = (wal.background and wal.background ~= "") and wal.background or "rgb(161027)"

hl.config({
	general = {
		no_focus_fallback = false,
		snap = {
			respect_gaps = false,
			border_overlap = false,
			monitor_gap = 10,
			window_gap = 10,
			enabled = false,
		},
		hover_icon_on_border = false,
		extend_border_grab_area = 15,
		gaps_in = 3,
		gaps_out = 10,
		gaps_workspaces = 50,
		border_size = 0,
		col = {
			active_border = { colors = { active_c1, active_c2 }, angle = 90 },
			inactive_border = inactive_bg,
		},
		resize_on_border = true,
		allow_tearing = true,
		layout = "dwindle",
	},

	decoration = {
		motion_blur = {
			samples = 7,
			enabled = false,
		},
		wobble = {
			intensity = 0.50,
			mass = 1.0,
			damping = 12,
			stiffness = 400,
			mesh = 20,
			enabled = false,
		},
		border_part_of_window = true,
		dim_modal = true,
		shadow = {
			sharp = false,
			scale = 1.00,
			render_power = 2,
			range = 2,
			enabled = false,
		},
		dim_special = 0.20,
		dim_strength = 0.50,
		dim_inactive = false,
		glow = {
			enabled = false,
			range = 100,
			render_power = 4,
			color = "rgba(ff000040)",
			color_inactive = "rgba(ffffff18)",
		},
		rounding_power = 2.00,
		rounding = 20,
		active_opacity = 1.00,
		inactive_opacity = 1.00,
		blur = {
			drops = {
				speed = 3.0,
			},
			heat_shimmer = {
				speed = 1.0,
			},
			ripple = {
				duration = 0.45,
				width = 32,
				radius = 400,
				strength = 30.0,
			},
			water = {
				duration = 12.0,
				damping = 0.95,
				speed = 0.76,
				radius = 20,
				strength = 32.0,
			},
			fluid_jar = {
				distortion = 8.0,
				turbulence = 1.2,
				precision = 2.0,
				mass = 1.4,
				fill_amount = 0.50,
				speed = 3.7,
				color = "rgba(3399ffcc)",
			},
			haze = {
				iridescence = 0.14,
				intensity = 0.12,
			},
			aurora = {
				color2 = "rgba(4dffff7a)",
				color1 = "rgba(f0a0ff29)",
				intensity = 0.35,
				speed = 1.0,
			},
			acrylic = {
				tint = "rgba(0000001f)",
				aberration = 0.045,
				clarity = 0.82,
				bulb = 52,
				refraction = 22.0,
			},
			glass = {
				roughness = 0.23,
				refraction = 3.7,
				size = 44,
			},
			variant = "kawase",
			proportional = false,
			enabled = true,
			size = 3,
			passes = 3,
			ignore_opacity = true,
			new_optimizations = true,
			xray = false,
			noise = 0.01200,
			contrast = 1.096,
			brightness = 1.000,
			vibrancy = 0.200,
			vibrancy_darkness = 0.2,
			special = true,
			popups = true,
			popups_ignorealpha = 0.2,
			input_methods = false,
			input_methods_ignorealpha = 0.2,
		},
	},

	animations = {
		workspace_wraparound = false,
		enabled = true,
	},

	dwindle = {
		precise_mouse_move = false,
		smart_resizing = true,
		default_split_ratio = 1.00,
		force_split = 0,
		preserve_split = true,
		smart_split = false,
	},

	master = {
		drop_at_cursor = true,
		smart_resizing = true,
		new_on_top = false,
		mfact = 0.55,
		orientation = "left",
		new_status = "master",
	},

	misc = {
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
	},
})

-- Bezier curves
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.curve("easeInOutExpo", { type = "bezier", points = { { 0.87, 0 }, { 0.13, 1 } } })
hl.curve("menu_decel", { type = "bezier", points = { { 0.1, 1 }, { 0, 1 } } })
hl.curve("emphasizedDecel", { type = "bezier", points = { { 0.05, 0.7 }, { 0.1, 1 } } })
hl.curve("emphasizedAccel", { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })

-- Animations — Windows
hl.animation({ leaf = "windows", enabled = true, speed = 3, bezier = "quick" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3, bezier = "quick", style = "popin" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "quick", style = "popin" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, bezier = "easeInOutExpo", style = "slide" })

-- Animations — Borders
hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 8, bezier = "default" })

-- Animations — Fade
hl.animation({ leaf = "fade", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })

-- Animations — Layers
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })

-- Animations — Workspaces (end-4 style)
hl.animation({ leaf = "workspaces", enabled = true, speed = 7, bezier = "menu_decel", style = "slide" })
hl.animation({
	leaf = "specialWorkspaceIn",
	enabled = true,
	speed = 2.8,
	bezier = "emphasizedDecel",
	style = "slidevert",
})
hl.animation({
	leaf = "specialWorkspaceOut",
	enabled = true,
	speed = 1.2,
	bezier = "emphasizedAccel",
	style = "slidevert",
})

-- Animations — Misc
hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 7, bezier = "quick" })

if hl.plugin and hl.plugin.hyprglass then
	local hg = hl.plugin.hyprglass

	hg.config({
		enabled = true, -- ventanas con vidrio
		default_theme = "dark", -- "light" para tema claro
		default_preset = "pomme",
		blur_iterations = 3, -- bajalo a 2 si tu GPU sufre

		-- Calibración afinada para igualar el shader LiquidGlass (rim light, bisel y tinte oscuro)
		dark = {
			-- Brillo rim y bisel especular
			bevel_strength = 0.85, -- borde nítido iluminado
			bevel_size = 2.0, -- grosor del bisel en píxeles
			bevel_angle = 325.0, -- luz direccional desde arriba a la izquierda
			bevel_shadow = 0.20, -- sombra suave en el borde opuesto
			fresnel_strength = 0.45, -- resplandor rim perimetral suave
			fresnel_tint = 0.00, -- blanco cristalino sin teñir
			specular_strength = 0.35, -- destello especular superior
			specular_angle = 325.0,

			-- Tinte y colorimetría
			tint_color = 0x1f000000, -- negro al 12% de opacidad (equivalente a #000000 tintAmount 0.12)
			saturation = 1.25, -- saturación realzada para colores vivos
			contrast = 1.05, -- profundidad de contraste sutil

			-- Refracción física
			refraction_strength = 0.40, -- distorsión refractiva elegante
			edge_thickness = 0.035, -- profundidad del borde hacia el centro
			chromatic_aberration = 0.06, -- dispersión cromática RGB idéntica al shader
		},

		layers = {
			enabled = true, -- barra, dock, notificaciones, launcher...
			preset = "pomme",
			mask_threshold = 0.05, -- alpha mínimo para recibir vidrio (barra y dock usan 0.25)
			mask_feather = 0.02, -- suavizado de transición en bordes antialiasing
		},
	})

	-- Ventanas donde el vidrio molesta o no sirve
	hl.window_rule({ match = { fullscreen = true }, tag = "+hyprglass_disabled" })
	hl.window_rule({ match = { class = "mpv" }, tag = "+hyprglass_disabled" })
end
