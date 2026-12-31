local _, ns = ...
if not ns.active then return end

-- Range marks: a swirl over the nameplate of every enemy that a spell can reach.
-- The game only reports range by itself for the current target, so the other enemies
-- are checked a few times a second, and only while there is one to check.
local INTERVAL = 0.15
ns.RANGE_SPELLS = { cyclone = 33786, roots = 339, beam = 78675, skull = 106839 }

-- The picture of a mark. The options window shows one too.
function ns.CreateMark(parent)
	local mark = CreateFrame("Frame", nil, parent)
	local still = mark:CreateTexture(nil, "ARTWORK")
	still:SetTexture(ns.MEDIA .. "swirl")
	still:SetAllPoints()
	local spin = mark:CreateTexture(nil, "ARTWORK")
	spin:SetTexture(ns.MEDIA .. "swirl_spin")
	spin:SetAllPoints()
	local turning = spin:CreateAnimationGroup()
	turning:SetLooping("REPEAT")
	local book = turning:CreateAnimation("FlipBook")
	book:SetDuration(1.4)
	book:SetFlipBookColumns(8)
	book:SetFlipBookRows(4)
	book:SetFlipBookFrames(32)
	local pop = mark:CreateAnimationGroup()
	local shrink = pop:CreateAnimation("Scale")
	shrink:SetScaleFrom(1.7, 1.7)
	shrink:SetScaleTo(1, 1)
	shrink:SetDuration(0.22)
	shrink:SetSmoothing("OUT")

	function mark.Style()
		local db = ShiftwheelDB
		local r, g, b = ns.Rgb(db.rangeColor)
		mark:SetSize(db.rangeSize, db.rangeSize)
		still:SetVertexColor(r, g, b)
		spin:SetVertexColor(r, g, b)
		still:SetShown(not db.rangeSpin)
		spin:SetShown(db.rangeSpin)
		if db.rangeSpin then turning:Play() else turning:Stop() end
	end
	function mark.Pop()
		pop:Stop()
		if ShiftwheelDB.rangePop then pop:Play() end
	end
	return mark
end

local plates = {} -- the mark of each enemy nameplate on screen, by unit
local spare = {}
local ticker

local function InPvP()
	local _, kind = IsInInstance()
	return kind == "arena" or kind == "pvp"
end

-- Enemy players, and outside PvP your target too, whatever it is. The game can
-- refuse to compare two units, so it is asked first.
local function Counts(unit, pvp)
	if not UnitCanAttack("player", unit) or UnitIsDeadOrGhost(unit) then return false end
	if UnitIsPlayer(unit) then return true end
	if pvp or not UnitExists("target") or not C_Secrets.CanCompareUnitTokens("target", unit) then return false end
	local same = UnitIsUnit("target", unit)
	return not ns.IsSecret(same) and same
end

local function Hide(mark)
	mark.inRange = nil
	mark:Hide()
end

local function Check()
	local db, pvp = ShiftwheelDB, InPvP()
	local spell = ns.RANGE_SPELLS[db.rangeSpell]
	for unit, mark in pairs(plates) do
		local inRange = Counts(unit, pvp) and C_Spell.IsSpellInRange(spell, unit)
		if ns.IsSecret(inRange) then
			-- Not the case in 12.1.7. The game can still show the answer without telling it.
			mark.inRange = nil
			mark:Show()
			mark:SetAlphaFromBoolean(inRange, db.rangeOpacity, 0)
		elseif not inRange then
			Hide(mark)
		elseif not mark.inRange then
			mark.inRange = true
			mark:SetAlpha(db.rangeOpacity)
			mark:Show()
			mark.Pop()
		end
	end
end

function ns.RefreshRange()
	local on = ShiftwheelDB.rangeMarks == "all" or ShiftwheelDB.rangeMarks == "pvp" and InPvP()
	if on and next(plates) then
		ticker = ticker or C_Timer.NewTicker(INTERVAL, Check)
		Check()
		return
	end
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	for _, mark in pairs(plates) do Hide(mark) end
end

local function Place(mark)
	mark:ClearAllPoints()
	mark:SetPoint("BOTTOM", mark:GetParent(), "TOP", 0, ShiftwheelDB.rangeHeight)
	mark.Style()
end

function ns.OnPlateAdded(unit)
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	if not plate or not UnitCanAttack("player", unit) then return end
	local mark = plates[unit] or table.remove(spare) or ns.CreateMark(plate)
	mark:SetParent(plate)
	-- The game fades the nameplates of enemies that are not your target.
	mark:SetIgnoreParentAlpha(true)
	Hide(mark)
	plates[unit] = mark
	Place(mark)
	ns.RefreshRange()
end

function ns.OnPlateRemoved(unit)
	local mark = plates[unit]
	if not mark then return end
	Hide(mark)
	plates[unit] = nil
	spare[#spare + 1] = mark
	if not next(plates) then ns.RefreshRange() end
end

function ns.ApplyRange()
	for _, mark in pairs(plates) do
		Hide(mark)
		Place(mark)
	end
	ns.RefreshRange()
end

-- For /shiftwheel status.
function ns.PrintRange()
	local id, count = ns.RANGE_SPELLS[ShiftwheelDB.rangeSpell], 0
	for _ in pairs(plates) do count = count + 1 end
	local answer = "no target"
	if UnitExists("target") then
		local inRange = C_Spell.IsSpellInRange(id, "target")
		if ns.IsSecret(inRange) then answer = "hidden by the game"
		elseif inRange == nil then answer = "no answer"
		else answer = inRange and "in range" or "out of range" end
	end
	print(("%s (%d): %s, enemy nameplates: %d, target: %s"):format(ns.L["range_" .. ShiftwheelDB.rangeSpell], id,
		C_SpellBook.IsSpellKnown(id) and "known" or "not known", count, answer))
end
