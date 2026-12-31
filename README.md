# rsg-range
Shooting ranges for the RSG FiveM framework (GTA V Enhanced): challenges with medals, the test for the weapon licence, and matches for two players with an optional bet.

## Where
The two ranges the game has, behind the door in Ammu-Nation at **Pillbox Hill** and **Cypress Flats**, with an icon on the map. Aim at the door with rsg-target (hold Left Alt) and choose **Shooting range**.

## How it works
The range lends you a gun with a limited number of bullets. Put your own weapon away first. The gun cannot leave the line and hurts nobody. Right mouse button aims, R reloads, holding Backspace or `/leaverange` stops.

**Weapon licence (needs rsg-weaponplant 1.4.0).** Three steps with a pistol, in this order. Passed steps are saved, a failed step can be repeated at once, and the test costs nothing.

| Step | Targets | Needed |
|---|---|---|
| Aim | 10, two at a time, 7 seconds | 8 hits |
| React | 12, one at a time, 2.2 seconds | 9 hits |
| Judge | 10, each beside one marked HOLD FIRE, 3.5 seconds | 8 hits, and none on HOLD FIRE |

After that the licence can be bought at the range or at the weapon desk, for the same price and time as before. Whoever has a licence, or had one that ran out, needs no test. If the police take it away, the test has to be passed again.

**Challenges.** Pistol, SMG, rifle, shotgun and machine gun, with three levels each: standing targets, faster ones, then moving ones with targets that must not be hit. Points for a hit: 100 in the middle, then 50, 25 and 10. Bronze, silver and gold at 35, 55 and 75% of all points (shotgun 60, 80 and 95%). Bronze opens the next level. Your best results are saved, and each challenge has a list of the best players. There is no prize money.

**Matches.** One player chooses the kind of match, the gun, the rounds to win (1 to 3) and the bet (0 to $5,000 each, cash), and players nearby get a message. Both bets are taken when the match begins, and the winner gets both.
- *Own targets:* each player has the same targets on their own side.
- *First hit:* both shoot at the same targets.
- *Hold fire:* own targets, and hitting a marked one costs 100 points.

Giving up, walking away, dying or leaving the server loses the match. After three rounds in a row without a winner, both get their bet back.

## Install
1. Put `rsg-range` in `resources` and add `ensure rsg-range` after `rsg-weaponplant` in server.cfg.
2. The tables are created on start. To do it by hand, import `sql/rsg-range.sql` and set `Config.AutoDatabase = false`.
3. Needs rsg-core and oxmysql. Optional: rsg-weaponplant 1.4.0 (licence), rsg-inventory, rsg-target, rsg-police, rsg-chat 1.2.18.

Settings: `shared/config.lua`.

## Test
Staff (`rsg.admin`): `/rangetest pass` passes your own licence test, `/rangetest reset` starts it again and takes your licence away. Nothing has been tested in game yet; see "To check in game" in DOCS.md.

## Discord log
Channel `range`: `set rsg_webhook_range "https://discord.com/api/webhooks/..."` in server.cfg (or the default `set rsg_webhook`). Logged: licence tests passed and the staff command (`Config.LogLicence`), matches with a bet of $100 or more (`Config.LogResults`, `Config.LogMinimum`). The sale of a licence is logged by rsg-weaponplant.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
