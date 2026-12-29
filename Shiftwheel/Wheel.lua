local _, ns = ...
if not ns.active then return end

local FORMS, MEDIA = ns.FORMS, ns.MEDIA
local RADIUS = 120
local SPIN_TIME = 0.3
local TURN = 2 * math.pi
local STEP = TURN / 5

-- The frame is the full disc. Docked, its center is on the screen edge, so the
-- screen hides the other half. Floating, a mask tears the other half away.
local wheel = CreateFrame("Frame", "ShiftwheelWheel", UIParent)
wheel:SetSize(RADIUS * 2, RADIUS * 2)
wheel:SetPoint("CENTER")
wheel:SetMovable(true)
ns.wheel, ns.RADIUS = wheel, RADIUS

local function DiscTexture(layer)
	local t = wheel:CreateTexture(nil, layer)
	t:SetAllPoints()
	return t
end

-- One blurred disc with every form, and one sharp portion for each form.
local blurred = DiscTexture("BACKGROUND")
local sharp = {}
for i in ipairs(FORMS) do sharp[i] = DiscTexture("ARTWORK") end
local extra = {}
for name in pairs(ns.VARIANTS) do extra[name] = DiscTexture("ARTWORK") end
local highlight = DiscTexture("OVERLAY")

local torn = wheel:CreateMaskTexture()
torn:SetAllPoints()
local masked = false

local rotation, spinFrom, spinTo, spinElapsed = 0, 0, 0, 0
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

-- Runs only while the wheel is turning, then removes itself.
local function Spin(self, elapsed)
	spinElapsed = spinElapsed + elapsed
	local t = math.min(spinElapsed / SPIN_TIME, 1)
	rotation = spinFrom + (spinTo - spinFrom) * (1 - (1 - t) ^ 3)
	if t == 1 then
		rotation = spinTo % TURN
		self:SetScript("OnUpdate", nil)
	end
	DrawWheel()
end

-- A variant swaps the picture in place: the wheel only turns if the slot changes.
function ns.SetWheelForm(index, variant, instant)
	current = variant
	highlight:SetVertexColor(unpack((ns.VARIANTS[variant] or FORMS[index]).color))
	local delta = ((index - 1) * STEP - rotation + math.pi) % TURN - math.pi
	spinFrom, spinTo, spinElapsed = rotation, rotation + delta, instant and SPIN_TIME or 0
	wheel:SetScript("OnUpdate", Spin)
	if instant then Spin(wheel, 0) end
end

local function SetMasked(on)
	if on == masked then return end
	masked = on
	local method = on and "AddMaskTexture" or "RemoveMaskTexture"
	blurred[method](blurred, torn)
	for _, portion in ipairs(sharp) do portion[method](portion, torn) end
	for _, portion in pairs(extra) do portion[method](portion, torn) end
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
		for i, form in ipairs(FORMS) do sharp[i]:SetTexture(MEDIA .. form.art .. "_" .. side) end
		for name, portion in pairs(extra) do portion:SetTexture(MEDIA .. name .. "_" .. side) end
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
