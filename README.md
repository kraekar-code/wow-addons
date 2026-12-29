# WoW Addons

World of Warcraft Retail add-ons. Each folder at the root is one add-on.

## Shiftwheel

Shows your current druid form at a glance, with every resource always visible.

**Install:** copy the `Shiftwheel` folder into `World of Warcraft/_retail_/Interface/AddOns/`, then restart the game.

**Commands:** `/shiftwheel` opens the options. `/shiftwheel lock`, `unlock`, `scale 0.5-2` and `reset` also work.

**Tests:** `lua5.1 tests/run.lua` from the root runs the add-on against a fake WoW API. It does not replace a check in the game.
