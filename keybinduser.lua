local mainMod = "SUPER"

-- =============================================================================
-- 0. OVERRIDES LOCALES (cargados ANTES que los defaults; ignorados por Git)
-- =============================================================================
local _local_keys = {}
local _local_names = {}
local _self_line_to_name = {}
local _orig_bind = hl["bind"]

local function _norm_key(k)
	return tostring(k or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""):upper()
end

do
	local xdg = os.getenv("XDG_CONFIG_HOME")
	local hypr_dir = (xdg and xdg ~= "" and xdg or (os.getenv("HOME") .. "/.config")) .. "/hypr"
	local local_path = hypr_dir .. "/keybinduser.local.lua"
	local self_path = hypr_dir .. "/keybinduser.lua"

	local fl = io.open(local_path, "r")
	if fl then
		local pending = nil
		for line in fl:lines() do
			local n = line:match('^%s*%-%-%s*[Nn]ame:%s*"([^"]+)"')
			if n then
				pending = n
			elseif pending and line:match('^%s*hl%.bind%(') then
				_local_names[pending] = true
				pending = nil
			elseif line:match('%S') and not line:match('^%s*%-%-') then
				pending = nil
			end
		end
		fl:close()
	end

	local fs = io.open(self_path, "r")
	if fs then
		local pending = nil
		local lnum = 0
		for line in fs:lines() do
			lnum = lnum + 1
			local n = line:match('^%s*%-%-%s*[Nn]ame:%s*"([^"]+)"')
			if n then
				pending = n
			elseif pending and line:match('^%s*hl%.bind%(') then
				_self_line_to_name[lnum] = pending
				pending = nil
			elseif line:match('%S') and not line:match('^%s*%-%-') then
				pending = nil
			end
		end
		fs:close()
	end

	hl["bind"] = function(keys, action)
		_local_keys[_norm_key(keys)] = true
		return _orig_bind(keys, action)
	end

	local chunk = loadfile(local_path)
	if chunk then
		pcall(chunk)
	end

	hl["bind"] = function(keys, action)
		if _local_keys[_norm_key(keys)] then
			return
		end
		if debug and debug.getinfo then
			local info = debug.getinfo(2, "l")
			local nm = info and _self_line_to_name[info.currentline]
			if nm and _local_names[nm] then
				return
			end
		end
		return _orig_bind(keys, action)
	end
end

-- =============================================================================
-- 1. APLICACIONES DE USUARIO GENÉRICAS (Defaults compartidos)
-- =============================================================================

--Title: common.categories.apps

--Name: "config.shortcuts.terminal" --CustomName: "Super Term"
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd("kitty"))
--Name: "config.shortcuts.filemanager" --CustomName: "Abrir explorador de archivos principal."
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("xdg-open ~"))
--Name: "config.shortcuts.browser" --CustomName: "Abrir navegador web."
hl.bind(mainMod .. " + Z", hl.dsp.exec_cmd("xdg-open https://"))
--Name: "config.shortcuts.taskmanager" --CustomName: "administrador de tareas"
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("kitty --title btm btm"))

-- Teclas de hardware / XF86
--Name: "config.shortcuts.calculator"
hl.bind("XF86Calculator", hl.dsp.exec_cmd("kitty -e qalc"))
--Name: "config.shortcuts.explorer" --CustomName: "Abrir explorador de archivos en carpeta personal."
hl.bind("XF86EXPLORER", hl.dsp.exec_cmd("xdg-open ~"))

--Name: "config.shortcuts.notas" --CustomName: "Notas"
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("criperto-notes"))

hl["bind"] = _orig_bind
