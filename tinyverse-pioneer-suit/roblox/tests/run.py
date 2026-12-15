"""Runs tests/SchemaSpec.luau in the standalone Luau CLI with minimal Roblox shims.

    python tests/run.py /path/to/luau
"""
import os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src", "ReplicatedStorage", "TinyverseSuit")
SHIM = r'''
local Color3 = {}
Color3.__index = Color3
function Color3.new(r, g, b) return setmetatable({ R = r, G = g, B = b }, Color3) end
function Color3:ToHSV()
	local r, g, b = self.R, self.G, self.B
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local h, d = 0, mx - mn
	if d > 0 then
		if mx == r then h = ((g - b) / d) % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
		h = h / 6
	end
	return h, (mx > 0 and d / mx or 0), mx
end
function Color3.fromRGB(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end
function Color3.fromHex(h)
	h = string.gsub(h, "#", "")
	return Color3.fromRGB(tonumber(string.sub(h, 1, 2), 16), tonumber(string.sub(h, 3, 4), 16), tonumber(string.sub(h, 5, 6), 16))
end
local Random = {}
Random.__index = Random
function Random.new(seed) math.randomseed(seed or 1) return setmetatable({}, Random) end
function Random:NextInteger(a, b) return math.random(a, b) end
function Random:NextNumber(a, b) a = a or 0 b = b or 1 return a + math.random() * (b - a) end
local MODULES = {}
local LOADED = {}
local function req(name)
	if LOADED[name] == nil then LOADED[name] = MODULES[name]() end
	return LOADED[name]
end
local script = setmetatable({ Parent = setmetatable({}, { __index = function(_, k) return k end }) }, {})
'''

def module(name):
    src = open(os.path.join(SRC, name + ".luau")).read().replace("--!strict", "")
    src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'req("\1")', src.replace("export type ", "type "))
    src = src.replace("game:GetService", "(function() error('no services in pure modules') end)")
    return f"MODULES[{name!r}] = function()\n{src}\nend\n"

def main():
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    body = SHIM + module("SuitCatalog") + module("AppearanceSchema")
    body += "local spec = (function()\n" + open(os.path.join(HERE, "SchemaSpec.luau")).read().replace("--!strict", "") + "\nend)()\n"
    body += '''
local pass, fail = 0, 0
spec(req("SuitCatalog"), req("AppearanceSchema"), function(ok, msg)
	if ok then pass += 1 else fail += 1 print("FAIL  " .. msg) end
end)
print(string.format("%d passed, %d failed", pass, fail))
if fail > 0 then error("tests failed") end
'''
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(body)
    sys.exit(subprocess.call([luau, f.name]))

main()
