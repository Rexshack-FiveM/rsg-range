-- The page at the door of the range, the score on the screen and the messages. The server decides everything that matters.
Range = { session = nil }             -- session: the round this player is in, as the server started it
local page, opening = nil, false      -- page: the range the page is open for
local waiting = nil                   -- an open match of this player
local blips, zones = {}, {}
local loggedIn = exports['rsg-core']:GetPlayerData() ~= nil
local GENERIC = { ok = false, err = 'err_generic' }
local WEAPONS, LEVELS, STEPS, STEP_IDS, MATCHES = {}, {}, {}, {}, {} -- what the page needs of the config

for i, w in ipairs(Config.Weapons) do WEAPONS[i] = w.id end
for i, l in ipairs(Config.Levels) do LEVELS[i] = { targets = l.waves * l.shoot, hold = (l.hold or 0) > 0, move = l.move ~= nil } end
for i, s in ipairs(Config.Test.steps) do STEPS[i], STEP_IDS[i] = { id = s.id, need = s.need, targets = s.waves * s.shoot, rounds = s.rounds }, s.id end
for i, m in ipairs(Config.Matches) do MATCHES[i] = m.id end

function Range.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind or 'info', icon = 'star' }) end
function Range.send(action, data)
    data = data or {}
    data.action = action
    SendNUIMessage(data)
end
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

---------------------------------------------------------------- the page and the mouse
local function closePage()
    if not page then return end
    page = nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    Range.send('close')
end
-- result: what to show about the round that just ended.
local function open(i, result)
    if page or opening or not loggedIn or Range.session or IsPauseMenuActive() or IsNuiFocused() or IsEntityDead(PlayerPedId()) then return end
    opening = true
    local res = Callback.await('page', i) or GENERIC
    opening = false
    if not res.ok then return Range.notify(res.err, 'error') end
    if page or Range.session or IsNuiFocused() then return end
    page = i
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    Range.send('open', { labels = LocaleTable(), data = res, result = result,
        config = { maxBet = Config.MaxBet, bet = math.min(Config.DefaultBet, Config.MaxBet), wins = Config.Wins, weapons = WEAPONS, levels = LEVELS, steps = STEPS, matches = MATCHES, penalty = Config.HoldPenalty } })
    CreateThread(function()
        while page do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if IsEntityDead(PlayerPedId()) or Range.session then closePage() end
            Wait(0)
        end
    end)
end

RegisterNUICallback('close', function(_, cb) cb({}) closePage() end)
local ASKS = { page = {}, solo = { 'id' }, test = {}, licence = { 'price' }, host = { 'bet', 'wins', 'match', 'weapon' }, join = { 'id' }, leave = {} }
local STARTS = { solo = true, test = true, host = true, join = true, leave = true }
for name, f in pairs(ASKS) do
    RegisterNUICallback(name, function(d, cb)
        if not page or type(d) ~= 'table' then return cb(GENERIC) end
        local res = Callback.await(name, page, d[f[1] or ''], d[f[2] or ''], d[f[3] or ''], d[f[4] or '']) or GENERIC
        cb(res)
        if res.ok and STARTS[name] then closePage() end
    end)
end
RegisterNUICallback('top', function(d, cb) cb(page and type(d) == 'table' and Callback.await('top', d.id) or GENERIC) end)

---------------------------------------------------------------- the doors
local function forgetZones()
    if GetResourceState('rsg-target') == 'started' then for _, z in pairs(zones) do exports['rsg-target']:removeZone(z) end end
    zones = {}
end
local function makeZones()
    if next(zones) or not useTarget() then return end
    for i, p in ipairs(Places) do
        zones[i] = exports['rsg-target']:addSphereZone({ coords = p.door, radius = 1.0, name = 'rsg-range:' .. p.id, options = { {
            name = 'range_' .. p.id, label = L('target'), icon = 'fa-solid fa-bullseye', distance = 3.5,
            canInteract = function() return not page and not Range.session end, onSelect = function() CreateThread(function() open(i) end) end } } })
    end
end
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then zones = {} end end)

