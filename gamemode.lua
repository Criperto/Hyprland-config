local runtime_dir = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local file = io.open(runtime_dir .. "/hyprland-gamemode", "r")
local active = false
if file then
    local content = file:read("*all")
    if content then
        active = content:gsub("%s+", "") == "true"
    end
    file:close()
end

if active then
    hl.config({
        general = {
            border_size = 0,
            gaps_in = 0,
            gaps_out = 0,
            float_gaps = 0,
            gaps_workspaces = 0,
            allow_tearing = true,
            snap = {
                enabled = false,
            },
        },
        decoration = {
            rounding = 0,
            active_opacity = 1.0,
            inactive_opacity = 1.0,
            fullscreen_opacity = 1.0,
            dim_inactive = false,
            dim_modal = false,
            dim_special = 0.0,
            dim_around = 0.0,
            screen_shader = "",
            shadow = {
                enabled = false,
            },
            glow = {
                enabled = false,
            },
            motion_blur = {
                enabled = false,
            },
            wobble = {
                enabled = false,
            },
            blur = {
                enabled = false,
                special = false,
                popups = false,
                input_methods = false,
                xray = false,
                proportional = false,
            },
        },
        animations = {
            enabled = false,
        },
        group = {
            groupbar = {
                blur = false,
            },
        },
        misc = {
            animate_manual_resizes = false,
            animate_mouse_windowdragging = false,
            session_lock_xray = false,
            session_lock_blur = false,
        },
        render = {
            use_shader_blur_blend = false,
            ctm_animation = 0,
            direct_scanout = 2, -- solo aplica bypass real si no_hardware_cursors = 0 o 2
        },
        -- Descomentar si querés habilitar direct_scanout real en juegos fullscreen:
        -- cursor = {
        --     no_hardware_cursors = 0,
        -- },
    })

    if hl.plugin and hl.plugin.hyprglass then
        hl.plugin.hyprglass.config({
            enabled = false,
            layers = {
                enabled = false,
            },
        })
    end

    -- Forzar opacidad 1.0 (incluyendo fullscreen) y bloquear wobble/glow/blur/shadow en todas las ventanas
    hl.window_rule({
        name = "gamemode-opaque-override",
        match = { class = ".*" },
        opaque = true,
        no_wobble = true,
        no_glow = true,
        no_blur = true,
        no_shadow = true,
    })
end
