local _, ns = ...

if select(2, UnitClass("player")) ~= "DRUID" then return end
ns.active = true

ns.MEDIA = "Interface\\AddOns\\Shiftwheel\\Media\\"

ns.defaults = {
	-- Wheel. dock: left, right, top, bottom or float. facing uses the same names
	-- and gives the side where the floating wheel is torn.
	wheelShown = true, dock = "left", facing = "left", wheelScale = 1, wheelX = -300, wheelY = 0,
	-- Bars. values: auto, number, percent, both or none.
	barsShown = true, barsScale = 1, barsX = 0, barsY = -200,
	barWidth = 130, barHeight = 9, spacing = 4,
	formShown = true, namesShown = true, values = "auto",
	HEALTH = true, MANA = true, RAGE = true, ENERGY = true, COMBO = true, ASTRAL = true,
}

-- Order on the wheel. It matches tools/bake.py.
ns.FORMS = {
	{ key = "HUMAN", art = "human", color = { 0.35, 0.66, 1 }, power = "MANA" },
	{ key = "BEAR", art = "bear", color = { 1, 0.35, 0.30 }, power = "RAGE" },
	{ key = "CAT", art = "cat", color = { 1, 0.82, 0.25 }, power = "ENERGY" },
	{ key = "MOONKIN", art = "moonkin", color = { 0.71, 0.55, 1 }, power = "ASTRAL" },
	{ key = "TRAVEL", art = "travel", color = { 0.37, 0.84, 0.54 }, power = "MANA" },
}
local HUMAN, BEAR, CAT, MOONKIN, TRAVEL = 1, 2, 3, 4, 5

-- GetShapeshiftFormID() values. They describe the real form, so glyphs and
-- cosmetic models have no effect. Tree of Life and Treant cast like the human form.
local FORM_BY_ID = {
	[1] = CAT, [5] = BEAR, [31] = MOONKIN, [35] = MOONKIN,
	[3] = TRAVEL, [4] = TRAVEL, [27] = TRAVEL, [29] = TRAVEL,
}

function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

function ns.ReadForm()
	local id = GetShapeshiftFormID()
	if ns.IsSecret(id) then return ns.form or HUMAN end
	return id and FORM_BY_ID[id] or HUMAN
end

function ns.UpdateForm(instant)
	local index = ns.ReadForm()
	if index == ns.form then return end
	ns.form = index
	ns.SetWheelForm(index, instant)
	ns.SetBarsForm(ns.FORMS[index])
end

-- Places a movable frame from an offset in screen units, whatever its scale.
function ns.Place(frame, scale, anchor, x, y)
	frame:SetScale(scale)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, anchor, x / scale, y / scale)
end