local function prompt()
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L('prompt'))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
CreateThread(function()
    for i, p in ipairs(Config.Blip and Places or {}) do
        blips[i] = AddBlipForCoord(p.door.x, p.door.y, p.door.z)
        SetBlipSprite(blips[i], Config.Blip.sprite)
        SetBlipColour(blips[i], Config.Blip.colour)
        SetBlipScale(blips[i], Config.Blip.scale)
        SetBlipAsShortRange(blips[i], true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(L('blip'))
        EndTextCommandSetBlipName(blips[i])
    end
    while true do
        local wait = 1000
        makeZones()
        if loggedIn and not useTarget() and not page and not Range.session then
            local pos = GetEntityCoords(PlayerPedId())
            for i, p in ipairs(Places) do
                local far = #(pos - p.door)
                if far < 15.0 then wait = math.min(wait, 250) end
                if far < 2.0 then
                    wait = 0
                    prompt()
                    if IsControlJustPressed(0, 38) then CreateThread(function() open(i) end) end
                end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- what the server says
function Range.panel()
    Range.send('panel', { labels = LocaleTable(), position = Config.PanelPosition, session = Range.session, waiting = waiting, steps = STEP_IDS, command = Config.LeaveCommand or nil })
end
RegisterNetEvent('rsg-range:client:state', function(s) -- waiting for an opponent, or not any more
    waiting = s
    Range.panel()
end)
RegisterNetEvent('rsg-range:client:start', function(s)
    waiting, Range.session = nil, s
    closePage()
    Range.panel()
    CreateThread(function() Range.begin(s) end)
end)
RegisterNetEvent('rsg-range:client:round', function(id, r)
    local s = Range.session
    if not s or s.id ~= id then return end
    s.rounds, s.live, s.refill = r.rounds, false, true
    Range.send('round', r)
    CreateThread(function()
        local till = GetGameTimer() + r.ms
        for n = 3, 1, -1 do
            Wait(math.max(0, till - n * 1000 - GetGameTimer()))
            if Range.session ~= s then return end
            Range.send('count', { n = n })
            PlaySoundFrontend(-1, '3_2_1', 'HUD_MINI_GAME_SOUNDSET', true)
        end
        Wait(math.max(0, till - GetGameTimer()))
        if Range.session ~= s then return end
        Range.send('count', { n = 0 })
        PlaySoundFrontend(-1, 'GO', 'HUD_MINI_GAME_SOUNDSET', true)
        s.live = true
    end)
end)
RegisterNetEvent('rsg-range:client:score', function(id, d) if Range.session and Range.session.id == id then Range.send('score', d) end end)
RegisterNetEvent('rsg-range:client:between', function(id, d)
    local s = Range.session
    if not s or s.id ~= id then return end
    s.live = false
    Range.send('between', d)
end)

local MEDALS = { 'MEDAL_BRONZE', 'MEDAL_SILVER', 'MEDAL_GOLD' }
RegisterNetEvent('rsg-range:client:over', function(r)
    Range.session = nil -- the loop in client/gun.lua takes the gun back
    Range.panel()
    local good = r.passed or r.won or (r.medal or 0) > 0
    if r.kind == 'match' then
        if r.draw then Range.notify(r.bet > 0 and 'draw_bet' or 'draw', 'info')
        elseif r.won then
            if r.why then Range.notify('won_gave_up', 'success', r.name) else Range.notify('won', 'success', r.name, r.score) end
            if r.bet > 0 then Range.notify('won_pot', 'success', r.bet * 2) end
        else
            if r.why then Range.notify('lost_' .. (r.why == 'far' and 'far' or 'left'), 'warn') else Range.notify('lost', 'warn', r.name) end
            if r.bet > 0 then Range.notify('lost_bet', 'warn', r.bet) end
        end
    elseif r.why == 'far' or r.why == 'left' or r.why == 'dead' or r.why == 'cuffed' or r.why == 'gone' then return Range.notify('stopped', 'info') end
    if good then PlaySoundFrontend(-1, MEDALS[r.medal or 3] or MEDALS[3], 'HUD_AWARDS', true) end
    if r.kind ~= 'match' then
        Wait(1200)
        open(r.place, r)
    end
end)

local paused = false
CreateThread(function() -- the score makes room for the pause menu
    while true do
        Wait(300)
        local now = (Range.session or waiting) ~= nil and IsPauseMenuActive()
        if now ~= paused then
            paused = now
            Range.send('hide', { hidden = paused })
        end
    end
end)
if Config.LeaveCommand then
    RegisterCommand(Config.LeaveCommand, function()
        local res = Callback.await('leave') or GENERIC
        if not res.ok then Range.notify(res.err, 'error') end
    end, false)
end

---------------------------------------------------------------- coming and going
local function clean()
    closePage()
    Range.session, waiting = nil, nil
    Range.panel()
end
AddEventHandler('rsg-core:client:dataChanged', function(data)
    local was = loggedIn
    loggedIn = data ~= nil and data ~= false
    if was and not loggedIn then clean() end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clean()
    Range.returnGun()
    Range.sweep()
    forgetZones()
    for _, b in pairs(blips) do RemoveBlip(b) end
end)
