local _, ns = ...
if not ns.active then return end

local BAR = ns.MEDIA .. "bar"
local Power = Enum.PowerType
local EASE = Enum.StatusBarInterpolation.ExponentialEaseOut
local INSTANT = Enum.StatusBarInterpolation.Immediate
local COMBO_POINTS = 5
local BORDER = 1

-- token is what UNIT_POWER_FREQUENT sends.
local ROWS = {
	{ key = "HEALTH", token = "HEALTH", color = { 0.26, 0.77, 0.39 }, percent = true },
	{ key = "MANA", token = "MANA", power = Power.Mana, color = { 0.35, 0.66, 1 }, percent = true },
	{ key = "RAGE", token = "RAGE", power = Power.Rage, color = { 1, 0.35, 0.30 } },
	{ key = "ENERGY", token = "ENERGY", power = Power.Energy, color = { 1, 0.82, 0.25 } },
	{ key = "COMBO", token = "COMBO_POINTS", power = Power.ComboPoints, color = { 1, 0.60, 0.24 }, points = {} },
	{ key = "ASTRAL", token = "LUNAR_POWER", power = Power.LunarPower, color = { 0.71, 0.55, 1 } },
}
local rowByToken, rowByKey = {}, {}

local bars = CreateFrame("Frame", "ShiftwheelBars", UIParent)
bars:SetSize(1, 1)
bars:SetPoint("CENTER")
bars:SetMovable(true)
ns.bars = bars

local function CreateBar(parent, color)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(BAR)
	bar.color = color
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.bg:SetColorTexture(color[1] * 0.16, color[2] * 0.16, color[3] * 0.16, 0.92)
	return bar
end

for _, row in ipairs(ROWS) do
	rowByToken[row.token], rowByKey[row.key] = row, row
	-- The row is black and one unit larger than its bar, which draws the border.
	row.frame = CreateFrame("Frame", nil, bars)
	local border = row.frame:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0, 0, 0, 1)
	if row.points then
		for i = 1, COMBO_POINTS do
			-- A one-point bar per combo point also works when the value is secret.
			row.points[i] = CreateBar(row.frame, row.color)
			row.points[i]:SetMinMaxValues(i - 1, i)
		end
	else
		row.bar = CreateBar(row.frame, row.color)
		row.bar:SetPoint("TOPLEFT", BORDER, -BORDER)
		row.bar:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
		row.value = row.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.value:SetPoint("CENTER")
		row.font = row.value:GetFont()
	end
end

-- In combat these values may be "secret": they can be handed to a widget, but
-- never compared, used in arithmetic or tested as true or false. Nothing below
-- reads them, so choose between them with if, not with and/or.
local function UpdateRow(row, instant)
	if row.hidden then return end
	local power = row.power
	if row.points then
		local value = UnitPower("player", power)
		for _, point in ipairs(row.points) do point:SetValue(value) end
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

local function Tint(bar, bright)
	local k = bright and 1 or 0.62
	bar:SetStatusBarColor(bar.color[1] * k, bar.color[2] * k, bar.color[3] * k)
end

-- Stacks the shown bars in the chosen order. Borders overlap, so with no
-- spacing the bars touch and share one thin line.
local function StackRows()
	local db = ShiftwheelDB
	local y = 0
	for slot = 1, #ROWS do
		local row = rowByKey[db["order" .. slot]]
		row.frame:SetShown(not row.hidden)
		if not row.hidden then
			local active = row.key == activePower
			local height = active and db.activeHeight or db.barHeight
			row.frame:SetSize(db.barWidth + 2 * BORDER, height + 2 * BORDER)
			row.frame:ClearAllPoints()
			row.frame:SetPoint("TOPLEFT", 0, -y)
			y = y + height + BORDER + db.spacing
			if row.points then
				local bright = activePower == "ENERGY"
				local width = (db.barWidth - (COMBO_POINTS - 1) * BORDER) / COMBO_POINTS
				for i, point in ipairs(row.points) do
					point:SetSize(width, height)
					point:ClearAllPoints()
					point:SetPoint("LEFT", BORDER + (i - 1) * (width + BORDER), 0)
					Tint(point, bright)
				end
			else
				Tint(row.bar, active or row.key == "HEALTH")
				row.value:SetFont(row.font, math.max(7, math.min(16, height * 0.8)), "OUTLINE")
				row.value:SetAlpha(active and 1 or 0.85)
				row.value:SetShown(db.values ~= "none")
			end
		end
	end
end

function ns.SetBarsForm(power)
	activePower = power
	StackRows()
end

-- Applies every bar setting. Also called when the spec changes.
function ns.ApplyBars()
	local db = ShiftwheelDB
	local shown = 0
	for _, row in ipairs(ROWS) do
		row.hidden = not db[row.key]
		if row.key == "ASTRAL" and not row.hidden then
			-- Specs without astral power have a maximum of 0.
			local max = UnitPowerMax("player", row.power)
			row.hidden = not ns.IsSecret(max) and max == 0
		end
		if not row.hidden then shown = shown + 1 end
	end
	StackRows()
	-- Always leaves room for the taller active bar, so the size does not depend on the form.
	local height = shown * (db.barHeight + BORDER + db.spacing) - db.spacing + BORDER
	bars:SetSize(db.barWidth + 2 * BORDER, math.max(height + db.activeHeight - db.barHeight, 20))
	ns.Place(bars, db.barsScale, "CENTER", db.barsX, db.barsY)
	bars:SetShown(db.barsShown)
	ns.UpdateBars(true)
end
