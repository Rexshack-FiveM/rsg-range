-- The shooting range. The server owns the rounds, the points, the bets and the licence test. A player's game only says which target it hit and
-- how far from the middle; see server/session.lua. This file: helpers, what is saved, and what players ask for.
Range = {
    core = exports['rsg-core'],
    ready = false,
    open = {},     -- [place] = { id, place, src, name, bet, wins, match, weapon, till }: waits for an opponent
    at = {},       -- [place] = { [station] = session }
    where = {},    -- [src] = the open match or the session they are in
    data = {},     -- [citizenid] = { steps, scores = { [challenge] = { score, medal } } }
    cid = {},      -- [src] = citizenid whose data is loaded
    nextId = 0,
}
for i in ipairs(Places) do Range.at[i] = {} end
local R, core, RES = Range, Range.core, GetCurrentResourceName()
local GENERIC = { ok = false, err = 'err_generic' }
local MATCH = {}
for _, m in ipairs(Config.Matches) do MATCH[m.id] = m end

local function fail(err, arg) return { ok = false, err = err, arg = arg } end
function R.notify(src, key, kind, ...) core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'star' }) end
function R.log(on, event, src, title, level, fields)
    if on then core:Log('range', event, { src = src, title = title, level = level or 'info', fields = fields }) end
