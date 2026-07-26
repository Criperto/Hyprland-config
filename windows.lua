hl.config({
    ecosystem = { no_update_news = true },
    xwayland  = { force_zero_scaling = true },
    misc = {
        enable_anr_dialog = false,
        enable_swallow = true,
    },
})

--- Window rules
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "floating_windows",
    match = { class = ".*" },
    float = false,
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

hl.window_rule({
    name  = "move-twintaillauncher",
    match = { class = "twintaillauncher" },
    center = true,
    float  = true,
})

hl.window_rule({
    name  = "move-honkersrailway",
    match = { class = "The Honkers Railway Launcher" },
    center = true,
    float  = true,
})

hl.window_rule({
    name  = "Picture-in-Picture",
    match = { title = "Picture-in-Picture" },
    size   = "1000 600",
    center = true,
    float  = true,
})

hl.window_rule({
    name  = "sone-miniplayer",
    match = { class = "io.github.lullabyX.sone", title = "SONE Miniplayer" },
    no_blur     = true,
    border_size = 0,
    no_shadow   = true,
})

hl.window_rule({
    name  = "xdg-portal-gtk",
    match = { class = "xdg-desktop-portal-gtk" },
    float = true,
    center = true,
    no_blur     = true,
    border_size = 0,
    no_shadow   = true,
})

hl.window_rule({
    name  = "xdg-portal-kde",
    match = { class = "org.freedesktop.impl.portal.desktop.kde" },
    float = true,
    center = true,
    no_blur     = true,
    border_size = 0,
    no_shadow   = true,
})

hl.window_rule({
    name  = "xdg-portal-lxqt",
    match = { class = "xdg-desktop-portal-lxqt" },
    float = true,
    center = true,
    no_blur     = true,
    border_size = 0,
    no_shadow   = true,
})

hl.window_rule({
    name  = "qs_windows",
    match = { class = "org.quickshell|quickshell" },
    float = true,
})

--- Layer rules (orden de z-index para Quickshell)
hl.layer_rule({ name = "overview",          match = { namespace = "qs-overview" },            order = 52 })
hl.layer_rule({ name = "wallpaper",         match = { namespace = "qs-wallpaper-picker" },    order = 51 })
hl.layer_rule({ name = "gameoverlay",       match = { namespace = "gameoverlay" },            order = 50 })
hl.layer_rule({ name = "dock",              match = { namespace = "qs-dock" },                order = 13  })
hl.layer_rule({ name = "dock-menu",         match = { namespace = "qs-dock-menu" },           order = 12  })
hl.layer_rule({ name = "dock-preview",      match = { namespace = "qs-dock-preview" },        order = 11  })
hl.layer_rule({ name = "dock-edge",         match = { namespace = "qs-dock-edge" },           order = 10  })
hl.layer_rule({ name = "bluetooth-shell",   match = { namespace = "qs-bluetooth" },           order = 9  })
hl.layer_rule({ name = "emoji_picker",      match = { namespace = "qs-emoji-picker" },        order = 8  })
hl.layer_rule({ name = "mixer",             match = { namespace = "qs-mixer" },               order = 7  })
hl.layer_rule({ name = "customlauncher",    match = { namespace = "qs-custom-launcher" },     order = 6  })
hl.layer_rule({ name = "clipboard",         match = { namespace = "qs-clipboard-launcher" },  order = 5  })
hl.layer_rule({ name = "applancher",        match = { namespace = "qs-app-launcher" },        order = 4  })
hl.layer_rule({ name = "osd_notifications", match = { namespace = "notif_osd" },              order = 3  })
hl.layer_rule({ name = "polkit",            match = { namespace = "qs-polkit" },              order = 2  })
hl.layer_rule({ name = "sudoask",           match = { namespace = "qs-asksudo" },             order = 1  })


-- Blur unificado para todas las superficies de Quickshell
hl.layer_rule({
    name  = "qs_blur",
    match = { namespace = "(.*_osd|qs-.*|wlogout|gameoverlay)" },
    blur         = true,
    ignore_alpha = 0.5,
})

hl.layer_rule({
    name  = "qs_force_blur",
    match = { namespace = "(qsf-.*|qs-dock|qsf-app-launcher|qsf-custom-launcher|qs-dock-preview|qs-dock-menu|status_bar|.*_applet|notif_osd)" },
    blur         = true,
    ignore_alpha = 0.1,
})






-- 1. Forzar que la ventana principal de la biblioteca se quede en mosaico (tile)
hl.window_rule({
    match = { class = "^(steam)$", title = "^(Steam)$" },
    tile = true
})

-- 2. Hacer que absolutamente todo lo demás de Steam flote por defecto
hl.window_rule({
    match = { class = "^(steam)$", title = "negative:^(Steam)$" },
    float = true
})

-- 3. Fix definitivo para los menús del click derecho (ventanas sin título)
hl.window_rule({
    match = { class = "^(steam)$", title = "^$" },
    stay_focused = true,
    min_size = { 1, 1 },
    rounding = 0
})


