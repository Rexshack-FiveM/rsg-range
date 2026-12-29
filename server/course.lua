-- What a round is made of: groups of targets ("waves"), and the points for a hit.
Course = {}
Course.weapon, Course.solo = {}, {}
for _, w in ipairs(Config.Weapons) do Course.weapon[w.id] = w end
Course.order = {} -- ids of the solo challenges
for _, w in ipairs(Config.Weapons) do
    for level, def in ipairs(Config.Levels) do
        local id = w.id .. level
        Course.solo[id] = { id = id, weapon = w, level = level, def = def }
        Course.order[#Course.order + 1] = id
    end
end

local ARMS = { 'normal', 'short', 'long' }
local function shuffled(list)
    local out = { table.unpack(list) }
    for i = #out, 2, -1 do
        local j = math.random(i)
        out[i], out[j] = out[j], out[i]
    end
    return out
end
local function other(max, not_)
    local v = math.random(max - 1)
    return v >= not_ and v + 1 or v
end

-- Targets of one wave never hang behind each other, so every one can be hit from the line.
function Course.build(def, weapon)
    local waves = {}
    for n = 1, def.waves do
        local list = {}
        local columns = shuffled(def.lanes and { 1, 2 } or { 1, 2, 3, 4, 5 })
        for k = 1, math.min(#columns, def.shoot + (def.hold or 0)) do
            local t = { id = #list + 1, row = math.random(4), column = columns[k], arm = ARMS[math.random(#ARMS)], hold = k > def.shoot or nil, hp = weapon.hp, far = weapon.far }
            if t.hold then t.hp = 1 end
            if def.move then t.to, t.secs = { row = other(4, t.row), column = def.lanes and t.column or other(5, t.column) }, def.move end
            list[#list + 1] = t
            if def.lanes then -- the same for the other player, mirrored
                t.side = 1
                local m = {}
                for key, v in pairs(t) do m[key] = v end
                m.id, m.side, m.column = #list + 1, 2, 6 - t.column
                if t.to then m.to = { row = t.to.row, column = 6 - t.to.column } end
                list[#list + 1] = m
            end
        end
        waves[n] = { stay = math.floor(def.stay * weapon.slow * 1000), list = list }
    end
    return waves
end

-- Hits that are needed to shoot everything down, for one player.
function Course.hits(def, weapon) return def.waves * def.shoot * weapon.hp end
function Course.best(def, weapon) return Course.hits(def, weapon) * Rings[1][2] end
function Course.goals(def, weapon)
    local out, best = {}, Course.best(def, weapon)
    for i, share in ipairs(weapon.spread and Config.ShotgunMedals or Config.Medals) do out[i] = math.ceil(best * share / 10) * 10 end
    return out
end

-- Points for a hit d metres from the middle, or nil for a miss.
function Course.points(d, weapon)
    if weapon.spread then return d <= weapon.spread and Rings[1][2] or nil end
    for _, r in ipairs(Rings) do if d <= r[1] then return r[2] end end
end
