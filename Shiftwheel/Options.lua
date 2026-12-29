local _, ns = ...
local L = ns.L
local category, settings = nil, {}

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

local function Set(key, value)
	settings[key]:SetValue(value)
end

function ns.CreateOptions()
	category = Settings.RegisterVerticalLayoutCategory("Shiftwheel")
	local function Register(key, name)
		local setting = Settings.RegisterAddOnSetting(category, "Shiftwheel_" .. key, key, ShiftwheelDB,
			type(ns.defaults[key]), name, ns.defaults[key])
		setting:SetValueChangedCallback(ns.ApplySettings)
		settings[key] = setting
		return setting
	end
	Settings.CreateCheckbox(category, Register("locked", L.LOCK), L.LOCK_TIP)
	Settings.CreateCheckbox(category, Register("right", L.RIGHT), L.RIGHT_TIP)
	local options = Settings.CreateSliderOptions(0.5, 2, 0.05)
	options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v)
		return ("%.0f%%"):format(v * 100)
	end)
	Settings.CreateSlider(category, Register("scale", L.SCALE), options, L.SCALE_TIP)
	Settings.RegisterAddOnCategory(category)
end

SLASH_SHIFTWHEEL1 = "/shiftwheel"
SlashCmdList.SHIFTWHEEL = function(input)
	local cmd, arg = input:lower():match("^(%S*)%s*(.-)$")
	local scale = tonumber(arg)
	if cmd == "lock" then
		Set("locked", true)
		Print(L.LOCKED)
	elseif cmd == "unlock" then
		Set("locked", false)
		Print(L.UNLOCKED)
	elseif cmd == "left" or cmd == "right" then
		Set("right", cmd == "right")
	elseif cmd == "scale" and scale and scale >= 0.5 and scale <= 2 then
		Set("scale", scale)
	elseif cmd == "reset" then
		ShiftwheelDB.x, ShiftwheelDB.y = ns.defaults.x, ns.defaults.y
		Set("scale", ns.defaults.scale)
		ns.ApplySettings()
		Print(L.RESET)
	elseif cmd == "" or cmd == "options" then
		OpenOptions()
	else
		Print(L.HELP)
	end
end
