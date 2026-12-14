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

local _unpack = table.unpack or unpack

local function _make_layered_hook(field, key_fn, is_disabled_fn)
	local orig = hl and hl[field] or nil
	if type(orig) ~= "function" then
		return nil
	end
	local queue = {}
	local idx = {}
	hl[field] = function(...)
		local n = select("#", ...)
		local args = { ... }
		local key = key_fn(...)
		local disabled = is_disabled_fn(...)
		local item = { n = n, args = args, disabled = disabled }
		if key ~= nil then
			if idx[key] then
				queue[idx[key]] = item
			else
				table.insert(queue, item)
				idx[key] = #queue
			end
		else
			table.insert(queue, item)
		end
	end
	return function(mod_name)
		hl[field] = orig
		for _, item in ipairs(queue) do
			if not item.disabled then
				local ok, err = pcall(orig, _unpack(item.args, 1, item.n))
				if not ok then
					io.stderr:write("[hyprland.lua] " .. field .. " error in " .. mod_name .. ": " .. tostring(err) .. "\n")
				end
			end
		end
	end
end

local function _install_layered_hooks()
	local flushers = {}
	local function add(flusher)
		if flusher then
			table.insert(flushers, flusher)
		end
	end

	-- Deduplica hl.window_rule y hl.layer_rule por spec.name (soporta disable = true)
	add(_make_layered_hook(
		"window_rule",
		function(spec) return type(spec) == "table" and spec.name or nil end,
		function(spec) return type(spec) == "table" and spec.disable == true end
	))
	add(_make_layered_hook(
		"layer_rule",
		function(spec) return type(spec) == "table" and spec.name or nil end,
		function(spec) return type(spec) == "table" and spec.disable == true end
	))

	-- Deduplica hl.curve por nombre (debe flushearse ANTES que hl.animation) y hl.animation por spec.leaf
	add(_make_layered_hook(
		"curve",
		function(name)
			if type(name) == "string" and name ~= "" then
				return name
			end
			return type(name) == "table" and name.name or nil
		end,
		function(name, spec)
			return (type(spec) == "table" and spec.disable == true)
				or (type(name) == "table" and name.disable == true)
		end
	))
	add(_make_layered_hook(
		"animation",
		function(spec) return type(spec) == "table" and spec.leaf or nil end,
		function(spec) return type(spec) == "table" and spec.disable == true end
	))

	-- Deduplica hl.gesture por (fingers, direction, mod) (soporta disable = true)
	add(_make_layered_hook(
		"gesture",
		function(spec)
			if type(spec) ~= "table" then
				return nil
			end
			return table.concat({
				tostring(spec.fingers or ""),
				tostring(spec.direction or ""),
				tostring(spec.mod or ""),
			}, "|")
		end,
		function(spec) return type(spec) == "table" and spec.disable == true end
	))

	-- Deduplica hl.bind por combo + press/release (soporta opts.disable = true o dispatcher nil/false)
	add(_make_layered_hook(
		"bind",
		function(combo, _dsp, opts)
			if type(combo) ~= "string" or combo == "" then
				return nil
			end
			local norm = combo:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s*%+%s*", " + ")
			local rel = (type(opts) == "table" and opts.release) and "release" or "press"
			return norm .. "|" .. rel
		end,
		function(_combo, dsp, opts)
			return (type(opts) == "table" and opts.disable == true) or dsp == nil or dsp == false
		end
	))

	return function(mod_name)
		for _, flush in ipairs(flushers) do
			flush(mod_name)
		end
	end
end

-- Carga en capas: carga defaults/*.lua y superpone overrides parciales local/*.local.lua encima
local function _load_layered(name, optional)
	local base_path = hypr_dir .. "/defaults/" .. name .. ".lua"
	local local_path = hypr_dir .. "/local/" .. name .. ".local.lua"

	local flush_hooks = _install_layered_hooks()
	local base_ok = _load_file(base_path, optional)
	local local_ok = _load_file(local_path, true)
	flush_hooks(name)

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
	local parent = dst:match("^(.+)/[^/]+$")
	if parent and parent ~= "" then
		os.execute("mkdir -p '" .. parent:gsub("'", "'\\''") .. "'")
	end
	local tmp = dst .. ".tmp"
	local df = io.open(tmp, "wb")
	if df then
		local ok_w = df:write(data)
		df:close()
		if ok_w then
			if not os.rename(tmp, dst) then
				os.remove(tmp)
			end
		else
			os.remove(tmp)
		end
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
_load_layered("keybinduser", false)
_load_mod("keybindsys", false)
_load_layered("windows", false)
_load_layered("devices", true)
_load_layered("gamemode", false)
