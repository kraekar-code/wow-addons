local _, ns = ...

ns.L = {
	nature = "Force of Nature", inc = "Incarnation", ecl = "Eclipse",

	LAYOUT = "Layout",
	layout = "Where the lights are", layout_TIP = "Halo is a ring around your character. Frame lights the edges of the screen. Crown is one band across the top.",
	halo = "Halo", frame = "Frame", crown = "Crown",
	haloScale = "Size", haloWidth = "Thickness", thin = "Thin", normal = "Normal", bold = "Bold",
	haloX = "Left and right", haloY = "Up and down",
	frameSize = "Thickness", crownSize = "Thickness",
	topGap = "Distance from the top", topGap_TIP = "Leaves room for the mega bar of Shiftwheel.",

	LOOK = "Look",
	opacity = "Overall opacity",
	glow = "Glow", glow_TIP = "Light around a spell that is ready or running.",
	recharge = "Recharging brightness", recharge_TIP = "How bright a spell is while it comes back.",
	track = "Empty part opacity", track_TIP = "Dark part that is still empty. At 0% it disappears.",

	COLORS = "Colors",
	palette_nature = "Nature", palette_moonlight = "Moonlight", palette_ember = "Ember",
	palette_neon = "Neon", palette_contrast = "Contrast", palette_custom = "Custom",
	palette_contrast_TIP = "Blue, orange and yellow, easier to tell apart if you are color-blind.",
	palette_custom_TIP = "Click a spell color below to choose your own.",
	PICK = "Click to choose this color.",

	SPELLS = "Spells",
	EFFECTS = "Effects",
	readyAnim = "Animate a spell that comes back", readyAnim_TIP = "A white flash, a surge of glow and a wave of light when a spell or a charge is ready again.",
	burstAnim = "Breathe when the whole burst is ready", burstAnim_TIP = "When every spell shown is ready, the lights pulse slowly.",
	breathing = "Breathing strength", breathing_TIP = "How far the light drops each time.",
	burstRing = "White line when the whole burst is ready", burstRing_TIP = "Closes the ring between the spells. Halo only.",
	ringOpacity = "White line opacity",
	running = "Show the time left of a running spell", running_TIP = "The light turns white and empties. The game hides buffs from add-ons in combat, so it counts the base length from your cast.",
	combatOnly = "Only in combat",
	minimapShown = "Minimap button", MINIMAP_HINT = "Click: options. Drag: move this button.",

	PREVIEW = "Preview",
	preview_recharge = "Recharging", preview_ready = "Comes back", preview_run = "Running", preview_burst = "Burst ready",
	OPEN = "Open the Burstlight options", CLOSE = "Close", RESET_ALL = "Reset everything", RESET_SURE = "Click again to reset",
	OTHER_SPEC = "Burstlight shows in Balance only. You can still use the previews.",
	RESET = "All settings reset.",
	HELP = "Commands: /burstlight (options), halo, frame, crown, recharge, ready, run, burst, status, reset.",
}
