local H = Config.Heist
local IT = Config.Items
local QBCore = exports['qb-core']:GetCoreObject()

local hs = {}
local props = {}
local groundCache = {}
local anchorCache = {}
local inv = { c4 = false, defuse = false }
local busy = false
local planting = false
local laptop = { open = false, prop = nil, dui = nil, cam = nil }
local LAP_W, LAP_H = 1024, 612
local wires = { open = false, hold = false, locked = false, id = nil, spot = nil, c = nil, cam = nil, cut = {}, hover = 0, result = nil, deadline = nil }
local FACE_W, FACE_H = 512, 256
local WIRE_U = { 80 / 512, 168 / 512, 256 / 512, 344 / 512, 432 / 512 }
local WIRE_V0, WIRE_V1 = 0.52, 0.9
local faces = {}
local bombDims = nil

for _, b in ipairs(Config.Bridges) do
    hs[b.id] = { broken = false, charges = {}, countdownEnd = nil }
    props[b.id] = {}
end

local function notify(msg, kind)
    QBCore.Functions.Notify(msg, kind or 'primary')
end

function PbrIsPolice(rules)
    local pd = QBCore.Functions.GetPlayerData()
    local job = pd and pd.job or {}
    local ok = (rules.jobs and rules.jobs[job.name]) or (rules.leoType and job.type == 'leo')
    if not ok then return false end
    if rules.requireDuty and not job.onduty then return false end
    return true
end


local function loadModel(model)
    local h = type(model) == 'number' and model or GetHashKey(model)
    if not IsModelInCdimage(h) then return nil end
    RequestModel(h)
    local t = GetGameTimer() + 8000
    while not HasModelLoaded(h) and GetGameTimer() < t do Wait(0) end
    return HasModelLoaded(h) and h or nil
end

local function loadDict(dict)
    RequestAnimDict(dict)
    local t = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < t do Wait(0) end
    return HasAnimDictLoaded(dict)
end

local function groundAt(x, y, z, ignore)
    local h = StartExpensiveSynchronousShapeTestLosProbe(x, y, z + 2.0, x, y, z - 8.0, 17, ignore or 0, 7)
    local _, hit, pos = GetShapeTestResult(h)
    if hit == 1 or hit == true then return pos.z end
    return nil
end

local function spotGround(b, i)
    local key = b.id .. ':' .. i
    if groundCache[key] then return groundCache[key], true end
    local sp = b.spots[i]
    local x, y = BridgeWorld(b, sp.s, sp.t, 0.0)
    local base = b.origin.z + (sp.z or 0.0)
    local z = groundAt(x, y, base + 4.0, PlayerPedId())
    if not z then return vector3(x, y, base + 1.5), false end
    local v = vector3(x, y, z)
    groundCache[key] = v
    return v, true
end

local function headingFromNormal(nx, ny)
    return (math.deg(math.atan(-nx, ny)) + 360.0) % 360.0
end

local function wallAnchor(b, i)
    local key = b.id .. ':' .. i
    local cached = anchorCache[key]
    if cached ~= nil then return cached or nil end
    local sp = b.spots[i]
    if sp.wall == false then
        anchorCache[key] = false
        return nil
    end
    local g, ok = spotGround(b, i)
    if not ok then return nil end
    local ped = PlayerPedId()
    local z = g.z + (sp.h or H.wallHeight)
    local best, bd
    for k = 0, 15 do
        local a = k * math.pi / 8.0
        local dx, dy = math.cos(a), math.sin(a)
        local r = StartExpensiveSynchronousShapeTestLosProbe(g.x, g.y, z, g.x + dx * H.wallReach, g.y + dy * H.wallReach, z, 17, ped, 7)
        local _, hit, pos, n = GetShapeTestResult(r)
        if (hit == 1 or hit == true) and n and math.abs(n.z) < 0.5 then
            local d = #(vector2(pos.x, pos.y) - vector2(g.x, g.y))
            if not bd or d < bd then
                local l = math.sqrt(n.x * n.x + n.y * n.y)
                best = { pos = vector3(pos.x + n.x / l * H.wallBack, pos.y + n.y / l * H.wallBack, pos.z), n = vector3(n.x / l, n.y / l, 0.0) }
                bd = d
            end
        end
    end
    anchorCache[key] = best or false
    return best
end

local function plantedCount(id)
    local n = 0
    for _ in pairs(hs[id].charges) do n = n + 1 end
    return n
end

local function spawnCharge(model, c)
    local hash = loadModel(model)
    if not hash then return nil end
    local e = CreateObjectNoOffset(hash, c.x, c.y, c.z, false, false, false)
    if e == 0 then return nil end
    if model == H.c4Model and not bombDims then
        local mn, mx = GetModelDimensions(hash)
        bombDims = { mn, mx }
    end
    if c.nx and c.ny then
        local rot = H.wallRot
        SetEntityRotation(e, rot.x, rot.y, headingFromNormal(c.nx, c.ny) + rot.z, 2, false)
        SetEntityCoordsNoOffset(e, c.x, c.y, c.z, false, false, false)
    else
        SetEntityHeading(e, c.h or 0.0)
        PlaceObjectOnGroundProperly(e)
    end
    FreezeEntityPosition(e, true)
    SetEntityInvincible(e, true)
    SetEntityCollision(e, false, false)
    SetEntityLodDist(e, 250)
    SetModelAsNoLongerNeeded(hash)
    return e
end

