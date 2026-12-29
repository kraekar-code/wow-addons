local _, ns = ...
local L = ns.L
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
	local function Dropdown(key, values, prefix)
		Settings.CreateDropdown(category, Register(key), function()
			local container = Settings.CreateControlTextContainer()
			for _, v in ipairs(values) do container:Add(v, L[(prefix or "") .. v]) end
			return container:GetData()
		end, L[key .. "_TIP"])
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

	apply = function() ns.ApplyBars() end
	Header(L.BARS)
	Checkbox("barsShown")
	Checkbox("formShown")
	Checkbox("namesShown")
	Dropdown("values", { "auto", "number", "percent", "both", "none" })
	Slider("barsScale", 0.5, 2, 0.05, "%.0f%%", 100)
	Slider("barWidth", 60, 300, 5, "%.0f", 1)
	Slider("barHeight", 4, 20, 1, "%.0f", 1)
	Slider("spacing", 0, 30, 1, "%.0f", 1)
	for _, row in ipairs(ns.ROWS) do Checkbox(row.key, L.SHOW:format(L[row.key]:lower())) end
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
		Print(L.RESET)
	end,
	options = OpenOptions,
}
commands[""], commands.unlock = OpenOptions, commands.move
for _, dock in ipairs({ "left", "right", "top", "bottom", "float" }) do
	commands[dock] = function() ns.Set("dock", dock) end
end

SLASH_SHIFTWHEEL1 = "/shiftwheel"
SlashCmdList.SHIFTWHEEL = function(input)
	local command = commands[input:lower():match("^%s*(%S*)")]
	if command then command() else Print(L.HELP) end
end
