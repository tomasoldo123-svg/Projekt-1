-- Lune-side module loader that emulates Rojo's `script.Parent.X` require style, so the pure
-- shared modules can be tested outside Roblox exactly as they ship. Usage (from project root):
--   lune run tests/run.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Loader = {}
local cache = {}
local nodeMeta = {}

local function node(path: string)
	return setmetatable({ __path = path }, nodeMeta)
end

nodeMeta.__index = function(self, key)
	local path = rawget(self, "__path")
	if key == "Parent" then
		local parent = string.match(path, "^(.*)/[^/]+$")
		return node(parent or "")
	end
	return node(path .. "/" .. key)
end

local function load(n)
	local path = rawget(n, "__path")
	if cache[path] ~= nil then
		return cache[path]
	end
	local file = path .. ".luau"
	if not fs.isFile(file) then
		file = path .. "/init.luau"
	end
	assert(fs.isFile(file), "module not found: " .. path)
	local chunk = luau.load(fs.readFile(file), {
		debugName = file,
		environment = { script = n, require = load },
	})
	local result = chunk()
	cache[path] = result
	return result
end

function Loader.require(path: string)
	return load(node(path))
end

return Loader
