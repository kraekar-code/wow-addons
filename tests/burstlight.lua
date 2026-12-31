-- Runs Burstlight against a strict fake of the WoW API: lua5.1 tests/burstlight.lua
-- Widget methods that Blizzard does not document raise an error, and secret
-- values raise an error when they are compared, counted or joined.
local METHODS = dofile("tests/widget_methods.lua")
local COOLDOWN = { SetHideCountdownNumbers = true } -- Cooldown frames are not in that list
local function check(ok, msg) if not ok then error(msg, 2) end end
local NATURE, INC, CA, ECLIPSE = 205636, 102560, 194223, 1239669

local function Load(class, db)
	local env = setmetatable({}, { __index = _G })
	local W = { now = 100, timers = {}, events = {}, prints = {}, spec = 1, clocks = {},
		known = { [NATURE] = true, [INC] = true }, width = 1920, height = 1080,
		-- used: charges spent. gcd: only the global cooldown runs.
		spells = { [NATURE] = { max = 1, used = 0 }, [INC] = { max = 2, used = 0 }, [ECLIPSE] = { max = 2, used = 0 } } }
	local function Secret() return newproxy(false) end

	local function Widget(kind, parent)
		local o = { kind = kind, parent = parent, children = {}, scripts = {}, shown = true, alpha = 1 }
		if parent then parent.children[#parent.children + 1] = o end
		local impl = {}
		function impl.CreateTexture() return Widget("Texture", o) end
		function impl.CreateMaskTexture() return Widget("Mask") end
		function impl.CreateFontString() return Widget("FontString", o) end
		function impl.CreateAnimationGroup() local g = Widget("AnimationGroup"); o.groups = o.groups or {}; o.groups[#o.groups + 1] = g; return g end
		function impl.CreateAnimation() return Widget("Animation") end
		function impl.Play(s) s.playing = true; s.plays = (s.plays or 0) + 1 end
		function impl.Stop(s) s.playing = false end
		function impl.IsPlaying(s) return s.playing end
		function impl.SetShown(s, v) check(type(v) == "boolean", "SetShown wants a boolean"); s.shown = v end
		function impl.Show(s) s.shown = true end
		function impl.Hide(s) s.shown = false end
		function impl.IsShown(s) return s.shown end
		function impl.SetAlpha(s, v) s.alpha = v end
		function impl.SetPoint(s, ...) s.point = { ... } end
		function impl.SetSize(s, w, h) check(w > 0 and h > 0, "size"); s.width, s.height = w, h end
		function impl.GetWidth(s) return s.width end
		function impl.GetHeight(s) return s.height end
		function impl.SetTexture(s, v) s.texture = v end
		function impl.SetStatusBarTexture(s, v) s.texture = v end
		function impl.GetStatusBarTexture(s) s.fill = s.fill or Widget("Texture"); return s.fill end
		function impl.SetVertexColor(s, ...) s.color = { ... } end
		function impl.SetStatusBarColor(s, ...) s.color = { ... } end
		function impl.SetOrientation(s, v) s.orientation = v end
		function impl.SetTimerDuration(s, d, i, way) check(kind == "StatusBar" and d.isDuration and i == 0, "timer"); s.timer, s.way = d, way end
		function impl.SetText(s, v) s.text = v end
		function impl.SetValue(s, v) s.value = v end
		function impl.SetScript(s, n, f) s.scripts[n] = f end
		function impl.RegisterEvent(s, e) W.events[e] = s end
		function impl.RegisterUnitEvent(s, e, u) check(u == "player", "unit"); W.events[e] = s end
		function impl.UnregisterEvent(s, e) W.events[e] = nil end
		function impl.GetCenter() return 1500, 800 end
		function impl.GetEffectiveScale() return 1 end
		if kind == "Cooldown" then
			W.clocks[#W.clocks + 1] = o
			function impl.SetCooldownFromDurationObject(s, d) check(d.isDuration, "clock"); s.timer = d end
		end
		return setmetatable(o, { __index = function(_, k)
			if impl[k] then return impl[k] end
			if METHODS[k] or kind == "Cooldown" and COOLDOWN[k] then return function() end end
			if type(k) == "string" and k:find("^%u") then error("undocumented widget method " .. kind .. ":" .. k, 2) end
		end })
	end

	env.UIParent = Widget("UIParent")
	env.UIParent.GetWidth = function() return W.width end
	env.UIParent.GetHeight = function() return W.height end
	env.Minimap = Widget("Minimap"); env.Minimap.width = 200
	env.GetCursorPosition = function() return 1500, 700 end
	env.GameTooltip = setmetatable({}, { __index = function() return function() end end })
	env.CreateFrame = function(kind, name, parent, template) check(not template, "template"); local f = Widget(kind, parent); if name then env[name] = f end; return f end
	env.UnitClass = function() return class, class end
	env.UISpecialFrames, env.SlashCmdList = {}, {}
	env.Enum = { StatusBarInterpolation = { Immediate = 0 }, StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 } }
	env.issecretvalue = function(v) return type(v) == "userdata" end
	env.GetTime = function() return W.now end
	env.InCombatLockdown = function() return W.combat or false end
	env.print = function(s) W.prints[#W.prints + 1] = s end
	env.Settings = { RegisterCanvasLayoutCategory = function() return {} end, RegisterAddOnCategory = function() end }
	env.C_SpecializationInfo = { GetSpecialization = function() return W.spec end }
	env.C_SpellBook = { IsSpellKnown = function(id) return W.known[id] == true end }
	env.C_DurationUtil = { CreateDuration = function()
		return { isDuration = true, SetTimeFromStart = function(s, start, seconds) s.start, s.seconds = start, seconds end }
	end }
	-- As in combat: every time and the charges left are secret.
	env.C_Spell = {
		GetSpellCooldown = function(id)
			local s = W.spells[id]
			local empty = s.used >= s.max
			return { startTime = Secret(), duration = Secret(), isActive = empty or W.gcd == true, isOnGCD = not empty and W.gcd or nil }
		end,
		GetSpellCharges = function(id)
			local s = W.spells[id]
			if s.max > 1 then return { currentCharges = Secret(), maxCharges = s.max, isActive = s.used > 0 } end
		end,
		GetSpellCooldownDuration = function(id, ignoreGCD) check(ignoreGCD == true, "with the global cooldown"); return { isDuration = true, spell = id } end,
		GetSpellChargeDuration = function(id) return { isDuration = true, spell = id, charge = true } end,
	}
	env.C_Timer = {
		NewTimer = function(s, f) local t = { at = W.now + s, f = f }; function t:Cancel() W.timers[t] = nil end; W.timers[t] = true; return t end,
		After = function(s, f) W.timers[{ at = W.now + s, f = f }] = true end,
	}
	function W.wait(seconds)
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
	W.picker = {}
	env.ColorPickerFrame = { SetupColorPickerAndShow = function(_, info) W.picker.info = info end, GetColorRGB = function() return unpack(W.picker.rgb) end }

	env.BurstlightDB = db
	local ns = {}
	for line in io.lines("Burstlight/Burstlight.toc") do
		if line:find("%.lua%s*$") then
			local chunk = assert(loadfile("Burstlight/" .. line:gsub("%s+$", "")))
			setfenv(chunk, env)
			chunk("Burstlight", ns)
		end
	end
	W.env, W.ns = env, ns
	function W.fire(event, ...) local f = W.events[event]; if f then f.scripts.OnEvent(f, event, ...) end end
	return W
end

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
	W.fire("ADDON_LOADED", "Burstlight")
	W.fire("PLAYER_ENTERING_WORLD")
	W.spell, W.link = Up(W.ns.DrawSpell, "spells"), Up(W.ns.DrawBurst, "link")
	W.db, W.cmd = W.env.BurstlightDB, W.env.SlashCmdList.BURSTLIGHT
	function W.update() W.fire("SPELL_UPDATE_COOLDOWN"); W.wait(0) end
	function W.cast(id) W.spells[id].used = W.spells[id].used + 1; W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id); W.wait(0) end
	return W
end
-- What a piece shows: lit, filling, empty or none.
local function Look(W, key, i)
	local p = W.spell[key].pieces[i]
	if not p.track.shown then return "none" end
	return p.core.shown and "lit" or p.fill.shown and "filling" or "empty"
end
local function Looks(W)
	local t = {}
	for _, key in ipairs({ "nature", "inc", "ecl" }) do for i = 1, 2 do t[#t + 1] = Look(W, key, i) end end
	return table.concat(t, " ")
end
local function Pops(W, key, i) return W.spell[key].pieces[i].flash.groups[1].plays or 0 end
local function Find(frame, text, out)
	out = out or {}
	for _, child in ipairs(frame.children) do
		if child.text == text then out[#out + 1] = frame end
		Find(child, text, out)
	end
	return out
end

local tests = {}
local function test(name, f) tests[#tests + 1] = { name, f } end

test("charges are read without touching a secret value", function()
	local W = Start({ running = false })
	check(Looks(W) == "lit none lit lit lit lit", "all ready: " .. Looks(W))
	W.gcd = true; W.update(); check(Looks(W) == "lit none lit lit lit lit", "the global cooldown is not a cooldown")
	W.cast(NATURE); W.cast(INC); W.cast(ECLIPSE); W.cast(ECLIPSE)
	check(Looks(W) == "filling none lit filling filling empty", "spent: " .. Looks(W))
	local p = W.spell
	check(p.nature.pieces[1].fill.timer.spell == NATURE and p.nature.pieces[1].fill.way == 0, "cooldown time")
	check(p.inc.pieces[2].fill.timer.charge and p.ecl.pieces[1].fill.timer.charge, "charge time")
	check(#W.clocks == 3 and W.clocks[1].alpha == 0, "hidden clocks")
end)
test("a spell that comes back is animated, once, and only the piece that came back", function()
	local W = Start({ running = false })
	check(Pops(W, "nature", 1) == 0, "nothing at login")
	W.cast(INC); W.cast(INC); W.cast(NATURE); check(Pops(W, "inc", 1) == 0 and Pops(W, "nature", 1) == 0, "nothing when cast")
	W.spells[INC].used = 1
	for _, clock in ipairs(W.clocks) do if clock.timer and clock.timer.spell == INC then clock.scripts.OnCooldownDone(clock) end end
	W.wait(0)
	check(Look(W, "inc", 1) == "lit" and Pops(W, "inc", 1) == 1 and Pops(W, "inc", 2) == 0, "first charge")
	W.update(); W.update(); check(Pops(W, "inc", 1) == 1, "once")
	W.spells[INC].used = 0; W.update(); check(Pops(W, "inc", 1) == 1 and Pops(W, "inc", 2) == 1, "second charge")
	W.ns.Set("readyAnim", false); W.spells[NATURE].used = 0; W.update(); check(Look(W, "nature", 1) == "lit" and Pops(W, "nature", 1) == 0, "option off")
end)
test("the running spell drains, then shows its charges again", function()
	local W = Start()
	W.cast(NATURE); local s = W.spell.nature
	check(s.run.shown and s.runGlow.shown and not s.lit.shown and s.run.way == 1 and s.run.timer.seconds == 10, "treants")
	check(not s.pieces[1].fill.shown, "no recharge under it")
	W.wait(10); check(not s.run.shown and s.lit.shown and Look(W, "nature", 1) == "filling", "over")
	W.known[429215] = true; W.spells[NATURE].used = 0; W.cast(NATURE); check(s.run.timer.seconds == 14, "Bounteous Bloom")
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 1233272); W.wait(0); check(W.spell.ecl.run.shown, "Eclipse by its other name")
	W.cast(INC); check(W.spell.inc.run.timer.seconds == 20 and not W.spell.ecl.run.shown, "Incarnation replaces Eclipse")
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", newproxy(false)); W.wait(0)
	W.fire("PLAYER_DEAD"); W.wait(0); check(not W.spell.inc.run.shown and not s.run.shown, "death")
end)
test("the ring closes only when every shown spell is ready", function()
	local W = Start()
	local breath = W.spell.nature.pieces[1].glow.groups[2]
	check(W.link.shown and breath.playing, "ready")
	W.cast(ECLIPSE); check(not W.link.shown and not breath.playing, "Eclipse running")
	W.wait(15); check(W.link.shown, "one charge is enough")
	W.cast(NATURE); W.wait(10); check(not W.link.shown, "no treants")
	W.ns.Set("show_nature", false); check(W.link.shown and not W.spell.nature.frame.shown, "hidden spells do not count")
	W.ns.Set("layout", "frame"); check(not W.link.shown and breath.playing, "no ring in Frame")
	W.ns.Set("burstAnim", false); check(not breath.playing, "option off")
end)
test("the breathing and the white line are set separately", function()
	local W = Start()
	local breath, line = W.spell.nature.pieces[1].glow.groups[2], W.link.groups[1]
	W.ns.Set("burstAnim", false); check(W.link.shown and not line.playing and not breath.playing, "still line")
	W.ns.Set("ringOpacity", 0.3); check(W.link.alpha == 0.3, "opacity")
	W.ns.Set("burstAnim", true); check(breath.playing and line.playing, "both")
	W.ns.Set("burstRing", false); check(breath.playing and not W.link.shown and not line.playing, "breathing alone")
	W.ns.Set("burstAnim", false); check(not breath.playing and not W.link.shown, "neither")
	check(not Start({ version = 1, burstAnim = false }).db.burstRing, "0.1.0 with both off")
	check(Start({ version = 1, burstAnim = true }).db.burstRing, "0.1.0 with both on")
end)
test("talents: Celestial Alignment, one charge, no treants", function()
	local W = Start(nil, function(W) W.known = { [CA] = true }; W.spells[CA] = { max = 1, used = 0 } end)
	check(not W.spell.nature.frame.shown and Looks(W):find("lit none lit lit$"), Looks(W))
	check(W.spell.inc.pieces[1].core.texture:find("top_normal$"), "one whole arc")
	W.cast(CA); check(W.spell.inc.run.timer.seconds == 15, "15 s")
	W.known[INC] = true; W.fire("SPELLS_CHANGED"); W.wait(15)
	check(W.spell.inc.pieces[1].core.texture:find("top1_normal$") and Look(W, "inc", 2) == "lit" and Pops(W, "inc", 2) == 0, "two halves")
end)
test("Balance only, and only in combat if asked", function()
	local W = Start()
	local root = W.env.BurstlightFrame
	check(root.shown, "balance"); W.spec = 2; W.fire("PLAYER_SPECIALIZATION_CHANGED"); W.wait(0); check(not root.shown, "feral")
	W.cmd("burst"); check(root.shown, "preview anywhere"); W.wait(6); check(not root.shown, "preview over")
	W.spec = 1; W.fire("PLAYER_SPECIALIZATION_CHANGED"); W.wait(0); W.ns.Set("combatOnly", true); check(not root.shown, "out of combat")
	W.spells[NATURE].used = 1; W.fire("PLAYER_REGEN_DISABLED"); W.wait(0); check(root.shown and Look(W, "nature", 1) == "filling", "combat")
	W.fire("PLAYER_REGEN_ENABLED"); W.wait(0); check(not root.shown, "after")
	W.spells[NATURE].used = 0; W.fire("PLAYER_REGEN_DISABLED"); W.wait(0); check(Pops(W, "nature", 1) == 0, "no old news")
end)
-- Edges of a region, from the lower left corner of the screen.
local function Edges(W, r)
	local p = r.point
	local x, y = p[4], p[5]
	if p[3] == "CENTER" then x, y = x + W.width / 2, y + W.height / 2 end
	return x - r.width / 2, y - r.height / 2, x + r.width / 2, y + r.height / 2
end
test("the three layouts stay on the screen without overlap, at any size", function()
	local W = Start()
	for _, screen in ipairs({ { 1920, 1080 }, { 1365, 768 }, { 2560, 1080 } }) do
		W.width, W.height = screen[1], screen[2]; W.fire("DISPLAY_SIZE_CHANGED")
		for _, layout in ipairs({ "halo", "frame", "crown" }) do
			W.cmd(layout)
			local boxes = {}
			for _, key in ipairs({ "nature", "inc", "ecl" }) do for i = 1, key == "nature" and 1 or 2 do
				local b = { Edges(W, W.spell[key].pieces[i].core) }
				check(b[1] > -0.01 and b[2] > -0.01 and b[3] < W.width + 0.01 and b[4] < W.height + 0.01, layout .. " off screen " .. key)
				if layout ~= "halo" then
					check(b[4] <= W.height - 16 + 0.01, "room for the mega bar")
					for _, o in ipairs(boxes) do check(b[1] >= o[3] or o[1] >= b[3] or b[2] >= o[4] or o[2] >= b[4], layout .. " overlap " .. key) end
				end
				boxes[#boxes + 1] = b
			end end
		end
	end
	local fill = W.spell.ecl.pieces[1].fill
	W.cmd("frame"); check(fill.orientation == "VERTICAL" and W.spell.inc.run.orientation == "HORIZONTAL", "directions")
	local low, high = { Edges(W, W.spell.ecl.pieces[1].core) }, { Edges(W, W.spell.ecl.pieces[2].core) }
	check(low[4] < high[2], "the first charge is the lower one")
end)
test("size, opacity and palettes", function()
	local W = Start()
	local core = W.spell.nature.pieces[1].core
	local width = core.width
	W.ns.Set("haloScale", 1.5); check(math.abs(core.width - width * 1.5) < 0.01, "size")
	W.ns.Set("haloWidth", "bold"); check(core.texture:find("left_bold$"), "thickness")
	W.ns.Set("opacity", 0.5); check(W.env.BurstlightFrame.alpha == 0.5, "opacity")
	W.ns.Set("glow", 0); check(W.spell.nature.pieces[1].glow.alpha == 0, "glow")
	W.ns.Set("palette", "ember"); check(math.abs(core.color[2] - 0xdc / 255) < 0.001, "ember")
	W.cmd("options")
	local window = W.env.BurstlightOptions
	for _, name in ipairs({ "Nature", "Moonlight", "Neon", "Contrast", "Custom" }) do local b = Find(window, name)[1]; b.scripts.OnClick(b); check(W.db.palette == name:lower(), name) end
	-- Choosing a color.
	W.ns.Set("palette", "ember")
	local swatch; for _, c in ipairs(window.children) do if c.width == 36 then swatch = swatch or c end end
	swatch.scripts.OnClick(swatch)
	W.picker.rgb = { 1, 0xdc / 255, 0x3a / 255 }; W.picker.info.swatchFunc(); check(W.db.palette == "ember", "opening changes nothing")
	W.picker.rgb = { 1, 0, 0.5 }; W.picker.info.swatchFunc()
	check(W.db.palette == "custom" and W.db.custom_nature == "ff0080" and W.db.custom_ecl == "ff3048" and core.color[2] == 0, "own color")
	W.picker.info.cancelFunc(); check(W.db.palette == "ember" and W.db.custom_nature == "ffdc3a", "cancel")
end)
test("the options window works in combat", function()
	local W = Start(); W.combat = true
	W.cmd(""); local window = W.env.BurstlightOptions
	local function Click(text) local b = Find(window, text)[1]; check(b, "no " .. text); b.scripts.OnClick(b) end
	Click("Frame"); check(W.db.layout == "frame", "layout")
	Click("Eclipse"); check(not W.db.show_ecl and not W.spell.ecl.frame.shown, "hide a spell")
	Click("Comes back"); check(Look(W, "nature", 1) == "filling", "preview"); W.wait(3); check(Pops(W, "nature", 1) == 1 and Pops(W, "inc", 1) == 1, "each comes back"); W.wait(7)
	check(Look(W, "nature", 1) == "lit", "back to the real state")
	for _, kind in ipairs({ "Recharging", "Running", "Burst ready" }) do Click(kind) end
	local shown = 0
	for _, name in ipairs({ "Size", "Distance from the top" }) do
		for _, row in ipairs(Find(window, name)) do if row.parent.shown then shown = shown + 1 end end
	end
	check(shown == 1, "only the settings of this layout: " .. shown)
	Click("Reset everything"); check(W.db.layout == "frame", "asks first"); Click("Click again to reset"); check(W.db.layout == "halo" and W.db.show_ecl, "reset")
	Click("Close"); check(not window.shown, "close"); W.cmd("status"); W.cmd("what"); check(W.prints[#W.prints]:find("Commands"), "help")
	local button = W.env.BurstlightMinimapButton
	button.scripts.OnClick(button); check(window.shown, "minimap"); button.scripts.OnDragStart(button); button.scripts.OnUpdate(button); check(W.db.minimapAngle == -90, "slides")
end)
test("saved settings stay, new ones get their default", function()
	local W = Start({ layout = "crown", opacity = 0.6 })
	check(W.db.layout == "crown" and W.db.opacity == 0.6 and W.db.palette == "nature", "kept")
end)
test("every texture exists", function()
	local W = Start()
	for _, name in ipairs({ "icon", "link", "fade_left", "fade_right", "fade_top" }) do assert(io.open("Burstlight/Media/" .. name .. ".tga")):close() end
	for name in pairs(W.ns.SHAPES) do assert(io.open("Burstlight/Media/" .. name .. ".tga")):close() end
end)
test("other classes load nothing", function()
	local W = Load("MAGE")
	check(next(W.events) == nil and not W.env.BurstlightFrame, "loaded"); W.env.Burstlight_OnAddonCompartmentClick()
end)

local failed = 0
for _, t in ipairs(tests) do
	local ok, err = pcall(t[2])
	print((ok and "ok    " or "FAIL  ") .. t[1] .. (ok and "" or ": " .. tostring(err)))
	if not ok then failed = failed + 1 end
end
print(("%d of %d passed"):format(#tests - failed, #tests))
os.exit(failed == 0 and 0 or 1)
