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

function ns.CreateOptions()
	local layout
	category, layout = Settings.RegisterVerticalLayoutCategory("Shiftwheel")
	local apply

	local function Register(key, name)
		local default = ns.defaults[key]
		local setting = Settings.RegisterAddOnSetting(category, "Shiftwheel_" .. key, key, ShiftwheelDB,
			type(default), name or L[key], default)
		setting:SetValueChangedCallback(apply)
		settings[key] = setting
		return setting
	end
	local function Header(text)
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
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

	apply = function() ns.ApplyBars() end
	Header(L.BARS)
	Checkbox("barsShown")
	Dropdown("barStyle", { "gloss", "flat", "neon" })
	Slider("inactive", 0.2, 1, 0.05, "%.0f%%", 100)
	Dropdown("values", { "auto", "number", "percent", "both", "none" })
	Slider("barsScale", 0.5, 2, 0.05, "%.0f%%", 100)
	Slider("barWidth", 60, 300, 5, "%.0f", 1)
	Slider("barHeight", 4, 40, 1, "%.0f", 1)
	Slider("activeHeight", 4, 40, 1, "%.0f", 1)
	Slider("spacing", 0, 30, 1, "%.0f", 1)
	for _, key in ipairs(BARS) do Checkbox(key, L.SHOW:format(L[key]:lower())) end

	-- Picking a bar that is already in another place swaps the two.
	Header(L.ORDER)
	local order = {}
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
	Settings.RegisterAddOnCategory(category)
end

local commands = {
	move = function() ns.SetMoving(true); Print(L.UNLOCKED) end,
	lock = function() ns.SetMoving(false); Print(L.LOCKED) end,
	reset = function()
		for key, value in pairs(ns.defaults) do
			if settings[key] then ns.Set(key, value) else ShiftwheelDB[key] = value end
		end
		ns.ApplyWheel()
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
for _, kind in ipairs({ "burst", "solar", "lunar" }) do
	commands[kind] = function() ns.TestBurst(kind) end
end

SLASH_SHIFTWHEEL1 = "/shiftwheel"
SlashCmdList.SHIFTWHEEL = function(input)
	local command = commands[input:lower():match("^%s*(%S*)")]
	if command then command() else Print(L.HELP) end
end
