# WoW Addons

World of Warcraft Retail add-ons. Each folder at the root is one add-on.

## Shiftwheel

A half-wheel rolls to your current druid form, sharp and lit, while the other forms stay blurred. Tree of Life, aquatic and flight forms change the picture without turning the wheel. During Berserk, Celestial Alignment, Incarnation and Convoke the Spirits, flames burn around the wheel. During Eclipse, a sun or a moon lights its hub. Barkskin, Survival Instincts and Frenzied Regeneration add tree bark, an iron chain and green leaves, together with the flames if both are active. A compact stack of bars keeps every resource visible.

**Install:** copy the `Shiftwheel` folder into `World of Warcraft/_retail_/Interface/AddOns/`, then restart the game.

**Move things:** open the game's Edit Mode, or type `/shiftwheel move`. The wheel, the bars and the burst lights move separately: the Halo goes anywhere, while Frame and Crown stay on the edges and only their top band goes up or down. Drop the wheel near a screen edge to stick it there, or elsewhere to let it float with a torn edge. Scroll over a blue box to resize it.

**Mega bar:** the resource of your current form can also run across the whole top of the screen: energy, rage, astral power or mana. Choose Band (fills from the left), Center (grows from the middle), Light (a thin bar with a glow below) or Off in the options, with its height, amount, combo points and a pulse when it is full in combat. It is the same in every specialization.

**Burst lights (Balance):** your burst cooldowns as light around the middle of the screen, so you read them without looking away from the fight. Force of Nature is on the left, Incarnation or Celestial Alignment in the middle, Eclipse on the right.

- **Dark, filling up:** the spell is coming back.
- **Full color:** ready. A flash and a wave of light mark the moment it comes back. A spell with two charges has two halves.
- **White, emptying:** the spell is running.
- **All ready:** the lights breathe, and with Halo a white line closes the ring.

There are three layouts: Halo (a ring around your character), Frame (the edges of the screen) and Crown (one band across the top). The "Burst lights" tab of the options has their size, thickness and position, the opacity, the glow, five palettes or your own colors, and an on/off switch for each spell and each effect. Choose Off to remove them. `/shiftwheel halo`, `frame` and `crown` pick a layout, and `/shiftwheel status` prints what the add-on can read. In combat the game hides cooldown times and charges from add-ons, but not whether a cooldown is running, so the hidden times are handed to the game without being read. A running spell is counted from your cast with its base length: buffs that end early, or that most talents make longer, are not seen.

**Range marks:** a swirl over the nameplate of every enemy player that your Cyclone can reach, gone as soon as they are too far. Outside arenas and battlegrounds it also marks your target, so it can be tried on a training dummy. The "Range marks" tab of the options has where it works (off, arenas and battlegrounds, or everywhere), the spell (Cyclone, Entangling Roots, Solar Beam or Skull Bash), and the size, height, opacity, color and animations. The game answers in range or not, without a distance, and does not count line of sight. It only reports range by itself for your target, so the other enemies are checked about seven times a second, only while an enemy nameplate is on screen. Enemy nameplates must be on.

**Options:** click the minimap button or type `/shiftwheel`, in combat too. The window belongs to the add-on, because the game does not let add-ons open its own options panel in combat. Right-click the button to move things. You can choose the wheel position, the bar style (gloss, flat or neon), how dark the inactive bars are, which bars show, their order, width, thickness and spacing, and how amounts show (numbers, percent, both or hidden). `lock`, `left`, `right`, `top`, `bottom`, `float` and `reset` also work as commands.

**Specializations:** the bar settings, their order and their position are saved for each specialization, and change with it. Tabs in the options pick the specialization to set up. Its bars show on screen until you close the window. Turn off "Separate bars for each specialization" to use the current settings everywhere.

**Burst, Eclipse and defensives:** the game hides buffs from add-ons in combat and in arena, so the glow starts from your own cast and stops after the base length of the buff. Barkskin also counts Improved Barkskin and Ursoc's Endurance, but not Ward of the Forest (Guardian), which makes it 40% shorter. Other talents that change a length, and buffs that end early, are not seen. `/shiftwheel burst`, `solar`, `lunar`, `barkskin`, `instincts` and `regen` show a preview. The defensive ones add up.

**Tests:** `lua5.1 tests/run.lua` from the root runs the add-on against a fake WoW API. It does not replace a check in the game.

<<<<<<< HEAD
**Art:** the pictures in `art/` were generated with GPT Image 2.6 through Higgsfield. `python3 tools/bake.py art Shiftwheel/Media` turns them into the game textures (needs NumPy and Pillow). `python3 tools/bake_lights.py Shiftwheel` draws those of the burst lights, and `python3 tools/bake_range.py Shiftwheel` the swirl of the range marks.
=======
**Art:** the pictures in `art/` were generated with GPT Image 2.6 through Higgsfield. `python3 tools/bake.py art Shiftwheel/Media` turns them into the game textures (needs NumPy and Pillow). `python3 tools/bake_lights.py Shiftwheel` draws those of the burst lights.

## Releases

1. In a pull request, raise `## Version` in the add-on's TOC and describe it under the same number in `changelogs/<AddOn>.md`. Players see that text.
2. Merging it into `main` prepares a [draft release](https://github.com/kraekar-code/wow-addons/releases) with the zip. Nothing is public yet: install that zip and test it in the game.
3. Press **Publish release** on the draft. GitHub sends the version to CurseForge and Wago Addons. A version that contains `beta` or `alpha` goes out as such.

If one site fails, use **Re-run failed jobs** in the Actions tab: the other site does not get the version twice.

This needs two repository secrets, `CF_API_TOKEN` ([CurseForge](https://wow.curseforge.com/account/api-tokens)) and `WAGO_API_TOKEN` ([Wago Addons](https://addons.wago.io/account/apikeys)), and the ids `X-Curse-Project-ID` and `X-Wago-ID` in the TOC. A new add-on is published by hand once, to get its ids.
>>>>>>> origin/main
