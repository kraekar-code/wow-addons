local _, ns = ...
if not ns.active then return end

local L, RADIUS = ns.L, ns.RADIUS
local SNAP = 50 -- distance to a screen edge that docks the wheel, in screen units
local movers = {}

-- onScroll gets 1 or -1. onDrag, if any, is called with the place of the frame while it moves.
local function CreateMover(frame, label, onScroll, onDrop, onDrag)
	local mover = CreateFrame("Frame", nil, frame)
	mover:SetFrameStrata("HIGH")
	mover:EnableMouse(true)
	mover:EnableMouseWheel(true)
	mover:RegisterForDrag("LeftButton")
	local fill = mover:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(0.1, 0.55, 0.95, 0.28)
	local name = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	name:SetPoint("CENTER", 0, 8)
	name:SetText(label)
	local hint = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOP", name, "BOTTOM", 0, -2)
	hint:SetText(L.MOVE_HINT)
	-- From the middle of the screen, in screen units.
	local function Where()
		local x, y = frame:GetCenter()
		local ux, uy = UIParent:GetCenter()
		local scale = frame:GetScale()
		return x * scale - ux, y * scale - uy
	end
	mover:SetScript("OnDragStart", function()
		frame:StartMoving()
		if onDrag then mover:SetScript("OnUpdate", function() onDrag(Where()) end) end
	end)
	mover:SetScript("OnDragStop", function()
		mover:SetScript("OnUpdate", nil)
		frame:StopMovingOrSizing()
		onDrop(Where())
	end)
	mover:SetScript("OnMouseWheel", function(_, delta) onScroll(delta) end)
	mover:Hide()
	movers[#movers + 1] = mover
	return mover
end

local function Resize(key, step, min, max)
	return function(delta)
		local steps = math.floor(ShiftwheelDB[key] / step + delta + 0.5)
		ns.Set(key, math.floor(math.min(max, math.max(min, steps * step)) * 100 + 0.5) / 100)
	end
end

local wheelMover = CreateMover(ns.wheel, L.WHEEL, Resize("wheelScale", 0.05, 0.5, 2), function(x, y)
	local db = ShiftwheelDB
	local halfWidth, halfHeight = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
	local dock, distance = "float", SNAP
	for side, d in pairs({ left = x + halfWidth, right = halfWidth - x, bottom = y + halfHeight, top = halfHeight - y }) do
		if d < distance then dock, distance = side, d end
	end
	-- Docked, only the position along the edge is kept.
	if dock ~= "left" and dock ~= "right" then db.wheelX = x end
	if dock ~= "top" and dock ~= "bottom" then db.wheelY = y end
	if dock == "float" and db.dock ~= "float" then ns.Set("facing", db.dock) end
	ns.Set("dock", dock)
	ns.ApplyWheel()
	ns.RefreshOptions()
end)

local barsMover = CreateMover(ns.bars, L.BARS, Resize("barsScale", 0.05, 0.5, 2), function(x, y)
	ShiftwheelDB.barsX, ShiftwheelDB.barsY = x, y
	ns.ApplyBars()
end)
barsMover:SetPoint("TOPLEFT", -8, 8)
barsMover:SetPoint("BOTTOMRIGHT", 8, -8)

-- The burst lights surround the screen, so they move with a small box: in the middle
-- of the Halo, or on the top band of Frame and Crown, which only goes up and down.
local BOX_HEIGHT = 44
local box = CreateFrame("Frame", nil, UIParent)
box:SetSize(190, BOX_HEIGHT)
box:SetMovable(true)
local RESIZE = {
	halo = Resize("lightsHaloSize", 0.05, 0.15, 1.5),
	frame = Resize("lightsFrameSize", 1, 4, 40),
	crown = Resize("lightsCrownSize", 1, 4, 40),
}
local function Clamp(v, min, max) return math.floor(math.min(max, math.max(min, v)) + 0.5) end
-- Middle of the top band when it is as high as it can be, from the middle of the screen.
local function BandTop(db)
	local size = db.lights == "crown" and db.lightsCrownSize or db.lightsFrameSize
	return UIParent:GetHeight() / 2 - ns.MegaHeight() - size / 2
end
local function MoveLights(x, y)
	local db = ShiftwheelDB
	if db.lights == "halo" then
		db.lightsHaloX, db.lightsHaloY = Clamp(x, -800, 800), Clamp(y, -500, 500)
	else
		db.lightsGap = Clamp(BandTop(db) - y, 0, 400)
	end
	ns.ApplyLights()
	ns.RefreshLights(true)
end
local lightsMover = CreateMover(box, L.TAB_LIGHTS, function(delta) RESIZE[ShiftwheelDB.lights](delta) end, function(x, y)
	MoveLights(x, y)
	ns.PlaceMovers()
	ns.RefreshOptions()
end, MoveLights)
lightsMover:SetAllPoints()

-- The wheel's mover covers only the half that is visible.
local HALF = {
	left = { "LEFT", "CENTER", 1, 2 }, right = { "RIGHT", "CENTER", 1, 2 },
	top = { "TOP", "CENTER", 2, 1 }, bottom = { "BOTTOM", "CENTER", 2, 1 },
}
function ns.PlaceMovers()
	local point, relative, w, h = unpack(HALF[ns.WheelSide()])
	wheelMover:ClearAllPoints()
	wheelMover:SetPoint(point, ns.wheel, relative)
	wheelMover:SetSize(RADIUS * w, RADIUS * h)
	local db = ShiftwheelDB
	local halo = db.lights == "halo"
	ns.Place(box, 1, "CENTER", halo and db.lightsHaloX or 0, halo and db.lightsHaloY or BandTop(db) - db.lightsGap)
	lightsMover:SetShown(ns.moving and db.lights ~= "off" or false)
end

function ns.SetMoving(on)
	ns.moving = on
	for _, mover in ipairs(movers) do mover:SetShown(on) end
	ns.PlaceMovers()
	ns.RefreshLights(true)
	ns.RefreshOptions()
end

-- The game's own Edit Mode shows and hides the movers.
EventRegistry:RegisterCallback("EditMode.Enter", function() ns.SetMoving(true) end, movers)
EventRegistry:RegisterCallback("EditMode.Exit", function() ns.SetMoving(false) end, movers)
