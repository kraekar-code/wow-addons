local _, ns = ...
if not ns.active then return end

local L, RADIUS = ns.L, ns.RADIUS
local SNAP = 50 -- distance to a screen edge that docks the wheel, in screen units
local movers = {}

local function CreateMover(frame, label, scaleKey, onDrop)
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
	mover:SetScript("OnDragStart", function() frame:StartMoving() end)
	mover:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local x, y = frame:GetCenter()
		local ux, uy = UIParent:GetCenter()
		local scale = frame:GetScale()
		onDrop(x * scale - ux, y * scale - uy)
	end)
	mover:SetScript("OnMouseWheel", function(_, delta)
		local scale = ShiftwheelDB[scaleKey] + delta * 0.05
		ns.Set(scaleKey, math.floor(math.min(2, math.max(0.5, scale)) * 20 + 0.5) / 20)
	end)
	mover:Hide()
	movers[#movers + 1] = mover
	return mover
end

local wheelMover = CreateMover(ns.wheel, L.WHEEL, "wheelScale", function(x, y)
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

local barsMover = CreateMover(ns.bars, L.BARS, "barsScale", function(x, y)
	ShiftwheelDB.barsX, ShiftwheelDB.barsY = x, y
	ns.ApplyBars()
end)
barsMover:SetPoint("TOPLEFT", -8, 8)
barsMover:SetPoint("BOTTOMRIGHT", 8, -8)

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
end

function ns.SetMoving(on)
	ns.moving = on
	ns.PlaceMovers()
	for _, mover in ipairs(movers) do mover:SetShown(on) end
	ns.RefreshOptions()
end

-- The game's own Edit Mode shows and hides the movers.
EventRegistry:RegisterCallback("EditMode.Enter", function() ns.SetMoving(true) end, movers)
EventRegistry:RegisterCallback("EditMode.Exit", function() ns.SetMoving(false) end, movers)
