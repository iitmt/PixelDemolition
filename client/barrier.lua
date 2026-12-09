local BC = Config.Barrier
local QBCore = exports['qb-core']:GetCoreObject()

local list = {}
local ents = {}
local placing = false
local hashes = {}

local function loadHash(model)
    if hashes[model] ~= nil then return hashes[model] or nil end
    local h = GetHashKey(model)
    if not IsModelInCdimage(h) then
        hashes[model] = false
        return nil
    end
    RequestModel(h)
    local t = GetGameTimer() + 8000
    while not HasModelLoaded(h) and GetGameTimer() < t do Wait(0) end
    hashes[model] = HasModelLoaded(h) and h or false
    return hashes[model] or nil
end

local function despawn(id)
    local e = ents[id]
    if e and DoesEntityExist(e) then DeleteObject(e) end
    ents[id] = nil
end

local function spawn(b)
    local cfg = BC.models[b.m]
    local h = cfg and loadHash(cfg.model)
    if not h then return nil end
    local e = CreateObjectNoOffset(h, b.x, b.y, b.z, false, false, false)
    if e == 0 then return nil end
    SetEntityHeading(e, b.h)
    SetEntityCoordsNoOffset(e, b.x, b.y, b.z, false, false, false)
    FreezeEntityPosition(e, true)
    SetEntityInvincible(e, true)
    SetEntityLodDist(e, 200)
    return e
end

local function pickup(id)
    local b = list[id]
    if not b then return end
    local ped = PlayerPedId()
    TaskTurnPedToFaceCoord(ped, b.x, b.y, b.z, 500)
    Wait(500)
    RequestAnimDict('random@domestic')
    local t = GetGameTimer() + 3000
    while not HasAnimDictLoaded('random@domestic') and GetGameTimer() < t do Wait(0) end
    TaskPlayAnim(ped, 'random@domestic', 'pickup_low', 4.0, -4.0, 1200, 0, 0, false, false, false)
    Wait(900)
    TriggerServerEvent('pbr:barrierRemove', id)
end

local function register(b)
    Interact.Add('pbr:barrier:' .. b.id, {
        title = (BC.models[b.m] and BC.models[b.m].label) or 'Barrier',
        coords = vector3(b.x, b.y, b.z + 0.7),
        showDistance = 4.0,
        useDistance = 2.2,
        options = {
            {
                label = 'Pick Up',
                hold = 700,
                canInteract = function() return not placing and PbrIsPolice(Config.Barrier) end,
                action = function() pickup(b.id) end
            }
        }
    })
end

RegisterNetEvent('pbr:barriers', function(data)
    local seen = {}
    for _, b in ipairs(data or {}) do
        seen[b.id] = true
        local old = list[b.id]
        if not old or old.x ~= b.x or old.y ~= b.y or old.z ~= b.z or old.h ~= b.h or old.m ~= b.m then
            despawn(b.id)
            list[b.id] = b
            register(b)
        end
    end
    for id in pairs(list) do
        if not seen[id] then
            despawn(id)
            list[id] = nil
            Interact.Remove('pbr:barrier:' .. id)
        end
    end
end)

CreateThread(function()
    while not Interact do Wait(100) end
    TriggerServerEvent('pbr:barrierRequest')
    while true do
        local pc = GetEntityCoords(PlayerPedId())
        for id, b in pairs(list) do
            local near = #(pc - vector3(b.x, b.y, b.z)) < BC.streamDistance
            local e = ents[id]
            if near and not (e and DoesEntityExist(e)) then
                ents[id] = spawn(b)
            elseif not near and e then
                despawn(id)
            end
        end
        Wait(1000)
    end
end)

local function buttons(entries)
    local sf = RequestScaleformMovie('instructional_buttons')
    local t = GetGameTimer() + 2000
    while not HasScaleformMovieLoaded(sf) and GetGameTimer() < t do Wait(0) end
    BeginScaleformMovieMethod(sf, 'CLEAR_ALL')
    EndScaleformMovieMethod()
    BeginScaleformMovieMethod(sf, 'SET_CLEAR_SPACE')
    ScaleformMovieMethodAddParamInt(200)
    EndScaleformMovieMethod()
    for i, en in ipairs(entries) do
        BeginScaleformMovieMethod(sf, 'SET_DATA_SLOT')
        ScaleformMovieMethodAddParamInt(i - 1)
        for k = #en.controls, 1, -1 do
            ScaleformMovieMethodAddParamPlayerNameString(GetControlInstructionalButton(0, en.controls[k], true))
        end
        BeginTextCommandScaleformString('STRING')
        AddTextComponentSubstringKeyboardDisplay(en.label)
        EndTextCommandScaleformString()
        EndScaleformMovieMethod()
    end
    BeginScaleformMovieMethod(sf, 'DRAW_INSTRUCTIONAL_BUTTONS')
    EndScaleformMovieMethod()
    return sf
end

local function rotToDir(r)
    local x, z = math.rad(r.x), math.rad(r.z)
    local c = math.abs(math.cos(x))
    return vector3(-math.sin(z) * c, math.cos(z) * c, math.sin(x))
end

local function aimPoint(ped, ignore)
    local cam = GetGameplayCamCoord()
    local dir = rotToDir(GetGameplayCamRot(2))
    local far = cam + dir * (BC.maxDistance + 12.0)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(cam.x, cam.y, cam.z, far.x, far.y, far.z, 1 + 16, ignore, 7)
    local _, hit, pos = GetShapeTestResult(ray)
    if hit ~= 1 and hit ~= true then return nil end
    return pos
end

local CONTROLS = { 14, 15, 16, 17, 24, 25, 37, 44, 45, 140, 141, 142, 143, 174, 175, 176, 177, 191, 194, 199, 200, 201, 202, 257, 263, 264 }

