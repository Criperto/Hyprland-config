-- Módulo de programas — importar con: local prog = require("programs")
local M = {}

M.qsreload      = "qs-reload"
M.overview      = "qs ipc call overview toggle"
M.browser       = "zen-browser"
M.calculator    = "gnome-calculator"
M.emojiPicker   = "qs -p ~/.config/quickshell/emoji_picker/emoji-picker.qml"
M.fileManager   = "pcmanfm-qt"
M.gameoverlay   = "qs ipc call gameOverlay toggle"
M.lock          = "loginctl lock-session"
M.mail          = 'zen-browser "mail.proton.me/u/0/inbox"'
M.menu          = "qs ipc call panel launcher"
M.mixer         = "qs ipc call mixer open"
M.screenrecord  = "~/.config/hypr/scripts/record-toggle.sh"
M.screenrecord_region = "~/.config/hypr/scripts/record-toggle.sh --region"
M.screenshot    = "~/.config/hypr/scripts/screenshot.sh"
M.screenshotcut = "~/.config/hypr/scripts/slurp-custom.sh"
M.terminal      = "kitty"
--M.togglewindows = "~/.config/hypr/scripts/toggle_float.sh"
M.tools         = "sone"
M.wallpaper     = "qs -p ~/.config/quickshell/wallpaper_selector/wallpaper-picker.qml"
M.wlogout       = "qs -p ~/.config/quickshell/wlogout/shell.qml"
M.clipboard     = "qs ipc call panel clipboard"
M.anime         = "env QT_FORCE_HTTP1_1=1 qs -p ~/.config/quickshell/anime/shell.qml"

-- App de configuración nueva (Quickshell, embebida en el shell)
M.configApp = "qs ipc call configApp toggle"

-- Editor de .lua de Hyprland (launcher custom) — antes en SUPER+I
M.config = [[CUSTOM_ICON="settings.svg" CUSTOM_LIST_CMD="find $HOME/.config/hypr/ -maxdepth 1 \( -name '*.lua' -o -name '*.conf' \) -printf '%f\n' | sed -E 's/\.(lua|conf)$//'" CUSTOM_EXEC_CMD="xargs -I{} sh -c 'test -f \"$HOME/.config/hypr/{}.lua\" && exec kitty nvim \"$HOME/.config/hypr/{}.lua\"; exec kitty nvim \"$HOME/.config/hypr/{}.conf\"'" CUSTOM_PLACEHOLDER="Configuraciones:" CUSTOM_TOKENIZE=1 CUSTOM_MATCH=fuzzy qs -p ~/.config/quickshell/launcher/custom-launcher.qml]]

M.quickFileManager = "~/.config/quickshell/scripts/file-explorer.sh"

M.quickTerminal = [[CUSTOM_FORMAT="f" CUSTOM_EXEC_CMD='fish -c "$1 &"' CUSTOM_PLACEHOLDER="Ejecutar..." CUSTOM_ICON="terminal.svg" qs -p ~/.config/quickshell/launcher/custom-launcher.qml]]

--M.test = "qs -p ~/.config/quickshell/Designs/kitchen-sink.qml"

return M