local function syncProps(id)
    local st = hs[id]
    local pr = props[id]
    for spot, e in pairs(pr) do
        local held = wires.hold and wires.id == id and wires.spot == spot
        if (not st.charges[spot] or st.broken) and not held then
            if DoesEntityExist(e) then DeleteObject(e) end
            pr[spot] = nil
        end
    end
    if st.broken then return end
    for spot, c in pairs(st.charges) do
        if not pr[spot] or not DoesEntityExist(pr[spot]) then
            pr[spot] = spawnCharge(H.c4Model, c)
        end
    end
end

local function clearAllProps()
    for _, pr in pairs(props) do
        for spot, e in pairs(pr) do
            if DoesEntityExist(e) then DeleteObject(e) end
            pr[spot] = nil
        end
    end
end

local function playLoop(dict, name)
    if dict and loadDict(dict) then
        TaskPlayAnim(PlayerPedId(), dict, name, 3.0, 3.0, -1, 1, 0, false, false, false)
    end
end

local function progress(name, label, time, anim)
    local p = promise.new()
    QBCore.Functions.Progressbar(name, label, time, false, true, {
        disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true
    }, anim and { animDict = anim.dict, anim = anim.name, flags = 1 } or {}, {}, {}, function()
        p:resolve(true)
    end, function()
        p:resolve(false)
    end)
    return Citizen.Await(p)
end

local function beepAt(x, y, z, kind)
    local B = H.beep
    local cam = GetFinalRenderedCamCoord()
    local dx, dy, dz = x - cam.x, y - cam.y, z - cam.z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    if d > B.range then return end
    local f = 1.0 - d / B.range
    local vol = B.volume * (0.15 + 0.85 * f * f)
    local pan = 0.0
    local flat = math.sqrt(dx * dx + dy * dy)
    if flat > 0.5 then
        local h = math.rad(GetFinalRenderedCamRot(2).z)
        pan = (dx * math.cos(h) + dy * math.sin(h)) / flat
        pan = math.max(-0.85, math.min(0.85, pan)) * math.min(1.0, flat / 4.0)
    end
    SendNUIMessage({ action = 'beep', vol = vol, pan = pan, kind = kind or 'armed', pitch = B.pitch })
end

local tool = nil

local function removeTool()
    if tool and DoesEntityExist(tool) then DeleteObject(tool) end
    tool = nil
end

local function attachTool()
    removeTool()
    if not H.cutterModel then return end
    local hash = loadModel(H.cutterModel)
    if not hash then return end
    local ped = PlayerPedId()
    local pc = GetEntityCoords(ped)
    tool = CreateObject(hash, pc.x, pc.y, pc.z, false, false, false)
    SetEntityCollision(tool, false, false)
    local A = H.cutterAttach
    AttachEntityToEntity(tool, ped, GetPedBoneIndex(ped, A.bone), A.pos.x, A.pos.y, A.pos.z, A.rot.x, A.rot.y, A.rot.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)
end

local function finish()
    removeTool()
    busy = false
    planting = false
    Interact.Lock(false)
    ClearPedTasks(PlayerPedId())
end

local function plant(b, i)
    if busy then return end
    local st = hs[b.id]
    if st.broken or st.charges[i] or st.countdownEnd then return end
    if not QBCore.Functions.HasItem(IT.c4) then return notify('You need a C4 Bomb.', 'error') end
    busy = true
    Interact.Lock(true)
    local ped = PlayerPedId()
    local anchor = wallAnchor(b, i)
    local g = spotGround(b, i)
    local target = anchor and anchor.pos or g
    TaskTurnPedToFaceCoord(ped, target.x, target.y, target.z, 700)
    Wait(700)

    planting = true
    LocalPlayer.state:set('pbrBag', false, true)
    local scene, bag, hand = nil, nil, nil
    local dict = H.placeAnim.dict
    local bagHash, c4Hash = loadModel(H.bagModel), loadModel(H.c4Model)
    if loadDict(dict) and bagHash and c4Hash then
        local pc = GetEntityCoords(ped)
        local rot = GetEntityRotation(ped, 2)
        scene = NetworkCreateSynchronisedScene(pc.x, pc.y, pc.z, rot.x, rot.y, rot.z, 2, false, false, 1065353216, 0, 1.3)
        bag = CreateObject(bagHash, pc.x, pc.y, pc.z, true, true, false)
        SetEntityCollision(bag, false, true)
        hand = CreateObject(c4Hash, pc.x, pc.y, pc.z + 0.2, true, true, false)
        SetEntityCollision(hand, false, true)
        local A = H.handAttach
        AttachEntityToEntity(hand, ped, GetPedBoneIndex(ped, A.bone), A.pos.x, A.pos.y, A.pos.z, A.rot.x, A.rot.y, A.rot.z, true, true, false, true, 1, true)
        NetworkAddPedToSynchronisedScene(ped, scene, dict, H.placeAnim.name, 1.5, -4.0, 1, 16, 1148846080, 0)
        NetworkAddEntityToSynchronisedScene(bag, scene, dict, 'bag_' .. H.placeAnim.name, 4.0, -8.0, 1)
        NetworkStartSynchronisedScene(scene)
    end

    local ok = progress('pbr_place', 'Placing C4 charge...', H.placeTime, nil)
    if hand and DoesEntityExist(hand) then
        DetachEntity(hand, true, true)
        DeleteObject(hand)
    end
    if bag and DoesEntityExist(bag) then DeleteObject(bag) end
    if scene then NetworkStopSynchronisedScene(scene) end
    if not ok then
        finish()
        return notify('Placement cancelled.', 'error')
    end

    local c
    if anchor then
        c = { x = anchor.pos.x, y = anchor.pos.y, z = anchor.pos.z, nx = anchor.n.x, ny = anchor.n.y, nz = 0.0, h = headingFromNormal(anchor.n.x, anchor.n.y) }
    else
        local front = GetOffsetFromEntityInWorldCoords(ped, 0.0, 0.65, 0.0)
        local gz = groundAt(front.x, front.y, front.z, ped) or g.z
        c = { x = front.x, y = front.y, z = gz, h = (GetEntityHeading(ped) + 180.0) % 360.0 }
    end
    local preview = spawnCharge(H.c4Model, c)
    if preview and not anchor then
        local p = GetEntityCoords(preview)
        c.x, c.y, c.z = p.x, p.y, p.z
    end

    local wiring = true
    CreateThread(function()
        while wiring do
            beepAt(c.x, c.y, c.z)
            Wait(700)
        end
    end)
    ok = progress('pbr_wire', 'Wiring detonator...', H.wireTime, H.wireAnim)
    wiring = false
    if preview and DoesEntityExist(preview) then DeleteObject(preview) end
    if not ok then
        finish()
        return notify('Wiring cancelled.', 'error')
    end
    local normal = c.nx and { x = c.nx, y = c.ny, z = 0.0 } or nil
    TriggerServerEvent('pbr:plant', b.id, i, { x = c.x, y = c.y, z = c.z }, c.h, normal)
    finish()
