local _, ns = ...
local L = ns.L

local function Print(msg)
	print("|cff35d6ffBurstlight|r: " .. msg)
end
ns.Print = Print

-- Global: named in the .toc for the minimap add-on menu.
function Burstlight_OnAddonCompartmentClick()
	if ns.ToggleOptions then ns.ToggleOptions() end
end

if select(2, UnitClass("player")) ~= "DRUID" then return end
ns.active = true

ns.MEDIA = "Interface\\AddOns\\Burstlight\\Media\\"
-- Left, top and right in every layout.
ns.KEYS = { "nature", "inc", "ecl" }

ns.defaults = {
	-- layout: halo, frame or crown. haloWidth: thin, normal or bold.
	layout = "halo", haloScale = 1, haloWidth = "normal", haloX = 0, haloY = 0,
	frameSize = 14, crownSize = 18, topGap = 16,
	opacity = 1, glow = 0.8, recharge = 0.4, track = 0.6,
	palette = "nature", custom_nature = "5dff4a", custom_inc = "35d6ff", custom_ecl = "ffc928",
	show_nature = true, show_inc = true, show_ecl = true,
	readyAnim = true, burstAnim = true, breathing = 0.5, burstRing = true, ringOpacity = 1, running = true, combatOnly = false,
	minimapShown = true, minimapAngle = 170,
}

-- Colors in the order of KEYS. White is left out: it means running.
ns.PALETTES = {
	nature = { "5dff4a", "35d6ff", "ffc928" },
	moonlight = { "35ffd0", "d67aff", "5a9bff" },
	ember = { "ffdc3a", "ff7a1a", "ff3048" },
	neon = { "c4ff1a", "ff2fd6", "2f9dff" },
	contrast = { "2f8dff", "ff6a00", "fff04d" },
}

function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

function ns.Rgb(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

function ns.PaletteColor(palette, i)
	if palette == "custom" then return BurstlightDB["custom_" .. ns.KEYS[i]] end
	return ns.PALETTES[palette][i]
end

local function ApplyAll()
	ns.ApplyLights()
	ns.Refresh(true)
	ns.PlaceMinimapButton()
	ns.RefreshOptions()
end
ns.ApplyAll = ApplyAll

function ns.Set(key, value)
	if BurstlightDB[key] == value then return end
	BurstlightDB[key] = value
	ApplyAll()
end

-- Choosing a color starts from the palette in use, so the other two stay.
function ns.SetColor(i, hex)
	local db = BurstlightDB
	if db.palette ~= "custom" then
		for j, key in ipairs(ns.KEYS) do db["custom_" .. key] = ns.PaletteColor(db.palette, j) end
		db.palette = "custom"
	end
	db["custom_" .. ns.KEYS[i]] = hex
	ApplyAll()
end

function ns.Reset()
	for key, value in pairs(ns.defaults) do BurstlightDB[key] = value end
	ApplyAll()
	Print(L.RESET)
end

local commands = {
	reset = ns.Reset,
	options = function() ns.ToggleOptions() end,
	status = function() ns.PrintStatus() end,
}
commands[""] = commands.options
for _, layout in ipairs({ "halo", "frame", "crown" }) do
	commands[layout] = function() ns.Set("layout", layout) end
end
for _, kind in ipairs({ "recharge", "ready", "run", "burst" }) do
	commands[kind] = function() ns.Preview(kind) end
end

SLASH_BURSTLIGHT1 = "/burstlight"
SlashCmdList.BURSTLIGHT = function(input)
	local command = commands[input:lower():match("^%s*(%S*)")]
	if command then command() else Print(L.HELP) end
end
