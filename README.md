# WoW Addons

World of Warcraft Retail add-ons. Each folder at the root is one add-on.

## Shiftwheel

A half-wheel rolls to your current druid form, sharp and lit, while the other forms stay blurred. Every resource stays visible beside it.

**Install:** copy the `Shiftwheel` folder into `World of Warcraft/_retail_/Interface/AddOns/`, then restart the game.

**Commands:** `/shiftwheel` opens the options. `/shiftwheel lock`, `unlock`, `left`, `right`, `scale 0.5-2` and `reset` also work.

**Tests:** `lua5.1 tests/run.lua` from the root runs the add-on against a fake WoW API. It does not replace a check in the game.

**Art:** the pictures in `art/` were generated with GPT Image 2.6 through Higgsfield. `python3 tools/bake.py art Shiftwheel/Media` turns them into the game textures (needs NumPy and Pillow).
