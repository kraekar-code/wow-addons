local _, ns = ...
if not ns.active then return end

-- Burst lights: the big cooldowns of Balance as light around the middle of the
-- screen, readable without looking at them. Colors and drawing are here.
ns.LIGHTS = { "nature", "inc", "ecl" } -- left, top and right in every layout
-- White is left out: it means running.
ns.PALETTES = {
	nature = { "5dff4a", "35d6ff", "ffc928" },
	moonlight = { "35ffd0", "d67aff", "5a9bff" },
	ember = { "ffdc3a", "ff7a1a", "ff3048" },
	neon = { "c4ff1a", "ff2fd6", "2f9dff" },
	contrast = { "2f8dff", "ff6a00", "fff04d" },
}

function ns.Rgb(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

function ns.LightColor(palette, i)
	if palette == "custom" then return ShiftwheelDB["lightsColor_" .. ns.LIGHTS[i]] end
	return ns.PALETTES[palette][i]
end

-- Choosing a color starts from the palette in use, so the other two stay.
function ns.SetLightColor(i, hex)
	local db = ShiftwheelDB
	if db.lightsPalette ~= "custom" then
		for j, key in ipairs(ns.LIGHTS) do db["lightsColor_" .. key] = ns.LightColor(db.lightsPalette, j) end
		db.lightsPalette = "custom"
	end
	db["lightsColor_" .. ns.LIGHTS[i]] = hex
	ns.ApplyAll()
end

-- Each spell is made of pieces, one for each charge, and each
-- piece can be empty, filling, or lit. Cooldowns.lua decides which.
local MEDIA, KEYS, SHAPES, ARCS = ns.MEDIA .. "Lights\\", ns.LIGHTS, ns.SHAPES, ns.ARCS
local PLAIN = "Interface\\Buttons\\WHITE8X8"
local RING = 0.31 -- radius of the ring at 100%, in screen heights
local GAP = 4 -- between two pieces of a band
local GLOW_DEPTH = 120 -- how far the light of a band reaches
local INSTANT = Enum.StatusBarInterpolation.Immediate
local ELAPSED, REMAINING = Enum.StatusBarTimerDirection.ElapsedTime, Enum.StatusBarTimerDirection.RemainingTime
local SIDE = { nature = "left", inc = "top", ecl = "right" }

-- Behind every other part of the interface. It never catches the mouse.
local root = CreateFrame("Frame", "ShiftwheelLights", UIParent)
root:SetFrameStrata("BACKGROUND")
root:SetAllPoints()
root:Hide()
ns.lights = root

local function Texture(parent, layer, sublevel, blend)
	local t = parent:CreateTexture(nil, layer, nil, sublevel)
	if blend then t:SetBlendMode("ADD") end
	return t
end

local function Fade(texture, from, to, seconds)
	local group = texture:CreateAnimationGroup()
	local fade = group:CreateAnimation("Alpha")
	fade:SetFromAlpha(from)
	fade:SetToAlpha(to)
	fade:SetDuration(seconds)
	return group, fade
end

-- Where things go. A box is the anchor on the screen, the middle of the box from
-- there, and its size. Waves grow away from the middle of the screen or into it.
local function RingBox(name)
	local db, shape = ShiftwheelDB, SHAPES[name]
	local radius = RING * UIParent:GetHeight() * db.lightsHaloSize
	return { "CENTER", db.lightsHaloX + shape[1] * radius, db.lightsHaloY + shape[2] * radius, shape[3] * radius, shape[4] * radius }, radius
end

local function Put(region, box)
	region:ClearAllPoints()
	region:SetPoint("CENTER", root, box[1], box[2], box[3])
	region:SetSize(box[4], box[5])
end

-- Turns the edge of an arc along its curve. Times can be secret, so a curve gives the
-- angle to the duration object and the result goes to SetRotation, unread. It runs
-- only while an arc of the ring recharges or drains, and stops with the lights hidden.
local moving = {}
local driver = CreateFrame("Frame", nil, root)
driver:Hide()
driver:SetScript("OnUpdate", function()
	for progress in pairs(moving) do progress.Draw() end
end)

-- The mask shows the half of the ring clockwise from its angle, or the other half
-- once turned around. It goes a little past both ends, to hide or show them whole.
local PAST = 0.6
local turns = {}
local function TurnCurve(arc, drain)
	local id = arc .. (drain and "-" or "+")
	if not turns[id] then
		local from, to = unpack(ARCS[arc])
		local way = to > from and 1 or -1
		from, to = from - way * PAST, to + way * PAST
		if way < 0 then from, to = from + 180, to + 180 end
		if drain then from, to = to, from end
		local curve = C_CurveUtil.CreateCurve()
		curve:SetType(Enum.LuaCurveType.Linear)
		curve:AddPoint(0, math.rad(from))
		curve:AddPoint(1, math.rad(to))
		turns[id] = curve
	end
	return turns[id]
end

-- Progress of a piece: a bar of the game when it is straight, a turning mask over
-- the whole picture when it is an arc.
local function CreateProgress(parent, level, blend)
	local progress = {}
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetFrameLevel(level)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	bar:Hide()
	local ring = CreateFrame("Frame", nil, parent)
	ring:SetFrameLevel(level)
	ring:SetAllPoints()
	ring:Hide()
	local picture = Texture(ring, "ARTWORK", 0, blend)
	local mask = ring:CreateMaskTexture()
	mask:SetTexture(MEDIA .. "half", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	picture:AddMaskTexture(mask)
	progress.bar, progress.ring, progress.picture, progress.mask = bar, ring, picture, mask
	local arc

	function progress.PlaceBar(box, texture, vertical, r, g, b, a)
		progress.Stop()
		arc = nil
		Put(bar, box)
		bar:SetStatusBarTexture(texture)
		bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
		if blend then bar:GetStatusBarTexture():SetBlendMode("ADD") end
		bar:SetStatusBarColor(r, g, b, a)
	end
	function progress.PlaceArc(name, box, texture, r, g, b, a)
		progress.Stop()
		arc = name
		Put(picture, box)
		picture:SetTexture(texture)
		picture:SetVertexColor(r, g, b, a)
		Put(mask, (RingBox("half")))
	end
	function progress.Draw()
		mask:SetRotation(progress.duration:EvaluateElapsedPercent(TurnCurve(arc, progress.drain)))
	end
	-- drain: it empties, otherwise it fills.
	function progress.Start(duration, drain)
		progress.duration, progress.drain = duration, drain
		bar:SetShown(not arc)
		ring:SetShown(arc ~= nil)
		if arc then
			moving[progress] = true
			driver:Show()
			progress.Draw()
		else
			bar:SetTimerDuration(duration, INSTANT, drain and REMAINING or ELAPSED)
		end
	end
	function progress.Stop()
		progress.duration = nil
		bar:Hide()
		ring:Hide()
		moving[progress] = nil
		if not next(moving) then driver:Hide() end
	end
	return progress
end

local function CreatePiece(spell)
	local piece = {}
	piece.track = Texture(spell.frame, "BACKGROUND", 0)
	piece.fill = CreateProgress(spell.frame, 2)
	piece.glow = Texture(spell.lit, "BACKGROUND", 0, true)
	piece.core = Texture(spell.lit, "ARTWORK", 0)
	piece.flash = Texture(spell.lit, "OVERLAY", 1, true)
	piece.wave = Texture(spell.lit, "BACKGROUND", 1, true)
	-- Hidden until an animation plays.
	piece.flash:SetAlpha(0)
	piece.wave:SetAlpha(0)

	-- A spell comes back: white flash, surge of glow and a wave that leaves the piece.
	local flash = Fade(piece.flash, 1, 0, 0.55)
	local surge = Fade(piece.glow, 1, 1, 0.35)
	local settle = surge:CreateAnimation("Alpha")
	settle:SetOrder(2)
	settle:SetFromAlpha(1)
	settle:SetDuration(0.6)
	local wave, waveFade = Fade(piece.wave, 0.95, 0, 0.7)
	waveFade:SetSmoothing("IN")
	local grow = wave:CreateAnimation("Scale")
	grow:SetDuration(0.7)
	grow:SetSmoothing("OUT")
	grow:SetScaleFrom(1, 1)
	piece.grow, piece.settle = grow, settle
	function piece.Pop()
		for _, group in ipairs({ flash, surge, wave }) do group:Stop(); group:Play() end
	end

	-- The whole burst is ready: the glow breathes.
	local breath, breathe = Fade(piece.glow, 1, 1, 0.9)
	breath:SetLooping("BOUNCE")
	breathe:SetSmoothing("IN_OUT")
	piece.breathe = breathe
	function piece.Breathe(on)
		if on then
			if not breath:IsPlaying() then breath:Play() end
		else
			breath:Stop()
		end
	end
	return piece
end

local spells = {}
for i, key in ipairs(KEYS) do
	local spell = { key = key, index = i, side = SIDE[key], max = 1, pieces = {} }
	spell.frame = CreateFrame("Frame", nil, root)
	spell.frame:SetAllPoints()
	spell.lit = CreateFrame("Frame", nil, spell.frame)
	spell.lit:SetFrameLevel(4)
	spell.lit:SetAllPoints()
	spell.pieces[1], spell.pieces[2] = CreatePiece(spell), CreatePiece(spell)
	-- A running spell drains as one piece, whatever its charges.
	spell.runGlow = CreateProgress(spell.frame, 6, true)
	spell.run = CreateProgress(spell.frame, 7)
	spells[key] = spell
end

local link = Texture(root, "ARTWORK", 0, true)
link:SetTexture(MEDIA .. "link")
link:Hide()
local linkBreath, linkBreathe = Fade(link, 1, 0.55, 0.9)
linkBreath:SetLooping("BOUNCE")

-- One piece of the ring, or both charges in one with charge nil.
local function Arc(side, charge)
	local name = side .. (charge or "")
	local core = name .. "_" .. ShiftwheelDB.lightsHaloWidth
	local glow = name .. (ShiftwheelDB.lightsHaloWidth == "heavy" and "_glow_heavy" or "_glow")
	local box, radius = RingBox(core)
	return {
		box = box, texture = MEDIA .. core, vertical = side ~= "top",
		glowBox = RingBox(glow), glowTexture = MEDIA .. glow,
		arc = name,
		-- The wave grows from the middle of the ring.
		scale = { 1.16, 1.16 }, origin = { "CENTER", -SHAPES[core][1] * radius, -SHAPES[core][2] * radius },
	}
end

-- One piece of a band. at is the edge of the screen it lies on.
local function Band(at, x, y, width, height)
	local vertical = at ~= "top"
	local glow = { "BOTTOMLEFT", x, y, width, height }
	if at == "left" then glow[2], glow[4] = x + width, GLOW_DEPTH
	elseif at == "right" then glow[2], glow[4] = x - GLOW_DEPTH, GLOW_DEPTH
	else glow[3], glow[5] = y - GLOW_DEPTH, GLOW_DEPTH end
	-- Boxes above are from the lower left corner. Put needs the middle.
	local function Middle(b) return { b[1], b[2] + b[4] / 2, b[3] + b[5] / 2, b[4], b[5] } end
	glow = Middle(glow)
	return {
		box = Middle({ "BOTTOMLEFT", x, y, width, height }), texture = PLAIN, vertical = vertical,
		glowBox = glow, glowTexture = MEDIA .. "fade_" .. at, runBox = glow, runTexture = MEDIA .. "fade_" .. at,
		scale = vertical and { 5, 1 } or { 1, 5 },
		origin = { at == "left" and "LEFT" or at == "right" and "RIGHT" or "TOP", 0, 0 },
	}
end

local function Piece(side, charge)
	local db = ShiftwheelDB
	if db.lights == "halo" then return Arc(side, charge) end
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	local top = height - ns.MegaHeight() - db.lightsGap
	if db.lights == "crown" then
		local part = (width - 2 * GAP * 2) / 3
		local x = (side == "left" and 0 or side == "top" and 1 or 2) * (part + 2 * GAP)
		if charge then
			part = (part - GAP) / 2
			x = x + (charge - 1) * (part + GAP)
		end
		return Band("top", x, top - db.lightsCrownSize, part, db.lightsCrownSize)
	end
	local size = db.lightsFrameSize
	if side == "top" then
		local x, part = size + GAP, width - 2 * (size + GAP)
		if charge then
			part = (part - GAP) / 2
			x = x + (charge - 1) * (part + GAP)
		end
		return Band("top", x, top - size, part, size)
	end
	local y, part = 0, top
	if charge then
		part = (part - GAP) / 2
		y = (charge - 1) * (part + GAP)
	end
	return Band(side, side == "left" and 0 or width - size, y, size, part)
end

local function ApplySpell(spell)
	local db = ShiftwheelDB
	local r, g, b = ns.Rgb(ns.LightColor(db.lightsPalette, spell.index))
	local two = spell.max > 1 and spell.side ~= "left"
	for i, piece in ipairs(spell.pieces) do
		if i == 1 or two then
			local look = Piece(spell.side, two and i or nil)
			for _, t in ipairs({ piece.track, piece.core, piece.flash, piece.wave }) do
				Put(t, look.box)
				t:SetTexture(look.texture)
			end
			Put(piece.glow, look.glowBox)
			piece.glow:SetTexture(look.glowTexture)
			if look.arc then
				piece.fill.PlaceArc(look.arc, look.box, look.texture, r, g, b, db.lightsRecharge)
			else
				piece.fill.PlaceBar(look.box, look.texture, look.vertical, r, g, b, db.lightsRecharge)
			end
			piece.track:SetVertexColor(0.02, 0.01, 0.05, db.lightsTrack)
			piece.core:SetVertexColor(r, g, b)
			piece.glow:SetVertexColor(r, g, b)
			piece.wave:SetVertexColor(r, g, b)
			piece.glow:SetAlpha(db.lightsGlow)
			piece.settle:SetToAlpha(db.lightsGlow)
			piece.breathe:SetFromAlpha(math.min(1, db.lightsGlow * 1.25))
			piece.breathe:SetToAlpha(db.lightsGlow * (1 - db.lightsBreathing))
			-- DrawLightsReady starts it again with the new values.
			piece.Breathe(false)
			piece.grow:SetScaleTo(unpack(look.scale))
			piece.grow:SetOrigin(unpack(look.origin))
			if i == 1 then
				local whole = two and Piece(spell.side) or look
				if whole.arc then
					spell.run.PlaceArc(whole.arc, whole.box, whole.texture, 1, 1, 1, 1)
					spell.runGlow.PlaceArc(whole.arc, whole.glowBox, whole.glowTexture, r, g, b, db.lightsGlow)
				else
					spell.run.PlaceBar(whole.box, whole.texture, whole.vertical, 1, 1, 1, 1)
					spell.runGlow.PlaceBar(whole.runBox, whole.runTexture, whole.vertical, r, g, b, db.lightsGlow)
				end
			end
		end
	end
end

function ns.ApplyLights()
	root:SetAlpha(ShiftwheelDB.lightsOpacity)
	Put(link, RingBox("link"))
	local db = ShiftwheelDB
	linkBreath:Stop()
	link:SetAlpha(db.lightsLineOpacity)
	linkBreathe:SetFromAlpha(db.lightsLineOpacity)
	linkBreathe:SetToAlpha(db.lightsLineOpacity * (1 - db.lightsBreathing))
	for _, spell in pairs(spells) do ApplySpell(spell) end
end

-- state.max: charges. state.ready: charges you can use now. state.recharge: the
-- duration object of the next one, which may hold secret times. state.run: the
-- duration object of the running buff. Without a state the spell is hidden.
function ns.DrawLight(key, state, instant)
	local spell = spells[key]
	local had = spell.ready
	spell.ready = state and state.ready
	spell.frame:SetShown(state ~= nil)
	if not state then
		for _, progress in ipairs({ spell.run, spell.runGlow, spell.pieces[1].fill, spell.pieces[2].fill }) do progress.Stop() end
		return
	end
	if state.max ~= spell.max then
		spell.max = state.max
		ApplySpell(spell)
		had = nil
	end
	local count = math.min(spell.max, spell.side == "left" and 1 or 2)
	-- One piece stands for every charge of the spell on the left.
	local ready = count == 1 and math.min(1, state.ready) or state.ready
	for i, piece in ipairs(spell.pieces) do
		local used = i <= count
		local lit, filling = used and i <= ready, used and i == ready + 1 and state.recharge ~= nil
		piece.track:SetShown(used)
		if filling and not state.run then piece.fill.Start(state.recharge) else piece.fill.Stop() end
		for _, t in ipairs({ piece.core, piece.glow, piece.flash, piece.wave }) do t:SetShown(lit) end
		if lit and had and i > math.min(had, count) and not instant and ShiftwheelDB.lightsReadyAnim then piece.Pop() end
	end
	spell.lit:SetShown(not state.run)
	for _, progress in ipairs({ spell.run, spell.runGlow }) do
		if state.run then progress.Start(state.run, true) else progress.Stop() end
	end
end

-- The whole burst is ready. The breathing and the white line are separate settings:
-- without the breathing, the line is still.
function ns.DrawLightsReady(ready)
	local db = ShiftwheelDB
	local on = ready and db.lightsBreathe
	for _, spell in pairs(spells) do
		for _, piece in ipairs(spell.pieces) do piece.Breathe(on) end
	end
	local ring = ready and db.lightsLine and db.lights == "halo"
	link:SetShown(ring)
	if not (ring and on) then linkBreath:Stop() elseif not linkBreath:IsPlaying() then linkBreath:Play() end
end
