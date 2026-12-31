local _, ns = ...
if not ns.active then return end

-- Decides what the burst lights show. In combat and in arena the game hides the times of your cooldowns and your
-- number of charges, but it still says whether a cooldown or a recharge is going
-- on. That is enough to know what is ready. The times stay in duration objects,
-- which are handed to the game's own bars without being read.
local L, KEYS = ns.L, ns.LIGHTS
local BALANCE = 1
local PREVIEW_TIME = 6

-- ids: versions of the spell, the first one known is used. casts: every spell
-- that starts it, with the base length of its buff in seconds.
local SPELLS = {
	nature = { ids = { 205636 }, casts = { [205636] = 10 }, longer = { [429215] = 4 } }, -- Bounteous Bloom
	inc = {
		ids = { 102560, 390414, 383410, 194223 }, -- Incarnation, then Celestial Alignment
		casts = { [102560] = 20, [390414] = 20, [383410] = 15, [194223] = 15 },
	},
	-- The button, then the two spells it becomes.
	ecl = { ids = { 1239669 }, always = true, casts = { [1239669] = 15, [1233346] = 15, [1233272] = 15 } },
}
local CASTS = {}
for key, spell in pairs(SPELLS) do
	for id, seconds in pairs(spell.casts) do CASTS[id] = { key, seconds } end
end

local preview

-- An invisible cooldown tells when a spell is back, so nothing has to be polled.
for _, spell in pairs(SPELLS) do
	local clock = CreateFrame("Cooldown", nil, ns.lights)
	clock:SetSize(1, 1)
	clock:SetPoint("TOPLEFT")
	clock:SetAlpha(0)
	clock:SetHideCountdownNumbers(true)
	clock:SetScript("OnCooldownDone", function() ns.QueueLights() end)
	spell.clock = clock
end

local function FindSpell(spell)
	for _, id in ipairs(spell.ids) do
		if spell.always or C_SpellBook.IsSpellKnown(id) then return id end
	end
end

-- A cooldown that is only the global one does not count.
local function Read(spell)
	local id = FindSpell(spell)
	local cooldown = id and C_Spell.GetSpellCooldown(id)
	if not cooldown then return end
	local empty = cooldown.isActive and not cooldown.isOnGCD
	local charges = C_Spell.GetSpellCharges(id)
	local max = charges and charges.maxCharges or 1
	local state = { id = id, max = max, ready = max }
	if max > 1 then
		if empty then state.ready = 0 elseif charges.isActive then state.ready = max - 1 end
		if state.ready < max then state.recharge = C_Spell.GetSpellChargeDuration(id) end
	elseif empty then
		state.ready = 0
		state.recharge = C_Spell.GetSpellCooldownDuration(id, true)
	end
	state.run = spell.run and spell.run.duration
	return state
end

-- Everything ready, to see the lights while they are moved.
local FULL = { nature = { max = 1, ready = 1 }, inc = { max = 2, ready = 2 }, ecl = { max = 2, ready = 2 } }

local function Visible()
	if ShiftwheelDB.lights == "off" then return false end
	if preview or ns.moving then return true end
	return C_SpecializationInfo.GetSpecialization() == BALANCE and (not ShiftwheelDB.lightsCombatOnly or ns.inCombat)
end

function ns.RefreshLights(instant)
	local db, visible = ShiftwheelDB, Visible()
	if not visible then
		ns.lights:Hide()
		return
	end
	-- What came back while the lights were hidden is not news.
	if not ns.lights:IsShown() then instant = true end
	ns.lights:Show()
	local shown, ready = 0, 0
	local example = preview or ns.moving and FULL
	for _, key in ipairs(KEYS) do
		local spell = SPELLS[key]
		local state
		if db["lightsShow_" .. key] then state = example and example[key] or not example and Read(spell) or nil end
		ns.DrawLight(key, state, instant)
		if state then
			shown = shown + 1
			if state.ready > 0 and not state.run then ready = ready + 1 end
			if state.recharge and not example then spell.clock:SetCooldownFromDurationObject(state.recharge) end
		end
	end
	ns.DrawLightsReady(shown > 1 and ready == shown)
end

-- The game sends several events for one cast, so they are drawn once, together.
local queued
function ns.QueueLights()
	if queued then return end
	queued = true
	C_Timer.After(0, function()
		queued = false
		ns.RefreshLights()
	end)
end

local function NewDuration(elapsed, seconds)
	local duration = C_DurationUtil.CreateDuration()
	duration:SetTimeFromStart(GetTime() - elapsed, seconds)
	return duration
end

local function StopRun(key)
	local spell = SPELLS[key]
	if spell.run then
		spell.run.timer:Cancel()
		spell.run = nil
	end
end

function ns.OnLightCast(id)
	if ns.IsSecret(id) or not CASTS[id] then return end
	local key, seconds = unpack(CASTS[id])
	for talent, more in pairs(SPELLS[key].longer or {}) do
		if C_SpellBook.IsSpellKnown(talent) then seconds = seconds + more end
	end
	if ShiftwheelDB.lightsRunning then
		StopRun(key)
		-- Incarnation holds both Eclipses, so it takes the place of the one running.
		if key == "inc" then StopRun("ecl") end
		SPELLS[key].run = { duration = NewDuration(0, seconds), timer = C_Timer.NewTimer(seconds, function()
			SPELLS[key].run = nil
			ns.RefreshLights()
		end) }
	end
	ns.QueueLights()
end

function ns.ClearLights()
	for _, key in ipairs(KEYS) do StopRun(key) end
	ns.QueueLights()
end

-- Shows a made-up state for a few seconds, in every specialization.
local previewTimer
function ns.PreviewLights(kind)
	if previewTimer then previewTimer:Cancel() end
	local function State(max, ready, elapsed, seconds, run)
		return { max = max, ready = ready, recharge = ready < max and NewDuration(elapsed, seconds) or nil,
			run = run and NewDuration(0, run) or nil }
	end
	if kind == "recharge" then
		preview = { nature = State(1, 0, 2, 9), inc = State(2, 0, 4, 14), ecl = State(2, 1, 1, 8) }
	elseif kind == "run" then
		preview = { nature = State(1, 0, 0, 60, 4), inc = State(2, 1, 0, 60, 6), ecl = State(2, 1, 4, 20) }
	elseif kind == "ready" then
		-- Each spell comes back in turn.
		preview = { nature = State(1, 0, 8.5, 9.5), inc = State(2, 0, 7, 9), ecl = State(2, 1, 5.5, 8.5) }
	else
		preview = FULL
	end
	ns.RefreshLights(true)
	local function Finish()
		previewTimer = C_Timer.NewTimer(PREVIEW_TIME, function()
			preview, previewTimer = nil, nil
			ns.RefreshLights(true)
		end)
	end
	if kind ~= "ready" then return Finish() end
	local steps = { { "nature", State(1, 1) }, { "inc", State(2, 1, 0, 30) }, { "ecl", State(2, 2) } }
	local function Step(i)
		previewTimer = C_Timer.NewTimer(1, function()
			preview[steps[i][1]] = steps[i][2]
			ns.RefreshLights()
			if steps[i + 1] then Step(i + 1) else Finish() end
		end)
	end
	Step(1)
end

-- For /shiftwheel status: what the add-on can read, to report a problem.
function ns.PrintLights()
	for _, key in ipairs(KEYS) do
		local state = Read(SPELLS[key])
		print(state and ("%s (%d): %d of %d ready%s"):format(L[key], state.id, state.ready, state.max, state.run and ", running" or "")
			or L[key] .. ": not known")
	end
end
