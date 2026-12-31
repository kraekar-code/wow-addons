-- Tests of the burst lights, run by tests/run.lua with its fake of the WoW API.
return function(T)
local check, test, Up, Find = T.check, T.test, T.Up, T.Find
local NATURE, INC, CA, ECLIPSE = 205636, 102560, 194223, 1239669

local function Start(db, setup)
	local W = T.Start(db, function(W)
		W.specIndex = 1
		if setup then setup(W) end
	end)
	W.spell, W.link = Up(W.ns.DrawLight, "spells"), Up(W.ns.DrawLightsReady, "link")
	function W.update() W.fire("SPELL_UPDATE_COOLDOWN"); W.wait(0) end
	function W.cast(id) W.spells[id].used = W.spells[id].used + 1; W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id); W.wait(0) end
	return W
end
local function On(progress) return progress.duration ~= nil and (progress.bar.shown or progress.ring.shown) end
-- What a piece shows: lit, filling, empty or none.
local function Look(W, key, i)
	local p = W.spell[key].pieces[i]
	if not p.track.shown then return "none" end
	return p.core.shown and "lit" or On(p.fill) and "filling" or "empty"
end
local function Looks(W)
	local t = {}
	for _, key in ipairs({ "nature", "inc", "ecl" }) do for i = 1, 2 do t[#t + 1] = Look(W, key, i) end end
	return table.concat(t, " ")
end
local function Pops(W, key, i) return W.spell[key].pieces[i].flash.groups[1].plays or 0 end
test("charges are read without touching a secret value", function()
	local W = Start({ lightsRunning = false })
	check(Looks(W) == "lit none lit lit lit lit", "all ready: " .. Looks(W))
	W.gcd = true; W.update(); check(Looks(W) == "lit none lit lit lit lit", "the global cooldown is not a cooldown")
	W.cast(NATURE); W.cast(INC); W.cast(ECLIPSE); W.cast(ECLIPSE)
	check(Looks(W) == "filling none lit filling filling empty", "spent: " .. Looks(W))
	local p = W.spell
	check(p.nature.pieces[1].fill.duration.spell == NATURE and not p.nature.pieces[1].fill.drain, "cooldown time")
	check(p.inc.pieces[2].fill.duration.charge and p.ecl.pieces[1].fill.duration.charge, "charge time")
	check(#W.clocks == 3 and W.clocks[1].alpha == 0, "hidden clocks")
end)
test("a spell that comes back is animated, once, and only the piece that came back", function()
	local W = Start({ lightsRunning = false })
	check(Pops(W, "nature", 1) == 0, "nothing at login")
	W.cast(INC); W.cast(INC); W.cast(NATURE); check(Pops(W, "inc", 1) == 0 and Pops(W, "nature", 1) == 0, "nothing when cast")
	W.spells[INC].used = 1
	for _, clock in ipairs(W.clocks) do if clock.timer and clock.timer.spell == INC then clock.scripts.OnCooldownDone(clock) end end
	W.wait(0)
	check(Look(W, "inc", 1) == "lit" and Pops(W, "inc", 1) == 1 and Pops(W, "inc", 2) == 0, "first charge")
	W.update(); W.update(); check(Pops(W, "inc", 1) == 1, "once")
	W.spells[INC].used = 0; W.update(); check(Pops(W, "inc", 1) == 1 and Pops(W, "inc", 2) == 1, "second charge")
	W.ns.Set("lightsReadyAnim", false); W.spells[NATURE].used = 0; W.update(); check(Look(W, "nature", 1) == "lit" and Pops(W, "nature", 1) == 0, "option off")
end)
test("the running spell drains, then shows its charges again", function()
	local W = Start()
	W.cast(NATURE); local s = W.spell.nature
	check(On(s.run) and On(s.runGlow) and not s.lit.shown and s.run.drain and s.run.duration.seconds == 10, "treants")
	check(not On(s.pieces[1].fill), "no recharge under it")
	W.wait(10); check(not On(s.run) and s.lit.shown and Look(W, "nature", 1) == "filling", "over")
	W.known[429215] = true; W.spells[NATURE].used = 0; W.cast(NATURE); check(s.run.duration.seconds == 14, "Bounteous Bloom")
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 1233272); W.wait(0); check(On(W.spell.ecl.run), "Eclipse by its other name")
	W.cast(INC); check(W.spell.inc.run.duration.seconds == 20 and not On(W.spell.ecl.run), "Incarnation replaces Eclipse")
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", newproxy(false)); W.wait(0)
	W.fire("PLAYER_DEAD"); W.wait(0); check(not On(W.spell.inc.run) and not On(s.run), "death")
end)
-- Where the edge of an arc is, in degrees, and whether it shows what is before or after it.
local function Edge(progress)
	check(progress.picture.mask == progress.mask, "masked")
	return math.deg(progress.mask.rotation)
end
local function Near(a, b) return math.abs(a - b) < 0.7 end
test("in Halo the progress follows the curve in one piece, with secret times", function()
	local W = Start({ lightsRunning = false })
	local driver
	for _, f in ipairs(W.env.ShiftwheelLights.children) do if f.scripts.OnUpdate then driver = f end end
	local function At(part) W.elapsed = part; driver.scripts.OnUpdate(driver, 0.1) end
	check(not driver.shown, "nothing to follow, nothing runs")
	W.cast(NATURE); W.cast(ECLIPSE); W.cast(INC); check(driver.shown, "it runs")
	local left, right, top = W.spell.nature.pieces[1].fill, W.spell.ecl.pieces[2].fill, W.spell.inc.pieces[2].fill
	check(left.ring.shown and not left.bar.shown, "an arc")
	-- The mask shows 180 degrees clockwise from its angle. Left and top fill clockwise, so theirs is turned around.
	At(0); check(Near(Edge(left), 217 + 180) and Near(Edge(right), 2.5) and Near(Edge(top), 87.5 + 180), "empty")
	At(0.5); check(Near(Edge(left), 180 + 180) and Near(Edge(right), 19.75), "half")
	At(1); check(Near(Edge(left), 143 + 180) and Near(Edge(right), 37) and Near(Edge(top), 53 + 180), "full")
	W.ns.Set("lightsHaloX", 50); check(left.mask.point[4] == 50 and left.mask.width > 2.4 * 0.31 * 900, "the mask is around the ring")
	W.cmd("frame"); check(not driver.shown and left.bar.shown and left.bar.timer and not left.ring.shown, "straight bars in Frame")
	W.cmd("halo"); check(driver.shown and left.ring.shown and not left.bar.shown, "back to Halo")
	for _, spell in pairs(W.spells) do spell.used = 0 end
	W.update(); check(not driver.shown, "all ready, it stops")
	W.ns.Set("lightsRunning", true); W.cast(NATURE); W.wait(2.5); driver.scripts.OnUpdate(driver, 0.1)
	local run = W.spell.nature
	check(Near(Edge(run.run), 180 + 217 - 74 * 0.75) and Edge(run.run) == Edge(run.runGlow), "a running spell drains back, with its glow")
	W.ns.Set("lightsShow_nature", false); check(not driver.shown, "hidden spell")
end)
test("Edit Mode moves and resizes the burst lights", function()
	local W = Start({ lightsCombatOnly = true, lightsHaloSize = 0.2 })
	local mover, root = W.movers[3], W.env.ShiftwheelLights
	local box = mover.parent
	local core = W.spell.nature.pieces[1].core
	check(not mover.shown and not root.shown, "hidden in play")
	W.specIndex = 2; W.edit["EditMode.Enter"]()
	check(mover.shown and root.shown and Looks(W) == "lit none lit lit lit lit", "shown in every specialization")
	local x = core.point[4]
	mover.scripts.OnDragStart(mover); box.center = { 850, 330.4 }; mover.scripts.OnUpdate(mover)
	check(W.db.lightsHaloY == -120 and core.point[4] == x + 50, "it follows the mouse")
	box.center = { 900, 300 }; mover.scripts.OnDragStop(mover)
	check(not mover.scripts.OnUpdate and W.db.lightsHaloX == 100 and box.point[4] == 100 and box.point[5] == -150, "dropped")
	mover.scripts.OnMouseWheel(mover, -1); check(W.db.lightsHaloSize == 0.15, "smaller"); mover.scripts.OnMouseWheel(mover, -1); check(W.db.lightsHaloSize == 0.15, "smallest")
	W.cmd("crown")
	local y = box.point[5]
	check(box.point[4] == 0 and y == 450 - 13 - 18 / 2 - 3, "on the band " .. y)
	mover.scripts.OnDragStart(mover); box.center = { 990, 450 + y - 60 }; mover.scripts.OnDragStop(mover)
	check(W.db.lightsGap == 63 and box.point[4] == 0 and W.db.lightsHaloX == 100, "the band only goes down")
	mover.scripts.OnMouseWheel(mover, 1); check(W.db.lightsCrownSize == 19, "thicker")
	W.ns.Set("lights", "off"); check(not mover.shown and not root.shown and W.movers[1].shown, "off"); W.ns.Set("lights", "halo"); check(mover.shown, "on again")
	W.edit["EditMode.Exit"](); check(not mover.shown and not root.shown, "hidden again")
end)
test("the ring closes only when every shown spell is ready", function()
	local W = Start()
	local breath = W.spell.nature.pieces[1].glow.groups[2]
	check(W.link.shown and breath.playing, "ready")
	W.cast(ECLIPSE); check(not W.link.shown and not breath.playing, "Eclipse running")
	W.wait(15); check(W.link.shown, "one charge is enough")
	W.cast(NATURE); W.wait(10); check(not W.link.shown, "no treants")
	W.ns.Set("lightsShow_nature", false); check(W.link.shown and not W.spell.nature.frame.shown, "hidden spells do not count")
	W.ns.Set("lights", "frame"); check(not W.link.shown and breath.playing, "no ring in Frame")
	W.ns.Set("lightsBreathe", false); check(not breath.playing, "option off")
end)
test("the breathing and the white line are set separately", function()
	local W = Start()
	local breath, line = W.spell.nature.pieces[1].glow.groups[2], W.link.groups[1]
	W.ns.Set("lightsBreathe", false); check(W.link.shown and not line.playing and not breath.playing, "still line")
	W.ns.Set("lightsLineOpacity", 0.3); check(W.link.alpha == 0.3, "opacity")
	W.ns.Set("lightsBreathe", true); check(breath.playing and line.playing, "both")
	W.ns.Set("lightsLine", false); check(breath.playing and not W.link.shown and not line.playing, "breathing alone")
	W.ns.Set("lightsBreathe", false); check(not breath.playing and not W.link.shown, "neither")
end)
test("talents: Celestial Alignment, one charge, no treants", function()
	local W = Start(nil, function(W) W.known = { [CA] = true }; W.spells[CA] = { max = 1, used = 0 } end)
	check(not W.spell.nature.frame.shown and Looks(W):find("lit none lit lit$"), Looks(W))
	check(W.spell.inc.pieces[1].core.texture:find("top_normal$"), "one whole arc")
	W.cast(CA); check(W.spell.inc.run.duration.seconds == 15, "15 s")
	W.known[INC] = true; W.fire("SPELLS_CHANGED"); W.wait(15)
	check(W.spell.inc.pieces[1].core.texture:find("top1_normal$") and Look(W, "inc", 2) == "lit" and Pops(W, "inc", 2) == 0, "two halves")
end)
test("Balance only, and only in combat if asked", function()
	local W = Start()
	local root = W.env.ShiftwheelLights
	check(root.shown, "balance"); W.specIndex = 2; W.fire("PLAYER_SPECIALIZATION_CHANGED"); W.wait(0); check(not root.shown, "feral")
	W.ns.PreviewLights("burst"); check(root.shown, "preview anywhere"); W.wait(6); check(not root.shown, "preview over")
	W.specIndex = 1; W.fire("PLAYER_SPECIALIZATION_CHANGED"); W.wait(0); W.ns.Set("lightsCombatOnly", true); check(not root.shown, "out of combat")
	W.spells[NATURE].used = 1; W.fire("PLAYER_REGEN_DISABLED"); W.wait(0); check(root.shown and Look(W, "nature", 1) == "filling", "combat")
	W.fire("PLAYER_REGEN_ENABLED"); W.wait(0); check(not root.shown, "after")
	W.spells[NATURE].used = 0; W.fire("PLAYER_REGEN_DISABLED"); W.wait(0); check(Pops(W, "nature", 1) == 0, "no old news")
end)
-- Edges of a region, from the lower left corner of the screen.
local function Edges(W, r)
	local p = r.point
	local x, y = p[4], p[5]
	if p[3] == "CENTER" then x, y = x + W.env.UIParent.width / 2, y + W.env.UIParent.height / 2 end
	return x - r.width / 2, y - r.height / 2, x + r.width / 2, y + r.height / 2
end
test("the three layouts stay on the screen without overlap, at any size", function()
	local W = Start()
	for _, screen in ipairs({ { 1920, 1080 }, { 1365, 768 }, { 2560, 1080 } }) do
		W.env.UIParent.width, W.env.UIParent.height = screen[1], screen[2]; W.fire("DISPLAY_SIZE_CHANGED")
		for _, layout in ipairs({ "halo", "frame", "crown" }) do
			W.cmd(layout)
			local boxes = {}
			for _, key in ipairs({ "nature", "inc", "ecl" }) do for i = 1, key == "nature" and 1 or 2 do
				local b = { Edges(W, W.spell[key].pieces[i].core) }
				check(b[1] > -0.01 and b[2] > -0.01 and b[3] < W.env.UIParent.width + 0.01 and b[4] < W.env.UIParent.height + 0.01, layout .. " off screen " .. key)
				if layout ~= "halo" then
					check(b[4] <= W.env.UIParent.height - 16 + 0.01, "room for the mega bar")
					for _, o in ipairs(boxes) do check(b[1] >= o[3] or o[1] >= b[3] or b[2] >= o[4] or o[2] >= b[4], layout .. " overlap " .. key) end
				end
				boxes[#boxes + 1] = b
			end end
		end
	end
	local fill = W.spell.ecl.pieces[1].fill
	W.cmd("frame"); check(fill.bar.orientation == "VERTICAL" and W.spell.inc.run.bar.orientation == "HORIZONTAL", "directions")
	local low, high = { Edges(W, W.spell.ecl.pieces[1].core) }, { Edges(W, W.spell.ecl.pieces[2].core) }
	check(low[4] < high[2], "the first charge is the lower one")
end)
test("size, opacity and palettes", function()
	local W = Start()
	local core = W.spell.nature.pieces[1].core
	local width = core.width
	W.ns.Set("lightsHaloSize", 1.5); check(math.abs(core.width - width * 1.5) < 0.01, "size")
	W.ns.Set("lightsHaloSize", 0.15); check(math.abs(core.height - 900 * 0.31 * 0.15 * 1.2343) < 0.1, "as small as the character")
	W.ns.Set("lightsHaloWidth", "heavy"); check(core.texture:find("left_heavy$"), "thick when small")
	W.ns.Set("lightsHaloWidth", "bold"); check(core.texture:find("left_bold$"), "thickness")
	W.ns.Set("lightsOpacity", 0.5); check(W.env.ShiftwheelLights.alpha == 0.5, "opacity")
	W.ns.Set("lightsGlow", 0); check(W.spell.nature.pieces[1].glow.alpha == 0, "glow")
	W.ns.Set("lightsPalette", "ember"); check(math.abs(core.color[2] - 0xdc / 255) < 0.001, "ember")
	W.cmd("options")
	local window = W.env.ShiftwheelOptions
	for _, name in ipairs({ "Nature", "Moonlight", "Neon", "Contrast", "Custom" }) do local found = Find(window, name); local b = found[#found]; b.scripts.OnClick(b); check(W.db.lightsPalette == name:lower(), name) end
	-- Choosing a color.
	W.ns.Set("lightsPalette", "ember")
	local swatch
	local function Search(frame) for _, c in ipairs(frame.children) do if c.width == 36 then swatch = swatch or c end; Search(c) end end
	Search(window)
	swatch.scripts.OnClick(swatch)
	W.picker.rgb = { 1, 0xdc / 255, 0x3a / 255 }; W.picker.info.swatchFunc(); check(W.db.lightsPalette == "ember", "opening changes nothing")
	W.picker.rgb = { 1, 0, 0.5 }; W.picker.info.swatchFunc()
	check(W.db.lightsPalette == "custom" and W.db.lightsColor_nature == "ff0080" and W.db.lightsColor_ecl == "ff3048" and core.color[2] == 0, "own color")
	W.picker.info.cancelFunc(); check(W.db.lightsPalette == "ember" and W.db.lightsColor_nature == "ffdc3a", "cancel")
end)
test("the options window works in combat", function()
	local W = Start(); W.combat = true
	W.cmd(""); local window = W.env.ShiftwheelOptions
	local function Click(text) local found = Find(window, text); local b = found[#found]; check(b, "no " .. text); b.scripts.OnClick(b) end
	Click("Frame"); check(W.db.lights == "frame", "layout")
	Click("Eclipse"); check(not W.db.lightsShow_ecl and not W.spell.ecl.frame.shown, "hide a spell")
	Click("Comes back"); check(Look(W, "nature", 1) == "filling", "preview"); W.wait(3); check(Pops(W, "nature", 1) == 1 and Pops(W, "inc", 1) == 1, "each comes back"); W.wait(7)
	check(Look(W, "nature", 1) == "lit", "back to the real state")
	for _, kind in ipairs({ "Recharging", "Running", "Burst ready" }) do Click(kind) end
	local function Visible(name)
		local n = 0
		for _, f in ipairs(Find(window, name)) do
			local shown = true
			while f do shown, f = shown and f.shown, f.parent end
			if shown then n = n + 1 end
		end
		return n
	end
	local tab = Find(window, "Burst lights")[1]; tab.scripts.OnClick(tab)
	check(Visible("Space below the mega bar") == 1 and Visible("Left and right") == 0, "only the settings of this layout")
	local off = Find(window, "Off")[2]; off.scripts.OnClick(off); check(not W.env.ShiftwheelLights.shown, "off"); W.ns.PreviewLights("burst"); check(not W.env.ShiftwheelLights.shown, "off stays off")
	W.cmd("status"); W.cmd("reset"); check(W.db.lights == "halo" and W.db.lightsShow_ecl, "reset")
end)
test("Frame and Crown sit under the mega bar, whatever its size", function()
	local W = Start()
	W.cmd("crown")
	local core = W.spell.nature.pieces[1].core
	local function Top() local _, _, _, top = Edges(W, core); return 900 - top end
	check(Top() == 16, "light " .. Top())
	W.ns.Set("mega", "band"); check(Top() == 24 + 2 + 3, "band"); W.ns.Set("megaHeight", 40); check(Top() == 45, "taller")
	W.ns.Set("mega", "off"); check(Top() == 3, "off")
end)
test("players of 0.9.2 keep every setting, the lights only add to them", function()
	local old = { version = 5, dock = "right", wheelScale = 1.4, mega = "band", megaHeight = 30, barWidth = 180, order1 = "MANA", order2 = "HEALTH",
		RAGE = false, minimapAngle = 12, perSpec = true, spec = 1, specs = { { barWidth = 180, RAGE = false }, { barWidth = 99 }, {}, {} } }
	local before = {}
	for key, value in pairs(old) do before[key] = value end
	local W = Start(old)
	for key, value in pairs(before) do check(W.db[key] == value, key) end
	check(W.db.lights == "halo" and W.db.specs[2].barWidth == 99, "added")
	for _, spec in ipairs(W.db.specs) do for key in pairs(spec) do check(not key:find("^lights"), "the lights are not saved per specialization") end end
end)
test("the options have two tabs", function()
	local W = Start(); W.cmd("options")
	local window = W.env.ShiftwheelOptions
	local wheel, page = Find(window, "Wheel size")[1].parent, Find(window, "Overall opacity")[1].parent
	check(wheel.shown and not page.shown, "wheel first")
	local tab = Find(window, "Burst lights")[1]; tab.scripts.OnClick(tab); check(page.shown and not wheel.shown, "lights")
end)
test("every texture of the lights exists", function()
	local W = Start()
	for _, name in ipairs({ "link", "fade_left", "fade_right", "fade_top" }) do assert(io.open("Shiftwheel/Media/Lights/" .. name .. ".tga")):close() end
	for name in pairs(W.ns.SHAPES) do assert(io.open("Shiftwheel/Media/Lights/" .. name .. ".tga")):close() end
end)
end
