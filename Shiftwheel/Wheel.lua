local _, ns = ...
if not ns.active then return end

local FORMS, MEDIA = ns.FORMS, ns.MEDIA
local RADIUS = 120
local SPIN_TIME = 0.45
local HIT = 0.28 -- when the new form first reaches its place
local FADE = 0.45 -- length of the flash and the shockwave after that
local TURN = 2 * math.pi
local STEP = TURN / 5

-- The frame is the full disc. Docked, its center is on the screen edge, so the
-- screen hides the other half. Floating, a mask tears the other half away.
local wheel = CreateFrame("Frame", "ShiftwheelWheel", UIParent)
wheel:SetSize(RADIUS * 2, RADIUS * 2)
wheel:SetPoint("CENTER")
wheel:SetMovable(true)
ns.wheel, ns.RADIUS = wheel, RADIUS

-- Holds every picture, so the punch can scale them around the center.
local art = CreateFrame("Frame", nil, wheel)
art:SetSize(RADIUS * 2, RADIUS * 2)
art:SetPoint("CENTER")

local function DiscTexture(layer)
	local t = art:CreateTexture(nil, layer)
	t:SetAllPoints()
	return t
end

-- Light effects reach outside the disc, so they get a larger torn mask.
local glows = {}
local glowTorn = art:CreateMaskTexture()
glowTorn:SetSize(RADIUS * 4.4, RADIUS * 4.4)
glowTorn:SetPoint("CENTER")

