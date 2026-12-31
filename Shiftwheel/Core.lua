local _, ns = ...

if select(2, UnitClass("player")) ~= "DRUID" then return end
ns.active = true

ns.MEDIA = "Interface\\AddOns\\Shiftwheel\\Media\\"

ns.defaults = {
	-- Wheel. dock: left, right, top, bottom or float. facing uses the same names
	-- and gives the side where the floating wheel is torn.
	wheelShown = true, dock = "left", facing = "left", wheelScale = 0.95, wheelX = -300, wheelY = 0,
	spinEffects = true, burstGlow = true, eclipseGlow = true, defenseGlow = true,
	minimapShown = true, minimapAngle = 150,
	-- Bar across the top of the screen: off, band, center or light.
	mega = "light", megaHeight = 24, megaText = true, megaPoints = true, megaPulse = true,
	-- Burst lights: off, halo, frame or crown. lightsHaloWidth: thin, normal, bold or heavy.
	lights = "halo", lightsHaloSize = 1, lightsHaloWidth = "normal", lightsHaloX = 0, lightsHaloY = 0,
	lightsFrameSize = 14, lightsCrownSize = 18, lightsGap = 3,
	lightsOpacity = 1, lightsGlow = 0.8, lightsRecharge = 0.4, lightsTrack = 0.6,
	lightsPalette = "nature", lightsColor_nature = "5dff4a", lightsColor_inc = "35d6ff", lightsColor_ecl = "ffc928",
	lightsShow_nature = true, lightsShow_inc = true, lightsShow_ecl = true,
	lightsReadyAnim = true, lightsBreathe = true, lightsBreathing = 0.5, lightsLine = true, lightsLineOpacity = 1,
	lightsRunning = true, lightsCombatOnly = false,
	-- Range marks over enemies: off, pvp (arenas and battlegrounds) or all.
	rangeMarks = "all", rangeSpell = "cyclone", rangeSize = 36, rangeHeight = 6, rangeOpacity = 1, rangeColor = "a8ffe4",
	rangeSpin = true, rangePop = true,
	-- Bars. perSpec: each specialization has its own. values: auto, number, percent, both or none.
	perSpec = true, barsShown = true, barsScale = 1.1, barsX = 0, barsY = -200, values = "auto",
	barStyle = "gloss", inactive = 0.55,
	barWidth = 215, barHeight = 12, activeHeight = 14, spacing = 0,
	HEALTH = true, MANA = true, RAGE = true, ENERGY = true, COMBO = true, ASTRAL = true,
	order1 = "HEALTH", order2 = "MANA", order3 = "ASTRAL", order4 = "RAGE", order5 = "ENERGY", order6 = "COMBO",
}

-- Order on the wheel. It matches tools/bake.py.
ns.FORMS = {
	{ art = "human", color = { 0.35, 0.66, 1 }, power = "MANA" },
	{ art = "bear", color = { 1, 0.35, 0.30 }, power = "RAGE" },
	{ art = "cat", color = { 1, 0.82, 0.25 }, power = "ENERGY" },
	{ art = "moonkin", color = { 0.71, 0.55, 1 }, power = "ASTRAL" },
	{ art = "travel", color = { 0.37, 0.84, 0.54 }, power = "MANA" },
}
-- Same place on the wheel as another form, with its own picture and color.
ns.VARIANTS = {
	tree = { slot = 1, color = { 0.66, 0.95, 0.25 } },
	aquatic = { slot = 5, color = { 0.20, 0.88, 0.85 } },
	flight = { slot = 5, color = { 0.86, 0.92, 0.97 } },
}
local HUMAN, BEAR, CAT, MOONKIN, TRAVEL = 1, 2, 3, 4, 5

-- GetShapeshiftFormID() values. They describe the real form, so glyphs and
-- cosmetic models have no effect. The cosmetic Treant Form counts as human.
local FORM_BY_ID = {
	[1] = CAT, [5] = BEAR, [31] = MOONKIN, [35] = MOONKIN,
	[3] = TRAVEL, [4] = TRAVEL, [27] = TRAVEL, [29] = TRAVEL,
}
local VARIANT_BY_ID = { [2] = "tree", [4] = "aquatic", [27] = "flight", [29] = "flight" }

function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

function ns.ReadForm()
	local id = GetShapeshiftFormID()
	if ns.IsSecret(id) then return ns.form or HUMAN, ns.variant end
	if not id then return HUMAN end
	return FORM_BY_ID[id] or HUMAN, VARIANT_BY_ID[id]
end

function ns.UpdateForm(instant)
	local index, variant = ns.ReadForm()
	if index == ns.form and variant == ns.variant then return end
	ns.form, ns.variant = index, variant
	ns.SetWheelForm(index, variant, instant)
	ns.SetBarsForm(ns.FORMS[index].power)
	ns.SetMegaForm(ns.FORMS[index].power)
end

-- Places a movable frame from an offset in screen units, whatever its scale.
function ns.Place(frame, scale, anchor, x, y)
	frame:SetScale(scale)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, anchor, x / scale, y / scale)
end
