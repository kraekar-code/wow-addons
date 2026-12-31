local _, ns = ...
if not ns.active then return end

-- The "Range marks" tab of the options window.
local L, ui = ns.L, ns.ui
local COLUMN, GOLD, refreshers = ui.COLUMN, ui.GOLD, ui.refreshers

local function PickColor()
	local before = ShiftwheelDB.rangeColor
	local r, g, b = ns.Rgb(before)
	ColorPickerFrame:SetupColorPickerAndShow({
		r = r, g = g, b = b, hasOpacity = false,
		swatchFunc = function()
			local red, green, blue = ColorPickerFrame:GetColorRGB()
			ns.Set("rangeColor", ("%02x%02x%02x"):format(red * 255 + 0.5, green * 255 + 0.5, blue * 255 + 0.5))
		end,
		cancelFunc = function() ns.Set("rangeColor", before) end,
	})
end

local function Note(column, text, height)
	local note = ui.Text(ui.Row(column, height), text, "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 0, -4)
	note:SetWidth(COLUMN)
	return note
end

-- A nameplate with the mark over it, as it looks with the current settings.
local function Example(column)
	local row = ui.Row(column, 190)
	row:SetClipsChildren(true)
	ui.Fill(row, "BACKGROUND", 0.30, 0.24, 0.40):SetAllPoints()
	local plate = CreateFrame("Frame", nil, row)
	plate:SetSize(130, 12)
	plate:SetPoint("BOTTOM", 0, 34)
	ui.Fill(plate, "BORDER", 0.03, 0.02, 0.07):SetAllPoints()
	local health = ui.Fill(plate, "ARTWORK", 0.25, 0.78, 0.92)
	health:SetPoint("TOPLEFT", 1, -1)
	health:SetPoint("BOTTOMRIGHT", -30, 1)
	local mark = ns.CreateMark(plate)
	refreshers[#refreshers + 1] = function(db)
		mark:ClearAllPoints()
		mark:SetPoint("BOTTOM", plate, "TOP", 0, db.rangeHeight)
		mark:SetAlpha(db.rangeOpacity)
		mark:SetShown(db.rangeMarks ~= "off")
		mark.Style()
	end
	return mark
end

function ns.BuildRangePage(page, leftX, rightX)
	local left = { parent = page, x = leftX, y = -44 }
	ui.Header(left, L.RANGE)
	ui.Choice(left, "rangeMarks", { "off", "pvp", "all" }, "range_")
	Note(left, L.RANGE_WHO, 44)
	ui.Choice(left, "rangeSpell", { "cyclone", "roots", "beam", "skull" }, "range_")
	local unknown = Note(left, L.RANGE_UNKNOWN, 24)
	refreshers[#refreshers + 1] = function(db) unknown:SetShown(not C_SpellBook.IsSpellKnown(ns.RANGE_SPELLS[db.rangeSpell])) end
	Note(left, L.RANGE_LIMITS, 90)

	local right = { parent = page, x = rightX, y = -44 }
	ui.Header(right, L.LIGHTS_LOOK)
	local mark = Example(right)
	right.y = right.y - 10
	ui.Slider(right, "rangeSize", 12, 90, 2, "%.0f", 1)
	ui.Slider(right, "rangeHeight", -60, 80, 2, "%.0f", 1)
	ui.Slider(right, "rangeOpacity", 0.1, 1, 0.05, "%.0f%%", 100)
	local row = ui.Row(right, 26)
	ui.Text(row, L.rangeColor, "GameFontHighlightSmall"):SetPoint("LEFT")
	local b = CreateFrame("Button", nil, row)
	b:SetSize(36, 16)
	b:SetPoint("RIGHT")
	ui.Fill(b, "BACKGROUND", unpack(GOLD)):SetAllPoints()
	local swatch = ui.Fill(b, "ARTWORK", 1, 1, 1)
	swatch:SetPoint("TOPLEFT", 1, -1)
	swatch:SetPoint("BOTTOMRIGHT", -1, 1)
	b:SetScript("OnClick", PickColor)
	ui.Tooltip(b, L.rangeColor, L.PICK)
	refreshers[#refreshers + 1] = function(db) swatch:SetColorTexture(ns.Rgb(db.rangeColor)) end
	ui.Check(right, "rangeSpin")
	ui.Check(right, "rangePop")
	ui.Buttons(right, { { L.PREVIEW, function() mark.Pop() end } }, 2)
end
