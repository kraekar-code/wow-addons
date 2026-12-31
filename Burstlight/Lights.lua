local _, ns = ...
if not ns.active then return end

-- Draws the lights. Each spell is made of pieces, one for each charge, and each
-- piece can be empty, filling, or lit. Cooldowns.lua decides which.
local MEDIA, KEYS, SHAPES = ns.MEDIA, ns.KEYS, ns.SHAPES
local PLAIN = "Interface\\Buttons\\WHITE8X8"
local RING = 0.31 -- radius of the ring at 100%, in screen heights
local GAP = 4 -- between two pieces of a band
local GLOW_DEPTH = 120 -- how far the light of a band reaches
local INSTANT = Enum.StatusBarInterpolation.Immediate
local ELAPSED, REMAINING = Enum.StatusBarTimerDirection.ElapsedTime, Enum.StatusBarTimerDirection.RemainingTime
local SIDE = { nature = "left", inc = "top", ecl = "right" }

-- Behind every other part of the interface. It never catches the mouse.
local root = CreateFrame("Frame", "BurstlightFrame", UIParent)
root:SetFrameStrata("BACKGROUND")
root:SetAllPoints()
root:Hide()
ns.root = root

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

local function CreateBar(parent, level, blend)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetFrameLevel(level)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	bar.blend = blend
	bar:Hide()
	return bar
end

local function CreatePiece(spell)
	local piece = {}
	piece.track = Texture(spell.frame, "BACKGROUND", 0)
	piece.fill = CreateBar(spell.frame, 2)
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
	spell.runGlow = CreateBar(spell.frame, 6, true)
	spell.run = CreateBar(spell.frame, 7)
	spells[key] = spell
end

local link = Texture(root, "ARTWORK", 0, true)
link:SetTexture(MEDIA .. "link")
link:Hide()
local linkBreath, linkBreathe = Fade(link, 1, 0.55, 0.9)
linkBreath:SetLooping("BOUNCE")

-- Where things go. A box is the anchor on the screen, the middle of the box from
-- there, and its size. Waves grow away from the middle of the screen or into it.
local function RingBox(name)
	local db, shape = BurstlightDB, SHAPES[name]
	local radius = RING * UIParent:GetHeight() * db.haloScale
	return { "CENTER", db.haloX + shape[1] * radius, db.haloY + shape[2] * radius, shape[3] * radius, shape[4] * radius }, radius
end

local function Put(region, box)
	region:ClearAllPoints()
	region:SetPoint("CENTER", root, box[1], box[2], box[3])
	region:SetSize(box[4], box[5])
end

local function PutBar(bar, box, texture, vertical)
	Put(bar, box)
	bar:SetStatusBarTexture(texture)
	bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
	if bar.blend then bar:GetStatusBarTexture():SetBlendMode("ADD") end
end

-- One piece of the ring, or both charges in one with charge nil.
local function Arc(side, charge)
	local name = side .. (charge or "")
	local core = name .. "_" .. BurstlightDB.haloWidth
	local box, radius = RingBox(core)
	return {
		box = box, texture = MEDIA .. core, vertical = side ~= "top",
		glowBox = RingBox(name .. "_glow"), glowTexture = MEDIA .. name .. "_glow",
		runBox = RingBox(side .. "_run"), runTexture = MEDIA .. side .. "_run",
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
	local db = BurstlightDB
	if db.layout == "halo" then return Arc(side, charge) end
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	local top = height - db.topGap
	if db.layout == "crown" then
		local part = (width - 2 * GAP * 2) / 3
		local x = (side == "left" and 0 or side == "top" and 1 or 2) * (part + 2 * GAP)
		if charge then
			part = (part - GAP) / 2
			x = x + (charge - 1) * (part + GAP)
		end
		return Band("top", x, top - db.crownSize, part, db.crownSize)
	end
	local size = db.frameSize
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
	local db = BurstlightDB
	local r, g, b = ns.Rgb(ns.PaletteColor(db.palette, spell.index))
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
			PutBar(piece.fill, look.box, look.texture, look.vertical)
			piece.track:SetVertexColor(0.02, 0.01, 0.05, db.track)
			piece.fill:SetStatusBarColor(r, g, b, db.recharge)
			piece.core:SetVertexColor(r, g, b)
			piece.glow:SetVertexColor(r, g, b)
			piece.wave:SetVertexColor(r, g, b)
			piece.glow:SetAlpha(db.glow)
			piece.settle:SetToAlpha(db.glow)
			piece.breathe:SetFromAlpha(math.min(1, db.glow * 1.25))
			piece.breathe:SetToAlpha(db.glow * (1 - db.breathing))
			-- DrawBurst starts it again with the new values.
			piece.Breathe(false)
			piece.grow:SetScaleTo(unpack(look.scale))
			piece.grow:SetOrigin(unpack(look.origin))
			if i == 1 then
				local whole = two and Piece(spell.side) or look
				PutBar(spell.run, whole.box, whole.texture, whole.vertical)
				PutBar(spell.runGlow, whole.runBox, whole.runTexture, whole.vertical)
				spell.run:SetStatusBarColor(1, 1, 1, 1)
				spell.runGlow:SetStatusBarColor(r, g, b, db.glow)
			end
		end
	end
end

function ns.ApplyLights()
	root:SetAlpha(BurstlightDB.opacity)
	Put(link, RingBox("link"))
	local db = BurstlightDB
	linkBreath:Stop()
	link:SetAlpha(db.ringOpacity)
	linkBreathe:SetFromAlpha(db.ringOpacity)
	linkBreathe:SetToAlpha(db.ringOpacity * (1 - db.breathing))
	for _, spell in pairs(spells) do ApplySpell(spell) end
end

-- state.max: charges. state.ready: charges you can use now. state.recharge: the
-- duration object of the next one, which may hold secret times. state.run: the
-- duration object of the running buff. Without a state the spell is hidden.
function ns.DrawSpell(key, state, instant)
	local spell = spells[key]
	local had = spell.ready
	spell.ready = state and state.ready
	spell.frame:SetShown(state ~= nil)
	if not state then return end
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
		piece.fill:SetShown(filling)
		if filling then piece.fill:SetTimerDuration(state.recharge, INSTANT, ELAPSED) end
		for _, t in ipairs({ piece.core, piece.glow, piece.flash, piece.wave }) do t:SetShown(lit) end
		if lit and had and i > math.min(had, count) and not instant and BurstlightDB.readyAnim then piece.Pop() end
	end
	spell.lit:SetShown(not state.run)
	spell.run:SetShown(state.run ~= nil)
	spell.runGlow:SetShown(state.run ~= nil)
	if state.run then
		for _, piece in ipairs(spell.pieces) do piece.fill:Hide() end
		spell.run:SetTimerDuration(state.run, INSTANT, REMAINING)
		spell.runGlow:SetTimerDuration(state.run, INSTANT, REMAINING)
	end
end

-- The whole burst is ready. The breathing and the white line are separate settings:
-- without the breathing, the line is still.
function ns.DrawBurst(ready)
	local db = BurstlightDB
	local on = ready and db.burstAnim
	for _, spell in pairs(spells) do
		for _, piece in ipairs(spell.pieces) do piece.Breathe(on) end
	end
	local ring = ready and db.burstRing and db.layout == "halo"
	link:SetShown(ring)
	if not (ring and on) then linkBreath:Stop() elseif not linkBreath:IsPlaying() then linkBreath:Play() end
end
