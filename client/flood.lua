Flood = {}

local FL = Config.Flood
local resName = GetCurrentResourceName()
local sites = {}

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

local function loadModel(name)
    local hash = GetHashKey(name)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local t = GetGameTimer() + 8000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(hash) then return nil end
    return hash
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

local function updateSegments(st, t)
    if not st.ents then return end
    for i, seg in ipairs(st.data.segments) do
        local e = st.ents[i]
        if e and DoesEntityExist(e) then
            local a, surge = segAmount(t, seg)
            local z = seg.pos.z - seg.hide * (1.0 - a) + surge
            local vis = a > 0.002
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

local function rushVolume(st, t, pc)
    local c = holeWorld(st)
    if not c then return 0.0 end
    local best = #(pc - c)
    for _, seg in ipairs(st.data.segments) do
        local a = segAmount(t, seg)
        if a > 0.05 then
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
    sites[id] = st
end

function Flood.Stop(id)
    local st = sites[id]
    if not st then return end
    st.active = false
    stopJets(st)
    despawnSegments(st)
    SendNUIMessage({ action = 'rush', vol = 0.0 })
end

function Flood.Shutdown()
    for id in pairs(sites) do Flood.Stop(id) end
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
                local c = holeWorld(st)
                local near = c and #(pc - c) < FL.range
                if t < st.finish and near then
                    sleep = 0
                    if not st.ents and not st.spawning then CreateThread(function() spawnSegments(st) end) end
                    updateSegments(st, t)
                    if t < FL.jetTime then startJets(st) else stopJets(st) end
                    splashes(st, t, pc)
                    anyRush = math.max(anyRush, rushVolume(st, t, pc))
                else
                    stopJets(st)
                    despawnSegments(st)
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
