hl.config({
	ecosystem = {
		no_update_news = true,
		enforce_permissions = false,
		no_donation_nag = true,
	},
	xwayland = {
		use_nearest_neighbor = true,
		force_zero_scaling = true,
		enabled = true,
	},
	misc = {
		disable_splash_rendering = true,
		animate_mouse_windowdragging = false,
		animate_manual_resizes = true,
		focus_on_activate = false,
		session_lock_xray = true,
		mouse_move_focuses_monitor = true,
		close_special_on_empty = true,
		middle_click_paste = true,
		anr_missed_pings = 3,
		enable_anr_dialog = false,
		enable_swallow = true,
	},
	render = {
		cm_auto_hdr = 0,
		cm_enabled = true,
		new_render_scheduling = false,
		direct_scanout = 0,
		use_fp16 = 2,
		use_shader_blur_blend = true,
	},
})

--- Window rules
hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

hl.window_rule({
	name = "floating_windows",
	match = { class = ".*" },
	float = false,
})

hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

hl.window_rule({
	name = "move-hyprland-run",
	match = { class = "hyprland-run" },
	move = "20 monitor_h-120",
	float = true,
})

hl.window_rule({
	name = "move-twintaillauncher",
	match = { class = "twintaillauncher" },
	center = true,
	float = true,
})

hl.window_rule({
	name = "move-honkersrailway",
	match = { class = "The Honkers Railway Launcher" },
	center = true,
	float = true,
})

hl.window_rule({
	name = "Picture-in-Picture",
	match = { title = "Picture-in-Picture" },
	size = "1000 600",
	center = true,
	float = true,
})

hl.window_rule({
	name = "sone-miniplayer",
	match = { class = "io.github.lullabyX.sone", title = "SONE Miniplayer" },
	no_blur = true,
	border_size = 0,
	no_shadow = true,
})

hl.window_rule({
	name = "xdg-portal-gtk",
	match = { class = "xdg-desktop-portal-gtk" },
	float = true,
	center = true,
	no_blur = true,
	border_size = 0,
	no_shadow = true,
})

hl.window_rule({
	name = "termfilechooser",
	match = { class = "termfilechooser" },
	float = true,
	center = true,
	size = "1000 650",
	border_size = 0,
})

hl.window_rule({
	name = "xdg-portal-lxqt",
	match = { class = "xdg-desktop-portal-lxqt" },
	float = true,
	center = true,
	no_blur = true,
	border_size = 0,
	no_shadow = true,
})

hl.window_rule({
	name = "qs_floating_windows",
	match = {
		class = "org.quickshell|quickshell",
		title = "^(qs-config|qs-shortcuts-viewer|qs-notes)$",
	},
	float = true,
	center = true,
})

--- Layer rules (orden de z-index para Quickshell; en Hyprland menor order se dibuja encima / al final)
hl.layer_rule({ name = "overview", match = { namespace = "qs-overview" }, order = 52 })
hl.layer_rule({ name = "wallpaper", match = { namespace = "qs-wallpaper-picker" }, order = 51 })
hl.layer_rule({ name = "gameoverlay", match = { namespace = "gameoverlay" }, order = 50 })
hl.layer_rule({ name = "welcome", match = { namespace = "(qs|qsf)-welcome" }, order = 49 })
hl.layer_rule({ name = "dock", match = { namespace = "qs-dock" }, order = 13 })
hl.layer_rule({ name = "dock-menu", match = { namespace = "qs-dock-menu" }, order = 12 })
hl.layer_rule({ name = "dock-preview", match = { namespace = "qs-dock-preview" }, order = 11 })
hl.layer_rule({ name = "dock-edge", match = { namespace = "qs-dock-edge" }, order = 10 })
hl.layer_rule({ name = "bluetooth-shell", match = { namespace = "qs-bluetooth" }, order = 9 })
hl.layer_rule({ name = "mixer", match = { namespace = "qs-mixer" }, order = 7 })
hl.layer_rule({ name = "customlauncher", match = { namespace = "(qs|qsf)-custom-launcher" }, order = 6 })
hl.layer_rule({ name = "clipboard", match = { namespace = "(qs|qsf)-clipboard-launcher" }, order = 5 })
hl.layer_rule({ name = "applancher", match = { namespace = "(qs|qsf)-app-launcher" }, order = 4 })
hl.layer_rule({ name = "osd_notifications", match = { namespace = "notif_osd" }, order = 3 })
hl.layer_rule({ name = "polkit", match = { namespace = "qs-polkit" }, order = -90 })
hl.layer_rule({ name = "sudoask", match = { namespace = "qs-asksudo" }, order = -100 })

-- Blur unificado para todas las superficies de Quickshell
hl.layer_rule({
	name = "qs_blur",
	match = { namespace = "(.*_osd|qs-.*|wlogout|gameoverlay)" },
	blur = true,
	ignore_alpha = 0.5,
})

hl.layer_rule({
	name = "qs_force_blur",
	match = {
		namespace = "(qsf-.*|qs-dock|qs-app-launcher|qs-custom-launcher|qs-clipboard-launcher|qsf-app-launcher|qsf-custom-launcher|qs-dock-preview|qs-dock-menu|status_bar|.*_applet|notif_osd)",
	},
	blur = true,
	ignore_alpha = 0.1,
})

-- hl.window_rule({ match = { class = ".*" }, float = true })

-- 1. Forzar que la ventana principal de la biblioteca se quede en mosaico (tile)
hl.window_rule({
	match = { class = "^(steam)$", title = "^(Steam)$" },
	tile = true,
})

-- 2. Hacer que absolutamente todo lo demás de Steam flote por defecto
hl.window_rule({
	match = { class = "^(steam)$", title = "negative:^(Steam)$" },
	float = true,
})

-- 3. Fix definitivo para los menús del click derecho (ventanas sin título)
hl.window_rule({
	match = { class = "^(steam)$", title = "^$" },
	stay_focused = true,
	min_size = { 1, 1 },
	rounding = 0,
})
