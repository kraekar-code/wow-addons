-- Tests of the range marks, run by tests/run.lua with its fake of the WoW API.
return function(T)
local check, test, Up, Find = T.check, T.test, T.Up, T.Find
local function Start(db)
	local W = T.Start(db)
	local plates = Up(W.ns.OnPlateAdded, "plates")
	function W.mark(unit) return plates[unit] end
	function W.shown(unit) return plates[unit] ~= nil and plates[unit].shown end
	function W.tick() for _, f in ipairs({ unpack(W.ticks) }) do f() end end
	W.idle = #W.ticks
	function W.running() return #W.ticks > W.idle end
	return W
end
test("every enemy player in range is marked, not only the target", function()
	local W = Start()
	check(not W.running(), "nothing to check, nothing runs")
	W.plate("nameplate1", { player = true, distance = 15 })
	W.plate("nameplate2", { player = true, distance = 28 })
	W.plate("nameplate3", { player = true, distance = 19 })
	check(W.running() and #W.ticks == W.idle + 1, "one check for all")
	check(W.shown("nameplate1") and not W.shown("nameplate2") and W.shown("nameplate3"), "who is in range")
	W.units.nameplate2.distance, W.units.nameplate1.distance = 20, 21; W.tick()
	check(W.shown("nameplate2") and not W.shown("nameplate1"), "they moved")
	W.known[197524] = true; W.tick(); check(W.shown("nameplate1"), "the game counts the talent")
	W.units.nameplate3.dead = true; W.tick(); check(not W.shown("nameplate3"), "dead")
	for i = 1, 3 do W.unplate("nameplate" .. i) end
	check(not W.running(), "stops with the last nameplate")
end)
test("friends and creatures are not marked, except a creature you target outside PvP", function()
	local W = Start()
	W.plate("nameplate1", { player = true, friend = true, distance = 5 }); check(not W.mark("nameplate1"), "friend")
	W.plate("nameplate2", { distance = 5 }); check(not W.shown("nameplate2"), "creature")
	W.target = "nameplate2"; W.fire("PLAYER_TARGET_CHANGED"); check(W.shown("nameplate2"), "training dummy")
	W.noCompare = true; W.tick(); check(not W.shown("nameplate2"), "not compared when the game refuses")
	W.noCompare = nil; W.instance = "arena"; W.tick(); check(not W.shown("nameplate2"), "a pet in arena")
end)
test("a mark pops once, and nameplates reuse marks", function()
	local W = Start()
	W.plate("nameplate1", { player = true, distance = 10 })
	local mark = W.mark("nameplate1")
	local function Pops() return mark.groups[1].plays or 0 end
	check(Pops() == 1, "pop"); W.tick(); W.tick(); check(Pops() == 1, "once")
	W.units.nameplate1.distance = 30; W.tick(); W.units.nameplate1.distance = 10; W.tick(); check(Pops() == 2, "again")
	W.unplate("nameplate1"); check(not mark.shown, "gone")
	W.plate("nameplate7", { player = true, distance = 30 })
	check(W.mark("nameplate7") == mark and not mark.shown and mark.parent == W.units.nameplate7.plate, "reused on the new nameplate")
	W.ns.Set("rangePop", false); W.units.nameplate7.distance = 10; W.tick(); check(mark.shown and Pops() == 2, "no pop")
end)
test("where, which spell and the look follow the settings", function()
	local W = Start({ rangeMarks = "pvp" })
	W.plate("nameplate1", { player = true, distance = 30 }); W.units.nameplate1.distance = 10
	check(not W.running() and not W.shown("nameplate1"), "outside PvP")
	W.instance = "arena"; W.fire("PLAYER_ENTERING_WORLD"); check(W.shown("nameplate1"), "arena")
	W.instance = "pvp"; W.fire("PLAYER_ENTERING_WORLD"); check(W.shown("nameplate1"), "battleground")
	W.units.nameplate1.distance = 30; W.tick(); check(not W.shown("nameplate1"), "too far for Cyclone")
	W.ns.Set("rangeSpell", "roots"); check(W.shown("nameplate1"), "Roots reach")
	local mark = W.mark("nameplate1")
	W.ns.Set("rangeSize", 60); W.ns.Set("rangeOpacity", 0.5); W.ns.Set("rangeHeight", 20); W.ns.Set("rangeColor", "ff0000")
	check(mark.width == 60 and mark.alpha == 0.5 and mark.point[5] == 20 and mark.children[1].color[2] == 0 and mark.shown, "look")
	W.ns.Set("rangeSpin", false); check(mark.children[1].shown and not mark.children[2].shown, "still")
	W.unknown = true; W.tick(); check(not mark.shown, "no answer"); W.unknown = nil
	W.ns.Set("rangeMarks", "off"); check(not mark.shown and not W.running(), "off")
end)
test("a hidden answer still reaches the mark", function()
	local W = Start()
	W.hideRange = true
	W.plate("nameplate1", { player = true, distance = 10 }); check(W.shown("nameplate1") and W.mark("nameplate1").alpha == 1, "in range")
	W.units.nameplate1.distance = 40; W.tick(); check(W.mark("nameplate1").alpha == 0, "too far")
	W.hideRange = nil; W.units.nameplate1.distance = 10; W.tick(); check(W.mark("nameplate1").alpha == 1, "back")
	W.target = "nameplate1"; W.cmd("status")
end)
test("the range tab works in combat, and saved settings get the marks", function()
	local W = Start({ version = 5, barWidth = 100 }); W.combat = true
	check(W.db.rangeMarks == "all" and W.db.barWidth == 100, "defaults added")
	W.plate("nameplate1", { player = true, distance = 10 })
	W.cmd(""); local window = W.env.ShiftwheelOptions
	local function Click(text) local b = Find(window, text)[1]; check(b, "no " .. text); b.scripts.OnClick(b) end
	Click("Range marks"); Click("Arena and BG"); check(W.db.rangeMarks == "pvp" and not W.shown("nameplate1"), "where")
	Click("Everywhere"); check(W.shown("nameplate1"), "everywhere"); Click("Solar Beam"); check(W.db.rangeSpell == "beam", "spell")
	Click("Spin"); check(not W.db.rangeSpin, "spin"); W.cmd("reset"); check(W.db.rangeSpell == "cyclone" and W.db.rangeSpin, "reset")
end)
end
