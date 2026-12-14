local function _is_uwsm_active()
	local f = os.getenv("UWSM_FINALIZE_VARNAMES")
	if f and f ~= "" then
		return true
	end
	local ok = os.execute("command -v uwsm >/dev/null 2>&1 && uwsm check is-active >/dev/null 2>&1")
	return ok == true or ok == 0
end

local function _spawn_managed(slice, unit_name, cmd)
	if _is_uwsm_active() then
		local unit_flag = unit_name and (" -u " .. unit_name) or ""
		hl.exec_cmd(
			"uwsm app -s " .. slice
			.. " -t service" .. unit_flag
			.. " -p PartOf=graphical-session.target"
			.. " -p After=graphical-session.target"
			.. " -- " .. cmd
		)
	else
		hl.exec_cmd(cmd)
	end
end

hl.on("hyprland.start", function()
	local uwsm_on = _is_uwsm_active()

	if uwsm_on then
		hl.exec_cmd("sh -c 'uwsm finalize; systemctl --user start --no-block wayland-wm-app-daemon.service >/dev/null 2>&1 || true'")
	end

	-- Shell principal (CripertoShell) en session-graphical.slice
	_spawn_managed(
		"s",
		"cripertoshell.service",
		"sh -c 'CFG=\"${XDG_CONFIG_HOME:-$HOME/.config}\"; export QML_IMPORT_PATH=\"$CFG/quickshell:$CFG${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}\"; command -v criperto-user-init >/dev/null 2>&1 && criperto-user-init --first-boot; exec quickshell -c CripertoShell -d'"
	)

	-- Daemons de sesión en background-graphical.slice (evita duplicar si ya corren por systemd user)
	_spawn_managed(
		"b",
		"criperto-hypridle.service",
		"sh -c 'systemctl --user is-active --quiet hypridle.service 2>/dev/null && exit 0; pkill -x hypridle 2>/dev/null || true; exec hypridle -c \"${XDG_CONFIG_HOME:-$HOME/.config}/hypr/conf/hypridle.conf\"'"
	)
	_spawn_managed(
		"b",
		"criperto-hyprsunset.service",
		"sh -c 'systemctl --user is-active --quiet hyprsunset.service 2>/dev/null && exit 0; bash \"${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/check_gamma.sh\" >/dev/null 2>&1 || true; exec hyprsunset'"
	)
	_spawn_managed(
		"b",
		"criperto-playerctld.service",
		"playerctld daemon"
	)
	_spawn_managed(
		"b",
		"criperto-cliphist-text.service",
		"wl-paste --type text --watch cliphist store"
	)
	_spawn_managed(
		"b",
		"criperto-cliphist-image.service",
		"wl-paste --type image --watch cliphist store"
	)

	-- Solo iniciar gnome-keyring-daemon manualmente si systemd socket/service no lo gestiona
	hl.exec_cmd("sh -c 'systemctl --user is-active --quiet gnome-keyring-daemon.socket 2>/dev/null || systemctl --user is-active --quiet gnome-keyring-daemon.service 2>/dev/null || exec gnome-keyring-daemon --start --components=secrets'")
end)
