Flood = {}

local FL = Config.Flood
local resName = GetCurrentResourceName()
local sites = {}
local loadedFor = nil

local function clamp(v, a, b)
    if v < a then return a end
    if v > b then return b end
    return v
end

local function smooth(p)
    p = clamp(p, 0.0, 1.0)
    return p * p * (3.0 - 2.0 * p)
end

local function defOf(id)
    for _, b in ipairs(Config.Bridges) do
        if b.id == id then return b end
    end
end

local function holeWorld(st)
    local d = st.def
    local hole = BridgeData[d.id] and BridgeData[d.id].hole
    if not hole then return nil end
    local O = d.origin
    return vector3(O.x + hole.center.x, O.y + hole.center.y, O.z + hole.center.z), hole.normal
end

local function quadLevel(q)
    local a, b = GetWaterQuadLevel(q)
    if type(a) == 'boolean' or a == 1 or a == 0 then return b end
    return a
end

local function segTimes(s)
    local arrive = FL.delay + s / FL.speed
    local recede = FL.peak + s / FL.speed * FL.recedeLag
    return arrive, recede
end

local function segAmount(t, seg)
    local arrive, recede = segTimes(seg.s)
    if t < arrive then return 0.0, 0.0 end
    local up = smooth((t - arrive) / FL.rise)
    local down = smooth((t - recede) / FL.recede)
    local surge = FL.surge * up * math.max(0.0, 1.0 - (t - arrive) / (FL.rise * 2.5))
    return up * (1.0 - down), surge * (1.0 - down)
end

local function endTime(st)
    local last = 0.0
    for _, seg in ipairs(st.data.segments) do
        local _, recede = segTimes(seg.s)
        if recede > last then last = recede end
    end
    return last + FL.recede + 2.0
end

local function reservoirLevel(st, t)
    local R = st.def.reservoir
    if not R then return nil end
    local p = clamp((t - FL.delay) / R.time, 0.0, 1.0)
    return R.level - (R.level - R.dry) * smooth(p)
end

local function loadModel(name)
    local hash = GetHashKey(name)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local t = GetGameTimer() + 8000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(hash) then return nil end
    return hash
end

