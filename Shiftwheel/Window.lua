local _, ns = ...
if not ns.active then return end

-- The game does not let add-ons open its own options panel in combat. This window
-- belongs to the add-on and holds no protected frame, so it opens at any time.
-- It is built the first time it opens.
local L, BARS = ns.L, ns.BARS
local WIDTH, HEIGHT, PAD, COLUMN = 700, 690, 20, 320
local GOLD = { 0.79, 0.73, 0.55 }
local window
local pages, shownPage = {}, 1
local refreshers = {}

local function Fill(parent, layer, r, g, b, a)
	local t = parent:CreateTexture(nil, layer)
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

local function Text(parent, text, font)
	local s = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	s:SetText(text)
	s:SetJustifyH("LEFT")
	return s
end

local function Tooltip(widget, title, tip)
	if not tip then return end
	widget:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title)
		GameTooltip:AddLine(tip, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A flat button with a thin gold edge. Lit, it is filled with gold.
local function Button(parent, label, width, height, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, height)
	Fill(b, "BACKGROUND", unpack(GOLD)):SetAllPoints()
	local inside = Fill(b, "BORDER", 0.05, 0.08, 0.10)
	inside:SetPoint("TOPLEFT", 1, -1)
	inside:SetPoint("BOTTOMRIGHT", -1, 1)
	local hover = Fill(b, "HIGHLIGHT", 1, 1, 1, 0.12)
	hover:SetAllPoints()
	b.label = Text(b, label, "GameFontHighlightSmall")
	b.label:SetPoint("CENTER")
	function b.Light(lit)
		inside:SetAlpha(lit and 0 or 1)
		if lit then b.label:SetTextColor(0.05, 0.08, 0.10) else b.label:SetTextColor(1, 1, 1) end
	end
	b:SetScript("OnClick", onClick)
	return b
end

-- Each function below adds one line to a column and moves its cursor down.
local function Row(column, height)
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(COLUMN, height)
	row:SetPoint("TOPLEFT", column.x, column.y)
	column.y = column.y - height
	return row
end

local function Header(column, text, forSpec)
	local row = Row(column, 30)
	local title = Text(row, text, "GameFontNormalLarge")
	title:SetPoint("BOTTOMLEFT", 0, 6)
	if not forSpec then return end
	-- Names the specialization that the settings below belong to.
	refreshers[#refreshers + 1] = function(db)
		local spec = db.perSpec and L.SPECS[db.spec]
		title:SetText(spec and L.FOR_SPEC:format(text, spec) or text)
	end
end

local function CheckButton(row, key, label, color)
	local b = CreateFrame("Button", nil, row)
	b:SetPoint("LEFT")
	b:SetSize(color and COLUMN - 70 or COLUMN, 22)
	local edge = Fill(b, "BACKGROUND", unpack(GOLD))
	edge:SetSize(16, 16)
	edge:SetPoint("LEFT")
	local inside = Fill(b, "BORDER", 0.05, 0.08, 0.10)
	inside:SetSize(14, 14)
	inside:SetPoint("CENTER", edge)
	local mark = Fill(b, "ARTWORK", unpack(color or GOLD))
	mark:SetSize(10, 10)
	mark:SetPoint("CENTER", edge)
	local text = Text(b, label)
	text:SetPoint("LEFT", edge, "RIGHT", 8, 0)
	b.Update = function(newKey, newLabel, newColor)
		key = newKey
		text:SetText(newLabel)
		mark:SetColorTexture(unpack(newColor))
	end
	b:SetScript("OnClick", function() ns.Set(key, not ShiftwheelDB[key]) end)
	Tooltip(b, label, L[key .. "_TIP"])
	refreshers[#refreshers + 1] = function(db)
		mark:SetShown(db[key])
		text:SetAlpha(db[key] and 1 or 0.6)
	end
	return b
end

local function Check(column, key)
	return CheckButton(Row(column, 24), key, L[key])
end

local function Choice(column, key, values, prefix)
	local row = Row(column, 48)
	local title = Text(row, L[key], "GameFontHighlightSmall")
	title:SetPoint("TOPLEFT", 0, -4)
	local width = (COLUMN - (#values - 1) * 4) / #values
	for i, value in ipairs(values) do
		local b = Button(row, L[(prefix or "short_") .. value] or L[value], width, 22, function() ns.Set(key, value) end)
		b:SetPoint("TOPLEFT", (i - 1) * (width + 4), -20)
		Tooltip(b, L[key], L[key .. "_TIP"])
		refreshers[#refreshers + 1] = function(db) b.Light(db[key] == value) end
	end
end

local function Slider(column, key, min, max, step, format, factor)
	local row = Row(column, 26)
	local title = Text(row, L[key], "GameFontHighlightSmall")
	title:SetPoint("LEFT")
	local value = Text(row, "", "GameFontHighlightSmall")
	value:SetPoint("RIGHT")
	local slider = CreateFrame("Slider", nil, row)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(130, 20)
	slider:SetPoint("RIGHT", -44, 0)
	local track = Fill(slider, "BACKGROUND", 0.35, 0.36, 0.34)
	track:SetHeight(4)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	local thumb = Fill(slider, "ARTWORK", unpack(GOLD))
	thumb:SetSize(10, 18)
	slider:SetThumbTexture(thumb)
	slider:SetMinMaxValues(min, max)
	slider:SetValueStep(step)
	slider:SetObeyStepOnDrag(true)
	local function Change(v)
		v = math.min(max, math.max(min, math.floor(v / step + 0.5) * step))
		ns.Set(key, math.floor(v * 100 + 0.5) / 100)
	end
	slider:SetScript("OnValueChanged", function(_, v, byUser)
		if byUser then Change(v) end
	end)
	slider:EnableMouseWheel(true)
	slider:SetScript("OnMouseWheel", function(_, delta) Change(ShiftwheelDB[key] + delta * step) end)
	Tooltip(slider, L[key], L[key .. "_TIP"])
	refreshers[#refreshers + 1] = function(db)
		slider:SetValue(db[key])
		value:SetText(format:format(db[key] * factor))
	end
end

-- One line for each place: show or hide the bar that is there, and move it.
local function Order(column)
	for place = 1, #BARS do
		local row = Row(column, 24)
		local check = CheckButton(row, "HEALTH", "", GOLD)
		local up = Button(row, "", 28, 20, function() ns.MoveBar(place, -1) end)
		local down = Button(row, "", 28, 20, function() ns.MoveBar(place, 1) end)
		up:SetPoint("RIGHT", -32, 0)
		down:SetPoint("RIGHT")
		for b, turn in pairs({ [up] = 0, [down] = math.pi }) do
			local arrow = b:CreateTexture(nil, "ARTWORK")
			arrow:SetTexture(ns.MEDIA .. "arrow")
			arrow:SetSize(12, 12)
			arrow:SetPoint("CENTER")
			arrow:SetRotation(turn)
		end
		up:SetShown(place > 1)
		down:SetShown(place < #BARS)
		-- Goes before the check box's own refresher, which reads the new bar.
		table.insert(refreshers, #refreshers, function(db)
			local key = db["order" .. place]
			check.Update(key, L[key], ns.rows[key].color)
		end)
	end
end

local function Buttons(column, list, perRow)
	local width = (COLUMN - (perRow - 1) * 4) / perRow
	local row
	for i, item in ipairs(list) do
		local n = (i - 1) % perRow
		if n == 0 then row = Row(column, 26) end
		local b = Button(row, item[1], width, 22, item[2])
		b:SetPoint("TOPLEFT", n * (width + 4), 0)
		item.button = b
	end
	return list
end

-- Tabs that choose the specialization to edit, and a line that says what shows.
local function Specs(column)
	local row = Row(column, 48)
	local width = (COLUMN - (#L.SPECS - 1) * 4) / #L.SPECS
	local note = Text(row, "", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 0, -28)
	for i, name in ipairs(L.SPECS) do
		local b = Button(row, name, width, 22, function() ns.EditSpec(i) end)
		b:SetPoint("TOPLEFT", (i - 1) * (width + 4), 0)
		refreshers[#refreshers + 1] = function(db)
			b:SetShown(db.perSpec)
			b.Light(db.spec == i)
		end
	end
	refreshers[#refreshers + 1] = function(db)
		local current = L.SPECS[C_SpecializationInfo.GetSpecialization()]
		if not db.perSpec then
			note:SetText(L.EDIT_ALL)
		elseif ns.editing and current then
			note:SetText(L.EDIT_OTHER:format(current))
		else
			note:SetText(L.EDIT_OWN)
		end
	end
end

local function Build()
	window = CreateFrame("Frame", "ShiftwheelOptions", UIParent)
	window:Hide()
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER")
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function(self) self:StartMoving() end)
	window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	window:SetScript("OnHide", function() ns.EditSpec(nil) end)
	UISpecialFrames[#UISpecialFrames + 1] = "ShiftwheelOptions" -- closes with Escape

	Fill(window, "BACKGROUND", unpack(GOLD)):SetAllPoints()
	local inside = Fill(window, "BORDER", 0.05, 0.08, 0.10)
	inside:SetPoint("TOPLEFT", 1, -1)
	inside:SetPoint("BOTTOMRIGHT", -1, 1)
	local title = Text(window, "Shiftwheel", "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", PAD, -16)
	local close = Button(window, L.CLOSE, 64, 24, function() window:Hide() end)
	close:SetPoint("TOPRIGHT", -PAD, -14)

	for i, name in ipairs({ L.TAB_MAIN, L.TAB_LIGHTS, L.TAB_RANGE }) do
		local page = CreateFrame("Frame", nil, window)
		page:SetAllPoints()
		pages[i] = page
		local tab = Button(window, name, 130, 24, function()
			shownPage = i
			ns.RefreshOptions()
		end)
		tab:SetPoint("TOPLEFT", 180 + (i - 1) * 136, -14)
		refreshers[#refreshers + 1] = function()
			page:SetShown(shownPage == i)
			tab.Light(shownPage == i)
		end
	end
	ns.BuildLightsPage(pages[2], PAD, WIDTH - PAD - COLUMN)
	ns.BuildRangePage(pages[3], PAD, WIDTH - PAD - COLUMN)

	local left = { parent = pages[1], x = PAD, y = -44 }
	Header(left, L.WHEEL)
	Check(left, "wheelShown")
	Choice(left, "dock", { "left", "right", "top", "bottom", "float" })
	Choice(left, "facing", { "left", "right", "top", "bottom" }, "face_")
	Slider(left, "wheelScale", 0.5, 2, 0.05, "%.0f%%", 100)
	Check(left, "minimapShown")
	Header(left, L.EFFECTS)
	for _, key in ipairs({ "spinEffects", "burstGlow", "eclipseGlow", "defenseGlow" }) do Check(left, key) end
	Header(left, L.MEGA)
	Choice(left, "mega", { "off", "band", "center", "light" }, "mega_")
	Slider(left, "megaHeight", 6, 60, 2, "%.0f", 1)
	for _, key in ipairs({ "megaText", "megaPoints", "megaPulse" }) do Check(left, key) end
	Header(left, L.PREVIEW)
	local previews = {}
	for i, kind in ipairs({ "burst", "solar", "lunar", "barkskin", "instincts", "regen" }) do
		previews[i] = { L["preview_" .. kind], function() ns.TestBurst(kind) end }
	end
	Buttons(left, previews, 3)
	left.y = left.y - 14
	local sure = false
	local actions
	actions = Buttons(left, {
		{ L.MOVE, function() ns.SetMoving(not ns.moving) end },
		{ L.RESET_ALL, function()
			-- Asks for a second click, because it cannot be undone.
			sure = not sure
			if sure then actions[2].button.label:SetText(L.RESET_SURE) else ns.Reset() end
		end },
	}, 2)
	refreshers[#refreshers + 1] = function()
		sure = false
		actions[1].button.Light(ns.moving)
		actions[2].button.label:SetText(L.RESET_ALL)
	end

	local right = { parent = pages[1], x = WIDTH - PAD - COLUMN, y = -44 }
	Header(right, L.BARS, true)
	Specs(right)
	Check(right, "perSpec")
	Check(right, "barsShown")
	Header(right, L.ORDER, true)
	Order(right)
	Header(right, L.LOOK, true)
	Choice(right, "barStyle", { "gloss", "flat", "neon" })
	Choice(right, "values", { "auto", "number", "percent", "both", "none" })
	Slider(right, "inactive", 0.2, 1, 0.05, "%.0f%%", 100)
	Slider(right, "barsScale", 0.5, 2, 0.05, "%.0f%%", 100)
	Slider(right, "barWidth", 60, 300, 5, "%.0f", 1)
	Slider(right, "barHeight", 4, 40, 1, "%.0f", 1)
	Slider(right, "activeHeight", 4, 40, 1, "%.0f", 1)
	Slider(right, "spacing", 0, 30, 1, "%.0f", 1)
end

-- For LightsPage.lua and RangePage.lua.
ns.ui = { COLUMN = COLUMN, GOLD = GOLD, refreshers = refreshers, Fill = Fill, Text = Text, Tooltip = Tooltip, Button = Button,
	Row = Row, Header = Header, Check = Check, CheckButton = CheckButton, Choice = Choice, Slider = Slider, Buttons = Buttons }

function ns.RefreshOptions()
	if not window or not window:IsShown() then return end
	for _, refresh in ipairs(refreshers) do refresh(ShiftwheelDB) end
end

function ns.ToggleOptions()
	if not window then Build() end
	window:SetShown(not window:IsShown())
	ns.RefreshOptions()
end

-- The game's own options panel only points here.
local page = CreateFrame("Frame")
page:Hide()
local open = Button(page, L.OPEN, 200, 28, function() ns.ToggleOptions() end)
open:SetPoint("TOPLEFT", 16, -16)
Settings.RegisterAddOnCategory((Settings.RegisterCanvasLayoutCategory(page, "Shiftwheel")))