end

local function faceFor(key)
    local f = faces[key]
    if f then return f end
    local dui = CreateDui(('nui://%s/html/bomb.html'):format(GetCurrentResourceName()), FACE_W, FACE_H)
    if not dui or dui == 0 then return nil end
    local txd = 'pbr_face_' .. key:gsub('[^%w]', '_')
    local handle = CreateRuntimeTxd(txd)
    CreateRuntimeTextureFromDuiHandle(handle, 'face', GetDuiHandle(dui))
    f = { dui = dui, txd = txd, txn = 'face', sig = nil, born = GetGameTimer(), sleeping = false, lastSend = 0 }
    faces[key] = f
    return f
end

local function chargeNormal(c)
    if c.nx and c.ny then return c.nx, c.ny end
    local h = math.rad(c.h or 0.0)
    return -math.sin(h), math.cos(h)
end

local function faceQuad(c)
    local F = H.face
    local nx, ny = chargeNormal(c)
    local out, midZ, w = F.out, F.up, F.width
    if bombDims then
        local mn, mx = bombDims[1], bombDims[2]
        out = out or (mx.y + 0.006)
        midZ = midZ + (mn.z + mx.z) * 0.5
        w = w or math.min(mx.x - mn.x, (mx.z - mn.z) * 2.0) * F.fill
    end
    out = out or 0.08
    w = math.max(F.minWidth, math.min(F.maxWidth, w or 0.3))
    local h = w * 0.5
    local rx, ry = -ny, nx
    local cx, cy, cz = c.x + nx * out, c.y + ny * out, c.z + midZ
    return {
        tl = vector3(cx - rx * w * 0.5, cy - ry * w * 0.5, cz + h * 0.5),
        r = vector3(rx, ry, 0.0), w = w, h = h,
        center = vector3(cx, cy, cz), nx = nx, ny = ny
    }
end

local function quadPoint(q, u, v)
    return q.tl + q.r * (q.w * u) - vector3(0.0, 0.0, q.h * v)
end

local function drawQuad(tl, tr, bl, br, txd, txn)
    DrawTexturedPoly(tl.x, tl.y, tl.z, tr.x, tr.y, tr.z, br.x, br.y, br.z, 255, 255, 255, 255, txd, txn, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0)
    DrawTexturedPoly(tl.x, tl.y, tl.z, br.x, br.y, br.z, bl.x, bl.y, bl.z, 255, 255, 255, 255, txd, txn, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0)
    DrawTexturedPoly(tl.x, tl.y, tl.z, br.x, br.y, br.z, tr.x, tr.y, tr.z, 255, 255, 255, 255, txd, txn, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0)
    DrawTexturedPoly(tl.x, tl.y, tl.z, bl.x, bl.y, bl.z, br.x, br.y, br.z, 255, 255, 255, 255, txd, txn, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0)
end

local function drawFace(q, f)
    drawQuad(q.tl, quadPoint(q, 1.0, 0.0), quadPoint(q, 0.0, 1.0), quadPoint(q, 1.0, 1.0), f.txd, f.txn)
end

local function colorList()
    local list = {}
    for i, c in ipairs(H.wireColors) do list[i] = c.hex end
    return list
end

local function faceState(id, spot, st, c)
    local nowMs = GetGameTimer()
    local mode, endAt, hover, cut = 'idle', nil, 0, {}
    if wires.id == id and wires.spot == spot and (wires.open or wires.hold) then
        mode = wires.result or 'cut'
        endAt = wires.deadline
        if st.countdownEnd and (not endAt or st.countdownEnd < endAt) then endAt = st.countdownEnd end
        hover = wires.hover or 0
        cut = wires.cut
    elseif st.countdownEnd then
        mode = 'count'
        endAt = st.countdownEnd
    elseif c and c.fuseEnd then
        mode = 'fuse'
        endAt = c.fuseEnd
    end
    if mode == 'ok' then endAt = nil end
    return mode, endAt, hover, cut, nowMs
end

local function pushFace(id, spot, st, c, f)
    local mode, endAt, hover, cut, nowMs = faceState(id, spot, st, c)
    local cutKey = ''
    for i = 1, #H.wireColors do cutKey = cutKey .. (cut[i] and '1' or '0') end
    local sig = mode .. '|' .. tostring(endAt) .. '|' .. hover .. '|' .. cutKey
    if f.sleeping then f.sig = nil end
    if sig == f.sig and nowMs - f.lastSend < 2000 then return end
    if nowMs - f.born < 400 then return end
    local cutArr = {}
    for i = 1, #H.wireColors do cutArr[i] = cut[i] and true or false end
    SendDuiMessage(f.dui, json.encode({ t = 's', colors = colorList(), mode = mode, left = endAt and (endAt - nowMs) or json.null, hover = hover, cut = cutArr }))
    f.sig = sig
    f.lastSend = nowMs
    f.sleeping = false
