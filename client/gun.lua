-- The shooter: the way to the line, the lent gun, and where the shots go.
local UNARMED = `WEAPON_UNARMED`
local DOOR = `v_ilev_gc_door01`
local lentGun = nil

-- rsg-inventory takes away every weapon it did not give itself, so the gun is lent through it.
local function lend(weapon)
    if GetResourceState('rsg-inventory') ~= 'started' then return true end
    return (pcall(function() exports['rsg-inventory']:LendWeapon(weapon) end))
end
local function ownWeapon()
    if GetResourceState('rsg-inventory') ~= 'started' then return false end
    local ok, w = pcall(function() return exports['rsg-inventory']:GetCurrentWeapon() end)
    return ok and w ~= nil
end
function Range.returnGun()
    if not lentGun then return end
    local ped = PlayerPedId()
    if HasPedGotWeapon(ped, lentGun, false) and not ownWeapon() then
        SetPedAmmo(ped, lentGun, 0)
        RemoveWeaponFromPed(ped, lentGun)
        SetCurrentPedWeapon(ped, UNARMED, true)
    end
    lentGun = nil
    lend(nil)
end
local function takeGun(ped, hash, rounds)
    if not lentGun and not lend(hash) then return false end
    lentGun = hash
    if not HasPedGotWeapon(ped, hash, false) then
        GiveWeaponToPed(ped, hash, 0, false, true)
        SetPedAmmo(ped, hash, rounds)
    end
    if GetSelectedPedWeapon(ped) ~= hash then SetCurrentPedWeapon(ped, hash, true) end
    return true
end

local OFF = { 21, 22, 23, 30, 31, 32, 33, 34, 35, 36, 44, 140, 141, 142, 143, 263, 264, 75, 26 } -- walking, jumping, cover, fists, cars, looking behind
local function weaponOf(id) for _, w in ipairs(Config.Weapons) do if w.id == id then return w end end end

function Range.begin(s)
    local place, w = Places[s.place], weaponOf(s.weapon)
    local spot, hash = place.stations[s.station], GetHashKey(w.hash)
    DoScreenFadeOut(300)
    RequestScriptAudioBank('SCRIPT\\HUD_321_GO', false, -1)
    while not IsScreenFadedOut() do Wait(0) end
    if Range.session == s then
        local ped = PlayerPedId()
        SetStateOfClosestDoorOfType(DOOR, place.door.x, place.door.y, place.door.z, false, 0.0, false) -- or nobody gets out
        ClearPedTasksImmediately(ped)
        SetEntityCoords(ped, spot.x, spot.y, spot.z, false, false, false, false)
        SetEntityHeading(ped, place.heading)
        SetGameplayCamRelativeHeading(0.0)
        SetGameplayCamRelativePitch(0.0, 1.0)
        Wait(300)
        Range.loadTargets()
    end
    DoScreenFadeIn(300)

    local h = math.rad(place.heading)
    local facing = vector3(-math.sin(h), math.cos(h), 0.0)
    local round, own, warned = nil, false, false
    local leaveAt, told, last
    while Range.session == s do
        local ped, now = PlayerPedId(), GetGameTimer()
        for _, c in ipairs(OFF) do DisableControlAction(0, c, true) end
        own = ownWeapon()
        if own then
            if not warned then Range.notify('err_own', 'warn') end
            warned = true
        elseif not IsEntityDead(ped) then
            warned = false
            local fresh = round ~= s.rounds or s.refill -- a new round begins with all its bullets
            if takeGun(ped, hash, told or s.rounds or 0) and fresh and s.rounds then
                round, s.refill = s.rounds, false
                SetPedAmmo(ped, hash, s.rounds)
                SetAmmoInClip(ped, hash, math.min(s.rounds, GetMaxAmmoInClip(ped, hash, true)))
            end
        end
        -- The gun only fires while the targets come, and only down the hall.
        local aside = math.abs((GetGameplayCamRot(2).z - place.heading + 180.0) % 360.0 - 180.0)
        if own or not s.live or aside > Config.AimLimit then
            DisablePlayerFiring(PlayerId(), true)
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 257, true)
        elseif not own then
            local hit, at = GetPedLastWeaponImpactCoord(ped)
            if hit and at ~= last then
                last = at
                Range.shot(GetPedBoneCoords(ped, 57005, 0.0, 0.0, 0.0), at, facing, w.spread or Rings[#Rings][1])
            end
        end
        if not own and round then
            local left = GetAmmoInPedWeapon(ped, hash)
            if left ~= told then
                told = left
                Range.send('ammo', { left = left })
            end
        end
        if IsControlPressed(0, 194) and not IsPauseMenuActive() and not IsNuiFocused() then
            leaveAt = leaveAt or now + 1500
            if now >= leaveAt then
                leaveAt = now + 5000
                CreateThread(function() Callback.await('leave') end)
            end
        else leaveAt = nil end
        Wait(0)
    end
    if not Range.session then Range.returnGun() end -- a new round may have begun already
    Range.idle()
end
