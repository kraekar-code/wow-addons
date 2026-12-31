local _, ns = ...
if not ns.active then return end

-- The "Burst lights" tab of the options window.
local L, KEYS, ui = ns.L, ns.LIGHTS, ns.ui
local COLUMN, GOLD, refreshers = ui.COLUMN, ui.GOLD, ui.refreshers
local Fill, Text, Tooltip, Button, Row = ui.Fill, ui.Text, ui.Tooltip, ui.Button, ui.Row
local Header, Check, CheckButton, Choice, Slider, Buttons = ui.Header, ui.Check, ui.CheckButton, ui.Choice, ui.Slider, ui.Buttons

-- One button for each palette, with its three colors.
local PALETTES = { "nature", "moonlight", "ember", "neon", "contrast", "custom" }
local function Palettes(column)
	local width, row = (COLUMN - 8) / 3
	for i, palette in ipairs(PALETTES) do
		local n = (i - 1) % 3
		if n == 0 then row = Row(column, 42) end
		local label = L["palette_" .. palette]
		local b = Button(row, label, width, 38, function() ns.Set("lightsPalette", palette) end)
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
			b.Light(db.lightsPalette == palette)
			for j, swatch in ipairs(swatches) do swatch:SetColorTexture(ns.Rgb(ns.LightColor(palette, j))) end
		end
	end
end

-- The game's own color picker.
local function PickColor(i)
	local db = ShiftwheelDB
	local before, palette = ns.LightColor(db.lightsPalette, i), db.lightsPalette
	local r, g, b = ns.Rgb(before)
	ColorPickerFrame:SetupColorPickerAndShow({
		r = r, g = g, b = b, hasOpacity = false,
		swatchFunc = function()
			local red, green, blue = ColorPickerFrame:GetColorRGB()
			local hex = ("%02x%02x%02x"):format(red * 255 + 0.5, green * 255 + 0.5, blue * 255 + 0.5)
			-- The picker also calls this when it opens.
			if hex ~= ns.LightColor(ShiftwheelDB.lightsPalette, i) then ns.SetLightColor(i, hex) end
		end,
		cancelFunc = function()
			if ShiftwheelDB.lightsPalette == "custom" then ns.SetLightColor(i, before) end
			ns.Set("lightsPalette", palette)
		end,
	})
end

-- Each spell can be hidden, and its color changed.
local function Spells(column)
	for i, key in ipairs(KEYS) do
		local row = Row(column, 24)
		CheckButton(row, "lightsShow_" .. key, L[key], GOLD)
		local b = CreateFrame("Button", nil, row)
		b:SetSize(36, 16)
		b:SetPoint("RIGHT")
		Fill(b, "BACKGROUND", unpack(GOLD)):SetAllPoints()
		local swatch = Fill(b, "ARTWORK", 1, 1, 1)
		swatch:SetPoint("TOPLEFT", 1, -1)
		swatch:SetPoint("BOTTOMRIGHT", -1, 1)
		b:SetScript("OnClick", function() PickColor(i) end)
		Tooltip(b, L[key], L.PICK)
		refreshers[#refreshers + 1] = function(db) swatch:SetColorTexture(ns.Rgb(ns.LightColor(db.lightsPalette, i))) end
	end
end

-- The three layouts have their own settings, in the same place.
local function LayoutSettings(column)
	local lowest = column.y
	for layout, build in pairs({
		halo = function(c)
			Slider(c, "lightsHaloSize", 0.15, 1.5, 0.05, "%.0f%%", 100)
			Choice(c, "lightsHaloWidth", { "thin", "normal", "bold", "heavy" }, "width_")
			Slider(c, "lightsHaloX", -800, 800, 5, "%.0f", 1)
			Slider(c, "lightsHaloY", -500, 500, 5, "%.0f", 1)
		end,
		frame = function(c)
			Slider(c, "lightsFrameSize", 4, 40, 1, "%.0f", 1)
			Slider(c, "lightsGap", 0, 400, 1, "%.0f", 1)
		end,
		crown = function(c)
			Slider(c, "lightsCrownSize", 4, 40, 1, "%.0f", 1)
			Slider(c, "lightsGap", 0, 400, 1, "%.0f", 1)
		end,
	}) do
		local group = CreateFrame("Frame", nil, column.parent)
		group:SetPoint("TOPLEFT", column.x, column.y)
		group:SetSize(COLUMN, 1)
		local inner = { parent = group, x = 0, y = 0 }
		build(inner)
		lowest = math.min(lowest, column.y + inner.y)
		refreshers[#refreshers + 1] = function(db) group:SetShown(db.lights == layout) end
	end
	column.y = lowest
end

function ns.BuildLightsPage(page, leftX, rightX)
	local left = { parent = page, x = leftX, y = -44 }
	Header(left, L.LIGHTS_LAYOUT)
	Choice(left, "lights", { "off", "halo", "frame", "crown" }, "lights_")
	LayoutSettings(left)
	Header(left, L.LIGHTS_LOOK)
	for _, key in ipairs({ "lightsOpacity", "lightsGlow", "lightsRecharge", "lightsTrack" }) do
		Slider(left, key, key == "lightsOpacity" and 0.1 or 0, 1, 0.05, "%.0f%%", 100)
	end
	Header(left, L.PREVIEW)
	local previews = {}
	for i, kind in ipairs({ "recharge", "ready", "run", "burst" }) do
		previews[i] = { L["lights_" .. kind], function() ns.PreviewLights(kind) end }
	end
	previews[5] = { L.MOVE, function() ns.SetMoving(not ns.moving) end }
	Buttons(left, previews, 2)
	refreshers[#refreshers + 1] = function() previews[5].button.Light(ns.moving) end
	local note = Text(Row(left, 30), L.OTHER_SPEC, "GameFontHighlightSmall")
	note:SetPoint("LEFT")
	refreshers[#refreshers + 1] = function() note:SetShown(C_SpecializationInfo.GetSpecialization() ~= 1) end

	local right = { parent = page, x = rightX, y = -44 }
	Header(right, L.COLORS)
	Palettes(right)
	Header(right, L.SPELLS)
	Spells(right)
	Header(right, L.EFFECTS)
	Check(right, "lightsReadyAnim")
	Check(right, "lightsBreathe")
	Slider(right, "lightsBreathing", 0.1, 1, 0.05, "%.0f%%", 100)
	Check(right, "lightsLine")
	Slider(right, "lightsLineOpacity", 0.05, 1, 0.05, "%.0f%%", 100)
	Check(right, "lightsRunning")
	Check(right, "lightsCombatOnly")
end
