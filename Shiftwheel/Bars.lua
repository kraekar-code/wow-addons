local _, ns = ...
if not ns.active then return end

local L = ns.L
local DOT, WHITE = ns.MEDIA .. "dot", "Interface\\Buttons\\WHITE8X8"
local Power = Enum.PowerType
local EASE = Enum.StatusBarInterpolation.ExponentialEaseOut
local INSTANT = Enum.StatusBarInterpolation.Immediate
local NAME_WIDTH, TITLE_HEIGHT = 56, 28
local VALUE_WIDTH = { auto = 48, number = 56, percent = 48, both = 100, none = 0 }
local COMBO_POINTS = 5

-- token is what UNIT_POWER_FREQUENT sends.
local ROWS = {
	{ key = "HEALTH", token = "HEALTH", color = { 0.26, 0.77, 0.39 }, percent = true },
	{ key = "MANA", token = "MANA", power = Power.Mana, color = { 0.35, 0.66, 1 }, percent = true },
	{ key = "RAGE", token = "RAGE", power = Power.Rage, color = { 1, 0.35, 0.30 } },
	{ key = "ENERGY", token = "ENERGY", power = Power.Energy, color = { 1, 0.82, 0.25 } },
	{ key = "COMBO", token = "COMBO_POINTS", power = Power.ComboPoints, color = { 1, 0.60, 0.24 }, dots = {} },
	{ key = "ASTRAL", token = "LUNAR_POWER", power = Power.LunarPower, color = { 0.71, 0.55, 1 } },
}
ns.ROWS = ROWS
local rowByToken = {}

local bars = CreateFrame("Frame", "ShiftwheelBars", UIParent)
bars:SetSize(1, 1)
bars:SetPoint("CENTER")
bars:SetMovable(true)
ns.bars = bars

local function Text(parent, font)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetShadowOffset(1, -1)
	return fs
end

local title = Text(bars, "GameFontNormalLarge")
title:SetPoint("TOPLEFT")
do
	local font = title:GetFont()
	title:SetFont(font, 20, "OUTLINE")
end

local function CreateBar(parent, file, color)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(file)
	bar:SetStatusBarColor(unpack(color))
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetTexture(file)
	bar.bg:SetAllPoints()
	bar.bg:SetVertexColor(0, 0, 0, 0.7)
	return bar
end

for _, row in ipairs(ROWS) do
	rowByToken[row.token] = row
	row.frame = CreateFrame("Frame", nil, bars)
	row.name = Text(row.frame, "GameFontHighlight")
	row.name:SetPoint("LEFT")
	row.name:SetText(L[row.key])
	if row.dots then
		for i = 1, COMBO_POINTS do
			-- A one-point bar per dot also works when the value is secret.
			row.dots[i] = CreateBar(row.frame, DOT, row.color)
			row.dots[i]:SetMinMaxValues(i - 1, i)
		end
	else
		row.bar = CreateBar(row.frame, WHITE, row.color)
		row.value = Text(row.frame, "GameFontHighlight")
		row.value:SetPoint("RIGHT")
	end
end

-- In combat these values may be "secret": they can be handed to a widget, but
-- never compared, used in arithmetic or tested as true or false. Nothing below
-- reads them, so choose between them with if, not with and/or.
local function UpdateRow(row, instant)
	if row.hidden then return end
	local power = row.power
	if row.dots then
		local points = UnitPower("player", power)
		for _, dot in ipairs(row.dots) do dot:SetValue(points) end
		return
	end
	local value, max
	if power then
		value, max = UnitPower("player", power), UnitPowerMax("player", power)
	else
		value, max = UnitHealth("player"), UnitHealthMax("player")
	end
	row.bar:SetMinMaxValues(0, max)
	row.bar:SetValue(value, instant and INSTANT or EASE)

	local style = ShiftwheelDB.values
	if style == "none" then return end
	if style == "auto" then style = row.percent and "percent" or "number" end
	if style == "number" then
		row.value:SetText(AbbreviateNumbers(value))
		return
	end
	local percent
	if power then
		percent = UnitPowerPercent("player", power, false, CurveConstants.ScaleTo100)
	else
		percent = UnitHealthPercent("player", true, CurveConstants.ScaleTo100)
	end
	if style == "percent" then
		row.value:SetFormattedText("%.0f%%", percent)
	else
		row.value:SetFormattedText("%s  %.0f%%", AbbreviateNumbers(value), percent)
	end
end

function ns.UpdateBars(instant)
	for _, row in ipairs(ROWS) do UpdateRow(row, instant) end
end

function ns.UpdatePower(token)
	local row = rowByToken[token]
	if row then UpdateRow(row) end
end

local activePower

local function StyleRows()
	local db = ShiftwheelDB
	local thin, thick = db.barHeight, db.barHeight * 2
	local left = db.namesShown and NAME_WIDTH or 0
	for _, row in ipairs(ROWS) do
		local on = row.key == activePower or (row.key == "COMBO" and activePower == "ENERGY")
		row.frame:SetAlpha((on or row.key == "HEALTH") and 1 or 0.65)
		if row.dots then
			local size = on and thick * 0.9 or thin * 1.3
			for i, dot in ipairs(row.dots) do
				dot:SetSize(size, size)
				dot:ClearAllPoints()
				dot:SetPoint("CENTER", row.frame, "LEFT", left + (i - 0.5) * thick * 1.15, 0)
			end
		else
			row.bar:SetHeight(on and thick or thin)
		end
	end
end

function ns.SetBarsForm(form)
	title:SetText(L[form.key])
	title:SetTextColor(unpack(form.color))
	activePower = form.power
	StyleRows()
end

-- Applies every bar setting. Also called when the spec changes.
function ns.ApplyBars()
	local db = ShiftwheelDB
	local left = db.namesShown and NAME_WIDTH or 0
	local width = left + db.barWidth + VALUE_WIDTH[db.values]
	local height = db.barHeight * 2 + db.spacing
	local y = db.formShown and -TITLE_HEIGHT or 0
	title:SetShown(db.formShown)
	for _, row in ipairs(ROWS) do
		row.hidden = not db[row.key]
		if row.key == "ASTRAL" and not row.hidden then
			-- Specs without astral power have a maximum of 0.
			local max = UnitPowerMax("player", row.power)
			row.hidden = not ns.IsSecret(max) and max == 0
		end
		row.frame:SetShown(not row.hidden)
		if not row.hidden then
			row.frame:SetSize(width, height)
			row.frame:ClearAllPoints()
			row.frame:SetPoint("TOPLEFT", 0, y)
			y = y - height
			row.name:SetShown(db.namesShown)
			if row.bar then
				row.bar:SetWidth(db.barWidth)
				row.bar:ClearAllPoints()
				row.bar:SetPoint("LEFT", left, 0)
				row.value:SetShown(db.values ~= "none")
			end
		end
	end
	bars:SetSize(width, math.max(-y, 20))
	StyleRows()
	ns.Place(bars, db.barsScale, "CENTER", db.barsX, db.barsY)
	bars:SetShown(db.barsShown)
	ns.UpdateBars(true)
end
