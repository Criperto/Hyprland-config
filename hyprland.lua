local src = debug.getinfo(1, "S").source
local xdg = os.getenv("XDG_CONFIG_HOME")
local hypr_dir = (src:sub(1, 1) == "@" and src:match("@(.+)/[^/]+$"))
	or ((xdg and xdg ~= "" and xdg or (os.getenv("HOME") .. "/.config")) .. "/hypr")

local function _load_mod(name, optional)
	local candidates = {
		hypr_dir .. "/local/" .. name .. ".local.lua",
		hypr_dir .. "/defaults/" .. name .. ".lua",
		hypr_dir .. "/" .. name .. ".lua",
	}
	for _, path in ipairs(candidates) do
		local f = io.open(path, "r")
		if f then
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
		end
	end
	return false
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
_load_mod("env", false)
_load_mod("perm", false)
_load_mod("theme", false)
_load_mod("input", false)
_load_mod("keybinduser", false)
_load_mod("keybindsys", false)
_load_mod("windows", false)
_load_mod("devices", true)
_load_mod("gamemode", false)
