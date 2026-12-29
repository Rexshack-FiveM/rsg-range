-- The targets: objects only this player's game knows, built as the game's own shooting range builds them. The server says which ones come.
-- hanging: how far the board hangs below the arm. Its mark is the middle of the target, attached to the board.
local ARMS = {
    normal = { model = `prop_target_arm`, hanging = -0.76 },
    long = { model = `prop_target_arm_long`, hanging = -1.117 },
    short = { model = `prop_target_arm_sm`, hanging = -0.45 },
}
local BOARD, MARK = `prop_target_backboard`, `prop_target_comp_wood`
local BOARD2, MARK2 = `prop_target_backboard_b`, `prop_target_comp_metal` -- for targets that must not be hit
local DROP, FLIP, FOLD = 350, 300, 450 -- ms: coming down, turning away after the last hit, going up again

local up = {}        -- { all targets on show }
local running = false
local loaded = false

local function load()
    if loaded then return true end
    local models = { BOARD, MARK, BOARD2, MARK2 }
    for _, a in pairs(ARMS) do models[#models + 1] = a.model end
    for _, m in ipairs(models) do if not IsModelInCdimage(m) then return false end RequestModel(m) end
    local till = GetGameTimer() + 5000
    for _, m in ipairs(models) do
        while not HasModelLoaded(m) do
            if GetGameTimer() > till then return false end
            Wait(0)
        end
    end
    RequestScriptAudioBank('SCRIPT\\TARGET_PRACTICE', false, -1)
    loaded = true
    return true
end
Range.loadTargets = load
local function unload()
    if not loaded then return end
    loaded = false
    for _, a in pairs(ARMS) do SetModelAsNoLongerNeeded(a.model) end
    for _, m in ipairs({ BOARD, MARK, BOARD2, MARK2 }) do SetModelAsNoLongerNeeded(m) end
end

local function object(model, at)
    local o = CreateObjectNoOffset(model, at.x, at.y, at.z, false, false, false)
    SetEntityCollision(o, true, true)
    return o
end
local function remove(t)
    for _, o in ipairs({ t.mark, t.board, t.arm }) do if DoesEntityExist(o) then DeleteEntity(o) end end
end
local function make(place, def, session, wave, now, stay)
    local p, arm = Places[place], ARMS[def.arm] or ARMS.normal
    local from = SlotAt(place, def.far, def.row, def.column)
    local t = { id = def.id, session = session, wave = wave, hp = def.hp, hold = def.hold, side = def.side, turn = p.turn, from = from, shown = now, ends = now + stay }
    if def.to then t.to, t.secs = SlotAt(place, def.far, def.to.row, def.to.column), def.secs end
    t.arm = object(arm.model, from)
    t.board = object(def.hold and BOARD2 or BOARD, from)
    t.mark = object(def.hold and MARK2 or MARK, from)
    FreezeEntityPosition(t.arm, true)
    SetEntityRotation(t.arm, -90.0, 0.0, t.turn, 2, true)
    t.hanging = arm.hanging
    AttachEntityToEntity(t.board, t.arm, 0, 0.0, 0.007, t.hanging, 0.0, 0.0, 180.0, false, false, false, false, 2, true)
    AttachEntityToEntity(t.mark, t.board, 0, 0.0, -0.04, -0.41, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
    PlaySoundFromEntity(-1, 'TARGET_PRACTICE_FLIP_MASTER', t.arm, 0, false, 0)
    return t
end

local function label(t, text)
    local at = GetEntityCoords(t.mark)
    SetDrawOrigin(at.x, at.y, at.z + 0.42, 0)
    SetTextFont(4)
    SetTextScale(0.0, 0.42)
    SetTextColour(255, 255, 255, 255)
    SetTextCentre(true)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.0, 0.0)
    ClearDrawOrigin()
end

-- Moves everything that is on show, until nothing is left.
local function run()
    if running then return end
    running = true
    CreateThread(function()
        local holdText = L('hold_fire')
        while next(up) do
            local now = GetGameTimer()
            for i = #up, 1, -1 do
                local t = up[i]
                if not t.gone and now >= t.ends then t.gone = now end
                if t.gone and now - t.gone > FOLD then
                    remove(t)
                    table.remove(up, i)
                else
                    local pitch = 0.0
                    if t.gone then pitch = -90.0 * math.min(1.0, (now - t.gone) / FOLD)
                    elseif now - t.shown < DROP then pitch = -90.0 * (1.0 - (now - t.shown) / DROP) end
                    if t.hit and not t.gone then -- a little swing after every hit
                        local s = (now - t.hit) / 1000
                        if s < 0.8 then pitch = pitch + math.sin(s * 22.0) * 6.0 * (0.8 - s) end
                    end
                    SetEntityRotation(t.arm, pitch, 0.0, t.turn, 2, true)
                    if t.to and not t.gone then
                        local share = math.min(1.0, math.max(0, now - t.shown - DROP) / (t.secs * 1000))
                        local at = t.from + (t.to - t.from) * share
                        SetEntityCoordsNoOffset(t.arm, at.x, at.y, at.z, false, false, false)
                    end
                    if t.dead and not t.turned then
                        local share = math.min(1.0, (now - t.dead) / FLIP)
                        AttachEntityToEntity(t.board, t.arm, 0, 0.0, 0.007, t.hanging, 0.0, 0.0, 180.0 * (1.0 - share), false, false, false, false, 2, true)
                        if share >= 1.0 then t.turned = true end
                    end
                    if t.hold and not t.dead and not t.gone then label(t, holdText) end
                end
            end
            Wait(0)
        end
        running = false
        if not Range.session then unload() end
    end)
end

RegisterNetEvent('rsg-range:client:wave', function(session, place, w)
    if not load() then return end
    local now = GetGameTimer()
    for _, def in ipairs(w.list) do up[#up + 1] = make(place, def, session, w.n, now, w.stay) end
    if Range.session and Range.session.id == session then Range.send('wave', { n = w.n, of = w.of, stay = w.stay }) end
    run()
end)
local function away(match)
    local now = GetGameTimer()
    for _, t in ipairs(up) do if not t.gone and match(t) then t.gone = now end end
end
RegisterNetEvent('rsg-range:client:down', function(session, wave) away(function(t) return t.session == session and t.wave == wave end) end)
RegisterNetEvent('rsg-range:client:clear', function(session) away(function(t) return t.session == session end) end)

-- hp: hits this target still takes.
local function struck(t, hp)
    if hp >= t.hp then return end
    t.hp, t.hit = hp, GetGameTimer()
    if hp <= 0 and not t.dead then
        t.dead = t.hit
        PlaySoundFromEntity(-1, 'TARGET_PRACTICE_FLIP_MASTER', t.arm, 0, false, 0)
    end
end
RegisterNetEvent('rsg-range:client:hit', function(session, wave, id, hp)
    for _, t in ipairs(up) do if t.session == session and t.wave == wave and t.id == id then return struck(t, hp) end end
end)

-- A shot from one point to where it landed. Tells the server which target of this round it went through first.
-- reach: metres from the middle that count.
function Range.shot(from, to, facing, reach)
    local s = Range.session
    local way = to - from
    local long = #way
    if not s or long < 0.5 then return end
    local best, share, far
    for _, t in ipairs(up) do
        if t.session == s.id and t.hp > 0 and not t.gone and GetGameTimer() - t.shown >= DROP and (not t.side or t.side == s.side) then
            local at = GetEntityCoords(t.mark)
            local across = way.x * facing.x + way.y * facing.y
            if across > 0.01 then
                local k = ((at.x - from.x) * facing.x + (at.y - from.y) * facing.y) / across -- where the shot crosses the plane of the target
                local d = #(from + way * k - at)
                if k > 0.0 and k <= 1.0 + 0.2 / long and d <= reach and (not share or k < share) then best, share, far = t, k, d end
            end
        end
    end
    if not best then return end
    struck(best, best.hp - 1)
    TriggerServerEvent('rsg-range:server:hit', s.id, best.wave, best.id, far)
end

function Range.idle() if not next(up) and not Range.session then unload() end end
function Range.sweep()
    for _, t in ipairs(up) do remove(t) end
    up = {}
    unload()
end