end
function R.name(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    return (('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end
-- Metres from a player to a point, or nil when the player is not in the same world.
function R.distance(src, at)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetPlayerRoutingBucket(src) ~= 0 then return end
    return #(GetEntityCoords(ped) - at)
end
function R.held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end
-- The player has a weapon of their own in the hand. The range only lends to empty hands.
local function armed(src)
    if GetResourceState('rsg-inventory') ~= 'started' then return false end
    local ok, w = pcall(function() return exports['rsg-inventory']:GetCurrentWeapon(src) end)
    return ok and w ~= nil
end
local function int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
local function has(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end
-- Whether this player can start something at this range now. Returns what is wrong, or nil.
local function unfit(src, place)
    if not R.ready or not core:GetCitizenId(src) or core:IsDead(src) ~= false then return 'err_now' end
    if R.held(src) then return 'err_cuffed' end
    local far = R.distance(src, Places[place].door)
    if not far or far > 10.0 then return 'err_far' end
    if armed(src) then return 'err_armed' end
end
local function freeStation(place)
    for i in ipairs(Places[place].stations) do if not R.at[place][i] then return i end end
end

---------------------------------------------------------------- what is saved
-- Yields the first time for each character.
local function dataOf(cid)
    if R.data[cid] then return R.data[cid] end
    local d = { steps = 0, scores = {} }
    d.steps = tonumber(MySQL.scalar.await('SELECT steps FROM rsg_range_players WHERE citizenid = ?', { cid })) or 0
    for _, r in ipairs(MySQL.query.await('SELECT challenge, score, medal FROM rsg_range_scores WHERE citizenid = ?', { cid }) or {}) do
        d.scores[r.challenge] = { score = r.score, medal = r.medal }
    end
    if not R.data[cid] then R.data[cid] = d end -- another request may have been faster
    return R.data[cid]
end
R.dataOf = dataOf
function R.saveSteps(cid, steps)
    dataOf(cid).steps = steps
    MySQL.query('INSERT INTO rsg_range_players (citizenid, steps) VALUES (?, ?) ON DUPLICATE KEY UPDATE steps = VALUES(steps)', { cid, steps })
end
-- Keeps the best result. Returns true for a new personal best.
function R.saveScore(cid, name, id, score, medal)
    local d = dataOf(cid)
    local old = d.scores[id]
    if score < 1 or old and old.score >= score then return false end
    d.scores[id] = { score = score, medal = medal }
    MySQL.query('INSERT INTO rsg_range_scores (citizenid, challenge, name, score, medal, updated) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name), score = VALUES(score), medal = VALUES(medal), updated = VALUES(updated)',
        { cid, id, name, score, medal, os.time() })
    return true
end

---------------------------------------------------------------- the licence (rsg-weaponplant keeps it)
local function plant(name, ...)
    if GetResourceState('rsg-weaponplant') ~= 'started' then return end
    local args = { ... }
    local ok, res = pcall(function() return exports['rsg-weaponplant'][name](nil, table.unpack(args)) end)
    return ok and res or nil
end
-- { left, blocked, tested, price, days } or nil without rsg-weaponplant 1.4.0.
function R.licence(src) return plant('GetLicence', src) end
function R.setTested(src) return plant('SetTested', src) == true end

---------------------------------------------------------------- the page
Callback.register('page', function(src, place)
    place = int(place, 1, #Places)
    local cid = core:GetCitizenId(src)
    if not place or not cid or not R.ready then return GENERIC end
    local licence, d = R.licence(src), dataOf(cid)
    R.cid[src] = cid
    local o, used, match = R.open[place], 0, false
    for _, s in pairs(R.at[place]) do used, match = used + 1, match or s.kind == 'match' end
    return { ok = true, place = place, name = Places[place].name, money = core:GetMoney(src, Config.PayWith) or 0, scores = next(d.scores) and d.scores or nil,
        steps = d.steps, licence = licence, full = used >= #Places[place].stations, used = used > 0, match = match, busy = R.where[src] ~= nil,
        open = o and { id = o.id, name = o.name, bet = o.bet, wins = o.wins, match = o.match, weapon = o.weapon, mine = o.src == src } or nil }
end)

Callback.register('top', function(_, id)
    if type(id) ~= 'string' or not Course.solo[id] or not R.ready then return GENERIC end
    return { ok = true, id = id, rows = MySQL.query.await('SELECT name, score, medal FROM rsg_range_scores WHERE challenge = ? ORDER BY score DESC, updated LIMIT ?', { id, Config.TopRows }) or {} }
end)

-- What every start has in common. Returns the free station, or nil and the answer for the page.
local function begin(src, place)
    if not place then return nil, GENERIC end
    if R.where[src] then return nil, fail('err_busy') end
    local bad = unfit(src, place)
    if bad then return nil, fail(bad) end
    local station = freeStation(place)
    if not station then return nil, fail('err_full') end
    return station
end

Callback.register('solo', function(src, place, id)
    place = int(place, 1, #Places)
    local c, cid = type(id) == 'string' and Course.solo[id], core:GetCitizenId(src)
    if not c or not cid then return GENERIC end
    local before = c.level > 1 and dataOf(cid).scores[c.weapon.id .. (c.level - 1)]
    if c.level > 1 and not (before and before.medal > 0) then return fail('err_locked') end
    local station, err = begin(src, place) -- after the database: the answer has to be true at the moment of the start
    if not station then return err end
    R.start(place, { { src = src, station = station } }, { kind = 'solo', challenge = c, weapon = c.weapon, def = c.def })
    return { ok = true }
end)

Callback.register('test', function(src, place)
    place = int(place, 1, #Places)
    local cid = core:GetCitizenId(src)
    if not cid then return GENERIC end
    local l = R.licence(src)
    if not l then return fail('err_no_licences') end
    if l.blocked then return fail('err_licence_blocked', l.blocked) end
    if l.tested then return fail('err_tested') end
    local step = dataOf(cid).steps + 1
    local def = Config.Test.steps[step]
    if not def then return GENERIC end
    local station, err = begin(src, place)
    if not station then return err end
    R.start(place, { { src = src, station = station } }, { kind = 'test', step = step, weapon = Course.weapon[Config.Test.weapon], def = def })
    return { ok = true }
end)

-- The last step: the licence itself. rsg-weaponplant checks the test, the police and the price, and takes the money.
Callback.register('licence', function(src, place, price)
    place = int(place, 1, #Places)
    if not place or R.where[src] then return GENERIC end
    if core:IsDead(src) ~= false or R.held(src) then return fail('err_now') end
    local far = R.distance(src, Places[place].door)
    if not far or far > 10.0 then return fail('err_far') end
    local res = plant('BuyLicence', src, price) or GENERIC
    return { ok = res.ok == true, err = res.err, arg = (res.args or {})[1] }
end)

---------------------------------------------------------------- matches that wait for a second player
function R.close(o, key)
    if R.open[o.place] ~= o then return end
    R.open[o.place] = nil
    if R.where[o.src] == o then R.where[o.src] = nil end
    TriggerClientEvent('rsg-range:client:state', o.src, nil)
    if key then R.notify(o.src, key, 'info') end
end

Callback.register('host', function(src, place, bet, wins, match, weapon)
    place, bet = int(place, 1, #Places), int(bet, 0, Config.MaxBet)
    if not place or not has(Config.Wins, wins) or type(match) ~= 'string' or not MATCH[match] or type(weapon) ~= 'string' or not Course.weapon[weapon] then return GENERIC end
    if not bet then return fail('err_bet', Config.MaxBet) end
    if R.where[src] then return fail('err_busy') end
    if R.open[place] then return fail('err_taken') end
    local bad = unfit(src, place)
    if bad then return fail(bad) end
    if bet > (core:GetMoney(src, Config.PayWith) or 0) then return fail('err_money') end
    R.nextId = R.nextId + 1
    local o = { id = R.nextId, place = place, src = src, name = R.name(src), bet = bet, wins = wins, match = match, weapon = weapon, till = os.time() + Config.WaitMinutes * 60 }
    R.open[place], R.where[src] = o, o
    TriggerClientEvent('rsg-range:client:state', src, { place = place, waiting = true, bet = bet, left = Config.WaitMinutes * 60000 })
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        local far = id ~= src and core:GetCitizenId(id) and R.distance(id, Places[place].door)
        if far and far <= Config.AnnounceRange then R.notify(id, bet > 0 and 'announce_bet' or 'announce', 'info', o.name, bet) end
    end
    return { ok = true }
end)

-- The id is that of the offer this player saw, so the bet cannot change under their hands.
Callback.register('join', function(src, place, id)
    place = int(place, 1, #Places)
    local o = place and R.open[place]
    if not o or o.id ~= id then return fail('err_gone') end
    if R.where[src] then return fail('err_busy') end
    local bad = unfit(src, place)
    if bad then return fail(bad) end
    if next(R.at[place]) then return fail('err_in_use') end
    if o.bet > (core:GetMoney(src, Config.PayWith) or 0) then return fail('err_money') end
    bad = unfit(o.src, place)
    if bad then return fail(bad == 'err_armed' and 'err_host_armed' or 'err_host') end
    if o.bet > 0 then
        if not core:RemoveMoney(o.src, Config.PayWith, o.bet, 'transfer:range') then
            R.close(o, 'host_money')
            return fail('err_gone')
        end
        if not core:RemoveMoney(src, Config.PayWith, o.bet, 'transfer:range') then
            core:AddMoney(o.src, Config.PayWith, o.bet, 'transfer:range_back')
            return fail('err_money')
        end
    end
    R.open[place] = nil
    R.start(place, { { src = o.src, station = 1 }, { src = src, station = 2 } }, { kind = 'match', weapon = Course.weapon[o.weapon], def = MATCH[o.match], bet = o.bet, winsTo = o.wins })
    return { ok = true }
end)

-- Stops waiting, or gives up the round.
Callback.register('leave', function(src)
    local o = R.where[src]
    if not o then return fail('err_none') end
    if o.sides then R.quit(o, src, 'left') else R.close(o) end
    return { ok = true }
end)

---------------------------------------------------------------- the clock
CreateThread(function()
    local slow = 0
    while true do
        local now, list = GetGameTimer(), {}
        for _, stations in ipairs(R.at) do for _, s in pairs(stations) do list[s] = true end end
        local check = now >= slow
        if check then slow = now + 1000 end
        for s in pairs(list) do
            local ok, err = pcall(R.tick, s, now, check)
            if not ok then print(('^1[rsg-range] %s^0'):format(tostring(err))) end
        end
        if check then
            local open = {}
            for _, o in pairs(R.open) do open[#open + 1] = o end
            for _, o in ipairs(open) do
                local far = R.distance(o.src, Places[o.place].door)
                if os.time() > o.till then R.close(o, 'nobody_came')
                elseif not far or far > Config.WaitRange then R.close(o, 'wait_left') end
            end
        end
        Wait(next(list) and 50 or 500)
    end
end)

---------------------------------------------------------------- coming and going
local function gone(src)
    local o = R.where[src]
    if o then
        if o.sides then R.quit(o, src, 'gone') else R.close(o) end
        R.where[src] = nil
    end
    if R.cid[src] then R.data[R.cid[src]], R.cid[src] = nil, nil end
end
AddEventHandler('rsg-core:server:playerUnloaded', function(src) gone(src) end)
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if type(cid) ~= 'string' then return end
    R.data[cid] = nil
    MySQL.update('DELETE FROM rsg_range_players WHERE citizenid = ?', { cid })
    MySQL.update('DELETE FROM rsg_range_scores WHERE citizenid = ?', { cid })
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    for _, stations in ipairs(R.at) do for _, s in pairs(stations) do R.refund(s) end end
end)

MySQL.ready(function()
    if Config.AutoDatabase then
        for statement in (LoadResourceFile(RES, 'sql/rsg-range.sql') or ''):gmatch('[^;]+') do
            if statement:find('CREATE') then MySQL.query.await(statement) end
        end
    end
    R.ready = true
end)

exports('IsShooting', function(src)
    local o = R.where[tonumber(src)]
    return o ~= nil and o.sides ~= nil
end)

---------------------------------------------------------------- staff
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return end
        if not IsPlayerAceAllowed(src, Config.Ace) then return R.notify(src, 'err_access', 'error') end
        local cid = core:GetCitizenId(src)
        if not cid or not R.ready then return end
        if args[1] == 'pass' then
            if not R.setTested(src) then return R.notify(src, 'err_no_licences', 'error') end
            R.saveSteps(cid, 0)
        elseif args[1] == 'reset' then
            R.saveSteps(cid, 0)
            plant('SetTested', src, false)
        else return R.notify(src, 'err_usage', 'info') end
        R.log(Config.LogLicence, 'admin', src, 'Staff command for the licence test', 'admin', { { name = 'Command', value = args[1] } })
        R.notify(src, 'saved', 'success')
    end, false)
end
