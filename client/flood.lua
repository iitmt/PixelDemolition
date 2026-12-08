Flood = {}

local FL = Config.Flood
local resName = GetCurrentResourceName()
local sites = {}
local customLoaded = nil

local function clamp(v, a, b)
    if v < a then return a end
    if v > b then return b end
    return v
end

local function smooth(p)
    p = clamp(p, 0.0, 1.0)
    return p * p * (3.0 - 2.0 * p)
end

local function easeOut(p)
    p = clamp(p, 0.0, 1.0)
    return 1.0 - (1.0 - p) * (1.0 - p)
end

local function defOf(id)
    for _, b in ipairs(Config.Bridges) do
        if b.id == id then return b end
    end
end

local function quadLevel(q)
    local ok, lvl = GetWaterQuadLevel(q)
    if ok == true or ok == 1 then return lvl end
    if type(ok) == 'number' and lvl == nil then return ok end
    return nil
end

local function findReservoir(st)
    local R = st.def.reservoir
    if not R or (R.drop or 0.0) <= 0.0 then
        st.reservoir = {}
        return
    end
    local seen, list = {}, {}
    for _, p in ipairs(R.points) do
        local q = GetWaterQuadAtCoords(p.x, p.y)
        if q and q >= 0 and not seen[q] then
            local lvl = quadLevel(q)
            if lvl and math.abs(lvl - R.level) < 0.2 then
                seen[q] = true
                list[#list + 1] = q
            end
        end
    end
    st.reservoir = list
end

local function findTiles(st)
    st.quads = {}
    for i, t in ipairs(st.data.tiles) do
        local q = GetWaterQuadAtCoords((t[1] + t[2]) * 0.5, (t[3] + t[4]) * 0.5)
        st.quads[i] = (q and q >= 0) and q or nil
    end
end

local function loadCustom(st)
    if customLoaded == st.id then return true end
    local ok = LoadWaterFromPath(resName, st.def.waterFile)
    if not ok then
        if not st.warned then
            print(('^3[PixelDemolition] could not load %s^7'):format(st.def.waterFile))
            st.warned = true
        end
        return false
    end
    customLoaded = st.id
    findTiles(st)
    findReservoir(st)
    st.lastLevels = {}
    return true
end

local function unloadCustom()
    if not customLoaded then return end
    ResetWater()
    customLoaded = nil
    for _, st in pairs(sites) do
        st.quads = nil
        st.lastLevels = {}
        findReservoir(st)
    end
end

local function tileTimes(s)
    local arrive = FL.delay + s / FL.speed
    local recede = FL.peak + s / FL.speed * FL.recedeLag
    return arrive, recede
end

local function tileLevel(t, tile)
    local level, low, s = tile[5], tile[6], tile[7]
    local arrive, recede = tileTimes(s)
    if t < arrive then return low end
    local up = smooth((t - arrive) / FL.rise)
    local down = smooth((t - recede) / FL.recede)
    local surge = 1.0 + FL.surge * math.max(0.0, 1.0 - (t - arrive) / (FL.rise * 2.5))
    local h = low + (level - low) * up * (1.0 - down)
    if down <= 0.0 then h = low + (level - low) * up * surge end
    return h
end

local function reservoirLevel(st, t)
    local R = st.def.reservoir
    return R.level - R.drop * easeOut(t / FL.drain)
end

local function setLevel(st, key, q, lvl)
    local last = st.lastLevels[key]
    if last and math.abs(last - lvl) < 0.01 then return end
    SetWaterQuadLevel(q, lvl)
    st.lastLevels[key] = lvl
end

local function holeWorld(st)
    local d = st.def
    local hole = BridgeData[d.id] and BridgeData[d.id].hole
    if not hole then return nil end
    local O = d.origin
    return vector3(O.x + hole.center.x, O.y + hole.center.y, O.z + hole.center.z), hole.normal
end

local function startJets(st)
    if st.jets then return end
    st.jets = {}
    local c, n = holeWorld(st)
    if not c then return end
    local ux, uy = -n.y, n.x
    local dx, dy = -n.x, -n.y
    local heading = math.deg(math.atan(-dx, dy)) + FL.jetRot.z
    UseParticleFxAssetNextCall('core')
    for _, j in ipairs(FL.jets) do
        local x = c.x + ux * j.u + dx * j.out
        local y = c.y + uy * j.u + dy * j.out
        local z = c.z + j.z
        UseParticleFxAssetNextCall('core')
        local h = StartParticleFxLoopedAtCoord(j.name, x, y, z, FL.jetRot.x, FL.jetRot.y, heading, j.scale, false, false, false, false)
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
    local tiles = st.data.tiles
    local n = 0
    for i = 1, #tiles do
        local tile = tiles[i]
        local arrive = tileTimes(tile[7])
        if t >= arrive and t < arrive + FL.rise then
            local x, y = (tile[1] + tile[2]) * 0.5, (tile[3] + tile[4]) * 0.5
            if (pc.x - x) ^ 2 + (pc.y - y) ^ 2 < FL.splashRange ^ 2 then
                UseParticleFxAssetNextCall('core')
                StartParticleFxNonLoopedAtCoord(FL.splashFx, x, y, tile[5] - 0.3, 0.0, 0.0, 0.0, FL.splashScale, false, false, false)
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
    local tiles = st.data.tiles
    for i = 1, #tiles, 3 do
        local tile = tiles[i]
        local arrive, recede = tileTimes(tile[7])
        if t >= arrive and t < recede + FL.recede * 0.5 then
            local x, y = (tile[1] + tile[2]) * 0.5, (tile[3] + tile[4]) * 0.5
            local d = math.sqrt((pc.x - x) ^ 2 + (pc.y - y) ^ 2 + (pc.z - tile[5]) ^ 2)
            if d < best then best = d end
        end
    end
    local flow = 1.0 - smooth((t - FL.drain * 0.7) / (FL.drain * 0.5))
    local f = clamp(1.0 - best / FL.soundRange, 0.0, 1.0)
    return FL.soundVolume * f * f * flow
end

local function endTime(st)
    local last = 0.0
    for _, tile in ipairs(st.data.tiles) do
        local _, recede = tileTimes(tile[7])
        if recede > last then last = recede end
    end
    return last + FL.recede + 2.0
end

function Flood.Start(id, localStart)
    local def = defOf(id)
    local data = FloodData and FloodData[id]
    if not def or not data then return end
    local st = sites[id] or { id = id, def = def, data = data, lastLevels = {} }
    st.localStart = localStart
    st.active = true
    st.finish = endTime(st)
    sites[id] = st
    if not st.reservoir then findReservoir(st) end
end

function Flood.Stop(id)
    local st = sites[id]
    if not st then return end
    st.active = false
    stopJets(st)
    if customLoaded == id then unloadCustom() end
    if st.reservoir and #st.reservoir > 0 and customLoaded ~= id then
        for _, q in ipairs(st.reservoir) do SetWaterQuadLevel(q, st.def.reservoir.level) end
    end
    st.lastLevels = {}
    SendNUIMessage({ action = 'rush', vol = 0.0 })
end

function Flood.Shutdown()
    for id in pairs(sites) do Flood.Stop(id) end
    unloadCustom()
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
                if t < st.finish then
                    sleep = near and FL.tick or 250
                    if loadCustom(st) and st.quads then
                        for i, tile in ipairs(st.data.tiles) do
                            local q = st.quads[i]
                            if q then setLevel(st, i, q, tileLevel(t, tile)) end
                        end
                    end
                    if near and t < FL.jetTime then startJets(st) else stopJets(st) end
                    if near then
                        splashes(st, t, pc)
                        anyRush = math.max(anyRush, rushVolume(st, t, pc))
                    end
                else
                    stopJets(st)
                    if customLoaded == st.id then unloadCustom() end
                    sleep = math.min(sleep, 2000)
                end
                if (st.def.reservoir.drop or 0.0) > 0.0 then
                    if not st.reservoir or #st.reservoir == 0 then findReservoir(st) end
                    local rl = reservoirLevel(st, t)
                    for _, q in ipairs(st.reservoir or {}) do setLevel(st, 'r' .. q, q, rl) end
                end
            end
        end
        local n = GetGameTimer()
        if anyRush > 0.001 or rushOn then
            if n - lastRush > 250 then
                lastRush = n
                SendNUIMessage({ action = 'rush', vol = anyRush })
                rushOn = anyRush > 0.001
            end
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= resName then return end
    Flood.Shutdown()
end)