end

local function sleepFace(f)
    if f.sleeping then return end
    SendDuiMessage(f.dui, json.encode({ t = 'sleep' }))
    f.sleeping = true
end

local function stopWireCam()
    if wires.cam then
        RenderScriptCams(false, true, H.defuseCam.ease, true, false)
        DestroyCam(wires.cam, false)
        wires.cam = nil
    end
end

local function closeWires(sendCancel)
    if not (wires.open or wires.hold) then return end
    local id = wires.id
    wires.open = false
    wires.hold = false
    stopWireCam()
    if sendCancel then TriggerServerEvent('pbr:wiresCancel') end
    wires.id, wires.spot, wires.c, wires.result, wires.hover, wires.deadline = nil, nil, nil, nil, 0, nil
    wires.cut = {}
    if id then syncProps(id) end
    finish()
end

local function startWireCam(c)
    local C = H.defuseCam
    local q = faceQuad(c)
    local rx, ry = q.r.x, q.r.y
    local cx = q.center.x + q.nx * C.distance + rx * C.side
    local cy = q.center.y + q.ny * C.distance + ry * C.side
    local cz = q.center.z + C.height
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, cx, cy, cz)
    PointCamAtCoord(cam, q.center.x, q.center.y, q.center.z)
    SetCamFov(cam, C.fov)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, C.ease, true, false)
    wires.cam = cam
end

local function pickWire(q, mx, my)
    local aspect = GetAspectRatio(false)
    local best, bd = 0, nil
    local pts = {}
    for i = 1, #H.wireColors do
        local u = WIRE_U[i]
        if u and not wires.cut[i] then
            for k = 0, 6 do
                local v = WIRE_V0 + (WIRE_V1 - WIRE_V0) * k / 6
                local p = quadPoint(q, u, v)
                local ok, sx, sy = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
                if ok then
                    local dx, dy = (sx - mx) * aspect, sy - my
                    local d = dx * dx + dy * dy
                    if not bd or d < bd then bd, best = d, i end
                end
            end
        end
    end
    local a = quadPoint(q, WIRE_U[1], 0.7)
    local b = quadPoint(q, WIRE_U[2], 0.7)
    local okA, ax, ay = GetScreenCoordFromWorldCoord(a.x, a.y, a.z)
    local okB, bx, by = GetScreenCoordFromWorldCoord(b.x, b.y, b.z)
    local limit = 0.02
    if okA and okB then
        local sp = math.sqrt(((ax - bx) * aspect) ^ 2 + (ay - by) ^ 2)
        limit = sp * 0.5
    end
    if bd and math.sqrt(bd) <= limit then return best end
    return 0
end

local function cutWire(i)
    if not wires.open or wires.locked then return end
    wires.locked = true
    wires.cut[i] = true
    wires.hover = 0
    PlaySoundFrontend(-1, 'Click', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true)
    TriggerServerEvent('pbr:cutWire', wires.id, wires.spot, i)
end

