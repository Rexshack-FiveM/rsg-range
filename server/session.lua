-- One round at the line, or a match of several rounds. The server decides which targets come, keeps the points and checks every hit:
-- the target has to be up, there have to be rounds left, and shots cannot come faster than the gun can fire.
-- What it cannot see is how well somebody aims, because that happens in the player's own game.
local R, core = Range, Range.core
local GRACE = 450       -- ms a hit may arrive after the targets are gone (the way over the net)
local EARLY = 250       -- ms after a target appears in which nobody can have hit it
local BURST = 4         -- hits that may arrive together

local function tell(s, event, ...) for _, p in ipairs(s.sides) do TriggerClientEvent('rsg-range:client:' .. event, p.src, ...) end end
-- The shooters, and those who watch. With two people practising at one range, the others see the targets of only one of them.
local function audience(s)
    local out = {}
    for _, p in ipairs(s.sides) do out[#out + 1] = p.src end
    local stations = R.at[s.place]
    if s.kind ~= 'match' and s.sides[1].station == 2 and stations[1] then return out end
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        local o = R.where[id]
        if not (o and o.sides) then
            local far = R.distance(id, Places[s.place].door)
            if far and far <= Config.WatchRange then out[#out + 1] = id end
        end
    end
    return out
end
local function show(s, event, ...) for _, id in ipairs(s.watching or {}) do TriggerClientEvent('rsg-range:client:' .. event, id, ...) end end

---------------------------------------------------------------- rounds
local function rounds(s)
    if s.kind == 'test' then return s.def.rounds end
    return math.ceil(Course.hits(s.def, s.weapon) * s.weapon.spare)
end
local function begin(s, ms)
    s.waves, s.wave, s.state, s.next = Course.build(s.def, s.weapon), 0, 'ready', GetGameTimer() + ms
    s.round = s.round + 1
    local n = rounds(s)
    for _, p in ipairs(s.sides) do p.score, p.down, p.wrong, p.hits, p.tokens, p.at = 0, 0, 0, 0, BURST, 0 end
    tell(s, 'round', s.id, { ms = ms, rounds = n, round = s.round, waves = #s.waves })
end

-- players: { { src, station } }. o: kind ('solo', 'test', 'match'), weapon, def, and challenge, step or bet and winsTo.
function R.start(place, players, o)
    R.nextId = R.nextId + 1
    local s = { id = R.nextId, place = place, kind = o.kind, weapon = o.weapon, def = o.def, challenge = o.challenge, step = o.step, bet = o.bet or 0, winsTo = o.winsTo, round = 0, draws = 0, sides = {} }
    for i, p in ipairs(players) do
        s.sides[i] = { src = p.src, cid = core:GetCitizenId(p.src), name = R.name(p.src), station = p.station, wins = 0 }
        R.where[p.src], R.at[place][p.station] = s, s
    end
    s.strict = GetGameTimer() + Config.ReadySeconds * 1000 -- until then they are on their way to the line
    local names = {}
    for i, p in ipairs(s.sides) do names[i] = p.name end
    for i, p in ipairs(s.sides) do
        TriggerClientEvent('rsg-range:client:start', p.src, { id = s.id, place = place, station = p.station, side = i, names = names, kind = s.kind, weapon = s.weapon.id,
            challenge = o.challenge and o.challenge.id, step = o.step, need = s.kind == 'test' and s.def.need or nil, match = s.kind == 'match' and s.def.id or nil,
            bet = s.bet, winsTo = s.winsTo, goals = s.kind == 'solo' and Course.goals(s.def, s.weapon) or nil })
    end
    begin(s, Config.ReadySeconds * 1000)
    return s
end

local function release(s)
    s.state = 'over'
    show(s, 'clear', s.id)
    for _, p in ipairs(s.sides) do
        if R.where[p.src] == s then R.where[p.src] = nil end
        if R.at[s.place][p.station] == s then R.at[s.place][p.station] = nil end
    end
end
function R.refund(s)
    if s.paid then return end
    s.paid = true
    if s.bet > 0 then for _, p in ipairs(s.sides) do core:PayCharacter(p.cid, Config.PayWith, s.bet, 'transfer:range_back') end end
end

---------------------------------------------------------------- the end
local function medal(s, score)
    local m = 0
    for i, goal in ipairs(Course.goals(s.def, s.weapon)) do if score >= goal then m = i end end
    return m
end
local function endSolo(s)
    local p = s.sides[1]
    release(s)
    local m = medal(s, p.score)
    local best = R.saveScore(p.cid, p.name, s.challenge.id, p.score, m)
    TriggerClientEvent('rsg-range:client:over', p.src, { kind = 'solo', challenge = s.challenge.id, place = s.place, score = p.score, medal = m, best = best, goals = Course.goals(s.def, s.weapon) })
end
local function endTest(s, why)
    local p = s.sides[1]
    release(s)
    local passed, done = not why and p.down >= s.def.need, false
    CreateThread(function() -- saving takes a moment, and the clock must not wait for it
        if passed then
            done = s.step >= #Config.Test.steps
            if done and not R.setTested(p.src) then passed, done, why = false, false, 'save' end
            if passed then R.saveSteps(p.cid, done and 0 or s.step) end
        end
        if done then R.log(Config.LogLicence, 'test_passed', p.src, 'Test for the weapon licence passed', 'success', { { name = 'Place', value = Places[s.place].name } }) end
        TriggerClientEvent('rsg-range:client:over', p.src, { kind = 'test', step = s.step, place = s.place, passed = passed, done = done, why = why, hits = p.down, need = s.def.need })
    end)
end
-- side: the winner, or nil when nobody won. why: how the other one lost, nil for a match played to the end.
local function endMatch(s, side, why)
    release(s)
    if not side then
        R.refund(s)
        return tell(s, 'over', { kind = 'match', place = s.place, draw = true, bet = s.bet })
    end
    local w, l = s.sides[side], s.sides[3 - side]
    if s.bet > 0 and not s.paid then core:PayCharacter(w.cid, Config.PayWith, s.bet * 2, 'transfer:range') end
    s.paid = true
    local score = ('%d:%d'):format(w.wins, l.wins)
    for _, p in ipairs(s.sides) do
        TriggerClientEvent('rsg-range:client:over', p.src, { kind = 'match', place = s.place, won = p == w, why = why, name = p == w and l.name or w.name, bet = s.bet, score = score })
    end
    if s.bet >= math.max(1, Config.LogMinimum) then
        R.log(Config.LogResults, 'result', w.src, 'Shooting match won', 'info', { { name = 'Beaten', value = ('%s (%s)'):format(l.name, l.cid) }, { name = 'Won', value = '$' .. s.bet },
            { name = 'Place', value = Places[s.place].name }, { name = 'Result', value = why and 'opponent gave up' or score } })
    end
end
local function endRound(s)
    if s.kind == 'solo' then return endSolo(s) end
    if s.kind == 'test' then return endTest(s) end
    local a, b = s.sides[1], s.sides[2]
    local side = a.score > b.score and 1 or b.score > a.score and 2 or nil
    if side then
        s.draws, s.sides[side].wins = 0, s.sides[side].wins + 1
        if s.sides[side].wins >= s.winsTo then return endMatch(s, side) end
    else
        s.draws = s.draws + 1
        if s.draws >= Config.MaxDraws then return endMatch(s) end
    end
    tell(s, 'between', s.id, { winner = side, scores = { a.score, b.score }, wins = { a.wins, b.wins } })
    begin(s, 6000)
end

-- why: 'left', 'gone', 'dead', 'far' or 'cuffed'.
function R.quit(s, src, why)
    if s.state == 'over' then return end
    if s.kind == 'match' then return endMatch(s, s.sides[1].src == src and 2 or 1, why) end
    if s.kind == 'test' then return endTest(s, why) end
    release(s)
    TriggerClientEvent('rsg-range:client:over', src, { kind = 'solo', challenge = s.challenge.id, place = s.place, why = why })
end

---------------------------------------------------------------- the clock (server/main.lua calls this)
local function nextWave(s, now)
    s.wave = s.wave + 1
    local w = s.waves[s.wave]
    s.state, s.began, s.ends = 'wave', now, now + w.stay
    s.up = {}
    for _, t in ipairs(w.list) do s.up[t.id] = { hp = t.hp, hold = t.hold, side = t.side } end
    s.watching = audience(s)
    show(s, 'wave', s.id, s.place, { n = s.wave, of = #s.waves, stay = w.stay, list = w.list })
end
local function cleared(s)
    for _, t in pairs(s.up) do if not t.hold and t.hp > 0 then return false end end
    return true
end
function R.tick(s, now, check)
    if check and now > s.strict then
        for _, p in ipairs(s.sides) do
            local far = R.distance(p.src, Places[s.place].stations[p.station])
            local why = core:IsDead(p.src) ~= false and 'dead' or R.held(p.src) and 'cuffed' or (not far or far > Config.LeaveRange) and 'far'
            if why then return R.quit(s, p.src, why) end
        end
    end
    if s.state == 'wave' then
        if now < s.ends + GRACE and not cleared(s) then return end
        show(s, 'down', s.id, s.wave)
        local p, left = s.sides[1], #s.waves - s.wave
        if s.kind == 'test' and p.down + left * s.def.shoot < s.def.need then return endTest(s, 'missed') end
        if left == 0 then return endRound(s) end
        s.state, s.next = 'pause', now + Config.PauseMs
    elseif (s.state == 'ready' or s.state == 'pause') and now >= s.next then nextWave(s, now) end
end

---------------------------------------------------------------- hits
RegisterNetEvent('rsg-range:server:hit', function(id, wave, target, far)
    local src = source
    local s = R.where[src]
    if not s or not s.sides or s.id ~= id or s.state ~= 'wave' or s.wave ~= wave then return end
    if type(far) ~= 'number' or far ~= far or far < 0 then return end
    local t, side = math.type(target) == 'integer' and s.up[target], s.sides[1].src == src and 1 or 2
    if not t or t.hp <= 0 or t.side and t.side ~= side then return end
    local p, now = s.sides[side], GetGameTimer()
    if now - s.began < EARLY or now > s.ends + GRACE then return end
    p.tokens = math.min(BURST, p.tokens + (now - p.at) / s.weapon.gap)
    p.at = now
    if p.tokens < 1 or p.hits >= rounds(s) then return end
    local points = Course.points(far, s.weapon)
    if not points then return end
    p.tokens, p.hits = p.tokens - 1, p.hits + 1
    t.hp = t.hp - 1
    if t.hold then
        points, p.wrong, p.score = -Config.HoldPenalty, p.wrong + 1, math.max(0, p.score - Config.HoldPenalty)
    else
        p.score = p.score + points
        if t.hp == 0 then p.down = p.down + 1 end
    end
    show(s, 'hit', s.id, s.wave, target, t.hp)
    local scores = {}
    for i, x in ipairs(s.sides) do scores[i] = x.score end
    tell(s, 'score', s.id, { scores = scores, down = p.down, side = side, points = points })
    if t.hold and s.kind == 'test' then endTest(s, 'hold') end
end)

-- The guns of the range hurt nobody.
AddEventHandler('weaponDamageEvent', function(sender)
    local s = R.where[tonumber(sender)]
    if s and s.sides then CancelEvent() end
end)