local function findQuads(st)
    local calls = 0
    local function at(x, y)
        calls = calls + 1
        if calls % 400 == 0 then Wait(0) end
        local w = GetWaterQuadAtCoords(x, y)
        if w and w >= 0 then return w end
        return nil
    end
    local qidx = {}
    for i, q in ipairs(st.data.quads or {}) do
        local list, seen = {}, {}
        local x = q[1] + 1.0
        while x < q[2] do
            local y = q[3] + 1.0
            while y < q[4] do
                local w = at(x, y)
                if w and not seen[w] then seen[w] = true list[#list + 1] = w end
                y = y + 6.0
            end
            x = x + 6.0
        end
        local w = at(q[2] - 1.0, q[4] - 1.0)
        if w and not seen[w] then list[#list + 1] = w end
        if #list > 0 then qidx[i] = list end
    end
    local res = {}
    local R = st.def.reservoir
    if R then
        local seen = {}
        local function try(x, y)
            local w = at(x, y)
            if w and not seen[w] then
                seen[w] = true
                local lvl = quadLevel(w)
                if lvl and math.abs(lvl - R.level) < 0.3 then res[#res + 1] = w end
            end
        end
        for _, p in ipairs(R.points) do try(p.x, p.y) end
        if R.area then
            local x = R.area[1].x
            while x <= R.area[2].x do
                local y = R.area[1].y
                while y <= R.area[2].y do
                    try(x, y)
                    y = y + 6.0
                end
                x = x + 6.0
            end
        end
    end
    if loadedFor ~= st.id then return end
    st.qidx = qidx
    st.res = res
    st.qlast = {}
    local n = 0
    for _ in pairs(qidx) do n = n + 1 end
    print(("[PixelDemolition] water %s: %d/%d flood quads, %d reservoir quads, %d total"):format(st.id, n, #(st.data.quads or {}), #res, GetWaterQuadCount and GetWaterQuadCount() or -1))
end

local function loadWater(st)
    if loadedFor == st.id then return true end
    if not st.def.waterFile then return false end
    if not LoadWaterFromPath(resName, st.def.waterFile) then
        if not st.waterWarned then
            print(('^3[PixelDemolition] could not load %s^7'):format(st.def.waterFile))
            st.waterWarned = true
        end
        return false
    end
    loadedFor = st.id
    findQuads(st)
    return true
end

local function unloadWater()
    if not loadedFor then return end
    ResetWater()
    loadedFor = nil
    for _, st in pairs(sites) do
        st.qidx = nil
        st.res = nil
        st.qlast = nil
    end
end

local function setQuad(st, key, w, lvl)
    local last = st.qlast[key]
    if last and math.abs(last - lvl) < 0.01 then return end
    SetWaterQuadLevel(w, lvl)
    st.qlast[key] = lvl
end

local function updateWater(st, t, segState)
    if not st.qidx then return end
    for i, q in ipairs(st.data.quads) do
        local list = st.qidx[i]
        if list then
            local s = segState[q[6]]
            local lvl = s and (q[5] - s.hide * (1.0 - s.a) + s.surge) or (q[5] - 40.0)
            if s and s.a <= 0.002 then lvl = q[5] - 40.0 end
            for _, w in ipairs(list) do setQuad(st, w, w, lvl) end
        end
    end
    local rl = reservoirLevel(st, t)
    if rl then
        for _, w in ipairs(st.res) do setQuad(st, w, w, rl) end
    end
end

local function spawnSegments(st)
    if st.ents or st.spawning then return end
    st.spawning = true
    local ents = {}
    for i, seg in ipairs(st.data.segments) do
        local hash = loadModel(seg.model)
        if hash then
            local e = CreateObjectNoOffset(hash, seg.pos.x, seg.pos.y, seg.pos.z - seg.hide, false, false, false)
            if e ~= 0 then
                SetEntityCollision(e, false, false)
                FreezeEntityPosition(e, true)
                SetEntityVisible(e, false, false)
                SetEntityLodDist(e, 1500)
                ents[i] = e
            end
            SetModelAsNoLongerNeeded(hash)
        elseif not st.warned then
            print(('^3[PixelDemolition] flood model %s not found^7'):format(seg.model))
            st.warned = true
        end
    end
    st.spawning = false
    if not st.active then
        for _, e in pairs(ents) do if DoesEntityExist(e) then DeleteObject(e) end end
        return
    end
    st.ents = ents
    st.lastZ = {}
    st.vis = {}
end

local function despawnSegments(st)
    if not st.ents then return end
    for _, e in pairs(st.ents) do
        if DoesEntityExist(e) then DeleteObject(e) end
    end
    st.ents = nil
    st.lastZ = nil
    st.vis = nil
end

local function segStates(st, t)
    local out = {}
    for i, seg in ipairs(st.data.segments) do
        local a, surge = segAmount(t, seg)
        out[i] = { a = a, surge = surge, hide = seg.hide }
    end
    return out
end

local function updateSegments(st, segState)
    if not st.ents then return end
    for i, seg in ipairs(st.data.segments) do
        local e = st.ents[i]
        if e and DoesEntityExist(e) then
            local s = segState[i]
            local z = seg.pos.z - seg.hide * (1.0 - s.a) + s.surge
            local vis = s.a > 0.002
            if st.lastZ[i] == nil or math.abs(st.lastZ[i] - z) > 0.004 then
                SetEntityCoordsNoOffset(e, seg.pos.x, seg.pos.y, z, false, false, false)
                st.lastZ[i] = z
            end
            if vis ~= st.vis[i] then
                SetEntityVisible(e, vis, false)
                st.vis[i] = vis
            end
        end
    end
end

local function segmentAt(st, x, y)
    for i, seg in ipairs(st.data.segments) do
        if x >= seg.min.x and x <= seg.max.x and y >= seg.min.y and y <= seg.max.y then return i, seg end
    end
end

local function pushEntity(e, dir, speed, k, frontHit)
    local v = GetEntityVelocity(e)
    local tx, ty = dir.x * speed, dir.y * speed
    SetEntityVelocity(e, v.x + (tx - v.x) * k, v.y + (ty - v.y) * k, v.z + (frontHit and 0.6 or 0.0))
end

local function pushAll(st, t, segState)
    local P = FL.push
    if not P or not P.enabled then return end
    local ped = PlayerPedId()
    local function current(x, y)
        local i, seg = segmentAt(st, x, y)
        if not i then return nil end
        local s = segState[i]
        if s.a < 0.12 then return nil end
        local arrive = segTimes(seg.s)
        return seg, s.a, (t - arrive) < FL.rise * 1.3
    end
    local pp = GetEntityCoords(ped)
    if IsEntityInWater(ped) then
        local seg, a, front = current(pp.x, pp.y)
        if seg then
            local veh = GetVehiclePedIsIn(ped, false)
            if veh == 0 then
                if front and P.ragdoll and GetGameTimer() > (st.nextRagdoll or 0) then
                    st.nextRagdoll = GetGameTimer() + 4000
                    SetPedToRagdoll(ped, 2500, 3500, 0, false, false, false)
                end
                pushEntity(ped, seg.dir, P.speed * a, P.ped, front)
            end
        end
    end
    local n = 0
    for _, v in ipairs(GetGamePool('CVehicle')) do
        if n >= P.maxVehicles then break end
        local c = GetEntityCoords(v)
        if (c.x - pp.x) ^ 2 + (c.y - pp.y) ^ 2 < P.range ^ 2 and IsEntityInWater(v) and (not NetworkGetEntityIsNetworked(v) or NetworkHasControlOfEntity(v)) then
            local seg, a, front = current(c.x, c.y)
            if seg then
                pushEntity(v, seg.dir, P.speed * a, P.vehicle, front)
                n = n + 1
            end
        end
    end
end

local function startJets(st)
    if st.jets then return end
    st.jets = {}
    local c, n = holeWorld(st)
    if not c then return end
    local ux, uy = -n.y, n.x
    local dx, dy = -n.x, -n.y
    local heading = math.deg(math.atan(-dx, dy)) + FL.jetRot.z
    for _, j in ipairs(FL.jets) do
        local x = c.x + ux * j.u + dx * j.out
        local y = c.y + uy * j.u + dy * j.out
        UseParticleFxAssetNextCall('core')
        local h = StartParticleFxLoopedAtCoord(j.name, x, y, c.z + j.z, FL.jetRot.x, FL.jetRot.y, heading, j.scale, false, false, false, false)
        if h and h ~= 0 then st.jets[#st.jets + 1] = h end
    end
    for _, sp in ipairs(FL.base) do
        local x = c.x + ux * sp.u + dx * sp.out
        local y = c.y + uy * sp.u + dy * sp.out
        UseParticleFxAssetNextCall('core')
        local h = StartParticleFxLoopedAtCoord(sp.name, x, y, st.def.floorZ + sp.z, 0.0, 0.0, heading, sp.scale, false, false, false, false)
        if h and h ~= 0 then st.jets[#st.jets + 1] = h end
    end
end

local function stopJets(st)
    if not st.jets then return end
    for _, h in ipairs(st.jets) do StopParticleFxLooped(h, false) end
    st.jets = nil
end

local function splashes(st, t, pc)
    local now = GetGameTimer()
    if now - (st.lastSplash or 0) < FL.splashInterval then return end
    st.lastSplash = now
    local n = 0
    for _, seg in ipairs(st.data.segments) do
        local arrive = segTimes(seg.s)
        if t >= arrive and t < arrive + FL.rise * 1.5 then
            local p = seg.pos
            if (pc.x - p.x) ^ 2 + (pc.y - p.y) ^ 2 < FL.splashRange ^ 2 then
                for _ = 1, 2 do
                    UseParticleFxAssetNextCall('core')
                    StartParticleFxNonLoopedAtCoord(FL.splashFx, p.x + (math.random() - 0.5) * 14.0, p.y + (math.random() - 0.5) * 14.0, p.z, 0.0, 0.0, 0.0, FL.splashScale, false, false, false)
                end
                n = n + 1
                if n >= FL.splashMax then break end
            end
        end
    end
end

local function rushVolume(st, t, pc, segState)
    local c = holeWorld(st)
    if not c then return 0.0 end
    local best = #(pc - c)
    for i, seg in ipairs(st.data.segments) do
        if segState[i].a > 0.05 then
            local d = #(pc - seg.pos)
            if d < best then best = d end
        end
    end
    local flow = 1.0 - smooth((t - FL.jetTime * 0.8) / (FL.jetTime * 0.6))
    local f = clamp(1.0 - best / FL.soundRange, 0.0, 1.0)
    return FL.soundVolume * f * f * flow
end

function Flood.Start(id, localStart)
    local def = defOf(id)
    local data = FloodData and FloodData[id]
    if not def or not data or not data.segments then return end
    local st = sites[id] or { id = id, def = def, data = data }
    st.localStart = localStart
    st.active = true
    st.finish = endTime(st)
    st.qlast = {}
    sites[id] = st
end

function Flood.Stop(id)
    local st = sites[id]
    if not st then return end
    st.active = false
    stopJets(st)
    despawnSegments(st)
    if loadedFor == id then unloadWater() end
    SendNUIMessage({ action = 'rush', vol = 0.0 })
end

function Flood.Shutdown()
    for id in pairs(sites) do Flood.Stop(id) end
    unloadWater()
end

CreateThread(function()
    local lastRush = 0
    local rushOn = false
    while true do
        local sleep = 1000
        local pc = GetFinalRenderedCamCoord()
        local anyRush = 0.0
        for _, st in pairs(sites) do
            if st.active then
                local t = (GetGameTimer() - st.localStart) / 1000.0
                local near = false
                for _, seg in ipairs(st.data.segments) do
                    if #(pc - seg.pos) < FL.range then near = true break end
                end
                local segState = segStates(st, t)
                if loadWater(st) then updateWater(st, t, segState) end
                if t < st.finish and near then
                    sleep = 0
                    if not st.ents and not st.spawning then CreateThread(function() spawnSegments(st) end) end
                    updateSegments(st, segState)
                    pushAll(st, t, segState)
                    if t < FL.jetTime then startJets(st) else stopJets(st) end
                    splashes(st, t, pc)
                    anyRush = math.max(anyRush, rushVolume(st, t, pc, segState))
                else
                    stopJets(st)
                    despawnSegments(st)
                    if t < st.finish then sleep = math.min(sleep, 250) end
                end
            end
        end
        local n = GetGameTimer()
        if (anyRush > 0.001 or rushOn) and n - lastRush > 250 then
            lastRush = n
            SendNUIMessage({ action = 'rush', vol = anyRush })
            rushOn = anyRush > 0.001
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= resName then return end
    Flood.Shutdown()
end)
