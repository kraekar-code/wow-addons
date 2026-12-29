-- Runs Shiftwheel against a strict fake of the WoW API: lua5.1 tests/run.lua
-- Widget methods that Blizzard does not document raise an error, and secret
-- values raise an error on arithmetic, ordering or concatenation.
local METHODS = dofile("tests/widget_methods.lua")
local function check(ok, msg) if not ok then error(msg, 2) end end

local function Load(class, db)
	local env = setmetatable({}, { __index = _G })
	env._G = env
	local W = { form = nil, spec = "balance", secret = true, prints = {}, events = {}, ticks = {}, edit = {} }
	local secrets = setmetatable({}, { __mode = "k" })
	local function Secret(v)
		if not W.secret then return v end
		local p = newproxy(false); secrets[p] = v; return p
	end
	W.reveal = function(v) if secrets[v] ~= nil then return secrets[v] end return v end

	local function Widget(kind)
		local o = { kind = kind, shown = true, alpha = 1, scripts = {}, scale = 1, events = {} }
		local impl = {}
		function impl.CreateTexture() return Widget("Texture") end
		function impl.CreateMaskTexture() return Widget("Mask") end
		function impl.CreateFontString() return Widget("FontString") end
		function impl.CreateAnimationGroup() return Widget("AnimationGroup") end
		function impl.CreateAnimation() return Widget("Animation") end
		function impl.GetFont() return "font", 12, "" end
		function impl.SetFont() return true end
		function impl.SetShown(s, v) s.shown = v end
		function impl.SetAlpha(s, v) s.alpha = v end
		function impl.SetScale(s, v) s.scale = v end
		function impl.GetScale(s) return s.scale end
		function impl.SetText(s, v) s.text = W.reveal(v) end
		function impl.SetFormattedText(s, f, a, b) s.text = f:format(W.reveal(a), W.reveal(b)) end
		function impl.SetValue(s, v) check(v ~= nil, "nil value"); s.value = W.reveal(v) end
		function impl.SetMinMaxValues(s, a, b) s.min, s.max = W.reveal(a), W.reveal(b) end
		function impl.SetTexture(s, v) s.texture = v end
		function impl.SetRotation(s, v) s.rotation = v end
		function impl.SetSize(s, w, h) s.width, s.height = w, h end
		function impl.SetWidth(s, v) s.width = v end
		function impl.GetWidth(s) return s.width end
		function impl.GetHeight(s) return s.height end
		function impl.AddMaskTexture(s, m) check(not s.mask, "mask added twice"); s.mask = m end
		function impl.RemoveMaskTexture(s, m) check(s.mask == m, "mask not there"); s.mask = nil end
		function impl.Hide(s) s.shown = false end
		function impl.SetHeight(s, v) s.height = v end
		function impl.SetPoint(s, ...) s.point = { ... } end
		function impl.GetCenter(s) if s.center then return unpack(s.center) end return 800, 450 end
		function impl.SetScript(s, n, f) s.scripts[n] = f end
		function impl.EnableMouse(s, v) s.mouse = v end
		function impl.RegisterEvent(s, e) W.events[e] = s end
		function impl.RegisterUnitEvent(s, e, u) check(u == "player", "unit"); W.events[e] = s end
		function impl.UnregisterEvent(s, e) W.events[e] = nil end
		return setmetatable(o, { __index = function(_, k)
			if impl[k] then return impl[k] end
			if METHODS[k] then return function() end end
			if k:find("^%u") then error("undocumented widget method " .. kind .. ":" .. k, 2) end
		end })
	end

	env.UIParent = Widget("UIParent")
	env.UIParent.width, env.UIParent.height = 1600, 900
	env.CreateFrame = function(kind, name) local f = Widget(kind); if name then env[name] = f end; return f end
	env.UnitClass = function() return class, class end
	env.AbbreviateNumbers = function(v) return Secret(tostring(W.reveal(v))) end
	env.EventRegistry = { RegisterCallback = function(_, e, f) W.edit[e] = f end }
	env.CreateSettingsListSectionHeaderInitializer = function(text) return text end
	env.Enum = { PowerType = { Mana = 0, Rage = 1, Energy = 3, ComboPoints = 4, LunarPower = 8 },
		StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 } }
	env.CurveConstants = { ScaleTo100 = {} }
	env.issecretvalue = function(v) return type(v) == "userdata" end
	local power = { [0] = 700, [1] = 35, [3] = 90, [4] = 3, [8] = 62 }
	W.power = power
	env.UnitPower = function(_, p) if p == 4 then return power[4] end return Secret(power[p]) end
	env.UnitPowerMax = function(_, p)
		if p == 8 then return W.spec == "balance" and 100 or 0 end
		return ({ [0] = 1000, [1] = 100, [3] = 100, [4] = 5 })[p]
	end
	env.UnitPowerPercent = function(_, p) return Secret(power[p] / 10) end
	env.UnitHealth = function() return Secret(840) end
	env.UnitHealthMax = function() return 1000 end
	env.UnitHealthPercent = function() return Secret(84) end
	env.GetShapeshiftFormID = function() return W.form end
	env.C_Spell = { GetSpellTexture = function(id) return 1, id end }
	env.C_Timer = { NewTicker = function(_, f) W.ticks[#W.ticks + 1] = f; return {} end }
	env.InCombatLockdown = function() return W.combat end
	env.MinimalSliderWithSteppersMixin = { Label = { Right = 1 } }
	env.print = function(s) W.prints[#W.prints + 1] = s end
	env.SlashCmdList = {}
	local S = {}
	env.Settings = S
	function S.RegisterVerticalLayoutCategory() return { GetID = function() return 7 end }, { AddInitializer = function() end } end
	function S.RegisterAddOnSetting(_, _, key, tbl, kind, name, default)
		check(type(name) == "string", "no name for " .. key)
		check(type(tbl[key]) == kind and type(default) == kind, "setting type")
		local s = {}
		function s:SetValueChangedCallback(f) self.cb = f end
		function s:SetValue(v) if tbl[key] ~= v then tbl[key] = v; self.cb(self, v) end end
		return s
	end
	function S.CreateControlTextContainer()
		local t = {}
		return { Add = function(_, v, label) check(v and label, "option without a label"); t[#t + 1] = v end, GetData = function() return t end }
	end
	function S.CreateDropdown(_, setting, options) check(#options() > 1, "options") end
	S.CreateCheckbox, S.CreateSlider, S.RegisterAddOnCategory = function() end, function() end, function() end
	function S.CreateSliderOptions() return { SetLabelFormatter = function() end } end
	function S.OpenToCategory(id) W.opened = id end

	env.ShiftwheelDB = db
	local ns = {}
	for _, file in ipairs({ "Locale", "Core", "Wheel", "Bars", "Movers", "Options", "Events" }) do
		local chunk = assert(loadfile("Shiftwheel/" .. file .. ".lua"))
		setfenv(chunk, env)
		chunk("Shiftwheel", ns)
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
local function Start(db)
	local W = Load("DRUID", db)
	W.fire("ADDON_LOADED", "Shiftwheel")
	W.fire("PLAYER_ENTERING_WORLD")
	local ns = W.ns
	W.db, W.cmd, W.set = W.env.ShiftwheelDB, W.env.SlashCmdList.SHIFTWHEEL, ns.Set
	W.title, W.wheel, W.bars = Up(ns.SetBarsForm, "title"), ns.wheel, ns.bars
	local draw = Up(ns.ApplyWheel, "DrawWheel")
	W.sharp, W.blurred = Up(draw, "sharp"), Up(draw, "blurred")
	W.rows = {}
	for _, row in ipairs(ns.ROWS) do W.rows[row.key] = row end
	W.movers = Up(ns.SetMoving, "movers")
	return W
end
local function Shift(W, id)
	W.form = id
	W.fire("UPDATE_SHAPESHIFT_FORM")
	for _ = 1, 30 do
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
	local p = frame.point
	check(p[3] == anchor and math.abs(p[4] - x) < 0.01 and math.abs(p[5] - y) < 0.01,
		("at %s %s %s"):format(tostring(p[3]), tostring(p[4]), tostring(p[5])))
end

local tests = {}
local function test(name, f) tests[#tests + 1] = { name, f } end

test("every form shows its name, is the only sharp one and lights its bar", function()
	local W = Start()
	local cases = { { 5, "Bear", 2, "RAGE" }, { 1, "Cat", 3, "ENERGY" }, { 31, "Moonkin", 4, "ASTRAL" },
		{ 1, "Cat", 3, "ENERGY" }, { 35, "Moonkin", 4, "ASTRAL" }, { nil, "Human", 1, "MANA" },
		{ 3, "Travel", 5, "MANA" }, { 4, "Travel", 5, "MANA" }, { 27, "Travel", 5, "MANA" }, { 36, "Human", 1, "MANA" } }
	for i = 1, 10 do
		local c = cases[i]
		Shift(W, c[1])
		check(W.title.text == c[2], "name " .. tostring(W.title.text))
		check(math.abs(W.blurred.rotation - (c[3] - 1) * 2 * math.pi / 5) < 0.001, "wheel angle for " .. c[2])
		for j, portion in ipairs(W.sharp) do
			check(portion.shown == (j == c[3]), "sharp portion " .. j .. " in " .. c[2])
		end
		check(W.wheel.scripts.OnUpdate == nil, "animation still running")
		for key, row in pairs(W.rows) do
			if row.bar then check((row.bar.height == 18) == (key == c[4]), key .. " highlight in " .. c[2]) end
		end
	end
end)
test("name changes before the wheel turns", function()
	local W = Start()
	W.form = 31; W.fire("UPDATE_SHAPESHIFT_FORM")
	check(W.title.text == "Moonkin", "late name")
end)
test("secret values reach the bars", function()
	local W = Start()
	check(W.rows.RAGE.bar.value == 35 and W.rows.RAGE.value.text == "35", "rage")
	check(W.rows.HEALTH.value.text == "84%" and W.rows.MANA.value.text == "70%", "percent")
	W.power[3] = 12; W.fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
	check(W.rows.ENERGY.bar.value == 12, "energy event")
	W.power[1] = 20; W.ticks[1]()
	check(W.rows.RAGE.bar.value == 20, "resync")
	local dot = W.rows.COMBO.dots[3]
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
	At(W.wheel, "CENTER", 150, 25); At(W.bars, "CENTER", 200, 100)
	Drop(W, wheelMover, W.wheel, 780, 60)
	check(W.db.dock == "right", "docks near the edge"); At(W.wheel, "RIGHT", 0, 30)
	Drop(W, wheelMover, W.wheel, 100, -440)
	check(W.db.dock == "bottom", "bottom"); At(W.wheel, "BOTTOM", 50, 0)
	barsMover.scripts.OnMouseWheel(barsMover, 1)
	check(math.abs(W.db.barsScale - 1.05) < 1e-9 and W.db.wheelScale == 2, "scroll resizes one element")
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
test("bar size, spacing, names and shown bars", function()
	local W = Start()
	check(W.bars.height == 28 + 6 * 22 and W.bars.width == 56 + 130 + 48, "default size")
	W.set("spacing", 10); W.set("barWidth", 200); W.set("barHeight", 5)
	check(W.bars.height == 28 + 6 * 20 and W.rows.MANA.bar.width == 200, "size")
	W.set("namesShown", false); W.set("formShown", false); W.set("RAGE", false); W.set("COMBO", false)
	check(W.bars.height == 4 * 20 and W.bars.width == 200 + 48, "compact")
	check(not W.rows.RAGE.frame.shown and W.rows.ENERGY.frame.shown, "chosen bars")
	W.set("barsShown", false)
	check(not W.bars.shown and W.wheel.shown, "bars hidden alone")
end)
test("commands, reset and combat", function()
	local W = Start()
	W.cmd("move"); check(W.movers[1].shown, "move")
	W.cmd("lock"); check(not W.movers[1].shown, "lock")
	W.set("barsScale", 1.5); W.db.barsX = 77; W.cmd("float"); W.cmd("reset")
	check(W.db.barsScale == 1 and W.db.barsX == 0 and W.db.dock == "left", "reset")
	At(W.bars, "CENTER", 0, -200)
	W.cmd(""); check(W.opened == 7, "options")
	W.opened, W.combat = nil, true; W.cmd("options"); check(not W.opened, "options in combat")
	W.cmd("nonsense"); check(W.prints[#W.prints]:find("Commands"), "help")
end)
test("every texture exists", function()
	for _, side in ipairs({ "left", "right", "top", "bottom" }) do
		for _, n in ipairs({ "disc", "frame", "torn", "human", "bear", "cat", "moonkin", "travel" }) do
			assert(io.open("Shiftwheel/Media/" .. n .. "_" .. side .. ".tga")):close()
		end
	end
	assert(io.open("Shiftwheel/Media/dot.tga")):close()
end)
test("other classes load nothing", function()
	local W = Load("MAGE")
	check(next(W.events) == nil and next(W.edit) == nil and not W.env.ShiftwheelWheel, "loaded")
	W.env.Shiftwheel_OnAddonCompartmentClick()
end)

local failed = 0
for _, t in ipairs(tests) do
	local ok, err = pcall(t[2])
	print((ok and "ok    " or "FAIL  ") .. t[1] .. (ok and "" or ": " .. tostring(err)))
	if not ok then failed = failed + 1 end
end
print(("%d of %d passed"):format(#tests - failed, #tests))
os.exit(failed == 0 and 0 or 1)
