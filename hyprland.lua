local src = debug.getinfo(1, "S").source
local xdg = os.getenv("XDG_CONFIG_HOME")
local hypr_dir = (src:sub(1, 1) == "@" and src:match("@(.+)/[^/]+$"))
	or ((xdg and xdg ~= "" and xdg or (os.getenv("HOME") .. "/.config")) .. "/hypr")

local function _load_file(path, optional)
	local f = io.open(path, "r")
	if not f then
		return false
	end
	f:close()
	local chunk, load_err = loadfile(path)
	if chunk then
		if optional then
			local ok, run_err = pcall(chunk)
			if ok then
				return true
			end
			io.stderr:write("[hyprland.lua] runtime error in " .. path .. ": " .. tostring(run_err) .. "\n")
		else
			chunk()
			return true
		end
	else
		io.stderr:write("[hyprland.lua] syntax error in " .. path .. ": " .. tostring(load_err) .. "\n")
	end
	return false
end

-- Carga exclusiva: prioriza local/*.local.lua o cae a defaults/*.lua (monitors, workspaces, autostart, binds)
-- Los overrides locales siempre se ejecutan protegidos con pcall para que un error de usuario
-- en local/*.local.lua nunca rompa el arranque ni impida cargar defaults/*.lua.
local function _load_mod(name, optional)
	local local_path = hypr_dir .. "/local/" .. name .. ".local.lua"
	if _load_file(local_path, true) then
		return true
	end
	local fallbacks = {
		hypr_dir .. "/defaults/" .. name .. ".lua",
		hypr_dir .. "/" .. name .. ".lua",
	}
	for _, path in ipairs(fallbacks) do
		if _load_file(path, optional) then
			return true
		end
	end
	return false
end

local function _read_all(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end
	local s = f:read("*all")
	f:close()
	return s
end

-- Carga en capas: carga defaults/*.lua y superpone overrides parciales local/*.local.lua encima
local function _load_layered(name, optional)
	local base_path = hypr_dir .. "/defaults/" .. name .. ".lua"
	local local_path = hypr_dir .. "/local/" .. name .. ".local.lua"
	local local_src = _read_all(local_path)

	-- Deduplica hl.gesture (misma combinación fingers/direction/mod) entre defaults y local
	-- para evitar warnings "Gesture will be overshadowed by a previous gesture" en Hyprland 0.57+.
	local orig_gesture = hl and hl.gesture or nil
	local gesture_queue = {}
	local gesture_idx = {}
	if type(orig_gesture) == "function" then
		hl.gesture = function(spec)
			if type(spec) ~= "table" then
				table.insert(gesture_queue, spec)
				return
			end
			local key = table.concat({
				tostring(spec.fingers or ""),
				tostring(spec.direction or ""),
				tostring(spec.mod or ""),
			}, "|")
			if gesture_idx[key] then
				gesture_queue[gesture_idx[key]] = spec
			else
				table.insert(gesture_queue, spec)
				gesture_idx[key] = #gesture_queue
			end
		end
	end

	local base_ok = _load_file(base_path, optional)
	local local_ok = _load_file(local_path, true)

	if type(orig_gesture) == "function" then
		hl.gesture = orig_gesture
		local disable_ws_swipe = false
		if local_src then
			-- Detecta `-- hl.gesture({ ... action = "workspace" })` comentado explícitamente en local/
			for line in local_src:gmatch("[^\r\n]+") do
				if line:match("^%s*%-%-+%s*hl%.gesture%s*%b()") and line:match('action%s*=%s*["\']workspace["\']') then
					disable_ws_swipe = true
					break
				end
			end
		end
		for _, spec in ipairs(gesture_queue) do
			if not (disable_ws_swipe and type(spec) == "table" and spec.action == "workspace") then
				local ok, g_err = pcall(orig_gesture, spec)
				if not ok then
					io.stderr:write("[hyprland.lua] gesture error in " .. name .. ": " .. tostring(g_err) .. "\n")
				end
			end
		end
	end

	if not base_ok and not local_ok then
		return _load_file(hypr_dir .. "/" .. name .. ".lua", optional)
	end
	return base_ok or local_ok
end

local function _ensure_default_file(dst_rel, src_rel)
	local dst = hypr_dir .. "/" .. dst_rel
	local f = io.open(dst, "r")
	if f then
		f:close()
		return
	end
	local sf = io.open(hypr_dir .. "/" .. src_rel, "rb")
	if not sf then
		return
	end
	local data = sf:read("*all")
	sf:close()
	local df = io.open(dst, "wb")
	if df then
		df:write(data)
		df:close()
	end
end

_ensure_default_file("hyprsunset.conf", "defaults/hyprsunset.conf")

_load_mod("monitors", true)
_load_mod("workspaces", true)
_load_mod("autostart", false)
_load_layered("env", false)
_load_layered("perm", false)
_load_layered("theme", false)
_load_layered("input", false)
_load_mod("keybinduser", false)
_load_mod("keybindsys", false)
_load_layered("windows", false)
_load_layered("devices", true)
_load_layered("gamemode", false)
