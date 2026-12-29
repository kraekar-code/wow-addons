local addonName, ns = ...

if select(2, UnitClass("player")) ~= "DRUID" then return end
ns.active = true

local L = ns.L
local MEDIA = "Interface\\AddOns\\Shiftwheel\\Media\\"
local DOT = MEDIA .. "dot"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local Power = Enum.PowerType
local EASE = Enum.StatusBarInterpolation.ExponentialEaseOut
local INSTANT = Enum.StatusBarInterpolation.Immediate

local RADIUS = 120
local BAR_WIDTH, ROW_HEIGHT, NAME_HEIGHT = 130, 22, 28
local BARS_WIDTH, GAP = 64 + BAR_WIDTH + 52, 16
local SPIN_TIME = 0.3
local STEP = 2 * math.pi / 5

ns.defaults = { locked = false, right = false, scale = 1, x = 0, y = -180 }

-- Order on the wheel, from top to bottom. It matches tools/bake.py.
local FORMS = {
	{ key = "HUMAN", art = "human", color = { 0.35, 0.66, 1 }, power = "MANA" },
	{ key = "BEAR", art = "bear", color = { 1, 0.35, 0.30 }, power = "RAGE" },
	{ key = "CAT", art = "cat", color = { 1, 0.82, 0.25 }, power = "ENERGY" },
	{ key = "MOONKIN", art = "moonkin", color = { 0.71, 0.55, 1 }, power = "LUNAR_POWER" },
	{ key = "TRAVEL", art = "travel", color = { 0.37, 0.84, 0.54 }, power = "MANA" },
}
local HUMAN, BEAR, CAT, MOONKIN, TRAVEL = 1, 2, 3, 4, 5

-- GetShapeshiftFormID() values. They describe the real form, so glyphs and
-- cosmetic models have no effect. Tree of Life and Treant cast like the human form.
local FORM_BY_ID = {
	[1] = CAT, [5] = BEAR, [31] = MOONKIN, [35] = MOONKIN,
	[3] = TRAVEL, [4] = TRAVEL, [27] = TRAVEL, [29] = TRAVEL,
}

-- Keys are the power tokens sent by UNIT_POWER_FREQUENT.
local ROWS = {
	{ token = "HEALTH", label = "HEALTH", color = { 0.26, 0.77, 0.39 } },
	{ token = "MANA", label = "MANA", power = Power.Mana, color = { 0.35, 0.66, 1 }, percent = true },
	{ token = "RAGE", label = "RAGE", power = Power.Rage, color = { 1, 0.35, 0.30 } },
	{ token = "ENERGY", label = "ENERGY", power = Power.Energy, color = { 1, 0.82, 0.25 } },
	{ token = "COMBO_POINTS", label = "COMBO", power = Power.ComboPoints, color = { 1, 0.60, 0.24 }, pips = 5 },
	{ token = "LUNAR_POWER", label = "ASTRAL", power = Power.LunarPower, color = { 0.71, 0.55, 1 }, optional = true },
}
local rowByToken = {}

local frame = CreateFrame("Frame", "ShiftwheelFrame", UIParent)
frame:SetSize(RADIUS + GAP + BARS_WIDTH, RADIUS * 2)
frame:SetPoint("CENTER", 0, ns.defaults.y)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:RegisterForDrag("LeftButton")
frame:EnableMouse(false)
ns.frame = frame

local function Text(parent, font)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetShadowOffset(1, -1)
	return fs
end

---------------------------------------------------------------- wheel

-- Half of the disc is outside this frame, which clips it.
local wheel = CreateFrame("Frame", nil, frame)
wheel:SetSize(RADIUS, RADIUS * 2)
wheel:SetClipsChildren(true)
local disc = CreateFrame("Frame", nil, wheel)
disc:SetSize(RADIUS * 2, RADIUS * 2)

local function DiscTexture(layer)
	local t = disc:CreateTexture(nil, layer)
	t:SetAllPoints()
	return t
end

-- One blurred disc with every form, and one sharp portion for each form.
local blurred = DiscTexture("BACKGROUND")
local sharp = {}
for i in ipairs(FORMS) do sharp[i] = DiscTexture("ARTWORK") end
local highlight = DiscTexture("OVERLAY")

local rotation, spinFrom, spinTo, spinElapsed = 0, 0, 0, 0
local direction = 1 -- 1 with the wheel on the left, -1 on the right

local function DrawWheel()
	blurred:SetRotation(rotation * direction)
	for i, portion in ipairs(sharp) do
		local offset = math.abs(((i - 1) * STEP - rotation + math.pi) % (2 * math.pi) - math.pi)
		local alpha = math.max(0, 1 - offset / (STEP * 0.55))
		portion:SetShown(alpha > 0)
		portion:SetAlpha(alpha)
		portion:SetRotation(rotation * direction)
	end
