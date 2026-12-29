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

local state = {} -- burst and eclipse, each { ends, value, timer }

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

function ns.OnCast(spellID)
	if ns.IsSecret(spellID) then return end
	if BURSTS[spellID] then return StartBurst(BURSTS[spellID]) end
	if spellID == ECLIPSE then spellID = C_Spell.GetOverrideSpell(ECLIPSE) end
	if not ns.IsSecret(spellID) and ECLIPSES[spellID] then StartEclipse(ECLIPSES[spellID]) end
end

function ns.ClearBurst()
	Stop("burst")
	Stop("eclipse")
	Draw()
end

-- After a loading screen, buffs are readable again if you are out of combat.
function ns.RestoreBurst()
	ns.ClearBurst()
	for id, burst in pairs(BURSTS) do
		if not C_Secrets.ShouldSpellAuraBeSecret(id) then
			local aura = C_UnitAuras.GetPlayerAuraBySpellID(id)
			local ends = aura and aura.expirationTime
			if ends and not ns.IsSecret(ends) and ends > GetTime() then StartBurst(burst, ends - GetTime()) end
		end
	end
end

-- Preview for /shiftwheel burst, solar and lunar.
function ns.TestBurst(kind)
	ns.ClearBurst()
	if kind == "burst" then
		local ids = { 102560, 106951, 50334, 33891 }
		StartBurst(BURSTS[ids[C_SpecializationInfo.GetSpecialization()] or 102560], 8)
	else
		StartEclipse(kind)
	end
end
