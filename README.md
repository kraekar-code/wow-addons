# WoW Addons

World of Warcraft Retail add-ons. Each folder at the root is one add-on.

## Shiftwheel

A half-wheel rolls to your current druid form, sharp and lit, while the other forms stay blurred. Tree of Life, aquatic and flight forms change the picture without turning the wheel. During Berserk, Celestial Alignment, Incarnation and Convoke the Spirits, flames burn around the wheel. During Eclipse, a sun or a moon lights its hub. Barkskin, Survival Instincts and Frenzied Regeneration add tree bark, an iron chain and green leaves, together with the flames if both are active. A compact stack of bars keeps every resource visible.

**Install:** copy the `Shiftwheel` folder into `World of Warcraft/_retail_/Interface/AddOns/`, then restart the game.

**Move things:** open the game's Edit Mode, or type `/shiftwheel move`. The wheel and the bars move separately. Drop the wheel near a screen edge to stick it there, or elsewhere to let it float with a torn edge. Scroll over a blue box to resize it.

**Mega bar:** the resource of your current form can also run across the whole top of the screen: energy, rage, astral power or mana. Choose Band (fills from the left), Center (grows from the middle), Light (a thin bar with a glow below) or Off in the options, with its height, amount, combo points and a pulse when it is full in combat. It is the same in every specialization.

**Options:** click the minimap button or type `/shiftwheel`, in combat too. The window belongs to the add-on, because the game does not let add-ons open its own options panel in combat. Right-click the button to move things. You can choose the wheel position, the bar style (gloss, flat or neon), how dark the inactive bars are, which bars show, their order, width, thickness and spacing, and how amounts show (numbers, percent, both or hidden). `lock`, `left`, `right`, `top`, `bottom`, `float` and `reset` also work as commands.

**Specializations:** the bar settings, their order and their position are saved for each specialization, and change with it. Tabs in the options pick the specialization to set up. Its bars show on screen until you close the window. Turn off "Separate bars for each specialization" to use the current settings everywhere.

**Burst, Eclipse and defensives:** the game hides buffs from add-ons in combat and in arena, so the glow starts from your own cast and stops after the base length of the buff. Barkskin also counts Improved Barkskin and Ursoc's Endurance, but not Ward of the Forest (Guardian), which makes it 40% shorter. Other talents that change a length, and buffs that end early, are not seen. `/shiftwheel burst`, `solar`, `lunar`, `barkskin`, `instincts` and `regen` show a preview. The defensive ones add up.

**Tests:** `lua5.1 tests/run.lua` from the root runs the add-on against a fake WoW API. It does not replace a check in the game.

**Art:** the pictures in `art/` were generated with GPT Image 2.6 through Higgsfield. `python3 tools/bake.py art Shiftwheel/Media` turns them into the game textures (needs NumPy and Pillow).

## Burstlight

Your burst cooldowns as light around the middle of the screen, so you read them without looking away from the fight. For Balance druids: Force of Nature on the left, Incarnation or Celestial Alignment in the middle, Eclipse on the right.

- **Dark, filling up:** the spell is coming back.
- **Full color:** ready. A flash and a wave of light mark the moment it comes back. A spell with two charges has two halves.
- **White, emptying:** the spell is running.
- **All ready:** the lights breathe, and with Halo a white line closes the ring.

**Install:** copy the `Burstlight` folder into `World of Warcraft/_retail_/Interface/AddOns/`, then restart the game.

**Options:** click the minimap button or type `/burstlight`, in combat too. There are three layouts: Halo (a ring around your character), Frame (the edges of the screen) and Crown (one band across the top). You can set the size, thickness and position, the overall opacity, the glow, the brightness while recharging and the empty part. Five palettes are ready to use, or you can choose your own colors. Each spell and each effect can be turned off. The breathing and the white line of a ready burst are separate, each with its own strength.

**Limits:** in combat the game hides cooldown times and charges from add-ons, but not whether a cooldown is running. The add-on hands the hidden times to the game's own bars. It also counts a running spell from your cast with its base length, so buffs that end early or are made longer by most talents are not seen. `/burstlight status` prints what it can read.

**Tests:** `lua5.1 tests/burstlight.lua` from the root. `python3 tools/bake_burstlight.py Burstlight` draws the textures again (needs NumPy and Pillow).