end

-- Runs only while the wheel is turning, then removes itself.
local function Spin(self, elapsed)
	spinElapsed = spinElapsed + elapsed
	local t = math.min(spinElapsed / SPIN_TIME, 1)
	rotation = spinFrom + (spinTo - spinFrom) * (1 - (1 - t) ^ 3)
	if t == 1 then
		rotation = spinTo % (2 * math.pi)
		self:SetScript("OnUpdate", nil)
	end
	DrawWheel()
end

local function SpinTo(index, instant)
	local delta = ((index - 1) * STEP - rotation + math.pi) % (2 * math.pi) - math.pi
	spinFrom, spinTo, spinElapsed = rotation, rotation + delta, instant and SPIN_TIME or 0
	wheel:SetScript("OnUpdate", Spin)
	if instant then Spin(wheel, 0) end
end

---------------------------------------------------------------- resource rows

local bars = CreateFrame("Frame", nil, frame)
bars:SetSize(BARS_WIDTH, NAME_HEIGHT + ROW_HEIGHT * #ROWS)

local formName = Text(bars, "GameFontNormalLarge")
formName:SetPoint("TOPLEFT")
do
	local font = formName:GetFont()
	formName:SetFont(font, 20, "OUTLINE")
end

local function PlaceWheel(right)
	direction = right and -1 or 1
	local side, other = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT"
	local suffix = right and "_right" or "_left"
	wheel:ClearAllPoints()
	wheel:SetPoint(side, frame, side)
	disc:ClearAllPoints()
	disc:SetPoint("CENTER", wheel, side)
	bars:ClearAllPoints()
	bars:SetPoint(other, frame, other)
	blurred:SetTexture(MEDIA .. "disc" .. suffix)
	highlight:SetTexture(MEDIA .. "frame" .. suffix)
	for i, form in ipairs(FORMS) do sharp[i]:SetTexture(MEDIA .. form.art .. suffix) end
	DrawWheel()
end

local function CreateBar(parent, file, color)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(file)
	bar:SetStatusBarColor(unpack(color))
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetTexture(file)
	bar.bg:SetAllPoints()
	bar.bg:SetVertexColor(0, 0, 0, 0.6)
	return bar
end

for _, row in ipairs(ROWS) do
	rowByToken[row.token] = row
	row.frame = CreateFrame("Frame", nil, bars)
	row.frame:SetSize(BARS_WIDTH, ROW_HEIGHT)
	row.name = Text(row.frame, "GameFontHighlightSmall")
	row.name:SetPoint("LEFT")
	row.name:SetText(L[row.label])
	if row.pips then
		row.dots = {}
		for i = 1, row.pips do
			-- A one-point bar per dot also works when the value is secret.
			local dot = CreateBar(row.frame, DOT, row.color)
			dot:SetPoint("LEFT", 64 + (i - 1) * 21, 0)
			dot:SetMinMaxValues(i - 1, i)
			row.dots[i] = dot
		end
	else
		row.bar = CreateBar(row.frame, WHITE, row.color)
		row.bar:SetPoint("LEFT", 64, 0)
		row.bar:SetWidth(BAR_WIDTH)
		row.value = Text(row.frame, "GameFontHighlightSmall")
		row.value:SetPoint("RIGHT")
	end
end

local function IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

-- In combat these values may be "secret": they can be handed to a widget, but
-- never compared or used in arithmetic. Nothing below reads them.
local function UpdateRow(row, instant)
	if row.hidden then return end
	local ease = instant and INSTANT or EASE
	if row.token == "HEALTH" then
		row.bar:SetMinMaxValues(0, UnitHealthMax("player"))
		row.bar:SetValue(UnitHealth("player"), ease)
		row.value:SetFormattedText("%.0f%%", UnitHealthPercent("player", true, CurveConstants.ScaleTo100))
	elseif row.dots then
		local points = UnitPower("player", row.power)
		for _, dot in ipairs(row.dots) do dot:SetValue(points) end
	else
		local value = UnitPower("player", row.power)
		row.bar:SetMinMaxValues(0, UnitPowerMax("player", row.power))
		row.bar:SetValue(value, ease)
		if row.percent then
			row.value:SetFormattedText("%.0f%%", UnitPowerPercent("player", row.power, false, CurveConstants.ScaleTo100))
		else
			row.value:SetFormattedText("%d", value)
		end
	end
end

local function LayoutRows()
	local y = -NAME_HEIGHT
	for _, row in ipairs(ROWS) do
		if row.optional then
			local max = UnitPowerMax("player", row.power)
			row.hidden = not IsSecret(max) and max == 0
		end
		row.frame:SetShown(not row.hidden)
		if not row.hidden then
			row.frame:ClearAllPoints()
			row.frame:SetPoint("TOPLEFT", 0, y)
			y = y - ROW_HEIGHT
		end
	end
	bars:SetHeight(-y)
end

local function HighlightRows(form)
	for _, row in ipairs(ROWS) do
		local on = row.token == form.power or (row.token == "COMBO_POINTS" and form.power == "ENERGY")
		row.frame:SetAlpha((on or row.token == "HEALTH") and 1 or 0.6)
		local font = on and "GameFontHighlight" or "GameFontHighlightSmall"
		row.name:SetFontObject(font)
		if row.dots then
			local size = on and 16 or 11
			for _, dot in ipairs(row.dots) do dot:SetSize(size, size) end
		else
			row.value:SetFontObject(font)
			row.bar:SetHeight(on and 18 or 9)
		end
	end
end

---------------------------------------------------------------- form

local current

local function ReadForm()
	local id = GetShapeshiftFormID()
	if IsSecret(id) then return current or HUMAN end
	return id and FORM_BY_ID[id] or HUMAN
end

local function UpdateForm(instant)
	local index = ReadForm()
	if index == current then return end
	current = index
	local form = FORMS[index]
	local r, g, b = unpack(form.color)
	highlight:SetVertexColor(r, g, b)
	formName:SetText(L[form.key])
	formName:SetTextColor(r, g, b)
	HighlightRows(form)
	SpinTo(index, instant)
end

local function RefreshAll(instant)
	LayoutRows()
	for _, row in ipairs(ROWS) do UpdateRow(row, instant) end
end

---------------------------------------------------------------- position, lock, scale

local hint = Text(frame, "GameFontNormal")
hint:SetPoint("BOTTOM", frame, "TOP", 0, 6)
hint:SetText(L.DRAG)
local backdrop = frame:CreateTexture(nil, "BACKGROUND")
backdrop:SetAllPoints()
backdrop:SetColorTexture(0, 0, 0, 0.35)

function ns.ApplySettings()
	local db = ShiftwheelDB
	frame:SetScale(db.scale)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER", db.x / db.scale, db.y / db.scale)
	frame:EnableMouse(not db.locked)
	PlaceWheel(db.right)
	hint:SetShown(not db.locked)
	backdrop:SetShown(not db.locked)
end

frame:SetScript("OnDragStart", function(self)
	if not ShiftwheelDB.locked then self:StartMoving() end
end)
frame:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local x, y = self:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local scale = self:GetScale()
	ShiftwheelDB.x, ShiftwheelDB.y = x * scale - ux, y * scale - uy
	ns.ApplySettings()
end)

