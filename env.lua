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
hl.env("QSG_RHI_BACKEND",               "vulkan")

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
hl.env("QS_CONFIG_NAME", "CripertoShell")
-- hl.env("QSG_NO_VSYNC", "1")

-- hl.env() no expande variables, por eso PATH es el valor completo explícito
hl.env("PATH", os.getenv("HOME") .. "/.local/bin:/usr/local/bin:/usr/bin:/usr/bin/site_perl:/usr/bin/vendor_perl:/usr/bin/core_perl")
