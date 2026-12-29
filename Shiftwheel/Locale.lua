local _, ns = ...

local L = {
	HUMAN = "Human", BEAR = "Bear", CAT = "Cat", MOONKIN = "Moonkin", TRAVEL = "Travel",
	HEALTH = "Health", MANA = "Mana", RAGE = "Rage", ENERGY = "Energy", COMBO = "Combo", ASTRAL = "Astral",
	LOCK = "Lock position", LOCK_TIP = "Uncheck to drag Shiftwheel with the mouse.",
	SCALE = "Size", SCALE_TIP = "Size of the whole display.",
	DRAG = "Drag me, then type /shiftwheel lock",
	LOCKED = "Position locked.", UNLOCKED = "Unlocked: drag Shiftwheel, then type /shiftwheel lock.",
	RESET = "Position and size reset.",
	COMBAT = "Options cannot be opened in combat.",
	HELP = "Commands: /shiftwheel lock, unlock, scale 0.5-2, reset, options",
}

if GetLocale() == "frFR" then
	L.HUMAN, L.BEAR, L.CAT, L.MOONKIN, L.TRAVEL = "Humain", "Ours", "Félin", "Sélénien", "Voyage"
	L.HEALTH, L.MANA, L.RAGE, L.ENERGY, L.COMBO, L.ASTRAL = "Vie", "Mana", "Rage", "Énergie", "Combo", "Astrale"
	L.LOCK, L.LOCK_TIP = "Verrouiller la position", "Décoche pour déplacer Shiftwheel à la souris."
	L.SCALE, L.SCALE_TIP = "Taille", "Taille de tout l'affichage."
	L.DRAG = "Déplace-moi, puis tape /shiftwheel lock"
	L.LOCKED = "Position verrouillée."
	L.UNLOCKED = "Déverrouillé : déplace Shiftwheel, puis tape /shiftwheel lock."
	L.RESET = "Position et taille réinitialisées."
	L.COMBAT = "Les options ne s'ouvrent pas en combat."
	L.HELP = "Commandes : /shiftwheel lock, unlock, scale 0.5-2, reset, options"
end

ns.L = L
