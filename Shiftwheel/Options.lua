local _, ns = ...
local L = ns.L
local BARS = { "HEALTH", "MANA", "ASTRAL", "RAGE", "ENERGY", "COMBO" }
local category
local settings = {}

local function Print(msg)
	print("|cffb48cffShiftwheel|r: " .. msg)
end

local function OpenOptions()
	if not category then return end
	if InCombatLockdown() then return Print(L.COMBAT) end
	Settings.OpenToCategory(category:GetID())
end

-- Global: named in the .toc for the minimap add-on menu.
function Shiftwheel_OnAddonCompartmentClick()
	OpenOptions()
end

if not ns.active then return end
ns.OpenOptions = OpenOptions

-- Changes a setting and keeps the options panel in step.
function ns.Set(key, value)
	settings[key]:SetValue(value)
end

local order = {} -- the bar in each place, to know what a swap replaces
local loading = false -- many settings are changing at once: apply them at the end

local function SetAll(values)
	loading = true
	for key, value in pairs(values) do
		if settings[key] then ns.Set(key, value) else ShiftwheelDB[key] = value end
	end
	loading = false
	for i in ipairs(BARS) do order[i] = ShiftwheelDB["order" .. i] end
end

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

-- Swaps in the bar settings of the current specialization. The first time, and
-- when the option is turned back on, every one starts from the settings in use.
function ns.LoadSpec()
	local db = ShiftwheelDB
	local spec = C_SpecializationInfo.GetSpecialization()
	if not db.perSpec then
		db.specs = nil
	elseif not db.specs then
		db.specs = {}
		for i in ipairs(L.SPECS) do db.specs[i] = CopyBars() end
	elseif spec and spec ~= db.spec then
		if db.spec then db.specs[db.spec] = CopyBars() end
		if db.specs[spec] then SetAll(db.specs[spec]) end
	end
	db.spec = spec or db.spec
end

function ns.CreateOptions()
	local layout
	category, layout = Settings.RegisterVerticalLayoutCategory("Shiftwheel")
	local apply

	local function Register(key, name)
		local default = ns.defaults[key]
		local setting = Settings.RegisterAddOnSetting(category, "Shiftwheel_" .. key, key, ShiftwheelDB,
			type(default), name or L[key], default)
		local onChange = apply
		setting:SetValueChangedCallback(function()
			if not loading then onChange() end
		end)
		settings[key] = setting
		return setting
	end
	local function Header(text, forSpec)
		local header = CreateSettingsListSectionHeaderInitializer(text)
		if forSpec then
			-- Names the specialization that the settings below belong to.
			header.customNameUpdateFunc = function()
				local spec = ShiftwheelDB.perSpec and L.SPECS[ShiftwheelDB.spec]
				return spec and L.FOR_SPEC:format(text, spec) or text
			end
		end
		layout:AddInitializer(header)
	end
	local function Checkbox(key, name)
		Settings.CreateCheckbox(category, Register(key, name), L[key .. "_TIP"])
	end
	local function Slider(key, min, max, step, format, factor)
		local options = Settings.CreateSliderOptions(min, max, step)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v)
			return format:format(v * factor)
		end)
		Settings.CreateSlider(category, Register(key), options, L[key .. "_TIP"])
	end
	local function Dropdown(key, values, prefix, name, tip)
		Settings.CreateDropdown(category, Register(key, name), function()
			local container = Settings.CreateControlTextContainer()
			for _, v in ipairs(values) do container:Add(v, L[(prefix or "") .. v]) end
			return container:GetData()
		end, tip or L[key .. "_TIP"])
	end

	apply = function()
		ns.ApplyWheel()
		ns.PlaceMovers()
	end
	Header(L.WHEEL)
	Checkbox("wheelShown")
	Dropdown("dock", { "left", "right", "top", "bottom", "float" })
	Dropdown("facing", { "left", "right", "top", "bottom" }, "face_")
	Slider("wheelScale", 0.5, 2, 0.05, "%.0f%%", 100)

	apply = function() ns.PlaceMinimapButton() end
	Checkbox("minimapShown")

	apply = function() ns.DrawBurst() end
	Header(L.EFFECTS)
	Checkbox("spinEffects")
	Checkbox("burstGlow")
	Checkbox("eclipseGlow")
	Checkbox("defenseGlow")

	Header(L.BARS, true)
	apply = function() ns.LoadSpec() end
	Checkbox("perSpec")
	apply = function() ns.ApplyBars() end
	Checkbox("barsShown")
	for _, key in ipairs(BARS) do Checkbox(key, L.SHOW:format(L[key]:lower())) end

	-- Picking a bar that is already in another place swaps the two.
	Header(L.ORDER, true)
	for i in ipairs(BARS) do order[i] = ShiftwheelDB["order" .. i] end
	apply = function()
		for i in ipairs(BARS) do
			local old, new = order[i], ShiftwheelDB["order" .. i]
			if old ~= new then
				order[i] = new
				for j in ipairs(BARS) do
					if j ~= i and order[j] == new then
						order[j] = old
						ns.Set("order" .. j, old)
					end
				end
			end
		end
		ns.ApplyBars()
	end
	for i in ipairs(BARS) do Dropdown("order" .. i, BARS, nil, L.SLOT:format(i), L.SLOT_TIP) end
	apply = function() ns.ApplyBars() end
	Header(L.LOOK, true)
	Dropdown("barStyle", { "gloss", "flat", "neon" })
	Slider("inactive", 0.2, 1, 0.05, "%.0f%%", 100)
	Dropdown("values", { "auto", "number", "percent", "both", "none" })
	Slider("barsScale", 0.5, 2, 0.05, "%.0f%%", 100)
	Slider("barWidth", 60, 300, 5, "%.0f", 1)
	Slider("barHeight", 4, 40, 1, "%.0f", 1)
	Slider("activeHeight", 4, 40, 1, "%.0f", 1)
	Slider("spacing", 0, 30, 1, "%.0f", 1)
	Settings.RegisterAddOnCategory(category)
end

local commands = {
	move = function() ns.SetMoving(true); Print(L.UNLOCKED) end,
	lock = function() ns.SetMoving(false); Print(L.LOCKED) end,
	reset = function()
		ShiftwheelDB.specs = nil
		SetAll(ns.defaults)
		ns.LoadSpec()
		ns.DrawBurst()
		ns.ApplyWheel()
		ns.PlaceMovers()
		ns.ApplyBars()
		ns.PlaceMinimapButton()
		Print(L.RESET)
	end,
	options = OpenOptions,
}
commands[""], commands.unlock = OpenOptions, commands.move
for _, dock in ipairs({ "left", "right", "top", "bottom", "float" }) do
	commands[dock] = function() ns.Set("dock", dock) end
end
for _, kind in ipairs({ "burst", "solar", "lunar", "barkskin", "instincts", "regen" }) do
	commands[kind] = function() ns.TestBurst(kind) end
end

SLASH_SHIFTWHEEL1 = "/shiftwheel"
SlashCmdList.SHIFTWHEEL = function(input)
	local command = commands[input:lower():match("^%s*(%S*)")]
	if command then command() else Print(L.HELP) end
end
