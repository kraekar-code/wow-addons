local addonName, ns = ...
if not ns.active then return end

local frame = CreateFrame("Frame")
local handlers = {}

function handlers.ADDON_LOADED(name)
	if name ~= addonName then return end
	frame:UnregisterEvent("ADDON_LOADED")
	BurstlightDB = BurstlightDB or {}
	-- Until 0.1.1 one setting turned off both the breathing and the white line.
	if BurstlightDB.version == 1 and BurstlightDB.burstAnim == false then BurstlightDB.burstRing = false end
	BurstlightDB.version = 2
	for key, value in pairs(ns.defaults) do
		if BurstlightDB[key] == nil then BurstlightDB[key] = value end
	end
	ns.PlaceMinimapButton()
	ns.loaded = true
end

function handlers.PLAYER_ENTERING_WORLD()
	ns.inCombat = InCombatLockdown()
	ns.ApplyAll()
end
handlers.UI_SCALE_CHANGED = handlers.PLAYER_ENTERING_WORLD
handlers.DISPLAY_SIZE_CHANGED = handlers.PLAYER_ENTERING_WORLD

function handlers.PLAYER_SPECIALIZATION_CHANGED()
	ns.ClearRuns()
	ns.RefreshOptions()
end
function handlers.PLAYER_DEAD() ns.ClearRuns() end
function handlers.PLAYER_REGEN_DISABLED() ns.inCombat = true; ns.QueueRefresh() end
function handlers.PLAYER_REGEN_ENABLED() ns.inCombat = false; ns.QueueRefresh() end
function handlers.UNIT_SPELLCAST_SUCCEEDED(_, _, spellID) ns.OnCast(spellID) end
for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED" }) do
	handlers[event] = function() ns.QueueRefresh() end
end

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