function ns.NewGlow(file, layer, sublevel, size)
	local t = art:CreateTexture(nil, layer, nil, sublevel)
	t:SetTexture(MEDIA .. file)
	t:SetBlendMode("ADD")
	t:SetSize(size, size)
	t:SetPoint("CENTER")
	t:Hide()
	glows[#glows + 1] = t
	return t
end

-- One blurred disc with every form, and one sharp portion for each form.
local blurred = DiscTexture("BACKGROUND")
local sharp = {}
for i in ipairs(FORMS) do sharp[i] = DiscTexture("ARTWORK") end
local extra = {}
for name in pairs(ns.VARIANTS) do extra[name] = DiscTexture("ARTWORK") end
local highlight = DiscTexture("OVERLAY")

-- Spin effects: streaks of light while turning, then a flash and a shockwave.
local streaks = ns.NewGlow("streaks", "ARTWORK", 5, RADIUS * 2)
local shock = ns.NewGlow("ring", "BACKGROUND", -7, RADIUS * 2)
local flash = ns.NewGlow("ring", "ARTWORK", 6, RADIUS * 2)

local torn = art:CreateMaskTexture()
torn:SetAllPoints()
local masked = false

local rotation, spinFrom, spinTo, clock, hit = 0, 0, 0, 0, HIT
local current -- name of the variant shown, or nil
local direction = 1 -- -1 on the right side, where the art is mirrored

local function DrawPortion(portion, slot, wanted)
	local offset = math.abs(((slot - 1) * STEP - rotation + math.pi) % TURN - math.pi)
	local alpha = wanted and math.max(0, 1 - offset / (STEP * 0.55)) or 0
	portion:SetShown(alpha > 0)
	portion:SetAlpha(alpha)
	portion:SetRotation(rotation * direction)
end

local function DrawWheel()
	blurred:SetRotation(rotation * direction)
	local replaced = current and ns.VARIANTS[current].slot
	for i, portion in ipairs(sharp) do DrawPortion(portion, i, i ~= replaced) end
	for name, portion in pairs(extra) do DrawPortion(portion, ns.VARIANTS[name].slot, name == current) end
end

-- Starts from rest, accelerates, overshoots by a few percent and settles.
local function Ease(t)
	local u = t ^ 1.7 - 1
	return 1 + u * u * (2.2 * u + 1.2)
end

local function DrawEffects()
	local turn = math.min(math.abs(spinTo - spinFrom) / STEP, 1)
	local speed = turn * math.sin(math.pi * math.min(clock / (HIT * 1.3), 1))
	streaks:SetShown(speed > 0.01)
	streaks:SetAlpha(speed)
	streaks:SetRotation(rotation * direction)

	local h = math.min((clock - hit) / FADE, 1)
	local on = h >= 0 and h < 1
	flash:SetShown(on)
	shock:SetShown(on)
	if on then
		flash:SetAlpha((1 - h) ^ 2)
		shock:SetAlpha(1 - h)
		-- The ring is drawn at 90% of its texture.
		local size = 2 * RADIUS * (0.95 + 0.5 * (1 - (1 - h) ^ 3)) / 0.9
		shock:SetSize(size, size)
	end
	art:SetScale(1 + (on and 0.07 * math.sin(math.pi * math.min(h * 1.6, 1)) or 0))
end

-- Runs only during a shift, then removes itself.
local function Spin(self, elapsed)
	clock = clock + elapsed
	local effects = ShiftwheelDB.spinEffects
	local t = math.min(clock / SPIN_TIME, 1)
	rotation = spinFrom + (spinTo - spinFrom) * Ease(t)
	local done = t == 1 and (not effects or clock >= hit + FADE)
	if effects then DrawEffects() end
	if done then
		rotation = spinTo % TURN
		spinFrom, spinTo = rotation, rotation
		self:SetScript("OnUpdate", nil)
	end
	DrawWheel()
end

local function StartSpin(to, hitTime, color)
	spinFrom, spinTo, clock, hit = rotation, to, 0, hitTime
	streaks:SetVertexColor(unpack(color))
	shock:SetVertexColor(unpack(color))
	wheel:SetScript("OnUpdate", Spin)
end

-- Flash and shockwave without a shift.
function ns.Punch(color)
	if not ShiftwheelDB.spinEffects then return end
	if clock < hit and wheel:GetScript("OnUpdate") then return end
	StartSpin(spinTo, 0, color)
end

-- The flash is the picture of the new form, added over itself.
local function SetFlashPicture()
	flash:SetTexture(MEDIA .. (ns.variant or FORMS[ns.form or 1].art) .. "_" .. ns.WheelSide())
end

-- A variant swaps the picture in place: the wheel only turns if the slot changes.
function ns.SetWheelForm(index, variant, instant)
	current = variant
	local color = (ns.VARIANTS[variant] or FORMS[index]).color
	highlight:SetVertexColor(unpack(color))
	SetFlashPicture()
	local delta = ((index - 1) * STEP - rotation + math.pi) % TURN - math.pi
	StartSpin(rotation + delta, math.abs(delta) > 0.01 and HIT or 0, color)
	if instant then Spin(wheel, SPIN_TIME + FADE) end
end

local function SetMasked(on)
	if on == masked then return end
	masked = on
	local method = on and "AddMaskTexture" or "RemoveMaskTexture"
	blurred[method](blurred, torn)
	for _, portion in ipairs(sharp) do portion[method](portion, torn) end
	for _, portion in pairs(extra) do portion[method](portion, torn) end
	for _, glow in ipairs(glows) do glow[method](glow, glowTorn) end
end

local ANCHORS = { left = "LEFT", right = "RIGHT", top = "TOP", bottom = "BOTTOM" }

function ns.WheelSide()
	local db = ShiftwheelDB
	return db.dock == "float" and db.facing or db.dock
end

local loadedSide
function ns.ApplyWheel()
	local db, side = ShiftwheelDB, ns.WheelSide()
	if side ~= loadedSide then
		loadedSide = side
		direction = side == "right" and -1 or 1
		blurred:SetTexture(MEDIA .. "disc_" .. side)
		highlight:SetTexture(MEDIA .. "frame_" .. side)
		torn:SetTexture(MEDIA .. "torn_" .. side, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		glowTorn:SetTexture(MEDIA .. "torn_" .. side, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		for i, form in ipairs(FORMS) do sharp[i]:SetTexture(MEDIA .. form.art .. "_" .. side) end
		for name, portion in pairs(extra) do portion:SetTexture(MEDIA .. name .. "_" .. side) end
		SetFlashPicture()
		DrawWheel()
	end
	SetMasked(db.dock == "float")
	if db.dock == "float" then
		ns.Place(wheel, db.wheelScale, "CENTER", db.wheelX, db.wheelY)
	elseif side == "left" or side == "right" then
		ns.Place(wheel, db.wheelScale, ANCHORS[side], 0, db.wheelY)
	else
		ns.Place(wheel, db.wheelScale, ANCHORS[side], db.wheelX, 0)
	end
	wheel:SetShown(db.wheelShown)
end