local function wireLoop()
    local q = faceQuad(wires.c)
    local lastSec = -1
    while wires.open do
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true)
        SetMouseCursorActiveThisFrame()
        local mx, my = GetDisabledControlNormal(0, 239), GetDisabledControlNormal(0, 240)
        local hv = wires.locked and 0 or pickWire(q, mx, my)
        if hv ~= wires.hover then
            wires.hover = hv
            if hv > 0 then PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
        end
        SetMouseCursorSprite(hv > 0 and 4 or 1)
        if not wires.locked then
            if hv > 0 and IsDisabledControlJustPressed(0, 24) then
                cutWire(hv)
            elseif IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 202) then
                closeWires(true)
                break
            end
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName('~INPUT_ATTACK~ Cut wire   ~INPUT_CELLPHONE_CANCEL~ Back')
            EndTextCommandDisplayHelp(0, false, false, -1)
        end
        local left = wires.deadline and (wires.deadline - GetGameTimer()) or nil
        local st = hs[wires.id]
        if st and st.countdownEnd and (not left or st.countdownEnd - GetGameTimer() < left) then left = st.countdownEnd - GetGameTimer() end
        if left and not wires.locked then
            local sec = math.ceil(left / 1000)
            if sec ~= lastSec then
                lastSec = sec
                PlaySoundFrontend(-1, 'Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true)
            end
            if left <= 0 then
                wires.locked = true
                TriggerServerEvent('pbr:cutWire', wires.id, wires.spot, 0)
            end
        end
        Wait(0)
    end
    for _ = 1, 10 do
        DisableControlAction(0, 200, true)
        DisableControlAction(0, 24, true)
        Wait(0)
    end
end

local function defuse(b, i)
    if busy then return end
    local st = hs[b.id]
    if st.broken or not st.charges[i] then return end
    if H.defuseItem and not QBCore.Functions.HasItem(H.defuseItem) then return notify('You need a bolt cutter.', 'error') end
    busy = true
    Interact.Lock(true)
    local c = st.charges[i]
    local ped = PlayerPedId()
    TaskTurnPedToFaceCoord(ped, c.x, c.y, c.z, 600)
    Wait(600)
    playLoop(H.defuseAnim.dict, H.defuseAnim.name)
    attachTool()
    TriggerServerEvent('pbr:defuseStart', b.id, i)
    local t = GetGameTimer() + 4000
    while busy and not wires.open and GetGameTimer() < t do Wait(50) end
    if not wires.open then finish() end
end

RegisterNetEvent('pbr:wiresStart', function(id, spot, colors, cutTime, countdownLeft)
    local st = hs[id]
    local c = st and st.charges[spot]
    if not c then
        TriggerServerEvent('pbr:wiresCancel')
        return finish()
    end
    faceFor(id .. ':' .. spot)
    wires.open = true
    wires.hold = false
    wires.locked = true
    wires.id, wires.spot, wires.c = id, spot, c
    wires.cut, wires.hover, wires.result = {}, 0, nil
    wires.deadline = GetGameTimer() + (tonumber(cutTime) or H.cutTime) * 1000
    startWireCam(c)
    Wait(H.defuseCam.ease)
    if not wires.open then return end
    wires.locked = false
    CreateThread(wireLoop)
end)

RegisterNetEvent('pbr:wiresResult', function(ok)
    if not wires.open then return end
    wires.result = ok and 'ok' or 'boom'
    wires.locked = true
    if ok then
        wires.hold = true
        PlaySoundFrontend(-1, 'Hack_Success', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
        SetTimeout(1600, function() closeWires(false) end)
    else
        PlaySoundFrontend(-1, 'Hack_Failed', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
        SetTimeout(300, function() closeWires(false) end)
    end
end)

RegisterNetEvent('pbr:chargeBlast', function(x, y, z, host)
    local E = Config.Explosion
    if host and host == GetPlayerServerId(PlayerId()) then
        AddExplosion(x, y, z, 2, 1.0, true, false, E.shake)
        AddExplosion(x, y, z + 0.4, 8, 1.0, true, false, E.shake)
        AddExplosion(x, y, z + 0.8, 29, 0.0, true, false, E.shake)
    end
    local d = #(GetFinalRenderedCamCoord() - vector3(x, y, z))
    local f = math.max(0.0, 1.0 - d / 160.0)
    if f > 0.02 then
        ShakeGameplayCam('LARGE_EXPLOSION_SHAKE', 2.2 * f)
        SetPadShake(0, 700, math.floor(255 * f))
    end
    PbrBoom(x, y, z, 0.7, Config.Sound.chargeRange)
    UseParticleFxAssetNextCall('core')
    StartParticleFxNonLoopedAtCoord('exp_grd_grenade_smoke', x, y, z, 0.0, 0.0, 0.0, 2.5, false, false, false)
end)

local function laptopPayload()
    local pc = GetEntityCoords(PlayerPedId())
    local list = {}
    for _, b in ipairs(Config.Bridges) do
        local st = hs[b.id]
        local d = #(pc - BridgeCenter(b))
        list[#list + 1] = {
            id = b.id,
            label = b.label,
            distance = math.floor(d),
            inRange = d <= H.laptopRange,
            planted = plantedCount(b.id),
            total = #b.spots,
            broken = st.broken,
            countdown = st.countdownEnd and math.max(0, st.countdownEnd - GetGameTimer()) or nil
        }
    end
    return list
end

local function laptopDui()
    if laptop.dui then return true end
    local res = GetCurrentResourceName()
    local dui = CreateDui(('nui://%s/html/laptop.html?res=%s'):format(res, res), LAP_W, LAP_H)
    if not dui or dui == 0 then return false end
    local handle = CreateRuntimeTxd('pbr_laptop')
    CreateRuntimeTextureFromDuiHandle(handle, 'screen', GetDuiHandle(dui))
    laptop.dui = dui
    return true
end

local function laptopCorners()
    local S = H.laptopScreen
    local p = laptop.prop
    local l = S.normal * (S.lift or 0.0)
    local tl = GetOffsetFromEntityInWorldCoords(p, S.tl.x + l.x, S.tl.y + l.y, S.tl.z + l.z)
    local tr = GetOffsetFromEntityInWorldCoords(p, S.tr.x + l.x, S.tr.y + l.y, S.tr.z + l.z)
    local bl = GetOffsetFromEntityInWorldCoords(p, S.bl.x + l.x, S.bl.y + l.y, S.bl.z + l.z)
    return tl, tr, bl, tr + bl - tl
end

local function screenUv(tl, tr, bl, mx, my)
    local okA, ax, ay = GetScreenCoordFromWorldCoord(tl.x, tl.y, tl.z)
    local okB, bx, by = GetScreenCoordFromWorldCoord(tr.x, tr.y, tr.z)
    local okC, cx, cy = GetScreenCoordFromWorldCoord(bl.x, bl.y, bl.z)
    if not (okA and okB and okC) then return nil end
    local ux, uy = bx - ax, by - ay
    local vx, vy = cx - ax, cy - ay
    local det = ux * vy - uy * vx
    if math.abs(det) < 1e-9 then return nil end
    local dx, dy = mx - ax, my - ay
    return (dx * vy - dy * vx) / det, (ux * dy - uy * dx) / det
end

local function stopLaptopCam()
    if laptop.cam then
        RenderScriptCams(false, true, H.laptopCam.ease, true, false)
        DestroyCam(laptop.cam, false)
        laptop.cam = nil
    end
end

local function startLaptopCam()
    local C = H.laptopCam
    local S = H.laptopScreen
    local tl, tr, bl, br = laptopCorners()
    local center = (tl + tr + bl + br) * 0.25
    local o = GetOffsetFromEntityInWorldCoords(laptop.prop, 0.0, 0.0, 0.0)
    local n = GetOffsetFromEntityInWorldCoords(laptop.prop, S.normal.x, S.normal.y, S.normal.z) - o
    n = n / #n
    local h = #(bl - tl)
    local w = #(tr - tl)
    local t = math.tan(math.rad(C.fov) * 0.5)
    local aspect = GetAspectRatio(false)
    local dist = math.max((h * 0.5) / t, (w * 0.5) / (t * aspect)) * C.margin
    local pos = center + n * dist
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, pos.x, pos.y, pos.z)
    PointCamAtCoord(cam, center.x, center.y, center.z)
    SetCamFov(cam, C.fov)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, C.ease, true, false)
    laptop.cam = cam
end

local function closeLaptop()
    if not laptop.open then return end
    laptop.open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'lapInput', on = false })
    stopLaptopCam()
    if laptop.dui then SendDuiMessage(laptop.dui, json.encode({ action = 'laptopClose' })) end
    if laptop.prop and DoesEntityExist(laptop.prop) then DeleteObject(laptop.prop) end
    laptop.prop = nil
    finish()
