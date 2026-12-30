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
end

local ticker
function handlers.PLAYER_ENTERING_WORLD()
	ns.form = nil
	ns.LoadSpec()
	ns.ApplyWheel()
	ns.ApplyBars()
	ns.UpdateForm(true)
	ns.RestoreBurst()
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
end
function handlers.PLAYER_DEAD()
	ns.ClearBurst()
end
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
frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