---------------------------------------------------------------- events

local handlers = {}

function handlers.ADDON_LOADED(name)
	if name ~= addonName then return end
	frame:UnregisterEvent("ADDON_LOADED")
	ShiftwheelDB = ShiftwheelDB or {}
	for k, v in pairs(ns.defaults) do
		if ShiftwheelDB[k] == nil then ShiftwheelDB[k] = v end
	end
	ns.ApplySettings()
	ns.CreateOptions()
end

function handlers.PLAYER_ENTERING_WORLD()
	current = nil
	UpdateForm(true)
	RefreshAll(true)
	if not ns.ticker then
		-- The server sends few updates for resources of inactive forms, so
		-- resync everything twice a second.
		ns.ticker = C_Timer.NewTicker(0.5, function()
			UpdateForm()
			for _, row in ipairs(ROWS) do UpdateRow(row) end
		end)
	end
end

function handlers.UPDATE_SHAPESHIFT_FORM()
	UpdateForm()
	RefreshAll()
end
handlers.UPDATE_SHAPESHIFT_FORMS = handlers.UPDATE_SHAPESHIFT_FORM
handlers.PLAYER_SPECIALIZATION_CHANGED = handlers.UPDATE_SHAPESHIFT_FORM
handlers.UNIT_DISPLAYPOWER = handlers.UPDATE_SHAPESHIFT_FORM

function handlers.UNIT_POWER_FREQUENT(_, token)
	local row = rowByToken[token]
	if row then UpdateRow(row) end
end

function handlers.UNIT_MAXPOWER()
	RefreshAll()
end

function handlers.UNIT_HEALTH()
	UpdateRow(rowByToken.HEALTH)
end
handlers.UNIT_MAXHEALTH = handlers.UNIT_HEALTH

for event in pairs(handlers) do
	if event:find("^UNIT_") or event == "PLAYER_SPECIALIZATION_CHANGED" then
		frame:RegisterUnitEvent(event, "player")
	else
		frame:RegisterEvent(event)
	end
end
frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