end

local function laptopLoop()
    while laptop.open do
        DisableAllControlActions(0)
        if not (laptop.prop and DoesEntityExist(laptop.prop)) or IsEntityDead(PlayerPedId()) then
            closeLaptop()
            break
        end
        Wait(0)
    end
    for _ = 1, 10 do
        DisableControlAction(0, 200, true)
        DisableControlAction(0, 24, true)
        Wait(0)
    end
end

RegisterNUICallback('lapMouse', function(data, cb)
    cb('ok')
    if not (laptop.open and laptop.dui and laptop.prop and DoesEntityExist(laptop.prop)) then return end
    local tl, tr, bl = laptopCorners()
    local u, v = screenUv(tl, tr, bl, tonumber(data.x) or 0.0, tonumber(data.y) or 0.0)
    if not u then return end
    local px = math.floor(math.max(-20.0, math.min(LAP_W + 20.0, u * LAP_W)))
    local py = math.floor(math.max(-20.0, math.min(LAP_H + 20.0, v * LAP_H)))
    SendDuiMouseMove(laptop.dui, px, py)
    if data.t == 'down' then
        SendDuiMouseDown(laptop.dui, 'left')
    elseif data.t == 'up' then
        SendDuiMouseUp(laptop.dui, 'left')
    elseif data.t == 'wheel' then
        SendDuiMouseWheel(laptop.dui, tonumber(data.d) or 0, 0)
    end
end)

RegisterNUICallback('lapKey', function(data, cb)
    cb('ok')
    if not (laptop.open and laptop.dui) then return end
    SendDuiMessage(laptop.dui, json.encode({ action = 'key', key = tostring(data.key or ''), ctrl = data.ctrl and true or false }))
end)

RegisterNetEvent('pbr:openLaptop', function()
    if busy or laptop.open then return end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then return notify('Get out of the vehicle first.', 'error') end
    if not laptopDui() then return notify('Laptop screen failed to load.', 'error') end
    busy = true
    Interact.Lock(true)
    local front = GetOffsetFromEntityInWorldCoords(ped, 0.0, 0.55, 0.0)
    local gz = groundAt(front.x, front.y, front.z, ped) or (front.z - 1.0)
    laptop.prop = spawnCharge(H.laptopModel, { x = front.x, y = front.y, z = gz, h = GetEntityHeading(ped) + 180.0 })
    if not laptop.prop then
        finish()
        return notify('Laptop model failed to load.', 'error')
    end
    SetEntityHeading(laptop.prop, GetEntityHeading(ped))
    CreateThread(function()
        local p = laptop.prop
        while laptop.prop == p and DoesEntityExist(p) do
            local tl, tr, bl, br = laptopCorners()
            drawQuad(tl, tr, bl, br, 'pbr_laptop', 'screen')
            Wait(0)
        end
    end)
    playLoop(H.laptopAnim.dict, H.laptopAnim.name)
    laptop.open = true
    SendDuiMessage(laptop.dui, json.encode({ action = 'laptop', bridges = laptopPayload(), range = math.floor(H.laptopRange) }))
    startLaptopCam()
    Wait(H.laptopCam.ease)
    if not laptop.open then return end
    SendNUIMessage({ action = 'lapInput', on = true })
    SetNuiFocus(true, true)
    CreateThread(laptopLoop)
    CreateThread(function()
        while laptop.open do
            Wait(500)
            if laptop.open then SendDuiMessage(laptop.dui, json.encode({ action = 'laptopData', bridges = laptopPayload() })) end
        end
    end)
end)

RegisterNUICallback('laptopClose', function(_, cb)
    cb('ok')
    closeLaptop()
end)

RegisterNUICallback('laptopDetonate', function(data, cb)
    cb('ok')
    if not laptop.open then return end
    TriggerServerEvent('pbr:detonate', tostring(data.id or ''))
end)

RegisterNetEvent('pbr:heist', function(payload)
    for id, d in pairs(payload or {}) do
        local st = hs[id]
        if st then
            st.broken = d.broken and true or false
            st.charges = {}
            local nowMs = GetGameTimer()
            for k, v in pairs(d.charges or {}) do
                if v.fuse then v.fuseEnd = nowMs + v.fuse end
                st.charges[tonumber(k)] = v
            end
            st.countdownEnd = d.countdown and (GetGameTimer() + d.countdown) or nil
            syncProps(id)
            if wires.open and not wires.hold and wires.id == id and not st.charges[wires.spot] then closeWires(false) end
        end
    end
end)

local function emptySpotPos(bb, ii)
    local sp = bb.spots[ii]
    local rx, ry, rz = BridgeWorld(bb, sp.s, sp.t, sp.z or 0.0)
    local rough = vector3(rx, ry, rz)
    if #(GetEntityCoords(PlayerPedId()) - rough) > 60.0 then return rough end
    local a = wallAnchor(bb, ii)
    if a then return a.pos end
    local g = spotGround(bb, ii)
    return vector3(g.x, g.y, g.z + 0.6)
