-- Runs Shiftwheel against a strict fake of the WoW API: lua5.1 tests/run.lua
-- Widget methods that Blizzard does not document raise an error, and secret
-- values raise an error on arithmetic, ordering or concatenation.
local METHODS = dofile("tests/widget_methods.lua")
METHODS.SetHideCountdownNumbers = true -- Cooldown frames are not in that list
local function check(ok, msg) if not ok then error(msg, 2) end end

local function Load(class, db)
	local env = setmetatable({}, { __index = _G })
	env._G = env
	local W = { form = nil, spec = "balance", secret = true, prints = {}, events = {}, ticks = {}, edit = {}, clocks = {}, picker = {},
		-- Spells of the burst lights, by id. used: charges spent.
		known = { [205636] = true, [102560] = true },
		spells = { [205636] = { max = 1, used = 0 }, [102560] = { max = 2, used = 0 }, [1239669] = { max = 2, used = 0 } } }
	local secrets = setmetatable({}, { __mode = "k" })
	local function Secret(v)
		if not W.secret then return v end
		local p = newproxy(false); secrets[p] = v; return p
	end
	W.reveal = function(v) if secrets[v] ~= nil then return secrets[v] end return v end

	local function Widget(kind, parent)
		local o = { parent = parent, points = {}, children = {}, kind = kind, shown = true, alpha = 1, scripts = {}, scale = 1, events = {} }
		if parent then parent.children[#parent.children + 1] = o end
		local impl = {}
		function impl.CreateTexture(s, _, layer) local w = Widget("Texture", s); w.layer = layer; return w end
		function impl.CreateMaskTexture() return Widget("Mask") end
		function impl.CreateFontString(s, _, layer, font) local w = Widget("FontString", s); w.layer, w.font = layer, font; return w end
		function impl.CreateAnimationGroup(s) local g = Widget("AnimationGroup"); s.groups = s.groups or {}; s.groups[#s.groups + 1] = g; return g end
		function impl.Play(s) s.playing = true; s.plays = (s.plays or 0) + 1 end
		function impl.Stop(s) s.playing = false end
		function impl.IsPlaying(s) return s.playing end
		function impl.SetVertexColor(s, ...) s.color = { ... } end
		function impl.SetOrientation(s, v) s.orientation = v end
		function impl.SetTimerDuration(s, d, i, way) check(kind == "StatusBar" and d.isDuration and i == 0, "timer"); s.timer, s.way = d, way end
		function impl.CreateAnimation() return Widget("Animation") end
		function impl.GetFont() return "font", 12, "" end
		function impl.SetFont(s, f, size) check(f and size > 0, "font"); s.fontSize = size; return true end
		function impl.SetStatusBarColor(s, r, g, b) s.tint = r + g + b end
		function impl.SetStatusBarTexture(s, v) s.texture = v end
		function impl.GetStatusBarTexture(s) s.fillTexture = s.fillTexture or Widget("Texture"); return s.fillTexture end
		function impl.SetReverseFill(s, v) s.reverse = v end
		function impl.SetFrameLevel(s, v) s.level = v end
		function impl.GetFrameLevel(s) return s.level or 1 end
		function impl.SetShown(s, v) local was = s.shown; s.shown = v; if was and not v and s.scripts.OnHide then s.scripts.OnHide(s) end end
		function impl.SetAlpha(s, v) s.alpha = W.reveal(v) end
		function impl.SetAlphaFromBoolean(s, v, yes, no) s.alpha = W.reveal(v) and yes or no end
		function impl.SetParent(s, p) s.parent = p end
		function impl.GetParent(s) return s.parent end
		function impl.SetScale(s, v) s.scale = v end
		function impl.GetScale(s) return s.scale end
		function impl.SetText(s, v) s.text = W.reveal(v) end
		function impl.SetFormattedText(s, f, a, b) s.text = f:format(W.reveal(a), W.reveal(b)) end
		function impl.SetValue(s, v) check(v ~= nil, "nil value"); s.value = W.reveal(v) end
		function impl.SetMinMaxValues(s, a, b) s.min, s.max = W.reveal(a), W.reveal(b) end
		function impl.SetTexture(s, v) s.texture = v end
		function impl.SetRotation(s, v) s.rotation = W.reveal(v) end
		function impl.SetSize(s, w, h) s.width, s.height = w, h end
		function impl.SetWidth(s, v) s.width = v end
		function impl.GetWidth(s) return s.width end
		function impl.GetHeight(s) return s.height end
		function impl.AddMaskTexture(s, m) check(not s.mask, "mask added twice"); s.mask = m end
		function impl.RemoveMaskTexture(s, m) check(s.mask == m, "mask not there"); s.mask = nil end
		function impl.Hide(s) s:SetShown(false) end
		function impl.Show(s) s:SetShown(true) end
		function impl.SetHeight(s, v) s.height = v end
		function impl.SetPoint(s, ...) s.point = { ... }; s.points[#s.points + 1] = s.point end
		function impl.SetAllPoints(s, to) s.all = to or s.parent end
		function impl.ClearAllPoints(s) s.points = {} end
		function impl.SetColorTexture(s, ...) s.fill = { ... } end
		function impl.SetTextColor(s, ...) s.color = { ... } end
		function impl.IsShown(s) return s.shown end
		function impl.SetProtected() error("protected frame") end
		function impl.GetCenter(s) if s.center then return unpack(s.center) end return 800, 450 end
		function impl.SetScript(s, n, f) s.scripts[n] = f end
		function impl.GetScript(s, n) return s.scripts[n] end
		function impl.EnableMouse(s, v) s.mouse = v end
		function impl.RegisterEvent(s, e) W.events[e] = s end
		function impl.RegisterUnitEvent(s, e, u) check(u == "player", "unit"); W.events[e] = s end
		function impl.UnregisterEvent(s, e) W.events[e] = nil end
		if kind == "Cooldown" then
			W.clocks[#W.clocks + 1] = o
			function impl.SetCooldownFromDurationObject(s, d) check(d.isDuration, "clock"); s.timer = d end
		end
		return setmetatable(o, { __index = function(_, k)
			if impl[k] then return impl[k] end
			if METHODS[k] then return function() end end
			if k:find("^%u") then error("undocumented widget method " .. kind .. ":" .. k, 2) end
		end })
	end

	env.UIParent = Widget("UIParent")
	env.UIParent.width, env.UIParent.height = 1600, 900
	env.Minimap = Widget("Minimap")
	env.Minimap.width = 200
	function env.Minimap:GetEffectiveScale() return 0.5 end
	env.Minimap.center = { 1500, 800 }
	env.GetCursorPosition = function() return unpack(W.cursor) end
	local function nothing() end
	env.GameTooltip = { SetOwner = nothing, SetText = nothing, AddLine = nothing, Show = nothing, Hide = nothing }
	env.CreateFrame = function(kind, name, parent, template) check(not template, "template"); local f = Widget(kind, parent); if name then env[name] = f end; return f end
	env.UnitClass = function() return class, class end
	env.AbbreviateNumbers = function(v) return Secret(tostring(W.reveal(v))) end
	env.EventRegistry = { RegisterCallback = function(_, e, f) W.edit[e] = f end }
	env.UISpecialFrames = {}
	env.Enum = { PowerType = { Mana = 0, Rage = 1, Energy = 3, ComboPoints = 4, LunarPower = 8 },
		LuaCurveType = { Linear = 0 },
		StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
		StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 } }
	env.CurveConstants = { ScaleTo100 = {} }
	env.issecretvalue = function(v) return type(v) == "userdata" end
	local power = { [0] = 700, [1] = 35, [3] = 90, [4] = 3, [8] = 62 }
	W.power = power
	env.UnitPower = function(_, p) if p == 4 then return power[4] end return Secret(power[p]) end
	env.UnitPowerMax = function(_, p)
		if p == 8 then return W.spec == "balance" and 100 or 0 end
		return ({ [0] = 1000, [1] = 100, [3] = 100, [4] = 5 })[p]
	end
	env.UnitPowerPercent = function(_, p, _, curve)
		if curve.points then return Secret(curve.Evaluate(power[p] / env.UnitPowerMax("player", p))) end
		return Secret(power[p] / 10)
	end
	env.C_CurveUtil = { CreateCurve = function()
		local c = { points = {} }
		function c:SetType(v) check(v == 0, "linear") end
		function c:AddPoint(x, y) c.points[#c.points + 1] = { x, y } end
		function c.Evaluate(x)
			for i = 2, #c.points do
				local a, b = c.points[i - 1], c.points[i]
				if x <= b[1] then return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]) end
			end
		end
		return c
	end }
	env.UnitHealth = function() return Secret(840) end
	env.UnitHealthMax = function() return 1000 end
	env.UnitHealthPercent = function() return Secret(84) end
	env.GetShapeshiftFormID = function() return W.form end
	-- W.elapsed: part of every cooldown of the game that is over.
	local function Duration(d)
		d.isDuration = true
		function d:EvaluateElapsedPercent(curve)
			local part = d.start and math.min(1, (W.now - d.start) / d.seconds) or W.elapsed or 0
			return Secret(curve.Evaluate(part))
		end
		return d
	end
	-- As in combat: every time and the charges left are secret.
	env.C_Spell = { GetOverrideSpell = function(id) return W.eclipseButton or id end,
		GetSpellCooldown = function(id)
			local s = W.spells[id]
			local empty = s.used >= s.max
			return { startTime = Secret(1), duration = Secret(1), isActive = empty or W.gcd == true, isOnGCD = not empty and W.gcd or nil }
		end,
		GetSpellCharges = function(id)
			local s = W.spells[id]
			if s.max > 1 then return { currentCharges = Secret(s.max - s.used), maxCharges = s.max, isActive = s.used > 0 } end
		end,
		GetSpellCooldownDuration = function(id, ignoreGCD) check(ignoreGCD == true, "with the global cooldown"); return Duration({ spell = id }) end,
		GetSpellChargeDuration = function(id) return Duration({ spell = id, charge = true }) end,
	}
	-- Enemies for the range marks, by unit: player, dead, friend, distance. W.target is a unit.
	W.units = {}
	env.C_Spell.IsSpellInRange = function(id, unit)
		if unit == "target" then unit = W.target end
		if W.unknown then return nil end
		local reach = ({ [33786] = 20, [339] = 35, [78675] = 40, [106839] = 13 })[id] + (W.known[197524] and 5 or 0)
		local answer = W.units[unit].distance <= reach
		if W.hideRange then return Secret(answer) end
		return answer
	end
	env.C_NamePlate = { GetNamePlateForUnit = function(unit) return W.units[unit] and W.units[unit].plate end }
	env.UnitCanAttack = function(_, unit) return not W.units[unit].friend end
	env.UnitExists = function(unit) return unit ~= "target" or W.target ~= nil end
	env.UnitIsPlayer = function(unit) return W.units[unit].player == true end
	env.UnitIsDeadOrGhost = function(unit) return W.units[unit].dead == true end
	env.UnitIsUnit = function(a, b) check(not W.noCompare, "compared"); return a == "target" and W.target == b end
	env.IsInInstance = function() return W.instance ~= nil, W.instance or "none" end
	W.plate = function(unit, info)
		info.plate = Widget("NamePlate"); W.units[unit] = info; W.fire("NAME_PLATE_UNIT_ADDED", unit)
	end
	W.unplate = function(unit) W.fire("NAME_PLATE_UNIT_REMOVED", unit); W.units[unit] = nil end
	env.C_DurationUtil = { CreateDuration = function()
		return Duration({ SetTimeFromStart = function(s, start, seconds) s.start, s.seconds = start, seconds end })
	end }
	env.ColorPickerFrame = { SetupColorPickerAndShow = function(_, info) W.picker.info = info end, GetColorRGB = function() return unpack(W.picker.rgb) end }
	env.C_SpecializationInfo = { GetSpecialization = function() return W.specIndex or 2 end }
	env.C_SpellBook = { IsSpellKnown = function(id) return W.known ~= nil and W.known[id] == true end }
	env.C_Secrets = { ShouldSpellAuraBeSecret = function() return W.secret end,
		CanCompareUnitTokens = function() return not W.noCompare end }
	env.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return W.auras and W.auras[id] end }
	W.now, W.timers = 100, {}
	env.GetTime = function() return W.now end
	W.wait = function(seconds)
		local stop = W.now + seconds
		while true do
			local first
			for t in pairs(W.timers) do if t.at <= stop and (not first or t.at < first.at) then first = t end end
			if not first then break end
			W.timers[first] = nil
			W.now = math.max(W.now, first.at)
			first.f()
		end
		W.now = stop
	end
	W.hide = Secret
	env.C_Timer = { After = function(s, f) W.timers[{ at = W.now + s, f = f }] = true end,
		NewTicker = function(_, f) W.ticks[#W.ticks + 1] = f; return { Cancel = function() for i, g in ipairs(W.ticks) do if g == f then table.remove(W.ticks, i) end end end } end,
		NewTimer = function(s, f) local t = { at = W.now + s, f = f }; function t:Cancel() W.timers[t] = nil end; W.timers[t] = true; return t end }
	env.InCombatLockdown = function() return W.combat or false end
	env.print = function(s) W.prints[#W.prints + 1] = s end
	env.SlashCmdList = {}
	-- Opening the game's options panel is restricted in combat, so only registration is here.
	env.Settings = { RegisterCanvasLayoutCategory = function(page, name) check(page and name, "page"); return {}, {} end,
		RegisterAddOnCategory = function(category) check(category, "category") end }

	env.ShiftwheelDB = db
	local ns = {}
	for line in io.lines("Shiftwheel/Shiftwheel.toc") do
		local file = line:match("^(%w+%.lua)%s*$")
		if file then
			local chunk = assert(loadfile("Shiftwheel/" .. file))
			setfenv(chunk, env)
			chunk("Shiftwheel", ns)
		end
	end
	W.env, W.ns = env, ns
	function W.fire(event, ...)
		local f = W.events[event]
		if f then f.scripts.OnEvent(f, event, ...) end
	end
	return W
end

-- Reads the add-on's locals through closures, so production code has no test hooks.
local function Up(f, name)
	for i = 1, 60 do
		local n, v = debug.getupvalue(f, i)
		if not n then return end
		if n == name then return v end
	end
end
local function Start(db, setup)
	local W = Load("DRUID", db)
	if setup then setup(W) end
	W.fire("SPELLS_CHANGED"); W.wait(0) -- before the saved settings
	W.fire("ADDON_LOADED", "Shiftwheel")
	W.fire("PLAYER_ENTERING_WORLD")
	local ns = W.ns
	W.db, W.cmd, W.set = W.env.ShiftwheelDB, W.env.SlashCmdList.SHIFTWHEEL, ns.Set
	W.wheel, W.bars = ns.wheel, ns.bars
	local draw = Up(ns.ApplyWheel, "DrawWheel")
	W.sharp, W.blurred = Up(draw, "sharp"), Up(draw, "blurred")
	W.extra = Up(draw, "extra")
	local drawBurst = ns.DrawBurst
	W.fx = { flames = Up(drawBurst, "flames"), sun = Up(drawBurst, "sun"), moon = Up(drawBurst, "moon"), rim = Up(drawBurst, "rim") }
	for kind, show in pairs(Up(drawBurst, "showDefense")) do W.fx[kind] = Up(show, "texture") end
	W.rows = {}
	for _, row in ipairs(Up(ns.ApplyBars, "ROWS")) do W.rows[row.key] = row end
	W.movers = Up(ns.SetMoving, "movers")
	return W
end
local function Shift(W, id)
	W.form = id
	W.fire("UPDATE_SHAPESHIFT_FORM")
	for _ = 1, 60 do
		local f = W.wheel.scripts.OnUpdate
		if f then f(W.wheel, 0.016) end
	end
end
local function Drop(W, mover, frame, x, y)
	mover.scripts.OnDragStart(mover)
	local scale = frame:GetScale()
	frame.center = { (800 + x) / scale, (450 + y) / scale }
	mover.scripts.OnDragStop(mover)
end
local function At(frame, anchor, x, y)
	-- In screen units, so the scale of the frame does not matter.
	local p, scale = frame.point, frame:GetScale()
	check(p[3] == anchor and math.abs(p[4] * scale - x) < 0.01 and math.abs(p[5] * scale - y) < 0.01,
		("at %s %s %s"):format(tostring(p[3]), tostring(p[4] * scale), tostring(p[5] * scale)))
end

local tests = {}
local function test(name, f) tests[#tests + 1] = { name, f } end

test("every form is the only sharp one and lights its bar", function()
	local W = Start()
	local cases = { { 5, "Bear", 2, "RAGE" }, { 1, "Cat", 3, "ENERGY" }, { 31, "Moonkin", 4, "ASTRAL" },
		{ 1, "Cat", 3, "ENERGY" }, { 35, "Moonkin", 4, "ASTRAL" }, { nil, "Human", 1, "MANA" },
		{ 3, "Travel", 5, "MANA" }, { 36, "Human", 1, "MANA" } }
	for i = 1, 8 do
		local c = cases[i]
		Shift(W, c[1])
		check(math.abs(W.blurred.rotation - (c[3] - 1) * 2 * math.pi / 5) < 0.001, "wheel angle for " .. c[2])
		for j, portion in ipairs(W.sharp) do
			check(portion.shown == (j == c[3]), "sharp portion " .. j .. " in " .. c[2])
		end
		check(W.wheel.scripts.OnUpdate == nil, "animation still running")
		for key, row in pairs(W.rows) do
			if row.bar then check((row.frame.height == 16) == (key == c[4]), key .. " highlight in " .. c[2]) end
		end
	end
end)
test("tree, aquatic and flight swap the picture without turning the wheel", function()
	local W = Start()
	for _, c in ipairs({ { nil, 1 }, { 2, 1, "tree" }, { nil, 1 }, { 3, 5 }, { 4, 5, "aquatic" }, { 27, 5, "flight" }, { 29, 5, "flight" }, { 3, 5 }, { 1, 3 }, { 2, 1, "tree" } }) do
		local before = W.blurred.rotation
		local slot = W.ns.form
		Shift(W, c[1])
		if slot == c[2] then check(math.abs(W.blurred.rotation - before) < 1e-9, "wheel turned") end
		for j, portion in ipairs(W.sharp) do check(portion.shown == (not c[3] and j == c[2]), "portion " .. j) end
		for name, portion in pairs(W.extra) do check(portion.shown == (name == c[3]), name) end
	end
	W.cmd("float")
	check(W.extra.tree.mask and W.extra.tree.texture:find("tree_left$"), "torn tree")
end)
test("the spin accelerates, overshoots a little and settles exactly", function()
	local W = Start()
	W.form = 5; W.fire("UPDATE_SHAPESHIFT_FORM")
	local step, last, peak, first = 2 * math.pi / 5, W.blurred.rotation, 0
	local moves = {}
	for i = 1, 60 do
		local f = W.wheel.scripts.OnUpdate
		if not f then break end
		f(W.wheel, 1 / 60)
		moves[i] = W.blurred.rotation - last
		last = W.blurred.rotation
		peak = math.max(peak, last)
	end
	check(moves[1] > 0 and moves[4] > 2 * moves[1], "accelerates")
	check(peak > step * 1.02 and peak < step * 1.12, "overshoot " .. peak / step)
	check(math.abs(last - step) < 1e-9 and #moves < 46, "settles")
end)
test("own casts light the burst and Eclipse glows, even in arena", function()
	local W = Start()
	local function Cast(id) W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id) end
	local function Glow(flames, sun, moon, msg)
		check(W.fx.flames.shown == flames and W.fx.sun.shown == sun and W.fx.moon.shown == moon, msg)
		check(W.fx.rim.shown == (flames or sun or moon), msg .. " rim")
	end
	Glow(false, false, false, "off")
	Cast(5176); Cast(W.hide(106951)); Glow(false, false, false, "other or secret casts")
	Cast(106951); Glow(true, false, false, "berserk")
	W.wait(10); Cast(391528); W.wait(4.5); Glow(true, false, false, "convoke does not cut berserk")
	W.wait(1); Glow(false, false, false, "berserk over")
	Cast(1233346); Glow(false, true, false, "solar"); W.wait(5)
	W.eclipseButton = 1233272; Cast(1239669); Glow(false, false, true, "lunar from the button")
	Cast(102560); Glow(true, true, true, "incarnation"); W.wait(16); Glow(true, true, true, "still on")
	W.wait(5); Glow(false, false, false, "over")
	Cast(102543); W.set("burstGlow", false); Glow(false, false, false, "option off")
	W.set("burstGlow", true); Glow(true, false, false, "option on"); W.fire("PLAYER_DEAD"); Glow(false, false, false, "death")
	W.secret, W.auras = false, { [106951] = { expirationTime = W.now + 3 } }
	W.fire("PLAYER_ENTERING_WORLD"); Glow(true, false, false, "restored"); W.wait(3); Glow(false, false, false, "restored end")
	W.cmd("burst"); Glow(true, false, false, "preview"); W.cmd("lunar"); Glow(false, false, true, "preview lunar")
end)
test("defensives show together and on top of the burst", function()
	local W = Start()
	local function Cast(id) W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id) end
	local function Glow(flames, bark, chain, regen, msg)
		check(W.fx.flames.shown == flames and W.fx.bark.shown == bark and W.fx.chain.shown == chain and W.fx.regen.shown == regen, msg)
	end
	Cast(W.hide(22812)); Glow(false, false, false, false, "off")
	Cast(106951); Cast(22812); Cast(61336); Cast(22842); Glow(true, true, true, true, "all at once")
	check(W.fx.regen.width > W.fx.bark.width, "leaves leave room for the bark")
	W.wait(3); Glow(true, true, true, false, "regeneration over")
	W.wait(3); Glow(true, true, false, false, "instincts over")
	W.wait(2); Glow(true, false, false, false, "barkskin over, berserk goes on")
	W.known = { [327993] = true }
	Cast(22812); W.wait(11); Glow(false, true, false, false, "improved barkskin"); W.wait(1); Glow(false, false, false, false, "12 s")
	Cast(22842); W.wait(2); Cast(22842); W.wait(2); Glow(false, false, false, true, "second charge starts again")
	Cast(22812); W.set("defenseGlow", false); Glow(false, false, false, false, "option off"); W.set("defenseGlow", true)
	W.fire("PLAYER_DEAD"); Glow(false, false, false, false, "death")
	W.secret, W.auras = false, { [61336] = { expirationTime = W.now + 2 } }
	W.fire("PLAYER_ENTERING_WORLD"); Glow(false, false, true, false, "restored"); W.wait(2); Glow(false, false, false, false, "restored end")
	W.cmd("burst"); W.cmd("barkskin"); W.cmd("instincts"); W.cmd("regen"); Glow(true, true, true, true, "previews stack")
end)
test("each specialization keeps its own bars and order", function()
	local W = Start({ version = 5, barWidth = 200, order1 = "MANA", order2 = "HEALTH" })
	local function Spec(i) W.specIndex = i; W.fire("PLAYER_SPECIALIZATION_CHANGED", "player") end
	local function Order() local t = {}; for i = 1, 6 do t[i] = W.db["order" .. i] end; return table.concat(t, " ") end
	local old = "MANA HEALTH ASTRAL RAGE ENERGY COMBO"
	check(Order() == old and W.db.barWidth == 200, "0.7.0 settings kept")
	for i = 5, 2, -1 do W.ns.MoveBar(i, -1) end; W.ns.MoveBar(6, 1); W.set("RAGE", false); W.set("barStyle", "neon")
	Drop(W, W.movers[2], W.bars, 200, 100)
	local feral = "ENERGY MANA HEALTH ASTRAL RAGE COMBO"
	check(Order() == feral, "feral order " .. Order())
	Spec(1)
	check(Order() == old and W.db.RAGE and W.db.barStyle == "gloss" and W.db.barWidth == 200, "balance untouched")
	At(W.bars, "CENTER", 0, -200)
	check(W.rows.MANA.frame.point[3] == 0 and W.rows.RAGE.frame.shown, "balance drawn")
	W.ns.MoveBar(1, 1); check(Order() == "HEALTH MANA ASTRAL RAGE ENERGY COMBO", "move after a spec change " .. Order())
	Spec(2)
	check(Order() == feral and not W.db.RAGE and W.db.barStyle == "neon", "feral back")
	At(W.bars, "CENTER", 200, 100); check(W.rows.ENERGY.frame.point[3] == 0 and not W.rows.RAGE.frame.shown, "feral drawn")
	-- A reload in another specialization, as when switching characters.
	local db = W.db
	W = Start(db); check(Order() == feral, "reload")
	W = Load("DRUID", db); W.specIndex = 1; W.db = db
	W.fire("ADDON_LOADED", "Shiftwheel"); W.fire("PLAYER_ENTERING_WORLD"); check(db.order1 == "HEALTH", "login in balance")
	W = Start(db); check(Order() == feral, "login in feral")
	W.set("perSpec", false);
	Spec(1); check(Order() == feral, "shared"); W.ns.MoveBar(1, 1)
	W.set("perSpec", true); Spec(3); check(W.db.order1 == "MANA", "all start from the shared ones")
	W.cmd("reset"); check(Order() == "HEALTH MANA ASTRAL RAGE ENERGY COMBO", "reset"); Spec(4); check(W.db.order1 == "HEALTH", "reset everywhere")
end)
-- Finds a button of the options window by its text, or by the text beside it.
local function Find(frame, text, out)
	out = out or {}
	for _, child in ipairs(frame.children) do
		if child.text == text then out[#out + 1] = frame end
		Find(child, text, out)
	end
	return out
end
test("the options window changes settings in combat and follows the specialization", function()
	local W = Start()
	W.combat = true
	check(not W.env.ShiftwheelOptions, "built only when needed")
	W.cmd("options")
	local window = W.env.ShiftwheelOptions
	local function Click(text, n) local b = Find(window, text)[n or 1]; check(b, "no " .. text); b.scripts.OnClick(b, "LeftButton") end
	check(#Find(window, "Bars (Feral)") == 1, "names the spec")
	Click("Neon"); check(W.db.barStyle == "neon" and W.rows.MANA.bar.texture:find("neon"), "style")
	Click("Right"); check(W.db.dock == "right", "dock"); Click("Defensive effects"); check(not W.db.defenseGlow, "check box")
	Click("Mana"); check(not W.db.MANA and not W.rows.MANA.frame.shown, "hide a bar")
	local line = Find(window, "Mana")[1].parent
	for _, b in ipairs(line.children) do if b.point[1] == "RIGHT" and not b.point[2] then b.scripts.OnClick(b) end end
	check(W.db.order3 == "MANA" and #Find(window, "Mana") == 1, "move down")
	local slider = Find(window, "Bar width")[1]
	for _, c in ipairs(slider.children) do if c.kind == "Slider" then
		check(c.value == 215, "slider value"); c.scripts.OnValueChanged(c, 223, true); check(W.db.barWidth == 225 and c.value == 225, "slider")
		c.scripts.OnValueChanged(c, 100, false); check(W.db.barWidth == 225, "only the player changes it")
	end end
	W.specIndex = 3; W.fire("PLAYER_SPECIALIZATION_CHANGED", "player")
	check(#Find(window, "Bars (Guardian)") == 1 and W.db.barWidth == 215 and slider.children[2].text == "215", "follows the spec")
	Click("Move on the screen"); check(W.movers[1].shown, "move"); Click("Move on the screen"); check(not W.movers[1].shown, "move off")
	Click("Barkskin"); check(not W.fx.bark.shown, "off"); Click("Defensive effects"); check(W.fx.bark.shown, "on")
	Click("Reset everything"); check(W.db.dock == "right", "asks first"); Click("Click again to reset"); check(W.db.dock == "left", "reset")
	check(#Find(window, "Reset everything") == 1, "label back")
end)
test("the tabs edit any specialization, and closing goes back to the current one", function()
	local W = Start()
	W.cmd("options")
	local window = W.env.ShiftwheelOptions
	local function Click(text) local b = Find(window, text)[1]; check(b, "no " .. text); b.scripts.OnClick(b, "LeftButton") end
	W.spec = "feral"; W.set("barWidth", 150)
	check(not W.rows.ASTRAL.frame.shown and #Find(window, "This is your current specialization.") == 1, "own spec")
	Click("Balance")
	check(W.db.barWidth == 215 and W.bars.width == 217 and W.rows.ASTRAL.frame.shown, "balance shows")
	check(#Find(window, "Shown for editing. Close this window to go back to Feral.") == 1 and #Find(window, "Bars (Balance)") == 1, "says so")
	Click("Neon"); W.set("barWidth", 250); W.ticks[1]()
	Click("Guardian"); check(W.db.barWidth == 215 and W.db.barStyle == "gloss" and not W.rows.ASTRAL.frame.shown, "guardian untouched")
	Click("Close"); check(W.db.barWidth == 150 and W.bars.width == 152 and not W.ns.editing, "back to feral")
	W.specIndex, W.spec = 1, "balance"; W.fire("PLAYER_SPECIALIZATION_CHANGED", "player")
	check(W.db.barWidth == 250 and W.db.barStyle == "neon", "balance has what was set from feral")
	-- A reload while editing another specialization.
	W.cmd("options"); Click("Restoration"); W.set("barWidth", 90)
	local db = W.db
	W = Start(db); check(db.barWidth == 150, "feral after a reload")
	W.specIndex = 4; W.fire("PLAYER_SPECIALIZATION_CHANGED", "player"); check(db.barWidth == 90, "restoration kept")
	W.cmd("options"); window = W.env.ShiftwheelOptions; Click("Feral"); Click("Separate bars for each specialization")
	check(not W.ns.editing and #Find(window, "The same bars are used in every specialization.") == 1, "shared")
	Click("Close")
end)
test("bar highlight changes before the wheel turns", function()
	local W = Start()
	W.form = 31; W.fire("UPDATE_SHAPESHIFT_FORM")
	check(W.rows.ASTRAL.frame.height == 16, "late highlight")
end)
test("secret values reach the bars", function()
	local W = Start()
	check(W.rows.RAGE.bar.value == 35 and W.rows.RAGE.value.text == "35", "rage")
	check(W.rows.HEALTH.value.text == "84%" and W.rows.MANA.value.text == "70%", "percent")
	W.power[3] = 12; W.fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
	check(W.rows.ENERGY.bar.value == 12, "energy event")
	W.power[1] = 20; W.ticks[1]()
	check(W.rows.RAGE.bar.value == 20, "resync")
	local dot = W.rows.COMBO.points[3]
	check(dot.value == 3 and dot.max == 3, "combo")
end)
test("astral power is hidden outside Balance", function()
	local W = Start()
	check(W.rows.ASTRAL.frame.shown, "should show")
	W.spec = "feral"; W.fire("PLAYER_SPECIALIZATION_CHANGED")
	check(not W.rows.ASTRAL.frame.shown, "should hide")
end)
test("the wheel docks to every edge or floats torn", function()
	local W = Start()
	At(W.wheel, "LEFT", 0, 0)
	for _, c in ipairs({ { "right", "RIGHT", 0, 0 }, { "top", "TOP", -300, 0 }, { "bottom", "BOTTOM", -300, 0 }, { "left", "LEFT", 0, 0 } }) do
		W.cmd(c[1])
		At(W.wheel, c[2], c[3], c[4])
		check(W.sharp[2].texture:find("bear_" .. c[1] .. "$") and not W.blurred.mask, "art for " .. c[1])
	end
	W.cmd("float")
	At(W.wheel, "CENTER", -300, 0)
	check(W.blurred.mask and W.sharp[5].mask, "torn")
	W.set("facing", "bottom")
	check(W.blurred.mask.texture:find("torn_bottom$") and W.blurred.texture:find("disc_bottom$"), "facing")
end)
test("Edit Mode moves the wheel and the bars separately", function()
	local W = Start({ wheelScale = 2 })
	local wheelMover, barsMover = W.movers[1], W.movers[2]
	check(not wheelMover.shown and not barsMover.shown, "hidden in play")
	W.edit["EditMode.Enter"]()
	check(wheelMover.shown and barsMover.shown, "shown in Edit Mode")
	Drop(W, barsMover, W.bars, 200, 100)
	At(W.bars, "CENTER", 200, 100); At(W.wheel, "LEFT", 0, 0)
	Drop(W, wheelMover, W.wheel, 300, 50)
	check(W.db.dock == "float" and W.db.facing == "left", "floats where dropped")
	At(W.wheel, "CENTER", 300, 50); At(W.bars, "CENTER", 200, 100)
	Drop(W, wheelMover, W.wheel, 780, 60)
	check(W.db.dock == "right", "docks near the edge"); At(W.wheel, "RIGHT", 0, 60)
	Drop(W, wheelMover, W.wheel, 100, -440)
	check(W.db.dock == "bottom", "bottom"); At(W.wheel, "BOTTOM", 100, 0)
	barsMover.scripts.OnMouseWheel(barsMover, 1)
	check(math.abs(W.db.barsScale - 1.15) < 1e-9 and W.db.wheelScale == 2, "scroll resizes one element")
	W.edit["EditMode.Exit"]()
	check(not wheelMover.shown and not barsMover.shown, "hidden again")
end)
test("every way to show amounts", function()
	local W = Start()
	local expected = { number = { "840", "90" }, percent = { "84%", "9%" }, both = { "840  84%", "90  9%" }, auto = { "84%", "90" } }
	for style, text in pairs(expected) do
		W.set("values", style)
		check(W.rows.HEALTH.value.text == text[1] and W.rows.ENERGY.value.text == text[2], style)
	end
	W.set("values", "none")
	check(not W.rows.HEALTH.value.shown, "hidden")
end)
test("bars touch, and size, spacing and shown bars can change", function()
	local W = Start()
	local function Top(key) return -W.rows[key].frame.point[3] end
	-- Human form: health 12, mana 14 (active), four more at 12, sharing one-unit borders.
	check(W.bars.width == 217 and W.bars.height == 5 * 13 + 15 + 1, "default size " .. W.bars.height)
	check(Top("HEALTH") == 0 and Top("MANA") == 13 and Top("ASTRAL") == 28, "stacked")
	check(math.abs(W.rows.MANA.value.fontSize - 11.2) < 0.01 and W.rows.RAGE.value.fontSize < 10, "text fits inside")
	W.set("HEALTH", false)
	check(not W.rows.HEALTH.frame.shown and Top("MANA") == 0, "health hidden leaves no gap")
	W.set("spacing", 5); W.set("barHeight", 10); W.set("barWidth", 100)
	check(Top("ASTRAL") == 20 and W.rows.MANA.frame.width == 102, "spacing")
	W.set("barsShown", false)
	check(not W.bars.shown and W.wheel.shown, "bars hidden alone")
end)
test("only the active bar is lit, in all three styles", function()
	local W = Start()
	local cases = { { 5, "RAGE" }, { 1, "ENERGY" }, { 31, "ASTRAL" }, { nil, "MANA" } }
	for style, texture in pairs({ gloss = "bar_gloss$", flat = "WHITE8X8$", neon = "bar_neon$" }) do
		W.set("barStyle", style)
		for i = 1, 4 do
			Shift(W, cases[i][1])
			for key, row in pairs(W.rows) do
				local active = key == cases[i][2]
				check((row.frame.level > 2) == active and not row.halo, key .. " outline")
				if row.bar then
					local c = row.color
					local k = active and 1 or 0.55
					check(row.bar.texture:find(texture) and math.abs(row.bar.tint - (c[1] + c[2] + c[3]) * k) < 0.001, key .. " tint in " .. style)
				end
			end
		end
	end
	W.set("inactive", 1)
	check(math.abs(W.rows.RAGE.bar.tint - 1.22) < 0.001, "no dimming at 100%")
end)
test("bars follow the chosen order", function()
	local W = Start()
	W.ns.MoveBar(2, -1); W.ns.MoveBar(1, -1)
	check(W.db.order1 == "MANA" and W.db.order2 == "HEALTH", "swapped")
	check(W.rows.MANA.frame.point[3] == 0 and W.rows.HEALTH.frame.point[3] < 0, "drawn in order")
	W.cmd("reset")
	for i, key in ipairs({ "HEALTH", "MANA", "ASTRAL", "RAGE", "ENERGY", "COMBO" }) do check(W.db["order" .. i] == key, "reset " .. i) end
end)
test("0.3.0 settings get the new bar sizes and keep the rest", function()
	local W = Start({ barWidth = 130, barHeight = 9, spacing = 4, barsX = 50, RAGE = false })
	check(W.db.barWidth == 215 and W.db.barHeight == 12 and W.db.spacing == 0, "sizes")
	check(W.db.barsX == 50 and W.db.RAGE == false, "kept")
end)
test("the mega bar shows the resource of every form in its three styles", function()
	local W = Start()
	local mega = W.env.ShiftwheelMegaBar
	local apply = W.ns.ApplyMega
	local left, right, glow, value, points = Up(apply, "left"), Up(apply, "right"), Up(apply, "glow"), Up(apply, "value"), Up(apply, "points")
	local full = Up(Up(apply, "Update"), "full")
	check(mega.shown and mega.height == 11 and glow.shown and not mega.mouse, "light by default")
	W.set("mega", "center"); W.set("megaHeight", 26)
	check(mega.height == 26 and left.reverse and not right.reverse, "center")
	local function Sum(key) local c = W.rows[key].color; return c[1] + c[2] + c[3] end
	for _, c in ipairs({ { 5, "RAGE", 35, "35" }, { 1, "ENERGY", 90, "90" }, { 31, "ASTRAL", 62, "62" }, { nil, "MANA", 700, "70%" } }) do
		Shift(W, c[1])
		check(left.value == c[3] and right.value == c[3] and value.text == c[4], c[2] .. " value")
		check(math.abs(right.tint - Sum(c[2])) < 0.001 and points[1].shown == (c[2] == "ENERGY"), c[2] .. " look")
	end
	Shift(W, 1)
	W.power[3], W.power[4] = 40, 5
	W.fire("UNIT_POWER_FREQUENT", "player", "ENERGY"); check(right.value == 40, "energy event")
	W.fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS"); check(points[5].value == 5, "combo event")
	check(not full.shown, "no pulse out of combat")
	W.combat = true; W.ticks[1](); check(full.shown and full.alpha == 0, "not full")
	W.power[3] = 100; W.fire("UNIT_POWER_FREQUENT", "player", "ENERGY"); check(full.alpha == 1, "full")
	W.set("megaPulse", false); check(not full.shown, "pulse off"); W.set("megaPulse", true)
	Shift(W, nil); check(not full.shown, "mana never pulses")
	W.set("mega", "band"); check(not left.shown and right.shown and right.points[1][3] == "TOPLEFT" and not glow.shown and value.shown, "band")
	W.set("mega", "light"); check(left.shown and glow.shown and not value.shown and mega.height == 12 and right.points[1][3] == "TOP", "light")
	W.set("mega", "center"); W.set("megaText", false); W.set("megaPoints", false); W.set("megaHeight", 40); Shift(W, 1)
	check(not value.shown and not points[1].shown and mega.height == 40, "options")
	W.set("mega", "off"); check(not mega.shown, "off"); W.power[3] = 7; W.fire("UNIT_POWER_FREQUENT", "player", "ENERGY"); check(right.value == 100, "off does no work")
	Shift(W, 31); W.set("mega", "center"); check(right.value == 62, "back on in another form")
	W.spec = "feral"; W.fire("PLAYER_SPECIALIZATION_CHANGED", "player"); check(right.value == 700, "moonkin without astral power uses mana")
	W.cmd("options"); local b = Find(W.env.ShiftwheelOptions, "Band")[1]; b.scripts.OnClick(b); check(W.db.mega == "band", "option")
end)
test("new players get the chosen look, and saved settings stay", function()
	local db = Start().db
	for key, value in pairs({ wheelShown = true, dock = "left", facing = "left", wheelScale = 0.95, minimapShown = true,
		spinEffects = true, burstGlow = true, eclipseGlow = true, defenseGlow = true, mega = "light", megaHeight = 24,
		megaText = true, megaPoints = true, megaPulse = true, perSpec = true, barsShown = true, barStyle = "gloss",
		values = "auto", inactive = 0.55, barsScale = 1.1, barWidth = 215, barHeight = 12, activeHeight = 14, spacing = 0 }) do
		check(db[key] == value, key)
		for i = 1, 4 do check(db.specs[i][key] == nil or db.specs[i][key] == value, key .. " in specialization " .. i) end
	end
	db = Start({ version = 5, wheelScale = 1, mega = "center", barWidth = 180, activeHeight = 20 }).db
	check(db.wheelScale == 1 and db.mega == "center" and db.barWidth == 180 and db.activeHeight == 20, "kept")
end)
test("the minimap button opens the options, moves things and slides around", function()
	local W = Start()
	local button = W.env.ShiftwheelMinimapButton
	button.scripts.OnClick(button, "LeftButton"); check(W.env.ShiftwheelOptions.shown, "options")
	button.scripts.OnClick(button, "RightButton"); check(W.movers[1].shown, "move on")
	button.scripts.OnClick(button, "RightButton"); check(not W.movers[1].shown, "move off")
	button.scripts.OnEnter(button); button.scripts.OnDragStart(button)
	W.cursor = { 750, 300 }; button.scripts.OnUpdate(button); button.scripts.OnDragStop(button)
	check(W.db.minimapAngle == -90 and math.abs(button.point[4]) < 0.01 and button.point[5] == -106, "slides")
	check(not button.scripts.OnUpdate, "stops following")
	W.set("minimapShown", false); check(not button.shown, "hidden")
	W.cmd("reset"); check(button.shown and W.db.minimapAngle == 150, "reset")
end)
test("0.6.0 dimming moves to the new default, a chosen one stays", function()
	check(Start({ version = 4, inactive = 0.4 }).db.inactive == 0.55, "default")
	local db = Start({ version = 4, inactive = 0.3, barWidth = 200 }).db
	check(db.inactive == 0.3 and db.barWidth == 200, "chosen")
end)
test("commands, reset and combat", function()
	local W = Start()
	W.cmd("move"); check(W.movers[1].shown, "move")
	W.cmd("lock"); check(not W.movers[1].shown, "lock")
	W.set("barsScale", 1.5); W.db.barsX = 77; W.cmd("float"); W.cmd("reset")
	check(W.db.barsScale == 1.1 and W.db.barsX == 0 and W.db.dock == "left", "reset")
	At(W.bars, "CENTER", 0, -200)
	W.combat = true; W.cmd(""); check(W.env.ShiftwheelOptions.shown, "options open in combat")
	W.cmd("options"); check(not W.env.ShiftwheelOptions.shown, "and close")
	W.cmd("nonsense"); check(W.prints[#W.prints]:find("Commands"), "help")
end)
test("every texture exists", function()
	for _, side in ipairs({ "left", "right", "top", "bottom" }) do
		for _, n in ipairs({ "disc", "frame", "torn", "human", "bear", "cat", "moonkin", "travel", "tree", "aquatic", "flight" }) do
			assert(io.open("Shiftwheel/Media/" .. n .. "_" .. side .. ".tga")):close()
		end
	end
	for _, n in ipairs({ "bar_gloss", "bar_neon", "flames", "ring", "streaks", "sun", "moon", "bark", "chain", "regen", "arrow", "mega_glow", "swirl", "swirl_spin" }) do assert(io.open("Shiftwheel/Media/" .. n .. ".tga")):close() end
end)
test("other classes load nothing", function()
	local W = Load("MAGE")
	check(next(W.events) == nil and next(W.edit) == nil and not W.env.ShiftwheelWheel, "loaded")
	W.env.Shiftwheel_OnAddonCompartmentClick()
end)

dofile("tests/lights.lua")({ check = check, test = test, Start = Start, Up = Up, Find = Find })
dofile("tests/range.lua")({ check = check, test = test, Start = Start, Up = Up, Find = Find })

local failed = 0
for _, t in ipairs(tests) do
	local ok, err = pcall(t[2])
	print((ok and "ok    " or "FAIL  ") .. t[1] .. (ok and "" or ": " .. tostring(err)))
	if not ok then failed = failed + 1 end
end
print(("%d of %d passed"):format(#tests - failed, #tests))
os.exit(failed == 0 and 0 or 1)
