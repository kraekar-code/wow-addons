-- Runs Shiftwheel against a strict fake of the WoW API: lua5.1 tests/run.lua
-- Widget methods that Blizzard does not document raise an error, and secret
-- values raise an error on arithmetic, ordering or concatenation.
local METHODS = dofile("tests/widget_methods.lua")
local function check(ok, msg) if not ok then error(msg, 2) end end

local function Load(class, locale, db)
	local env = setmetatable({}, { __index = _G })
	env._G = env
	local W = { form = nil, spec = "balance", secret = true, prints = {}, events = {}, ticks = {} }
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
		function impl.SetText(s, v) s.text = v end
		function impl.SetFormattedText(s, f, v) s.text = f:format(W.reveal(v)) end
		function impl.SetValue(s, v) check(v ~= nil, "nil value"); s.value = W.reveal(v) end
		function impl.SetMinMaxValues(s, a, b) s.min, s.max = W.reveal(a), W.reveal(b) end
		function impl.SetTexture(s, v) s.texture = v end
		function impl.SetRotation(s, v) s.rotation = v end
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
	env.CreateFrame = function(kind, name) local f = Widget(kind); if name then env[name] = f end; return f end
	env.UnitClass = function() return class, class end
	env.GetLocale = function() return locale end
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
	function S.RegisterVerticalLayoutCategory() return { GetID = function() return 7 end } end
	function S.RegisterAddOnSetting(_, _, key, tbl, kind, _, default)
		check(type(tbl[key]) == kind and type(default) == kind, "setting type")
		local s = {}
		function s:SetValueChangedCallback(f) self.cb = f end
		function s:SetValue(v) if tbl[key] ~= v then tbl[key] = v; self.cb(self, v) end end
		return s
	end
	S.CreateCheckbox, S.CreateSlider, S.RegisterAddOnCategory = function() end, function() end, function() end
	function S.CreateSliderOptions() return { SetLabelFormatter = function() end } end
	function S.OpenToCategory(id) W.opened = id end

	env.ShiftwheelDB = db
	local ns = {}
	for _, file in ipairs({ "Locale", "Shiftwheel", "Options" }) do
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
local function Start(...)
	local W = Load(...)
	W.fire("ADDON_LOADED", "Shiftwheel")
	W.fire("PLAYER_ENTERING_WORLD")
	local h = Up(W.ns.frame.scripts.OnEvent, "handlers")
	local update = Up(h.PLAYER_ENTERING_WORLD, "UpdateForm")
	W.name = Up(update, "formName")
	W.rows = Up(h.UNIT_POWER_FREQUENT, "rowByToken")
	local spin = Up(update, "SpinTo")
	W.wheel = Up(spin, "wheel")
	W.draw = Up(Up(spin, "Spin"), "DrawWheel")
	W.sharp, W.blurred = Up(W.draw, "sharp"), Up(W.draw, "blurred")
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