end

local function registerPoints()
    for _, b in ipairs(Config.Bridges) do
        for i in ipairs(b.spots) do
            local bb, ii = b, i
            Interact.Add('pbr:' .. b.id .. ':' .. i, {
                title = 'Demolition Point',
                coords = function()
                    local c = hs[bb.id].charges[ii]
                    if c then return vector3(c.x, c.y, c.z + (c.nx and 0.0 or 0.35)) end
                    return emptySpotPos(bb, ii)
                end,
                options = {
                    {
                        label = 'Plant C4',
                        hold = 700,
                        canInteract = function()
                            local st = hs[bb.id]
                            return inv.c4 and not busy and not st.broken and not st.charges[ii] and not st.countdownEnd
                        end,
                        action = function() plant(bb, ii) end
                    },
                    {
                        label = 'Defuse (Cut Wire)',
                        hold = 900,
                        canInteract = function()
                            local st = hs[bb.id]
                            return inv.defuse and not busy and not st.broken and st.charges[ii] ~= nil
                        end,
                        action = function() defuse(bb, ii) end
                    }
                }
            })
        end
    end
end

CreateThread(function()
    while true do
        inv.c4 = QBCore.Functions.HasItem(IT.c4)
        inv.defuse = (not H.defuseItem) or QBCore.Functions.HasItem(H.defuseItem)
        local want = inv.c4 and not planting
        if (LocalPlayer.state.pbrBag or false) ~= want then LocalPlayer.state:set('pbrBag', want, true) end
        Wait(1000)
    end
end)

local backBags = {}

local function dropBag(sid)
    local b = backBags[sid]
    if b and DoesEntityExist(b.e) then DeleteObject(b.e) end
    backBags[sid] = nil
end

CreateThread(function()
    local BB = H.backBag
    while true do
        local seen = {}
        local me = PlayerPedId()
        local pc = GetEntityCoords(me)
        for _, p in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(p)
            local sid = GetPlayerServerId(p)
            local on = (p == PlayerId()) and (inv.c4 and not planting) or Player(sid).state.pbrBag
            if on and ped ~= 0 and not IsEntityDead(ped) and #(GetEntityCoords(ped) - pc) < BB.distance then
                seen[sid] = true
                local b = backBags[sid]
                if not b or b.ped ~= ped or not DoesEntityExist(b.e) then
                    dropBag(sid)
                    local hash = loadModel(BB.model)
                    if hash then
                        local c = GetEntityCoords(ped)
                        local e = CreateObject(hash, c.x, c.y, c.z, false, false, false)
                        SetEntityCollision(e, false, false)
                        AttachEntityToEntity(e, ped, GetPedBoneIndex(ped, BB.bone), BB.pos.x, BB.pos.y, BB.pos.z, BB.rot.x, BB.rot.y, BB.rot.z, true, true, false, true, 1, true)
                        SetModelAsNoLongerNeeded(hash)
                        backBags[sid] = { e = e, ped = ped }
                    end
                end
            end
        end
        for sid in pairs(backBags) do
            if not seen[sid] then dropBag(sid) end
        end
        Wait(500)
    end
end)

CreateThread(function()
    while true do
        Wait(5000)
        local pc = GetEntityCoords(PlayerPedId())
        for _, b in ipairs(Config.Bridges) do
            for i in ipairs(b.spots) do
                local key = b.id .. ':' .. i
                if anchorCache[key] == false and #(pc - BridgeCenter(b)) < 120.0 then anchorCache[key] = nil end
            end
        end
    end
end)

CreateThread(function()
    local lastBlink, lastArmedBeep = 0, 0
    while true do
        local sleep = 500
        local pc = GetEntityCoords(PlayerPedId())
        local nowMs = GetGameTimer()
        for _, b in ipairs(Config.Bridges) do
            local st = hs[b.id]
            if not st.broken and next(st.charges) and #(pc - BridgeCenter(b)) < 300.0 then
                sleep = 0
                local left = st.countdownEnd and (st.countdownEnd - nowMs) or nil
                local interval = H.blinkInterval
                if left then interval = left > 6000 and 1000 or (left > 2500 and 450 or 160) end
                local blink = nowMs - lastBlink > interval
                if blink then lastBlink = nowMs end
                local on = nowMs - lastBlink < 140
                local armedBeep = false
                if not left and nowMs - lastArmedBeep > H.beep.armedInterval then
                    lastArmedBeep = nowMs
                    armedBeep = true
                end
                local nearest, nd = nil, nil
                for _, c in pairs(st.charges) do
                    local lx, ly = c.x + (c.nx or 0.0) * 0.12, c.y + (c.ny or 0.0) * 0.12
                    if on then DrawLightWithRange(lx, ly, c.z + 0.1, 255, 0, 0, left and 3.0 or 1.2, left and 30.0 or 8.0) end
                    local d = #(pc - vector3(c.x, c.y, c.z))
                    if not nd or d < nd then nearest, nd = c, d end
                end
                if nearest and ((blink and left) or armedBeep) then
                    beepAt(nearest.x, nearest.y, nearest.z, left and (left > 2500 and 'count' or 'final') or 'armed')
                end
            end
        end
        Wait(sleep)
    end
end)

local SM = H.spotMarker
local spotNotified = {}
local lastSpots = nil

local function sendSpots(list)
    local key = json.encode(list)
    if key == lastSpots then return end
    lastSpots = key
    SendNUIMessage({ action = 'spots', list = list })
end

