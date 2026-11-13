hl.config({
    input = {
        touchdevice = {
            enabled = true,
        },
        tablet = {
            left_handed = false,
            relative_input = false,
            enabled = false,
        },
        special_fallthrough = false,
        focus_on_close = 0,
        swallow_focus_click = false,
        repeat_delay = 600,
        repeat_rate = 25,
        numlock_by_default = false,
        mouse_refocus = false,
        left_handed = false,
        follow_mouse_shrink = 0,
        kb_layout = "us,es",
        kb_variant = "",
        kb_model   = "",
        kb_options = "grp:win_space_toggle",
        kb_rules   = "",

        accel_profile = "flat",
        force_no_accel = true,
        follow_mouse = 1,
        sensitivity = 0.00,

        touchpad = {
            drag_lock = false,
            drag_3fg = 0,
            middle_button_emulation = false,
            tap_and_drag = true,
            clickfinger_behavior = false,
            natural_scroll = false,
            tap_to_click = true,
            disable_while_typing = true,
        },
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })


