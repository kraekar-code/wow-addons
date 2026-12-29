local _, ns = ...

local L = {
	HUMAN = "Human", BEAR = "Bear", CAT = "Cat", MOONKIN = "Moonkin", TRAVEL = "Travel",
	HEALTH = "Health", MANA = "Mana", RAGE = "Rage", ENERGY = "Energy", COMBO = "Combo", ASTRAL = "Astral",
	LOCK = "Lock position", LOCK_TIP = "Uncheck to drag Shiftwheel with the mouse.",
	RIGHT = "Wheel on the right", RIGHT_TIP = "Show the half-wheel on the right of the bars instead of the left.",
	SCALE = "Size", SCALE_TIP = "Size of the whole display.",
	DRAG = "Drag me, then type /shiftwheel lock",
	LOCKED = "Position locked.", UNLOCKED = "Unlocked: drag Shiftwheel, then type /shiftwheel lock.",
	RESET = "Position and size reset.",
	COMBAT = "Options cannot be opened in combat.",
	HELP = "Commands: /shiftwheel lock, unlock, left, right, scale 0.5-2, reset, options",
}

ns.L = L
