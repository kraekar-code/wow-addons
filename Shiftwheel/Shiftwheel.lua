local addonName, ns = ...

if select(2, UnitClass("player")) ~= "DRUID" then return end
ns.active = true

local L = ns.L
local MEDIA = "Interface\\AddOns\\Shiftwheel\\Media\\"
local DISC, RING, GLOW = MEDIA .. "disc", MEDIA .. "ring", MEDIA .. "glow"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local Power = Enum.PowerType
local EASE = Enum.StatusBarInterpolation.ExponentialEaseOut
local INSTANT = Enum.StatusBarInterpolation.Immediate

local WHEEL_SIZE, ORBIT, NODE_SIZE, MEDAL_SIZE = 190, 74, 34, 86
local BAR_WIDTH, ROW_HEIGHT = 130, 22
local SPIN_TIME = 0.25
local STEP = 2 * math.pi / 5

ns.defaults = { locked = false, scale = 1, x = 0, y = -180 }

-- Clockwise order on the wheel. The active form is brought to the top.
local FORMS = {
	{ key = "HUMAN", icon = "Interface\\Icons\\ClassIcon_Druid", color = { 0.35, 0.66, 1 }, power = "MANA" },
	{ key = "BEAR", spell = 5487, color = { 1, 0.35, 0.30 }, power = "RAGE" },
	{ key = "CAT", spell = 768, color = { 1, 0.82, 0.25 }, power = "ENERGY" },
	{ key = "MOONKIN", spell = 24858, color = { 0.71, 0.55, 1 }, power = "LUNAR_POWER" },
	{ key = "TRAVEL", spell = 783, color = { 0.37, 0.84, 0.54 }, power = "MANA" },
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
frame:SetSize(WHEEL_SIZE + 24 + 64 + BAR_WIDTH + 52, WHEEL_SIZE)
frame:SetPoint("CENTER", 0, ns.defaults.y)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:RegisterForDrag("LeftButton")
frame:EnableMouse(false)
ns.frame = frame

local function Texture(parent, layer, file, size)
	local t = parent:CreateTexture(nil, layer)
	t:SetTexture(file)
	t:SetSize(size, size)
	return t
end

local function RoundIcon(parent, size)
	local icon = Texture(parent, "ARTWORK", nil, size)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local mask = parent:CreateMaskTexture()
	mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(icon)
	icon:AddMaskTexture(mask)
	return icon
end

local function Text(parent, font)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetShadowOffset(1, -1)
	return fs
end

---------------------------------------------------------------- wheel

local wheel = CreateFrame("Frame", nil, frame)
wheel:SetSize(WHEEL_SIZE, WHEEL_SIZE)
wheel:SetPoint("LEFT")

local orbit = Texture(wheel, "BACKGROUND", RING, ORBIT * 2)
orbit:SetPoint("CENTER")
orbit:SetVertexColor(1, 1, 1, 0.18)

local medal = CreateFrame("Frame", nil, wheel)
medal:SetSize(MEDAL_SIZE, MEDAL_SIZE)
medal:SetPoint("CENTER")
local glow = Texture(medal, "BACKGROUND", GLOW, MEDAL_SIZE * 1.6)
glow:SetPoint("CENTER")
glow:SetBlendMode("ADD")
local rim = Texture(medal, "BORDER", DISC, MEDAL_SIZE)
rim:SetPoint("CENTER")
local medalIcon = RoundIcon(medal, MEDAL_SIZE - 10)
medalIcon:SetPoint("CENTER")
local formName = Text(medal, "GameFontNormalLarge")
formName:SetPoint("CENTER", medal, "BOTTOM", 0, 8)
do
	local font, size = formName:GetFont()
	formName:SetFont(font, size, "OUTLINE")
end

local pulse = medal:CreateAnimationGroup()
local grow = pulse:CreateAnimation("Scale")
grow:SetScaleFrom(1.16, 1.16)
grow:SetScaleTo(1, 1)
grow:SetDuration(SPIN_TIME)
grow:SetSmoothing("OUT")

local nodes = {}
for i, form in ipairs(FORMS) do
	local node = CreateFrame("Frame", nil, wheel)
	node:SetSize(NODE_SIZE, NODE_SIZE)
	node.rim = Texture(node, "BORDER", DISC, NODE_SIZE)
	node.rim:SetPoint("CENTER")
	node.icon = RoundIcon(node, NODE_SIZE - 4)
	node.icon:SetPoint("CENTER")
	node.rim:SetVertexColor(unpack(form.color))
	nodes[i] = node
end

local rotation, spinFrom, spinTo, spinElapsed = 0, 0, 0, 0

local function PlaceNodes()
	for i, node in ipairs(nodes) do
		local a = (i - 1) * STEP + rotation
		node:SetPoint("CENTER", wheel, "CENTER", math.sin(a) * ORBIT, math.cos(a) * ORBIT)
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
	PlaceNodes()
end

local function SpinTo(index, instant)
	local target = -(index - 1) * STEP
	local delta = (target - rotation + math.pi) % (2 * math.pi) - math.pi
	spinFrom, spinTo, spinElapsed = rotation, rotation + delta, instant and SPIN_TIME or 0
	wheel:SetScript("OnUpdate", Spin)
	if instant then Spin(wheel, 0) end
end

---------------------------------------------------------------- resource rows

local bars = CreateFrame("Frame", nil, frame)
bars:SetSize(64 + BAR_WIDTH + 52, ROW_HEIGHT * #ROWS)
bars:SetPoint("LEFT", wheel, "RIGHT", 24, 0)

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
	row.frame:SetSize(64 + BAR_WIDTH + 52, ROW_HEIGHT)
	row.name = Text(row.frame, "GameFontHighlightSmall")
	row.name:SetPoint("LEFT")
	row.name:SetText(L[row.label])
	if row.pips then
		row.dots = {}
		for i = 1, row.pips do
			-- A one-point bar per dot also works when the value is secret.
			local dot = CreateBar(row.frame, DISC, row.color)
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
	local y = 0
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
	bars:SetHeight(math.max(-y, 1))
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
	rim:SetVertexColor(r, g, b)
	glow:SetVertexColor(r, g, b, 0.8)
	medalIcon:SetTexture(form.texture)
	formName:SetText(L[form.key])
	formName:SetTextColor(r, g, b)
	for i, node in ipairs(nodes) do node:SetAlpha(i == index and 1 or 0.5) end
	HighlightRows(form)
	SpinTo(index, instant)
	pulse:Stop()
	if not instant then pulse:Play() end
end

local function LoadIcons()
	for i, form in ipairs(FORMS) do
		if form.spell then
			-- The second value is the icon without the "form is active" override.
			local icon, original = C_Spell.GetSpellTexture(form.spell)
			form.texture = original or icon
		else
			form.texture = form.icon
		end
		nodes[i].icon:SetTexture(form.texture)
	end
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
	LoadIcons()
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
