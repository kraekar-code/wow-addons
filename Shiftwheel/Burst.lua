local _, ns = ...
if not ns.active then return end

-- Buffs are hidden from add-ons in combat and in arena, but your own casts are
-- not. So a cast starts the glow, and a timer with the length of the buff ends it.
-- Lengths are the base ones, in seconds.
local ASTRAL, FERAL, GUARDIAN, NATURE = { 0.62, 0.55, 1 }, { 1, 0.55, 0.12 }, { 1, 0.28, 0.20 }, { 0.55, 1, 0.35 }
local BURSTS = {
	[194223] = { 15, ASTRAL, true }, [383410] = { 15, ASTRAL, true }, -- Celestial Alignment
	[102560] = { 20, ASTRAL, true }, [390414] = { 20, ASTRAL, true }, -- Incarnation: Chosen of Elune
	[106951] = { 15, FERAL }, -- Berserk (Feral)
	[102543] = { 20, FERAL }, -- Incarnation: Avatar of Ashamane
	[50334] = { 15, GUARDIAN }, -- Berserk (Guardian)
	[102558] = { 30, GUARDIAN }, -- Incarnation: Guardian of Ursoc
	[33891] = { 30, NATURE }, -- Incarnation: Tree of Life
	[391528] = { 4, NATURE }, -- Convoke the Spirits
}
local ECLIPSE, ECLIPSE_TIME = 1239669, 15 -- the button, which becomes one of the two below
local ECLIPSES = { [1233346] = "solar", [1233272] = "lunar" }
-- Defensives, by spell. A known talent in "longer" adds its seconds.
local DEFENSES = {
	[22812] = { kind = "bark", seconds = 8, color = { 1, 0.74, 0.15 }, longer = { [327993] = 4, [393611] = 2 } }, -- Barkskin
	[61336] = { kind = "chain", seconds = 6, color = { 1, 0.25, 0.15 } }, -- Survival Instincts
	[22842] = { kind = "regen", seconds = 3, color = { 0.45, 1, 0.30 } }, -- Frenzied Regeneration
}
local GOLD, ICE = { 1, 0.74, 0.22 }, { 0.45, 0.75, 1 }

local R = ns.RADIUS
local function Animate(texture, degrees, turnTime, low, pulseTime)
	local turn = texture:CreateAnimationGroup()
	turn:SetLooping("REPEAT")
	local rotation = turn:CreateAnimation("Rotation")
	rotation:SetDegrees(degrees)
	rotation:SetDuration(turnTime)
	local pulse = texture:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local alpha = pulse:CreateAnimation("Alpha")
	alpha:SetFromAlpha(low)
	alpha:SetToAlpha(1)
	alpha:SetDuration(pulseTime)
	alpha:SetSmoothing("IN_OUT")
	return function(shown)
		texture:SetShown(shown)
		if shown then turn:Play(); pulse:Play() else turn:Stop(); pulse:Stop() end
	end
end

-- Two layers of the same flames turn against each other behind the disc.
local flames, flamesBack = ns.NewGlow("flames", "BACKGROUND", -6, R * 3.2), ns.NewGlow("flames", "BACKGROUND", -5, R * 3.2)
local rim = ns.NewGlow("ring", "OVERLAY", 1, 2 * R / 0.9)
local sun, moon = ns.NewGlow("sun", "OVERLAY", 2, R * 1.3), ns.NewGlow("moon", "OVERLAY", 2, R * 1.3)
local showFlames, showFlamesBack = Animate(flames, 360, 9, 0.55, 0.45), Animate(flamesBack, -360, 14, 0.35, 0.7)
local showRim = Animate(rim, 360, 20, 0.45, 0.6)
local showSun, showMoon = Animate(sun, -360, 24, 0.7, 0.9), Animate(moon, 360, 60, 0.6, 1.2)

-- Each defensive has its own place, so they can all show with the flames: tree
-- bark over the rim, leaves that grow on it and a chain around them. They are
-- solid, not added light, to stay visible over bright pictures and flames.
local showDefense = {}
local function NewDefense(kind, layer, sublevel, size, ...)
	local texture = ns.NewGlow(kind, layer, sublevel, size)
	texture:SetBlendMode("BLEND")
	showDefense[kind] = Animate(texture, ...)
	return texture
end
local chain = NewDefense("chain", "BACKGROUND", -4, R * 2.6, -360, 20, 1, 1)
NewDefense("bark", "ARTWORK", 4, R * 2.68, 360, 40, 1, 1)
local leaves = NewDefense("regen", "ARTWORK", 5, R * 2.68, -360, 10, 1, 1)

local state = {} -- burst, eclipse, bark, chain and regen, each { ends, value, timer }