CreateThread(function()
    while true do
        local sleep = 700
        local ped = PlayerPedId()
        local pc = GetEntityCoords(ped)
        local cand = {}
        if inv.c4 and not busy and not IsPauseMenuActive() and not IsEntityDead(ped) then
            for _, b in ipairs(Config.Bridges) do
                local st = hs[b.id]
                local siteNear = false
                if not st.broken and not st.countdownEnd then
                    for i, sp in ipairs(b.spots) do
                        if not st.charges[i] then
                            local rx, ry, rz = BridgeWorld(b, sp.s, sp.t, sp.z or 0.0)
                            local rd = #(pc - vector3(rx, ry, rz))
                            if rd < SM.distance then
                                cand[#cand + 1] = { b = b, i = i, rd = rd }
                                siteNear = true
                            end
                        end
                    end
                end
                if siteNear and not spotNotified[b.id] then
                    spotNotified[b.id] = true
                    notify(('Demolition points marked nearby: %s'):format(b.label or b.id), 'primary')
                elseif not siteNear and spotNotified[b.id] and #(pc - BridgeCenter(b)) > SM.distance + 80.0 then
                    spotNotified[b.id] = nil
                end
            end
        end
        local out = {}
        for _, e in ipairs(cand) do
            local pos = emptySpotPos(e.b, e.i)
            local d = #(pc - pos)
            if d > SM.hideDistance then
                sleep = 0
                local ok, sx, sy = GetScreenCoordFromWorldCoord(pos.x, pos.y, pos.z)
                if ok then
                    out[#out + 1] = { x = math.floor(sx * 1000) / 1000, y = math.floor(sy * 1000) / 1000, d = math.floor(d) }
                end
            end
        end
        sendSpots(out)
        Wait(sleep)
    end
end)

CreateThread(function()
    while true do
        local sleep = 600
        local pc = GetEntityCoords(PlayerPedId())
        local drawDist = H.face.drawDistance
        for _, b in ipairs(Config.Bridges) do
            local st = hs[b.id]
            local list = {}
            if not st.broken then
                for spot, c in pairs(st.charges) do list[spot] = c end
            end
            if wires.hold and wires.id == b.id and wires.c then list[wires.spot] = wires.c end
            for spot = 1, #b.spots do
                local key = b.id .. ':' .. spot
                local c = list[spot]
                local f = faces[key]
                local d = c and #(pc - vector3(c.x, c.y, c.z)) or nil
                if d and d < drawDist then
                    f = f or faceFor(key)
                    if f then
                        sleep = 0
                        pushFace(b.id, spot, st, c, f)
                        drawFace(faceQuad(c), f)
                    end
                elseif f then
                    sleepFace(f)
                end
            end
        end
        Wait(sleep)
    end
end)

local alertBlips = {}

local function clearAlert(id)
    local a = alertBlips[id]
    if not a then return end
    if DoesBlipExist(a.icon) then RemoveBlip(a.icon) end
    if DoesBlipExist(a.zone) then RemoveBlip(a.zone) end
    alertBlips[id] = nil
end

CreateThread(function()
    local A = Config.Alert
    while true do
        local see = A.everyone or PbrIsPolice(A)
        for _, b in ipairs(Config.Bridges) do
            local st = hs[b.id]
            local n, sx, sy, sz = 0, 0.0, 0.0, 0.0
            if see and not st.broken then
                for _, c in pairs(st.charges) do
                    n = n + 1
                    sx, sy, sz = sx + c.x, sy + c.y, sz + c.z
                end
            end
            if n == 0 then
                clearAlert(b.id)
            else
                local x, y, z = sx / n, sy / n, sz / n
                local a = alertBlips[b.id]
                if a and #(a.pos - vector3(x, y, z)) > 1.0 then
                    clearAlert(b.id)
                    a = nil
                end
                if not a then
                    local zone = AddBlipForRadius(x, y, z, A.zone.radius)
                    SetBlipColour(zone, A.zone.colour)
                    SetBlipAlpha(zone, A.zone.alpha)
                    SetBlipHighDetail(zone, true)
                    local icon = AddBlipForCoord(x, y, z)
                    SetBlipSprite(icon, A.blip.sprite)
                    SetBlipColour(icon, A.blip.colour)
                    SetBlipScale(icon, A.blip.scale)
                    SetBlipAsShortRange(icon, false)
                    SetBlipPriority(icon, 12)
                    a = { zone = zone, icon = icon, pos = vector3(x, y, z) }
                    alertBlips[b.id] = a
                end
                BeginTextCommandSetBlipName('STRING')
                AddTextComponentSubstringPlayerName(('%s - %s (%d)'):format(A.blip.label, b.label or b.id, n))
                EndTextCommandSetBlipName(a.icon)
                SetBlipFlashes(a.icon, st.countdownEnd ~= nil)
                SetBlipFlashes(a.zone, st.countdownEnd ~= nil)
            end
        end
        Wait(1000)
    end
end)

CreateThread(function()
    while not Interact do Wait(100) end
    registerPoints()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if laptop.prop and DoesEntityExist(laptop.prop) then DeleteObject(laptop.prop) end
    if laptop.cam then
        RenderScriptCams(false, false, 0, true, false)
        DestroyCam(laptop.cam, false)
    end
    if laptop.dui then DestroyDui(laptop.dui) end
    if laptop.open then SetNuiFocus(false, false) end
    stopWireCam()
    removeTool()
    for sid in pairs(backBags) do dropBag(sid) end
    for _, f in pairs(faces) do DestroyDui(f.dui) end
    SendNUIMessage({ action = 'spots', list = {} })
    for id in pairs(alertBlips) do clearAlert(id) end
    clearAllProps()
end)
