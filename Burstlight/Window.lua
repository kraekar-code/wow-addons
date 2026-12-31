local _, ns = ...
if not ns.active then return end

-- The game does not let add-ons open its own options panel in combat. This window
-- belongs to the add-on and holds no protected frame, so it opens at any time.
-- It is built the first time it opens.
local L, KEYS = ns.L, ns.KEYS
local WIDTH, HEIGHT, PAD, COLUMN = 700, 580, 20, 320
local GOLD = { 0.79, 0.73, 0.55 }
local window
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

local function Header(column, text)
	local row = Row(column, 30)
	local title = Text(row, text, "GameFontNormalLarge")
	title:SetPoint("BOTTOMLEFT", 0, 6)
end

local function Check(column, key, label)
	local b = CreateFrame("Button", nil, Row(column, 24))
	b:SetPoint("LEFT")
	b:SetSize(column.width or COLUMN, 22)
	local edge = Fill(b, "BACKGROUND", unpack(GOLD))
	edge:SetSize(16, 16)
	edge:SetPoint("LEFT")
	local inside = Fill(b, "BORDER", 0.05, 0.08, 0.10)
	inside:SetSize(14, 14)
	inside:SetPoint("CENTER", edge)
	local mark = Fill(b, "ARTWORK", unpack(GOLD))
	mark:SetSize(10, 10)
	mark:SetPoint("CENTER", edge)
	local text = Text(b, label or L[key])
	text:SetPoint("LEFT", edge, "RIGHT", 8, 0)
	b:SetScript("OnClick", function() ns.Set(key, not BurstlightDB[key]) end)
	Tooltip(b, label or L[key], L[key .. "_TIP"])
	refreshers[#refreshers + 1] = function(db)
		mark:SetShown(db[key])
		text:SetAlpha(db[key] and 1 or 0.6)
	end
end

local function Choice(column, key, values)
	local row = Row(column, 48)
	local title = Text(row, L[key], "GameFontHighlightSmall")
	title:SetPoint("TOPLEFT", 0, -4)
	local width = (COLUMN - (#values - 1) * 4) / #values
	for i, value in ipairs(values) do
		local b = Button(row, L[value], width, 22, function() ns.Set(key, value) end)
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
	slider:SetScript("OnMouseWheel", function(_, delta) Change(BurstlightDB[key] + delta * step) end)
	Tooltip(slider, L[key], L[key .. "_TIP"])
	refreshers[#refreshers + 1] = function(db)
		slider:SetValue(db[key])
		value:SetText(format:format(db[key] * factor))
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

-- One button for each palette, with its three colors.
local PALETTES = { "nature", "moonlight", "ember", "neon", "contrast", "custom" }
local function Palettes(column)
	local width, row = (COLUMN - 8) / 3
	for i, palette in ipairs(PALETTES) do
		local n = (i - 1) % 3
		if n == 0 then row = Row(column, 42) end
		local label = L["palette_" .. palette]
		local b = Button(row, label, width, 38, function() ns.Set("palette", palette) end)
		b:SetPoint("TOPLEFT", n * (width + 4), 0)
		b.label:ClearAllPoints()
		b.label:SetPoint("TOP", 0, -5)
		Tooltip(b, label, L["palette_" .. palette .. "_TIP"])
		local swatches = {}
		for j in ipairs(KEYS) do
			swatches[j] = Fill(b, "ARTWORK", 1, 1, 1)
			swatches[j]:SetSize(24, 8)
			swatches[j]:SetPoint("BOTTOM", (j - 2) * 28, 6)
		end
		refreshers[#refreshers + 1] = function(db)
			b.Light(db.palette == palette)
			for j, swatch in ipairs(swatches) do swatch:SetColorTexture(ns.Rgb(ns.PaletteColor(palette, j))) end
		end
	end
end

-- The game's own color picker.
local function PickColor(i)
	local db = BurstlightDB
	local before, palette = ns.PaletteColor(db.palette, i), db.palette
	local r, g, b = ns.Rgb(before)
	ColorPickerFrame:SetupColorPickerAndShow({
		r = r, g = g, b = b, hasOpacity = false,
		swatchFunc = function()
			local red, green, blue = ColorPickerFrame:GetColorRGB()
			local hex = ("%02x%02x%02x"):format(red * 255 + 0.5, green * 255 + 0.5, blue * 255 + 0.5)
			-- The picker also calls this when it opens.
			if hex ~= ns.PaletteColor(BurstlightDB.palette, i) then ns.SetColor(i, hex) end
		end,
		cancelFunc = function()
			if BurstlightDB.palette == "custom" then ns.SetColor(i, before) end
			ns.Set("palette", palette)
		end,
	})
end

-- Each spell can be hidden, and its color changed.
local function Spells(column)
	for i, key in ipairs(KEYS) do
		local y = column.y
		column.width = COLUMN - 50
		Check(column, "show_" .. key, L[key])
		column.width = nil
		local b = CreateFrame("Button", nil, column.parent)
		b:SetSize(36, 16)
		b:SetPoint("TOPLEFT", column.x + COLUMN - 36, y - 4)
		Fill(b, "BACKGROUND", unpack(GOLD)):SetAllPoints()
		local swatch = Fill(b, "ARTWORK", 1, 1, 1)
		swatch:SetPoint("TOPLEFT", 1, -1)
		swatch:SetPoint("BOTTOMRIGHT", -1, 1)
		b:SetScript("OnClick", function() PickColor(i) end)
		Tooltip(b, L[key], L.PICK)
		refreshers[#refreshers + 1] = function(db) swatch:SetColorTexture(ns.Rgb(ns.PaletteColor(db.palette, i))) end
	end
end

-- The three layouts have their own settings, in the same place.
local function LayoutSettings(column)
	local lowest = column.y
	for layout, build in pairs({
		halo = function(c)
			Slider(c, "haloScale", 0.5, 1.5, 0.05, "%.0f%%", 100)
			Choice(c, "haloWidth", { "thin", "normal", "bold" })
			Slider(c, "haloX", -400, 400, 5, "%.0f", 1)
			Slider(c, "haloY", -300, 300, 5, "%.0f", 1)
		end,
		frame = function(c)
			Slider(c, "frameSize", 4, 40, 1, "%.0f", 1)
			Slider(c, "topGap", 0, 100, 1, "%.0f", 1)
		end,
		crown = function(c)
			Slider(c, "crownSize", 4, 40, 1, "%.0f", 1)
			Slider(c, "topGap", 0, 100, 1, "%.0f", 1)
		end,
	}) do
		local group = CreateFrame("Frame", nil, column.parent)
		group:SetPoint("TOPLEFT", column.x, column.y)
		group:SetSize(COLUMN, 1)
		local inner = { parent = group, x = 0, y = 0 }
		build(inner)
		lowest = math.min(lowest, column.y + inner.y)
		refreshers[#refreshers + 1] = function(db) group:SetShown(db.layout == layout) end
	end
	column.y = lowest
end

local function Build()
	window = CreateFrame("Frame", "BurstlightOptions", UIParent)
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
	UISpecialFrames[#UISpecialFrames + 1] = "BurstlightOptions" -- closes with Escape

	Fill(window, "BACKGROUND", unpack(GOLD)):SetAllPoints()
	local inside = Fill(window, "BORDER", 0.05, 0.08, 0.10)
	inside:SetPoint("TOPLEFT", 1, -1)
	inside:SetPoint("BOTTOMRIGHT", -1, 1)
	local title = Text(window, "Burstlight", "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", PAD, -16)
	local close = Button(window, L.CLOSE, 64, 24, function() window:Hide() end)
	close:SetPoint("TOPRIGHT", -PAD, -14)

	local note = Text(window, L.OTHER_SPEC, "GameFontHighlightSmall")
	note:SetPoint("LEFT", title, "RIGHT", 16, 0)
	refreshers[#refreshers + 1] = function() note:SetShown(C_SpecializationInfo.GetSpecialization() ~= 1) end

	local left = { parent = window, x = PAD, y = -44 }
	Header(left, L.LAYOUT)
	Choice(left, "layout", { "halo", "frame", "crown" })
	LayoutSettings(left)
	Header(left, L.LOOK)
	Slider(left, "opacity", 0.1, 1, 0.05, "%.0f%%", 100)
	Slider(left, "glow", 0, 1, 0.05, "%.0f%%", 100)
	Slider(left, "recharge", 0, 1, 0.05, "%.0f%%", 100)
	Slider(left, "track", 0, 1, 0.05, "%.0f%%", 100)
	Header(left, L.PREVIEW)
	local previews = {}
	for i, kind in ipairs({ "recharge", "ready", "run", "burst" }) do
		previews[i] = { L["preview_" .. kind], function() ns.Preview(kind) end }
	end
	Buttons(left, previews, 2)

	local right = { parent = window, x = WIDTH - PAD - COLUMN, y = -44 }
	Header(right, L.COLORS)
	Palettes(right)
	Header(right, L.SPELLS)
	Spells(right)
	Header(right, L.EFFECTS)
	Check(right, "readyAnim")
	Check(right, "burstAnim")
	Slider(right, "breathing", 0.1, 1, 0.05, "%.0f%%", 100)
	Check(right, "burstRing")
	Slider(right, "ringOpacity", 0.05, 1, 0.05, "%.0f%%", 100)
	for _, key in ipairs({ "running", "combatOnly", "minimapShown" }) do Check(right, key) end
	right.y = right.y - 14
	local sure = false
	local actions
	actions = Buttons(right, { { L.RESET_ALL, function()
		-- Asks for a second click, because it cannot be undone.
		sure = not sure
		if sure then actions[1].button.label:SetText(L.RESET_SURE) else ns.Reset() end
	end } }, 1)
	refreshers[#refreshers + 1] = function()
		sure = false
		actions[1].button.label:SetText(L.RESET_ALL)
	end
end

function ns.RefreshOptions()
	if not window or not window:IsShown() then return end
	for _, refresh in ipairs(refreshers) do refresh(BurstlightDB) end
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
Settings.RegisterAddOnCategory((Settings.RegisterCanvasLayoutCategory(page, "Burstlight")))