local function place()
    if placing then return end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then return QBCore.Functions.Notify('Get out of the vehicle first.', 'error') end
    placing = true
    Interact.Lock(true)
    local idx = 1
    while idx <= #BC.models and not loadHash(BC.models[idx].model) do idx = idx + 1 end
    if idx > #BC.models then
        placing = false
        Interact.Lock(false)
        return QBCore.Functions.Notify('No barrier models available.', 'error')
    end
    local heading = (GetEntityHeading(ped) + 180.0) % 360.0
    local ghost
    local function makeGhost()
        if ghost and DoesEntityExist(ghost) then DeleteObject(ghost) end
        local pc = GetEntityCoords(ped)
        ghost = CreateObjectNoOffset(loadHash(BC.models[idx].model), pc.x, pc.y, pc.z - 5.0, false, false, false)
        SetEntityCollision(ghost, false, false)
        SetEntityAlpha(ghost, 170, false)
        FreezeEntityPosition(ghost, true)
    end
    local function cycle(dir)
        local n = #BC.models
        for _ = 1, n do
            idx = ((idx - 1 + dir) % n) + 1
            if loadHash(BC.models[idx].model) then break end
        end
        makeGhost()
        PlaySoundFrontend(-1, 'NAV_LEFT_RIGHT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    end
    makeGhost()
    local sf = buttons({
        { controls = { 24 }, label = 'Place' },
        { controls = { 25 }, label = 'Cancel' },
        { controls = { 15, 14 }, label = 'Rotate' },
        { controls = { 21 }, label = 'Fine rotate' },
        { controls = { 174, 175 }, label = 'Change barrier' },
        { controls = { 47 }, label = 'Face me' }
    })
    local result
    while placing do
        for _, c in ipairs(CONTROLS) do DisableControlAction(0, c, true) end
        DrawScaleformMovieFullscreen(sf, 255, 255, 255, 255, 0)
        if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then break end
        local step = IsControlPressed(0, 21) and BC.fineStep or BC.rotateStep
        if IsDisabledControlJustPressed(0, 15) then heading = (heading + step) % 360.0 end
        if IsDisabledControlJustPressed(0, 14) then heading = (heading - step) % 360.0 end
        if IsDisabledControlJustPressed(0, 174) then cycle(-1) end
        if IsDisabledControlJustPressed(0, 175) then cycle(1) end
        if IsControlJustPressed(0, 47) then heading = (GetEntityHeading(ped) + 180.0) % 360.0 end
        local pos = aimPoint(ped, ghost)
        local pc = GetEntityCoords(ped)
        local valid = false
        if pos then
            local d = #(vector2(pos.x, pos.y) - vector2(pc.x, pc.y))
            if d > BC.maxDistance then
                local dir = (vector2(pos.x, pos.y) - vector2(pc.x, pc.y)) / d
                local nx, ny = pc.x + dir.x * BC.maxDistance, pc.y + dir.y * BC.maxDistance
                local found, z = GetGroundZFor_3dCoord(nx, ny, pos.z + 2.0, false)
                pos = vector3(nx, ny, (found and z) or pos.z)
            end
            SetEntityCoordsNoOffset(ghost, pos.x, pos.y, pos.z, false, false, false)
            SetEntityHeading(ghost, heading)
            PlaceObjectOnGroundProperly(ghost)
            local g = GetEntityCoords(ghost)
            valid = math.abs(g.z - pc.z) < 4.0
            local r, gr = valid and 40 or 230, valid and 220 or 40
            DrawMarker(25, g.x, g.y, g.z + 0.03, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.4, 1.4, 1.0, r, gr, 60, 140, false, false, 2, false, nil, nil, false)
            SetEntityAlpha(ghost, valid and 190 or 90, false)
        end
        SetTextFont(4)
        SetTextScale(0.45, 0.45)
        SetTextColour(255, 255, 255, 230)
        SetTextOutline()
        SetTextCentre(true)
        BeginTextCommandDisplayText('STRING')
        AddTextComponentSubstringPlayerName(('%s  %d/%d'):format(BC.models[idx].label, idx, #BC.models))
        EndTextCommandDisplayText(0.5, 0.88)
        if IsDisabledControlJustPressed(0, 25) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then break end
        if valid and (IsDisabledControlJustPressed(0, 24) or IsDisabledControlJustPressed(0, 201)) then
            local g = GetEntityCoords(ghost)
            result = { m = idx, x = g.x, y = g.y, z = g.z, h = heading }
            break
        end
        Wait(0)
    end
    SetScaleformMovieAsNoLongerNeeded(sf)
    if ghost and DoesEntityExist(ghost) then DeleteObject(ghost) end
    if result then
        TaskTurnPedToFaceCoord(ped, result.x, result.y, result.z, 500)
        Wait(500)
        RequestAnimDict('random@domestic')
        local t = GetGameTimer() + 3000
        while not HasAnimDictLoaded('random@domestic') and GetGameTimer() < t do Wait(0) end
        TaskPlayAnim(ped, 'random@domestic', 'pickup_low', 4.0, -4.0, 1200, 0, 0, false, false, false)
        Wait(900)
        TriggerServerEvent('pbr:barrierPlace', result.m, { x = result.x, y = result.y, z = result.z }, result.h)
        PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    end
    for _ = 1, 10 do
        DisableControlAction(0, 24, true)
        DisableControlAction(0, 25, true)
        DisableControlAction(0, 200, true)
        Wait(0)
    end
    placing = false
    Interact.Lock(false)
end

RegisterNetEvent('pbr:barrierMode', function()
    CreateThread(place)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(ents) do despawn(id) end
end)
