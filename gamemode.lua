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
            gaps_in = 0,
            gaps_out = 0,
        },
        decoration = {
            rounding = 0,
            shadow = {
                enabled = false,
            },
            blur = {
                enabled = false,
            },
        },
        animations = {
            enabled = false,
        },
    })

    -- Forzar opacidad 1.0 (sólida) en todas las ventanas durante el modo de juego
    hl.window_rule({
        name = "gamemode-opaque-override",
        match = { class = ".*" },
        opacity = "1.0 override 1.0 override",
    })
end
