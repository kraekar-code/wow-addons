local _, ns = ...

ns.L = {
	HUMAN = "Human", BEAR = "Bear", CAT = "Cat", MOONKIN = "Moonkin", TRAVEL = "Travel",
	HEALTH = "Health", MANA = "Mana", RAGE = "Rage", ENERGY = "Energy", COMBO = "Combo", ASTRAL = "Astral",

	WHEEL = "Wheel", BARS = "Bars",
	wheelShown = "Show the wheel",
	dock = "Position", dock_TIP = "Stick the wheel to a screen edge, or let it float with a torn edge. In Edit Mode, drop it near an edge to stick it there.",
	facing = "Floating wheel opens to the", facing_TIP = "Only used when the wheel floats.",
	wheelScale = "Wheel size",
	barsShown = "Show the bars",
	formShown = "Show the form name",
	namesShown = "Show the resource names",
	values = "Amounts", values_TIP = "Automatic shows percent for health and mana, and numbers for the rest.",
	barsScale = "Overall size",
	barWidth = "Bar width", barHeight = "Bar thickness", spacing = "Space between bars",
	SHOW = "Show %s",
	left = "Left edge", right = "Right edge", top = "Top edge", bottom = "Bottom edge", float = "Floating",
	face_left = "Right", face_right = "Left", face_top = "Bottom", face_bottom = "Top",
	auto = "Automatic", number = "Numbers", percent = "Percent", both = "Numbers and percent", none = "Hidden",

	MOVE_HINT = "Drag to move, scroll to resize",
	LOCKED = "Position locked.", UNLOCKED = "Drag the wheel and the bars, scroll to resize, then type /shiftwheel lock.",
	RESET = "All settings reset.", COMBAT = "Options cannot be opened in combat.",
	HELP = "Commands: /shiftwheel (options), move, lock, left, right, top, bottom, float, reset. You can also use the game's Edit Mode.",
}