local function Draw()
	local burst = ShiftwheelDB.burstGlow and state.burst
	local eclipse = ShiftwheelDB.eclipseGlow and state.eclipse
	local side = eclipse and eclipse.value
	if burst then
		flames:SetVertexColor(unpack(burst.value))
		flamesBack:SetVertexColor(unpack(burst.value))
	end
	sun:SetVertexColor(unpack(GOLD))
	moon:SetVertexColor(unpack(ICE))
	local color = burst and burst.value or side == "lunar" and ICE or GOLD
	rim:SetVertexColor(unpack(color))
	showFlames(burst and true or false)
	showFlamesBack(burst and true or false)
	showRim(burst ~= nil and burst ~= false or side ~= nil and side ~= false)
	showSun(side == "solar" or side == "both")
	showMoon(side == "lunar" or side == "both")
	-- The chain and the leaves move out to leave room for the bark, and the flames for all.
	local defense = ShiftwheelDB.defenseGlow and state or {}
	local size = R * (defense.bark and 2.86 or 2.6)
	chain:SetSize(size, size)
	size = R * 2.68 * (defense.bark and 1.09 or 1)
	leaves:SetSize(size, size)
	size = R * 3.2 * (defense.chain and (defense.bark and 1.32 or 1.2) or defense.bark and 1.14 or 1)
	flames:SetSize(size, size)
	flamesBack:SetSize(size, size)
	for kind, show in pairs(showDefense) do
		show(ShiftwheelDB.defenseGlow and state[kind] ~= nil)
	end
end
ns.DrawBurst = Draw

local function Stop(kind)
	if state[kind] then
		state[kind].timer:Cancel()
		state[kind] = nil
	end
end

local function Start(kind, value, seconds)
	local ends = GetTime() + seconds
	-- A short burst inside a longer one does not cut it.
	if kind == "burst" and state.burst and state.burst.ends > ends then return end
	Stop(kind)
	state[kind] = { ends = ends, value = value, timer = C_Timer.NewTimer(seconds, function()
		state[kind] = nil
		Draw()
	end) }
end

local function StartBurst(burst, seconds)
	Start("burst", burst[2], seconds or burst[1])
	-- Celestial Alignment and Incarnation give both Eclipses.
	if burst[3] then Start("eclipse", "both", seconds or burst[1]) end
	Draw()
	if ShiftwheelDB.burstGlow then ns.Punch(burst[2]) end
end

local function StartEclipse(side)
	-- Both Eclipses are already active.
	if state.eclipse and state.eclipse.value == "both" then return end
	Start("eclipse", side, ECLIPSE_TIME)
	Draw()
	if ShiftwheelDB.eclipseGlow then ns.Punch(side == "lunar" and ICE or GOLD) end
end

local function StartDefense(defense, seconds)
	if not seconds then
		seconds = defense.seconds
		for talent, more in pairs(defense.longer or {}) do
			if C_SpellBook.IsSpellKnown(talent) then seconds = seconds + more end
		end
	end
	Start(defense.kind, true, seconds)
	Draw()
	if ShiftwheelDB.defenseGlow then ns.Punch(defense.color) end
end

function ns.OnCast(spellID)
	if ns.IsSecret(spellID) then return end
	if DEFENSES[spellID] then return StartDefense(DEFENSES[spellID]) end
	if BURSTS[spellID] then return StartBurst(BURSTS[spellID]) end
	if spellID == ECLIPSE then spellID = C_Spell.GetOverrideSpell(ECLIPSE) end
	if not ns.IsSecret(spellID) and ECLIPSES[spellID] then StartEclipse(ECLIPSES[spellID]) end
end

function ns.ClearBurst()
	for kind in pairs(state) do Stop(kind) end
	Draw()
end

-- After a loading screen, buffs are readable again if you are out of combat.
function ns.RestoreBurst()
	ns.ClearBurst()
	local function Restore(spells, start)
		for id, spell in pairs(spells) do
			if not C_Secrets.ShouldSpellAuraBeSecret(id) then
				local aura = C_UnitAuras.GetPlayerAuraBySpellID(id)
				local ends = aura and aura.expirationTime
				if ends and not ns.IsSecret(ends) and ends > GetTime() then start(spell, ends - GetTime()) end
			end
		end
	end
	Restore(BURSTS, StartBurst)
	Restore(DEFENSES, StartDefense)
end

-- Preview for /shiftwheel burst, solar, lunar, barkskin, instincts and regen.
-- Defensives add to what already shows, as in play.
local PREVIEW = { barkskin = 22812, instincts = 61336, regen = 22842 }
function ns.TestBurst(kind)
	if PREVIEW[kind] then return StartDefense(DEFENSES[PREVIEW[kind]], 8) end
	Stop("burst")
	Stop("eclipse")
	if kind == "burst" then
		local ids = { 102560, 106951, 50334, 33891 }
		StartBurst(BURSTS[ids[C_SpecializationInfo.GetSpecialization()] or 102560], 8)
	else
		StartEclipse(kind)
	end
end
