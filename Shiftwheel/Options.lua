local _, ns = ...
local L = ns.L

local function Print(msg)
	print("|cffb48cffShiftwheel|r: " .. msg)
end

-- Global: named in the .toc for the minimap add-on menu.
function Shiftwheel_OnAddonCompartmentClick()
	if ns.ToggleOptions then ns.ToggleOptions() end
end

if not ns.active then return end

-- The bars in the order of their check boxes.
ns.BARS = { "HEALTH", "MANA", "ASTRAL", "RAGE", "ENERGY", "COMBO" }
local BARS = ns.BARS

-- Settings that each specialization has its own copy of. ShiftwheelDB holds those
-- in use, and ShiftwheelDB.specs keeps the ones of every specialization.
local SPEC_KEYS = { "barsShown", "barsScale", "barsX", "barsY", "values", "barStyle", "inactive",
	"barWidth", "barHeight", "activeHeight", "spacing" }
for i, key in ipairs(BARS) do
	SPEC_KEYS[#SPEC_KEYS + 1] = key
	SPEC_KEYS[#SPEC_KEYS + 1] = "order" .. i
end

local function CopyBars()
	local copy = {}
	for _, key in ipairs(SPEC_KEYS) do copy[key] = ShiftwheelDB[key] end
	return copy
end

-- Swaps in the bar settings of the current specialization, or of the one picked
-- in the options window (ns.editing). The first time, and
-- when the option is turned back on, every one starts from the settings in use.
function ns.LoadSpec()
	local db = ShiftwheelDB
	if not db.perSpec then ns.editing = nil end
	local spec = ns.editing or C_SpecializationInfo.GetSpecialization()
	if not db.perSpec then
		db.specs = nil
	elseif not db.specs then
		db.specs = {}
		for i in ipairs(L.SPECS) do db.specs[i] = CopyBars() end
	elseif spec and spec ~= db.spec then
		if db.spec then db.specs[db.spec] = CopyBars() end
		for key, value in pairs(db.specs[spec] or {}) do db[key] = value end
	end
	db.spec = spec or db.spec
	ns.RefreshOptions()
end

local function ApplyAll()
	ns.LoadSpec()
	ns.ApplyWheel()
	ns.PlaceMovers()
	ns.DrawBurst()
	ns.ApplyBars()
	ns.ApplyMega()
	ns.ApplyLights()
	ns.RefreshLights(true)
	ns.ApplyRange()
	ns.PlaceMinimapButton()
end
ns.ApplyAll = ApplyAll

function ns.Set(key, value)
	if ShiftwheelDB[key] == value then return end
	ShiftwheelDB[key] = value
	ApplyAll()
end

-- Shows and edits the bars of a specialization, or of the current one without a value.
function ns.EditSpec(spec)
	if spec == C_SpecializationInfo.GetSpecialization() then spec = nil end
	if spec == ns.editing then return end
	ns.editing = spec
	ApplyAll()
end

-- Swaps the bar in this place with its neighbor: -1 is up, 1 is down.
function ns.MoveBar(place, step)
	local db, from, to = ShiftwheelDB, "order" .. place, "order" .. place + step
	if not db[to] then return end
	db[from], db[to] = db[to], db[from]
	ApplyAll()
end

function ns.Reset()
	ShiftwheelDB.specs = nil
	for key, value in pairs(ns.defaults) do ShiftwheelDB[key] = value end
	ApplyAll()
	Print(L.RESET)
end

local commands = {
	move = function() ns.SetMoving(true); Print(L.UNLOCKED) end,
	lock = function() ns.SetMoving(false); Print(L.LOCKED) end,
	reset = ns.Reset,
	options = function() ns.ToggleOptions() end,
	status = function() ns.PrintLights(); ns.PrintRange() end,
}
commands[""], commands.unlock = commands.options, commands.move
for _, dock in ipairs({ "left", "right", "top", "bottom", "float" }) do
	commands[dock] = function() ns.Set("dock", dock) end
end
for _, layout in ipairs({ "halo", "frame", "crown" }) do
	commands[layout] = function() ns.Set("lights", layout) end
end
for _, kind in ipairs({ "burst", "solar", "lunar", "barkskin", "instincts", "regen" }) do
	commands[kind] = function() ns.TestBurst(kind) end
end

SLASH_SHIFTWHEEL1 = "/shiftwheel"
SlashCmdList.SHIFTWHEEL = function(input)
	local command = commands[input:lower():match("^%s*(%S*)")]
	if command then command() else Print(L.HELP) end
end
