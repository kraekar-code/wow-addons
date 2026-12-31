local addonName, ns = ...
if not ns.active then return end

local frame = CreateFrame("Frame")
local handlers = {}
ns.events = frame

function handlers.ADDON_LOADED(name)
	if name ~= addonName then return end
	frame:UnregisterEvent("ADDON_LOADED")
	ShiftwheelDB = ShiftwheelDB or {}
	local version = ShiftwheelDB.version or 0
	if version < 4 then
		-- The bars were redesigned in 0.4.0: start again from their new sizes.
		for _, key in ipairs({ "barWidth", "barHeight", "spacing" }) do ShiftwheelDB[key] = nil end
	end
	-- 0.7.0 made inactive bars brighter by default.
	if version < 5 and ShiftwheelDB.inactive == 0.4 then ShiftwheelDB.inactive = nil end
	ShiftwheelDB.version = 5
	for key, value in pairs(ns.defaults) do
		if ShiftwheelDB[key] == nil then ShiftwheelDB[key] = value end
	end
	ns.PlaceMinimapButton()
	ns.loaded = true
end

local ticker
function handlers.PLAYER_ENTERING_WORLD()
	ns.form = nil
	ns.LoadSpec()
	ns.ApplyWheel()
	ns.ApplyBars()
	ns.UpdateForm(true)
	ns.RestoreBurst()
	ns.inCombat = InCombatLockdown()
	ns.ApplyLights()
	ns.RefreshLights(true)
	ns.ApplyRange()
	-- The server sends few updates for resources of inactive forms, so resync
	-- everything twice a second.
	ticker = ticker or C_Timer.NewTicker(0.5, function()
		ns.UpdateForm()
		ns.UpdateBars()
		ns.UpdateMega()
	end)
end

function handlers.UPDATE_SHAPESHIFT_FORM()
	ns.UpdateForm()
	ns.UpdateBars()
	ns.UpdateMega()
end
handlers.UPDATE_SHAPESHIFT_FORMS = handlers.UPDATE_SHAPESHIFT_FORM
handlers.UNIT_DISPLAYPOWER = handlers.UPDATE_SHAPESHIFT_FORM

function handlers.PLAYER_SPECIALIZATION_CHANGED()
	ns.editing = nil
	ns.LoadSpec()
	ns.ApplyBars()
	ns.ApplyMega()
	ns.UpdateForm()
	ns.ClearLights()
end
function handlers.UNIT_MAXPOWER(_, token)
	if token == "LUNAR_POWER" then ns.ApplyBars(); ns.ApplyMega() else ns.UpdatePower(token); ns.UpdateMega(token) end
end
function handlers.UNIT_POWER_FREQUENT(_, token)
	ns.UpdatePower(token)
	ns.UpdateMega(token)
end
function handlers.UNIT_SPELLCAST_SUCCEEDED(_, _, spellID)
	ns.OnCast(spellID)
	ns.OnLightCast(spellID)
end
function handlers.PLAYER_DEAD()
	ns.ClearBurst()
	ns.ClearLights()
end
function handlers.PLAYER_REGEN_DISABLED() ns.inCombat = true; ns.QueueLights() end
function handlers.PLAYER_REGEN_ENABLED() ns.inCombat = false; ns.QueueLights() end
for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED" }) do
	handlers[event] = function() ns.QueueLights() end
end
function handlers.NAME_PLATE_UNIT_ADDED(unit) ns.OnPlateAdded(unit) end
function handlers.NAME_PLATE_UNIT_REMOVED(unit) ns.OnPlateRemoved(unit) end
function handlers.PLAYER_TARGET_CHANGED() ns.RefreshRange() end
-- The lights are sized from the screen.
function handlers.UI_SCALE_CHANGED()
	ns.ApplyLights()
	ns.RefreshLights(true)
end
handlers.DISPLAY_SIZE_CHANGED = handlers.UI_SCALE_CHANGED
function handlers.UNIT_HEALTH()
	ns.UpdatePower("HEALTH")
end
handlers.UNIT_MAXHEALTH = handlers.UNIT_HEALTH

for event in pairs(handlers) do
	if event:find("^UNIT_") or event == "PLAYER_SPECIALIZATION_CHANGED" then
		frame:RegisterUnitEvent(event, "player")
	else
		frame:RegisterEvent(event)
	end
end
-- Some of these events come before the saved settings.
frame:SetScript("OnEvent", function(_, event, ...)
	if ns.loaded or event == "ADDON_LOADED" then handlers[event](...) end
end)
