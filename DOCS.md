# rsg-range: documentation

## What comes from the game
From `range_modern.c` and `range_modern_mp.c`: the places of the doors, the shooters and the targets, the parts of a target and how they hang together, the sizes and points of the rings, and the sounds. Written for this resource: the challenges, the licence test, the matches, their numbers and the page.

## Files
`server/course.lua` makes the groups of targets and counts points, `server/session.lua` runs the rounds and checks the hits, `server/main.lua` answers the page and keeps the results. `client/targets.lua` shows the targets, `client/gun.lua` handles the shooter, `client/main.lua` the page and messages.

## Configuration (`shared/config.lua`)
| Setting | What it does |
|---|---|
| `Weapons` | The guns: time between shots, hits a target takes, spare bullets, near or far targets |
| `Levels`, `Medals`, `ShotgunMedals`, `HoldPenalty` | The challenges and what the medals need |
| `Test` | Gun and steps of the licence test |
| `Matches`, `Wins`, `MaxDraws` | Kinds of matches |
| `MaxBet`, `DefaultBet`, `PayWith` | Bet for each player. `MaxBet = 0` turns bets off |
| `WaitMinutes`, `WaitRange`, `AnnounceRange`, `LeaveRange`, `WatchRange` | Waiting and distances |
| `ReadySeconds`, `PauseMs`, `AimLimit` | Course of a round |
| `PanelPosition`, `TopRows`, `LeaveCommand`, `TestCommand`, `Ace` | Panel and commands |

Test too hard or too easy? Change `need` and `stay` in `Config.Test.steps`. Turn the test off with `Config.Licence.needTest = false` in rsg-weaponplant.

## Security
- The server chooses the targets and keeps the points, the results and the bets. A hit only counts when that target is up, belongs to the player, still takes hits, there are bullets left and the gun can fire that fast.
- Where a shot lands is only known in the player's own game. A changed game could therefore aim perfectly. That is why there is no prize money.
- Both bets are taken together or not at all. The winner is paid by citizen ID. When the resource stops, both bets are paid back. A crash of the whole server loses the bets of matches being played at that moment.
- Damage by players who are shooting at the range is cancelled on the server. The lent gun is no item and is taken back at the end.
- Cuffed, jailed or dead players cannot start, and a round ends when that happens.

## Money
Bets are taken and paid as `transfer:range` and given back as `transfer:range_back`. No money is made or lost, so rsg-economy does not count it. The licence is sold by rsg-weaponplant (`service:weapon_licence`).

## Exports
Server: `exports['rsg-range']:IsShooting(src)` is true while the player is in a round.

## Commands
| Command | Who |
|---|---|
| `/leaverange` | Whoever is shooting or waiting |
| `/rangetest pass`, `reset` | `rsg.admin`, for their own test |

## Database
`rsg_range_players` (passed steps) and `rsg_range_scores` (best result for each character and challenge). Deleted with the character.

## To check in game
1. The door: does the target work, and is the door open afterwards, so that you can walk out?
2. The place at the line: do you stand well, look at the targets, and does the camera fit?
3. The targets: do they hang the right way round, come down, turn away after a hit, and slide?
4. Hits: does a shot in the middle give 100? Does the shotgun feel fair?
5. The gun: is it given with the right number of bullets, and taken back at the end, after dying and after `/leaverange`?
6. The licence test: is it as hard as you want?
7. Two players: both kinds of targets, the bet, giving up, and what a bystander sees.

## Discord log
Channel `range` (`set rsg_webhook_range`). Events: `test_passed`, `admin`, `result`. Switches: `Config.LogLicence`, `Config.LogResults`, `Config.LogMinimum`.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