local tests = {}
local function test(name, f) tests[#tests + 1] = { name, f } end

test("every form shows its name, is the only sharp one and lights its bar", function()
	local W = Start("DRUID", "frFR")
	local cases = { { 5, "Bear", 2, "RAGE" }, { 1, "Cat", 3, "ENERGY" }, { 31, "Moonkin", 4, "LUNAR_POWER" },
		{ 1, "Cat", 3, "ENERGY" }, { 35, "Moonkin", 4, "LUNAR_POWER" }, { nil, "Human", 1, "MANA" },
		{ 3, "Travel", 5, "MANA" }, { 4, "Travel", 5, "MANA" }, { 27, "Travel", 5, "MANA" }, { 36, "Human", 1, "MANA" } }
	for i = 1, 10 do
		local c = cases[i]
		Shift(W, c[1])
		check(W.name.text == c[2], "name " .. tostring(W.name.text))
		local angle = (c[3] - 1) * 2 * math.pi / 5
		check(math.abs(W.blurred.rotation - angle) < 0.001, "wheel angle for " .. c[2])
		for i, portion in ipairs(W.sharp) do
			check(portion.shown == (i == c[3]), "sharp portion " .. i .. " in " .. c[2])
		end
		check(W.sharp[c[3]].alpha > 0.999, "not fully sharp")
		check(W.wheel.scripts.OnUpdate == nil, "animation still running")
		for token, row in pairs(W.rows) do
			if row.bar then check((row.bar.height == 18) == (token == c[4]), token .. " highlight in " .. c[2]) end
		end
	end
end)
test("name and color change before the wheel turns", function()
	local W = Start("DRUID", "enUS")
	W.form = 31; W.fire("UPDATE_SHAPESHIFT_FORM")
	check(W.name.text == "Moonkin", "late name")
end)
test("secret values reach the bars without being read", function()
	local W = Start("DRUID", "enUS")
	check(W.rows.RAGE.bar.value == 35 and W.rows.RAGE.value.text == "35", "rage")
	check(W.rows.HEALTH.value.text == "84%" and W.rows.MANA.value.text == "70%", "percent")
	W.power[3] = 12; W.fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
	check(W.rows.ENERGY.bar.value == 12, "energy event")
	W.power[1] = 20; W.ticks[1]()
	check(W.rows.RAGE.bar.value == 20, "resync")
	check(W.rows.COMBO_POINTS.dots[3].value == 3 and W.rows.COMBO_POINTS.dots[3].max == 3, "combo")
end)
test("works with plain values", function()
	local W = Start("DRUID", "enUS"); W.secret = false; Shift(W, 1)
	check(W.rows.ENERGY.bar.value == 90, "energy")
end)
test("astral power is hidden outside Balance", function()
	local W = Start("DRUID", "enUS")
	check(W.rows.LUNAR_POWER.frame.shown, "should show")
	W.spec = "feral"; W.fire("PLAYER_SPECIALIZATION_CHANGED")
	check(not W.rows.LUNAR_POWER.frame.shown, "should hide")
end)
test("the wheel can sit on the right, mirrored", function()
	local W = Start("DRUID", "enUS")
	local cmd = W.env.SlashCmdList.SHIFTWHEEL
	Shift(W, 5)
	check(W.wheel.point[1] == "LEFT" and W.sharp[2].texture:find("bear_left$"), "left")
	cmd("right")
	check(W.env.ShiftwheelDB.right and W.wheel.point[1] == "RIGHT", "right")
	check(W.sharp[2].texture:find("bear_right$") and W.blurred.rotation < 0, "mirrored art")
	cmd("left"); check(W.wheel.point[1] == "LEFT" and W.blurred.rotation > 0, "back to left")
end)
test("every texture exists", function()
	for _, side in ipairs({ "left", "right" }) do
		for _, n in ipairs({ "disc", "frame", "human", "bear", "cat", "moonkin", "travel" }) do
			assert(io.open("Shiftwheel/Media/" .. n .. "_" .. side .. ".tga")):close()
		end
	end
	assert(io.open("Shiftwheel/Media/dot.tga")):close()
end)
test("drag, lock, scale and reset", function()
	local W = Start("DRUID", "enUS", { scale = 2 })
	local f, db, cmd = W.ns.frame, W.env.ShiftwheelDB, W.env.SlashCmdList.SHIFTWHEEL
	check(f.mouse, "unlocked at first")
	f.center = { 500, 300 }; f.scripts.OnDragStop(f)
	check(db.x == 200 and db.y == 150 and f.point[4] == 100 and f.point[5] == 75, "saved position")
	cmd("lock"); check(db.locked and not f.mouse, "lock")
	cmd("scale 1.5"); check(f.scale == 1.5, "scale")
	cmd("scale 9"); check(f.scale == 1.5, "bad scale")
	cmd("reset"); check(f.scale == 1 and db.x == 0 and db.y == -180, "reset")
	cmd(""); check(W.opened == 7, "options")
	W.opened, W.combat = nil, true; cmd("options"); check(not W.opened, "options in combat")
end)
test("other classes load nothing", function()
	local W = Load("MAGE", "enUS")
	check(next(W.events) == nil and not W.env.ShiftwheelFrame, "loaded")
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
