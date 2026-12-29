Config = {}
Config.AutoDatabase = true   -- false: import sql/rsg-range.sql yourself
Config.UseTarget = true      -- rsg-target at the door of the range; without it a prompt and the E key are used
Config.Blip = { sprite = 119, colour = 0, scale = 0.7 } -- icon on the map, false for none

-- The guns the range lends. They are no items: they are taken back when the round ends and cannot hurt anybody meanwhile.
--   gap     the shortest time between two shots, in ms (a little less than the gun really needs)
--   hp      hits a target takes before it falls
--   spare   rounds for each hit that is needed
--   slow    targets stay this much longer
--   spread  shotguns: a hit this many metres from the middle still counts, with full points
--   far     true for the targets at the back of the hall
Config.Weapons = {
    { id = 'pistol',  hash = 'WEAPON_PISTOL',       gap = 110, hp = 1, spare = 1.6, slow = 1.0 },
    { id = 'smg',     hash = 'WEAPON_SMG',          gap = 65,  hp = 3, spare = 2.5, slow = 1.2 },
    { id = 'rifle',   hash = 'WEAPON_CARBINERIFLE', gap = 70,  hp = 3, spare = 2.5, slow = 1.3, far = true },
    { id = 'shotgun', hash = 'WEAPON_PUMPSHOTGUN',  gap = 450, hp = 1, spare = 1.6, slow = 1.3, spread = 0.45 },
    { id = 'mg',      hash = 'WEAPON_COMBATMG',     gap = 65,  hp = 5, spare = 3.0, slow = 1.6, far = true },
}

-- The solo challenges: every gun has these levels. The next level opens with a bronze medal in the one before.
--   waves   groups of targets, one after the other. The next one comes when all are down or their time is up
--   shoot   targets in one wave
--   hold    targets in one wave that must not be hit (they are marked)
--   stay    seconds the targets stay
--   move    seconds a target takes to slide to another place (nil: they stand still)
-- shoot and hold together at most 5.
Config.Levels = {
    { waves = 6, shoot = 2, stay = 6.0 },
    { waves = 8, shoot = 2, stay = 3.5 },
    { waves = 8, shoot = 3, hold = 1, stay = 5.0, move = 2.5 },
}
Config.Medals = { 0.35, 0.55, 0.75 }        -- bronze, silver, gold: share of the points that are possible
Config.ShotgunMedals = { 0.60, 0.80, 0.95 } -- a shotgun always gets full points for a hit
Config.HoldPenalty = 100     -- points lost for hitting a marked target

-- The test for the weapon licence (needs rsg-weaponplant 1.4.0). The steps have to be passed in this order; passed steps are saved.
--   need    hits needed. rounds: rounds in the gun. A step with hold targets is failed at once when one of them is hit
Config.Test = {
    weapon = 'pistol',
    steps = {
        { id = 'aim',   waves = 5,  shoot = 2, stay = 7.0, need = 8, rounds = 15 },
        { id = 'react', waves = 12, shoot = 1, stay = 2.2, need = 9, rounds = 18 },
        { id = 'judge', waves = 10, shoot = 1, hold = 1, stay = 3.5, need = 8, rounds = 15 },
    },
}

-- Matches for two players. The bet: each player puts in this much, the winner takes both.
Config.MaxBet = 5000         -- dollars; 0 turns bets off
Config.DefaultBet = 100
Config.PayWith = 'cash'      -- 'cash' or 'bank'
Config.Wins = { 1, 2, 3 }    -- rounds needed to win the match, to choose from
Config.MaxDraws = 3          -- this many rounds in a row without a winner end the match, and both get their bet back
-- lanes = true: each player has their own targets, the same for both; shoot and hold together at most 2. Without it both shoot at the same targets.
Config.Matches = {
    { id = 'lanes', waves = 8,  shoot = 2, stay = 4.0, lanes = true },
    { id = 'rush',  waves = 10, shoot = 2, stay = 4.0 },
    { id = 'hold',  waves = 8,  shoot = 1, hold = 1, stay = 3.0, lanes = true },
}
Config.WaitMinutes = 10      -- how long an open match waits for a second player
Config.WaitRange = 15.0      -- metres from the door of the range the player who waits may go
Config.AnnounceRange = 25.0  -- players this near are told that somebody is looking for an opponent, 0 for nobody

Config.ReadySeconds = 6      -- from the start to the first targets: the player is brought to the line and gets the gun
Config.PauseMs = 900         -- between two waves
Config.LeaveRange = 3.5      -- farther than this from the own place at the line means giving up
Config.WatchRange = 40.0     -- players this near see the targets
Config.AimLimit = 50.0       -- degrees to the left and right in which the gun can be fired
Config.TopRows = 5           -- best results shown for each challenge
Config.PanelPosition = 'right' -- the score on the screen: 'right', 'left' or 'top-left'
Config.LeaveCommand = 'leaverange' -- false for none (holding Backspace also works)

Config.Ace = 'rsg.admin'
Config.TestCommand = 'rangetest' -- staff: /rangetest pass | reset, for their own licence test (false for none)

-- Discord log (rsg-core webhook channel "range").
Config.LogLicence = true     -- licence tests passed
Config.LogResults = true     -- matches with a bet
Config.LogMinimum = 100      -- from this bet on
