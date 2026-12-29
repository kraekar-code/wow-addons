local _, ns = ...

ns.L = {
	HEALTH = "Health", MANA = "Mana", RAGE = "Rage", ENERGY = "Energy", COMBO = "Combo", ASTRAL = "Astral",

	WHEEL = "Wheel", BARS = "Bars",
	wheelShown = "Show the wheel",
	dock = "Position", dock_TIP = "Stick the wheel to a screen edge, or let it float with a torn edge. In Edit Mode, drop it near an edge to stick it there.",
	facing = "Floating wheel opens to the", facing_TIP = "Only used when the wheel floats.",
	wheelScale = "Wheel size",
	minimapShown = "Minimap button", MINIMAP_HINT = "Left click: options. Right click: move the wheel and the bars. Drag: move this button.",
	EFFECTS = "Effects",
	spinEffects = "Spin effects", spinEffects_TIP = "Streaks of light, flash and shockwave when you shift.",
	burstGlow = "Burst glow", burstGlow_TIP = "Flames around the wheel during Berserk, Celestial Alignment, Incarnation and Convoke the Spirits.",
	eclipseGlow = "Eclipse glow", eclipseGlow_TIP = "A sun or a moon in the hub of the wheel during Eclipse.",
	defenseGlow = "Defensive effects", defenseGlow_TIP = "Bark plates for Barkskin, claws for Survival Instincts and green swirls for Frenzied Regeneration. They show together with the burst flames.",
	perSpec = "Separate settings for each specialization", perSpec_TIP = "Every bar setting below, the order and the position are saved for your current specialization only. Turn this off to use the current settings everywhere.",
	SPECS = { "Balance", "Feral", "Guardian", "Restoration" }, FOR_SPEC = "%s (%s)", LOOK = "Look of the bars",
	barsShown = "Show the bars",
	values = "Amounts", values_TIP = "Automatic shows percent for health and mana, and numbers for the rest.",
	barStyle = "Style", gloss = "Gloss", flat = "Flat", neon = "Neon",
	inactive = "Brightness of inactive bars", inactive_TIP = "Lower makes the bar of your current form stand out more.",
	barsScale = "Overall size",
	barWidth = "Bar width", barHeight = "Bar thickness", activeHeight = "Active bar thickness", spacing = "Space between bars",
	SHOW = "Show %s", ORDER = "Order of the bars", SLOT = "Bar %d", SLOT_TIP = "The two bars swap places.",
	left = "Left edge", right = "Right edge", top = "Top edge", bottom = "Bottom edge", float = "Floating",
	face_left = "Right", face_right = "Left", face_top = "Bottom", face_bottom = "Top",
	auto = "Automatic", number = "Numbers", percent = "Percent", both = "Numbers and percent", none = "Hidden",

	MOVE_HINT = "Drag to move, scroll to resize",
	LOCKED = "Position locked.", UNLOCKED = "Drag the wheel and the bars, scroll to resize, then type /shiftwheel lock.",
	RESET = "All settings reset.", COMBAT = "Options cannot be opened in combat.",
	HELP = "Commands: /shiftwheel (options), move, lock, left, right, top, bottom, float, burst, solar, lunar, barkskin, instincts, regen, reset. You can also use the game's Edit Mode.",
}
