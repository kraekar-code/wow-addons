local _, ns = ...
if not ns.active then return end

-- A bar across the whole top of the screen with the resource of the current form.
-- mega is off, band (fills from the left), center (grows from the middle) or
-- light (a thin bar from the middle, with a glow below it).
local EASE = Enum.StatusBarInterpolation.ExponentialEaseOut
local INSTANT = Enum.StatusBarInterpolation.Immediate
local COMBO_POINTS = 5
local GLOW_HEIGHT = 130

-- Behind every other part of the interface. It never catches the mouse.
local mega = CreateFrame("Frame", "ShiftwheelMegaBar", UIParent)
mega:SetFrameStrata("BACKGROUND")
mega:SetPoint("TOPLEFT")
mega:SetPoint("TOPRIGHT")
mega:Hide()
local empty = mega:CreateTexture(nil, "BACKGROUND")
empty:SetAllPoints()
local line = mega:CreateTexture(nil, "BACKGROUND")
line:SetColorTexture(0, 0, 0, 1)
line:SetPoint("TOPLEFT", mega, "BOTTOMLEFT")
line:SetPoint("TOPRIGHT", mega, "BOTTOMRIGHT")
line:SetHeight(2)

-- The fill's own texture moves with the value, so what is anchored to it follows
-- even when the value is secret.
local function CreateSide(edge)
	local bar = CreateFrame("StatusBar", nil, mega)
	bar:SetStatusBarTexture(ns.MEDIA .. "bar_gloss")
	bar:SetReverseFill(edge == "LEFT")
	bar.fill = bar:GetStatusBarTexture()
	local tip = bar:CreateTexture(nil, "OVERLAY")
	tip:SetColorTexture(1, 1, 1, 1)
	tip:SetWidth(3)
	tip:SetPoint("TOP" .. edge, bar.fill)
	tip:SetPoint("BOTTOM" .. edge, bar.fill)
	return bar
end
local left, right = CreateSide("LEFT"), CreateSide("RIGHT")

local glow = mega:CreateTexture(nil, "ARTWORK")
glow:SetTexture(ns.MEDIA .. "mega_glow")
glow:SetPoint("TOPLEFT", left.fill, "BOTTOMLEFT")
glow:SetPoint("TOPRIGHT", right.fill, "BOTTOMRIGHT")
glow:SetHeight(GLOW_HEIGHT)

-- The game turns the secret percentage into the opacity of this frame: 0 until
-- the resource is almost full. The pulse runs inside it.
local full = CreateFrame("Frame", nil, mega)
full:SetAllPoints()
local flash = full:CreateTexture(nil, "OVERLAY")
flash:SetAllPoints()
flash:SetColorTexture(1, 1, 1, 1)
flash:SetBlendMode("ADD")
flash:SetAlpha(0)
local pulse = flash:CreateAnimationGroup()
pulse:SetLooping("BOUNCE")
local fade = pulse:CreateAnimation("Alpha")
fade:SetFromAlpha(0)
fade:SetToAlpha(0.55)
fade:SetDuration(0.4)
local FULL = C_CurveUtil.CreateCurve()
FULL:SetType(Enum.LuaCurveType.Linear)
FULL:AddPoint(0, 0)
FULL:AddPoint(0.98, 0)
FULL:AddPoint(1, 1)

local top = CreateFrame("Frame", nil, mega)
top:SetAllPoints()
local value = top:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
value:SetPoint("CENTER")
local font = value:GetFont()

local points = {}
for i = 1, COMBO_POINTS do
	local point = CreateFrame("StatusBar", nil, top)
	point:SetSize(70, 9)
	point:SetPoint("TOP", mega, "BOTTOM", (i - 3) * 76, -8)
	point:SetMinMaxValues(i - 1, i)
	point:SetStatusBarTexture(ns.MEDIA .. "bar_gloss")
	local r, g, b = unpack(ns.rows.COMBO.color)
	point:SetStatusBarColor(r, g, b)
	local edge = point:CreateTexture(nil, "BACKGROUND", nil, -1)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(0, 0, 0, 1)
	local inside = point:CreateTexture(nil, "BACKGROUND")
	inside:SetAllPoints()
	inside:SetColorTexture(r * 0.16, g * 0.16, b * 0.16, 1)
	points[i] = point
end

local formPower = "MANA"
local row

-- As in Bars.lua, the values may be secret and are only handed to the game.
local function Update(instant)
	local power = row.power
	local amount, max = UnitPower("player", power), UnitPowerMax("player", power)
	for _, bar in ipairs({ left, right }) do
		bar:SetMinMaxValues(0, max)
		bar:SetValue(amount, instant and INSTANT or EASE)
	end
	if row.percent then
		value:SetFormattedText("%.0f%%", UnitPowerPercent("player", power, false, CurveConstants.ScaleTo100))
	else
		value:SetText(AbbreviateNumbers(amount))
	end
	-- Mana is full most of the time, and so is energy out of combat.
	local pulses = ShiftwheelDB.megaPulse and not row.percent and InCombatLockdown()
	full:SetShown(pulses)
	if pulses then
		full:SetAlpha(UnitPowerPercent("player", power, false, FULL))
		-- The game may stop an animation while its frame is hidden.
		if not pulse:IsPlaying() then pulse:Play() end
	end
	if row.key == "ENERGY" then
		local combo = UnitPower("player", ns.rows.COMBO.power)
		for _, point in ipairs(points) do point:SetValue(combo) end
	end
end

-- Without a token, updates whatever is shown.
function ns.UpdateMega(token)
	if not mega:IsShown() then return end
	if not token or token == row.token or (row.key == "ENERGY" and token == "COMBO_POINTS") then Update() end
end

function ns.ApplyMega()
	local db = ShiftwheelDB
	local style = db.mega
	mega:SetShown(style ~= "off")
	if style == "off" then return end

	row = ns.rows[formPower]
	if formPower == "ASTRAL" then
		-- Moonkin Form without astral power, outside Balance, runs on mana.
		local max = UnitPowerMax("player", row.power)
		if not ns.IsSecret(max) and max == 0 then row = ns.rows.MANA end
	end

	local light = style == "light"
	local height = light and math.max(4, math.floor(db.megaHeight * 0.45 + 0.5)) or db.megaHeight
	mega:SetHeight(height)
	right:ClearAllPoints()
	right:SetPoint("TOPLEFT", mega, style == "band" and "TOPLEFT" or "TOP")
	right:SetPoint("BOTTOMRIGHT")
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMRIGHT", mega, "BOTTOM")
	left:SetShown(style ~= "band")
	glow:SetShown(light)

	local r, g, b = unpack(row.color)
	left:SetStatusBarColor(r, g, b)
	right:SetStatusBarColor(r, g, b)
	glow:SetVertexColor(r, g, b, 0.8)
	empty:SetColorTexture(r * 0.14, g * 0.14, b * 0.14, 0.75)
	value:SetFont(font, math.max(8, math.min(32, height * 0.8)), "OUTLINE")
	value:SetShown(db.megaText and not light)
	for _, point in ipairs(points) do point:SetShown(db.megaPoints and row.key == "ENERGY") end
	Update(true)
end

-- Space it takes at the top of the screen, with the line under it.
function ns.MegaHeight()
	return ShiftwheelDB.mega == "off" and 0 or mega:GetHeight() + 2
end

function ns.SetMegaForm(power)
	formPower = power
	ns.ApplyMega()
end
