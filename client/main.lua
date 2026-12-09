local sqrt, sin, cos, max, min, abs = math.sqrt, math.sin, math.cos, math.max, math.min, math.abs

local PH = Config.Physics
local CO = Config.Collapse

local badFx = {}
local lastFx = {}

local function debug(...)
    if Config.Debug then print('^5[PixelDemolition]^7', ...) end
end

local function clamp(v, a, b)
    if v < a then return a end
    if v > b then return b end
    return v
end

local function rng(seed)
    local st = math.floor(seed) % 2147483647
    if st <= 0 then st = st + 2147483646 end
    return function()
        st = (st * 48271) % 2147483647
        return st / 2147483647
    end
end

local function dist2(ax, ay, az, bx, by, bz)
    local dx, dy, dz = ax - bx, ay - by, az - bz
    return dx * dx + dy * dy + dz * dz
end

local function qCopy(q)
    return { x = q.x, y = q.y, z = q.z, w = q.w }
end

local function qIntegrate(q, wx, wy, wz, dt)
    local hx, hy, hz = wx * 0.5 * dt, wy * 0.5 * dt, wz * 0.5 * dt
    local x0, y0, z0, w0 = q.x, q.y, q.z, q.w
    local x = x0 + (hx * w0 + hy * z0 - hz * y0)
    local y = y0 + (hy * w0 + hz * x0 - hx * z0)
    local z = z0 + (hz * w0 + hx * y0 - hy * x0)
    local w = w0 - (hx * x0 + hy * y0 + hz * z0)
    local l = sqrt(x * x + y * y + z * z + w * w)
    if l < 1e-9 then return end
    q.x, q.y, q.z, q.w = x / l, y / l, z / l, w / l
end

local function groundRay(x, y, zFrom, zTo, ignore)
    local h = StartExpensiveSynchronousShapeTestLosProbe(x, y, zFrom, x, y, zTo, PH.rayFlags, ignore or 0, 7)
    local _, hit, endPos = GetShapeTestResult(h)
    if hit == 1 or hit == true then return endPos.z end
    return nil
end

local function loadModel(hash, timeout)
    if not IsModelInCdimage(hash) then return false end
    RequestModel(hash)
    local t = GetGameTimer() + (timeout or 10000)
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    return HasModelLoaded(hash)
end

local function loadAsset(asset)
    if HasNamedPtfxAssetLoaded(asset) then return true end
    RequestNamedPtfxAsset(asset)
    local t = GetGameTimer() + 3000
    while not HasNamedPtfxAssetLoaded(asset) and GetGameTimer() < t do Wait(0) end
    return HasNamedPtfxAssetLoaded(asset)
end

local function rateOk(key, ms)
    local n = GetGameTimer()
    if lastFx[key] and n - lastFx[key] < ms then return false end
    lastFx[key] = n
    return true
end

local function fx(key, x, y, z, mul)
    if badFx[key] then return end
    local f = Config.Fx[key]
    if not f then return end
    if not HasNamedPtfxAssetLoaded(f.asset) then RequestNamedPtfxAsset(f.asset) return end
    local ok, res = pcall(function()
        UseParticleFxAssetNextCall(f.asset)
        return StartParticleFxNonLoopedAtCoord(f.name, x, y, z, 0.0, 0.0, math.random() * 360.0, (f.scale or 1.0) * (mul or 1.0), false, false, false)
    end)
    if not ok or res == false then
        badFx[key] = true
        debug(('particle %s/%s disabled'):format(f.asset, f.name))
    end
end

local function loopFx(key, x, y, z, mul)
    if badFx[key] then return nil end
    local f = Config.Fx[key]
    if not f or not loadAsset(f.asset) then return nil end
    UseParticleFxAssetNextCall(f.asset)
    local h = StartParticleFxLoopedAtCoord(f.name, x, y, z, 0.0, 0.0, math.random() * 360.0, (f.scale or 1.0) * (mul or 1.0), false, false, false, false)
    if not h or h == 0 then
        badFx[key] = true
        return nil
    end
    return h
end

local function camPos()
    return GetFinalRenderedCamCoord()
end

local function falloff(x, y, z)
    local p = camPos()
    local d = sqrt(dist2(p.x, p.y, p.z, x, y, z))
    return clamp(1.0 - d / Config.Shake.distance, 0.0, 1.0)
end

local shakeState = { shaking = false }

function PbrBoom(x, y, z, power, range)
    local S = Config.Sound
    range = range or S.range
    local p = camPos()
    local d = sqrt(dist2(p.x, p.y, p.z, x, y, z))
    if d >= range then return end
    local n = d / range
    SendNUIMessage({
        action = 'boom',
        vol = S.volume * (1.0 - n) ^ 1.3,
        far = n,
        power = power or 1.0,
        delay = math.floor(math.min(2500, d / 343.0 * 1000.0))
    })
end

local function blastShake(x, y, z)
    if not Config.Shake.enabled then return end
    local f = falloff(x, y, z)
    if f > 0.02 then
        local SH = Config.Shake
        local p = camPos()
        local delay = math.floor(math.min(2500, sqrt(dist2(p.x, p.y, p.z, x, y, z)) / 343.0 * 1000.0))
        SetTimeout(delay, function()
            ShakeGameplayCam(SH.blast, SH.blastPower * f)
            shakeState.shaking = false
            if SH.pad then SetPadShake(0, 900, math.floor(clamp(255 * f, 0, 255))) end
            if SH.aftershock then
                SetTimeout(450, function()
                    ShakeGameplayCam(SH.aftershock, SH.aftershockPower * f)
                end)
            end
        end)
    end
end

local function jolt(x, y, z, speed)
    if not Config.Shake.enabled or not rateOk('jolt', 160) then return end
    local p = camPos()
    local d = sqrt(dist2(p.x, p.y, p.z, x, y, z))
    local f = clamp(1.0 - d / Config.Shake.impactRadius, 0.0, 1.0) * clamp(speed / 15.0, 0.2, 1.0) * Config.Shake.impactJolt
    if f > 0.03 then
        ShakeGameplayCam(Config.Shake.jolt, f)
        shakeState.shaking = false
    end
end

local function rumble(cx, cy, cz, level)
    if not Config.Shake.enabled then return end
    local f = falloff(cx, cy, cz) * level * Config.Shake.rumblePower
    if f > 0.01 then
        if not shakeState.shaking or not IsGameplayCamShaking() then
            ShakeGameplayCam(Config.Shake.rumble, f)
            shakeState.shaking = true
        else
            SetGameplayCamShakeAmplitude(f)
        end
    elseif shakeState.shaking then
        StopGameplayCamShaking(false)
        shakeState.shaking = false
    end
end

local function stopShake()
    if shakeState.shaking or IsGameplayCamShaking() then StopGameplayCamShaking(true) end
    StopPadShake(0)
    shakeState.shaking = false
end

local function spawnObject(model, x, y, z, visible, collide)
    local hash = GetHashKey(model)
    if not HasModelLoaded(hash) and not loadModel(hash, 10000) then
        debug('model failed to load: ' .. model)
        return 0
    end
    local e = CreateObjectNoOffset(hash, x, y, z, false, false, false)
    if e == 0 then return 0 end
    FreezeEntityPosition(e, true)
    SetEntityInvincible(e, true)
    SetEntityCanBeDamaged(e, false)
    SetEntityCollision(e, collide, true)
    SetEntityLodDist(e, 1200)
    SetEntityRotation(e, 0.0, 0.0, 0.0, 2, false)
    if visible then
        ResetEntityAlpha(e)
        SetEntityVisible(e, true, false)
    else
        SetEntityAlpha(e, 0, false)
    end
    return e
end

local function personalDamage(x, y, z)
    local D = Config.Damage
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return end
    local p = GetEntityCoords(ped)
    local d = sqrt(dist2(p.x, p.y, p.z, x, y, z))
    if d < D.killRadius then
        SetEntityHealth(ped, 0)
    elseif d < D.hurtRadius then
        ApplyDamageToPed(ped, math.floor(D.hurtAmount * (1.0 - (d - D.killRadius) / (D.hurtRadius - D.killRadius)) + 10), false)
    end
    if d < D.ragdollRadius and not IsPedInAnyVehicle(ped, false) then
        SetPedToRagdoll(ped, 2500, 3500, 0, false, false, false)
    end
end

local function createBridge(def, data)
    local O = def.origin
    local UX, UY = BridgeAxis(def)
    local chunks = data.chunks or {}
    local statics = data.statics or {}
    local deckDef = data.deck

    local S = {
        active = false, seed = 0, localStart = 0, built = false, collapsed = false,
        hidden = false, roadsOff = false, chunksSpawned = false, chunksSpawning = false,
        chunksVisible = false, deck = nil, ents = {}, statics = {}, bodies = {},
        simT = 0.0, rr = 1, firedCharges = {}, lastLinger = 0, rumbleUntil = 0.0,
        near = false, fires = {}, firesUntil = 0, hurt = false
    }

    local function toWorldST(s, t, z)
        return O.x + s * UX - t * UY, O.y + s * UY + t * UX, O.z + z
    end

    local function localS(x, y)
        local dx, dy = x - O.x, y - O.y
        return dx * UX + dy * UY, -dx * UY + dy * UX
    end

    local function inBreach(s)
        return s >= def.breach.s0 and s <= def.breach.s1
    end

    local function now()
        return (GetGameTimer() - S.localStart) / 1000.0
    end

    local function camDistance()
        local p = camPos()
        return sqrt(dist2(p.x, p.y, p.z, O.x, O.y, O.z))
    end

    local function hideBridge(on)
        if on == S.hidden then return end
        for _, h in ipairs(def.hide) do
            local hash = type(h.model) == 'number' and h.model or GetHashKey(h.model)
            if hash > 0x7FFFFFFF then hash = hash - 0x100000000 end
            local r = h.radius or def.hideRadius
            if on then
                CreateModelHide(h.pos.x, h.pos.y, h.pos.z, r, hash, true)
            else
                RemoveModelHide(h.pos.x, h.pos.y, h.pos.z, r, hash, false)
            end
        end
        S.hidden = on
    end

    local function roads(off)
        if off == S.roadsOff then return end
        local r = def.roads
        if not r then
            S.roadsOff = off
            return
        end
        local x1, y1 = toWorldST(r.sFrom, 0.0, 0.0)
        local x2, y2 = toWorldST(r.sTo, 0.0, 0.0)
        local z1, z2, w = r.zMin, r.zMax, r.width
        local hw = w * 0.5
        local bx1, by1 = min(x1, x2) - hw, min(y1, y2) - hw
        local bx2, by2 = max(x1, x2) + hw, max(y1, y2) + hw
        pcall(function()
            if off then
                SetRoadsInAngledArea(x1, y1, z1, x2, y2, z2, w, false, false, false)
                SetPedPathsInArea(bx1, by1, z1, bx2, by2, z2, false, 0)
            else
                SetRoadsBackToOriginalInAngledArea(x1, y1, z1, x2, y2, z2, w, 0)
                SetPedPathsBackToOriginal(bx1, by1, z1, bx2, by2, z2, 0)
            end
        end)
        S.roadsOff = off
    end

    local function spawnDeck()
        if not deckDef or S.collapsed or S.deckSpawning or (S.deck and DoesEntityExist(S.deck)) then return end
        S.deckSpawning = true
        local e = spawnObject(deckDef.model, O.x + deckDef.off.x, O.y + deckDef.off.y, O.z + deckDef.off.z, false, true)
        S.deckSpawning = false
        if e ~= 0 and (S.collapsed or not S.near) then
            DeleteObject(e)
            SetModelAsNoLongerNeeded(GetHashKey(deckDef.model))
            return
        end
        if e ~= 0 then
            SetEntityVisible(e, false, false)
            S.deck = e
            SetModelAsNoLongerNeeded(GetHashKey(deckDef.model))
        end
    end

    local function despawnDeck()
        if S.deck and DoesEntityExist(S.deck) then DeleteObject(S.deck) end
        S.deck = nil
    end

    local function setVisible(e, on, collide)
        if not DoesEntityExist(e) then return end
        if on then
            ResetEntityAlpha(e)
            SetEntityVisible(e, true, false)
        else
            SetEntityAlpha(e, 0, false)
        end
        if collide ~= nil then
            SetEntityCollision(e, collide, true)
            if collide then
                FreezeEntityPosition(e, false)
                FreezeEntityPosition(e, true)
            end
        end
    end

    local function setChunksVisible(on)
        for _, e in pairs(S.ents) do setVisible(e, on, on) end
        for _, e in pairs(S.statics) do setVisible(e, on, on) end
        S.chunksVisible = on
    end

    local function spawnChunks()
        if S.chunksSpawned or S.chunksSpawning then return end
        S.chunksSpawning = true
        local hashes = {}
        for _, d in ipairs(chunks) do hashes[#hashes + 1] = GetHashKey(d.model) end
        for _, d in ipairs(statics) do hashes[#hashes + 1] = GetHashKey(d.model) end
        for _, h in ipairs(hashes) do if IsModelInCdimage(h) then RequestModel(h) end end
        local t = GetGameTimer() + 15000
        while GetGameTimer() < t do
            local all = true
            for _, h in ipairs(hashes) do
                if IsModelInCdimage(h) and not HasModelLoaded(h) then all = false break end
            end
            if all then break end
            Wait(0)
        end
        local vis = S.collapsed
        local missing = 0
        for i, d in ipairs(chunks) do
            local e = spawnObject(d.model, O.x + d.off.x, O.y + d.off.y, O.z + d.off.z, vis, vis)
            if e ~= 0 then S.ents[i] = e else missing = missing + 1 end
        end
        for i, d in ipairs(statics) do
            local e = spawnObject(d.model, O.x + d.off.x, O.y + d.off.y, O.z + d.off.z, vis, vis)
            if e ~= 0 then S.statics[i] = e else missing = missing + 1 end
        end
        for _, h in ipairs(hashes) do SetModelAsNoLongerNeeded(h) end
        if missing > 0 then print(('^3[PixelDemolition] %s: %d models failed to spawn^7'):format(def.id, missing)) end
        S.chunksSpawned = true
        S.chunksSpawning = false
        S.chunksVisible = vis
        if S.collapsed then setChunksVisible(true) end
        for _, b in ipairs(S.bodies) do b.restRendered = false end
        debug(('%s chunks spawned %d statics %d'):format(def.id, #chunks, #statics))
    end

    local function despawnChunks()
        for _, e in pairs(S.ents) do if DoesEntityExist(e) then DeleteObject(e) end end
        for _, e in pairs(S.statics) do if DoesEntityExist(e) then DeleteObject(e) end end
        S.ents, S.statics = {}, {}
        S.chunksSpawned = false
        S.chunksVisible = false
    end

    local function nearestCharge(x, y, z)
        local best, bd
        for _, c in ipairs(def.charges) do
            local cx, cy, cz = toWorldST(c.s, c.t, c.z)
            local d = dist2(x, y, z, cx, cy, cz)
            if not bd or d < bd then best, bd = c, d end
        end
        return best, sqrt(bd or 0.0)
    end

    local function build(seed)
        local r = rng(seed)
        local bodies = {}
        local midS = (def.breach.s0 + def.breach.s1) * 0.5
        for i, d in ipairs(chunks) do
            local x, y, z = O.x + d.off.x, O.y + d.off.y, O.z + d.off.z
            local hx, hy, hz = d.half.x, d.half.y, d.half.z
            local rr = (hx + hy + hz) / 3.0
            local s = localS(x, y)
            local b = {
                id = i,
                hx = hx * 0.85, hy = hy * 0.85, hz = hz * 0.85,
                sx = x, sy = y, sz = z, px = x, py = y, pz = z,
                vx = 0.0, vy = 0.0, vz = 0.0, wx = 0.0, wy = 0.0, wz = 0.0,
                r = max(0.5, rr),
                mass = max(500.0, 8.0 * hx * hy * hz * PH.density),
                released = false, asleep = false, grounded = false,
                sleepT = 0.0, groundZ = nil, inWater = false,
                static = not inBreach(s)
            }
            b.cr = max(0.4, min(hx, hy, hz) * 0.5 + rr * 0.5) * PH.collisionRadiusScale
            b.invMass = 1.0 / b.mass
            b.q0 = { x = 0.0, y = 0.0, z = 0.0, w = 1.0 }
            b.q = qCopy(b.q0)
            local c, cd = nearestCharge(x, y, z)
            local cx, cy, cz = toWorldST(c.s, c.t, c.z)
            b.releaseAt = b.static and math.huge or (CO.baseDelay + c.delay + cd / CO.spreadSpeed + r() * CO.jitter)
            local dx, dy, dz = x - cx, y - cy, z - cz
            local dl = max(0.5, sqrt(dx * dx + dy * dy + dz * dz))
            local f = clamp(1.0 - cd / CO.pushRadius, 0.15, 1.0)
            local push = CO.push * f * (0.7 + r() * 0.6)
            local inward = (midS - s) > 0 and 1.0 or -1.0
            local towerish = d.off.z > 6.0 and 1.0 or 0.0
            if data.hole then
                local out = (def.outward or 9.0) * (0.5 + r() * 0.8)
                b.ivx = dx / dl * push * 0.4 + data.hole.normal.x * out
                b.ivy = dy / dl * push * 0.4 + data.hole.normal.y * out
                b.ivz = r() * 3.5 - 0.5
            else
                b.ivx = dx / dl * push + UX * inward * CO.inward * (0.4 + towerish)
                b.ivy = dy / dl * push + UY * inward * CO.inward * (0.4 + towerish)
                b.ivz = max(-2.0, dz / dl * push * 0.5) + CO.upKick * f * (0.3 + r() * 0.7)
            end
            b.iwx = (r() - 0.5) * 2.0 * CO.spin
            b.iwy = (r() - 0.5) * 2.0 * CO.spin
            b.iwz = (r() - 0.5) * CO.spin
            b.shA, b.shB = r() * 100.0, r() * 100.0
            bodies[i] = b
        end
        S.bodies = bodies
        S.built = true
        S.simT = 0.0
        S.rr = 1
    end

    local function release(b, silent)
        b.released = true
        b.asleep = false
        b.px, b.py, b.pz = b.sx, b.sy, b.sz
        b.vx, b.vy, b.vz = b.ivx, b.ivy, b.ivz
        b.wx, b.wy, b.wz = b.iwx, b.iwy, b.iwz
        b.q = qCopy(b.q0)
        if not silent and math.random() < 0.35 then fx('concrete', b.px, b.py, b.pz, 1.2) end
    end

    local function rayFor(b)
        local e = S.ents[b.id]
        local z = groundRay(b.px, b.py, b.pz + 0.25, b.pz - PH.rayLength, e)
        if z and z > b.pz then z = nil end
        b.groundZ = z or def.floorZ
        b.nextRay = GetGameTimer() + PH.rayInterval
        local ok, wz = GetWaterHeight(b.px, b.py, b.pz + 20.0)
        b.waterZ = ok and wz or nil
    end

    local function lowExtent(b)
        local q = b.q
        local x, y, z, w = q.x, q.y, q.z, q.w
        local r20 = 2.0 * (x * z - w * y)
        local r21 = 2.0 * (y * z + w * x)
        local r22 = 1.0 - 2.0 * (x * x + y * y)
        return abs(r20) * b.hx + abs(r21) * b.hy + abs(r22) * b.hz, r20, r21, r22
    end

    local function stepBody(b, dt, silent)
        if b.asleep then return end
        b.vz = b.vz - PH.gravity * dt
        if b.waterZ and b.pz < b.waterZ then
            if not b.inWater then
                b.inWater = true
                if not silent then fx('splash', b.px, b.py, b.waterZ, clamp(abs(b.vz) / 10.0, 0.5, 1.6)) end
            end
            local k = 1.0 - min(1.0, PH.waterDrag * dt)
            b.vx, b.vy, b.vz = b.vx * k, b.vy * k, b.vz * k
        end
        b.vx, b.vy, b.vz = b.vx * PH.linearDamping, b.vy * PH.linearDamping, b.vz * PH.linearDamping
        b.px = b.px + b.vx * dt
        b.py = b.py + b.vy * dt
        b.pz = b.pz + b.vz * dt
        b.grounded = false
        local gz = b.groundZ or def.floorZ
        local ext, r20, r21 = lowExtent(b)
        ext = ext - (PH.sink or 0.0)
        if b.pz - ext < gz then
            b.pz = gz + ext
            if b.vz < 0 then
                local imp = -b.vz
                if imp > PH.impactFx and not silent then
                    if rateOk('impact', 50) then
                        local s = clamp(imp / 12.0, 0.4, 1.6)
                        fx('dust', b.px, b.py, gz, s)
                        fx('debris', b.px, b.py, gz, s)
                    end
                    jolt(b.px, b.py, b.pz, imp)
                end
                b.vz = imp * PH.restitution
                if b.vz < 0.8 then b.vz = 0.0 end
                b.wx = b.wx + r21 * imp * 0.04
                b.wy = b.wy - r20 * imp * 0.04
            end
            local f = 1.0 - min(1.0, PH.friction * dt * 8.0)
            b.vx, b.vy = b.vx * f, b.vy * f
            b.wx = b.wx + (-b.vy / b.r - b.wx) * 0.1
            b.wy = b.wy + (b.vx / b.r - b.wy) * 0.1
            b.wz = b.wz * 0.94
            local q = b.q
            local qx, qy, qz, qw = q.x, q.y, q.z, q.w
            local ax, ay, az
            if b.hx <= b.hy and b.hx <= b.hz then
                ax, ay, az = 1.0 - 2.0 * (qy * qy + qz * qz), 2.0 * (qx * qy + qw * qz), 2.0 * (qx * qz - qw * qy)
            elseif b.hy <= b.hz then
                ax, ay, az = 2.0 * (qx * qy - qw * qz), 1.0 - 2.0 * (qx * qx + qz * qz), 2.0 * (qy * qz + qw * qx)
            else
                ax, ay, az = 2.0 * (qx * qz + qw * qy), 2.0 * (qy * qz - qw * qx), 1.0 - 2.0 * (qx * qx + qy * qy)
            end
            if az < 0 then ax, ay, az = -ax, -ay, -az end
            if az < PH.toppleCos then
                local k = PH.topple * dt * (1.0 - az)
                b.wx = b.wx + ay * k
                b.wy = b.wy - ax * k
                b.sleepT = 0.0
            end
            b.grounded = true
        end
        b.wx, b.wy, b.wz = b.wx * PH.angularDamping, b.wy * PH.angularDamping, b.wz * PH.angularDamping
        qIntegrate(b.q, b.wx, b.wy, b.wz, dt)
        local sp = b.vx * b.vx + b.vy * b.vy + b.vz * b.vz
        local an = b.wx * b.wx + b.wy * b.wy + b.wz * b.wz
        local ss = PH.sleepSpeed * PH.sleepSpeed
        if b.grounded and sp < ss and an < ss then
            b.sleepT = b.sleepT + dt
            if b.sleepT > PH.sleepTime then
                b.asleep = true
                b.vx, b.vy, b.vz, b.wx, b.wy, b.wz = 0, 0, 0, 0, 0, 0
            end
        else
            b.sleepT = 0.0
        end
    end

    local function collide(bodies)
        local n = #bodies
        for i = 1, n - 1 do
            local a = bodies[i]
            for j = i + 1, n do
                local b = bodies[j]
                if (a.released or b.released) and not (a.asleep and b.asleep) then
                    local dx, dy, dz = b.px - a.px, b.py - a.py, b.pz - a.pz
                    local rr = a.cr + b.cr
                    local d2 = dx * dx + dy * dy + dz * dz
                    if d2 < rr * rr and d2 > 1e-6 then
                        local ima = (a.released and not a.asleep) and a.invMass or 0.0
                        local imb = (b.released and not b.asleep) and b.invMass or 0.0
                        if a.asleep and b.released and not b.asleep then a.asleep = false a.sleepT = 0 ima = a.invMass end
                        if b.asleep and a.released and not a.asleep then b.asleep = false b.sleepT = 0 imb = b.invMass end
                        local tot = ima + imb
                        if tot > 0 then
                            local d = sqrt(d2)
                            local nx, ny, nz = dx / d, dy / d, dz / d
                            local pen = min(rr - d, 1.0) * 0.6
                            local fa, fb = pen * ima / tot, pen * imb / tot
                            a.px, a.py, a.pz = a.px - nx * fa, a.py - ny * fa, a.pz - nz * fa
                            b.px, b.py, b.pz = b.px + nx * fb, b.py + ny * fb, b.pz + nz * fb
                            local rv = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny + (b.vz - a.vz) * nz
                            if rv < 0 then
                                local j2 = -(1.0 + PH.restitution) * rv / tot
                                a.vx, a.vy, a.vz = a.vx - j2 * ima * nx, a.vy - j2 * ima * ny, a.vz - j2 * ima * nz
                                b.vx, b.vy, b.vz = b.vx + j2 * imb * nx, b.vy + j2 * imb * ny, b.vz + j2 * imb * nz
                                local dva, dvb = j2 * ima * 0.3 / a.r, j2 * imb * 0.3 / b.r
                                a.wx, a.wy = a.wx + ny * dva, a.wy - nx * dva
                                b.wx, b.wy = b.wx - ny * dvb, b.wy + nx * dvb
                            end
                        end
                    end
                end
            end
        end
    end

    local function stepAll(dt, t, silent)
        local bodies = S.bodies
        for i = 1, #bodies do
            local b = bodies[i]
            if not b.released and t >= b.releaseAt then release(b, silent) end
            if b.released then stepBody(b, dt, silent) end
        end
        if PH.chunkCollisions then collide(bodies) end
        S.simT = t
    end

    local function rays(budget)
        local bodies = S.bodies
        local n = #bodies
        if n == 0 then return end
        local nowMs = GetGameTimer()
        local done, tries = 0, 0
        while done < budget and tries < n do
            local b = bodies[S.rr]
            S.rr = S.rr % n + 1
            tries = tries + 1
            if b.released and not b.asleep and (not b.nextRay or nowMs >= b.nextRay) then
                rayFor(b)
                done = done + 1
            end
        end
    end

    local function render(t)
        for i, b in ipairs(S.bodies) do
            local e = S.ents[i]
            if e then
                if b.static then
                    if not b.restRendered then
                        SetEntityCoordsNoOffset(e, b.sx, b.sy, b.sz, false, false, false)
                        SetEntityRotation(e, 0.0, 0.0, 0.0, 2, false)
                        b.restRendered = true
                    end
                elseif not b.released then
                    local a = CO.shake * clamp(t / max(b.releaseAt, 0.1), 0.0, 1.0)
                    SetEntityCoordsNoOffset(e, b.sx + sin(t * 31.0 + b.shA) * a, b.sy + cos(t * 27.0 + b.shB) * a, b.sz + sin(t * 23.0 + b.shB) * a * 0.5, false, false, false)
                elseif not b.asleep or not b.restRendered then
                    SetEntityCoordsNoOffset(e, b.px, b.py, b.pz, false, false, false)
                    SetEntityQuaternion(e, b.q.x, b.q.y, b.q.z, b.q.w)
                    b.restRendered = b.asleep
                end
            end
        end
    end

    local function simulate(t)
        if not S.built then return end
        local dt = PH.fixedDt
        if S.simT < t - dt * PH.maxSteps then S.simT = t - dt * PH.maxSteps end
        local steps = 0
        while S.simT + dt <= t and steps < PH.maxSteps do
            stepAll(dt, S.simT + dt, false)
            steps = steps + 1
        end
        rays(PH.raysPerFrame)
        if S.chunksSpawned then render(t) end
    end

    local function fastForward(t)
        if not S.built then return end
        local dt = PH.fixedDt
        S.settled = false
        S.simT = max(0.0, t - PH.fastForwardCap)
        for _, b in ipairs(S.bodies) do
            b.released, b.asleep, b.sleepT, b.inWater = false, false, 0.0, false
            b.px, b.py, b.pz = b.sx, b.sy, b.sz
            b.vx, b.vy, b.vz, b.wx, b.wy, b.wz = 0, 0, 0, 0, 0, 0
            b.q = qCopy(b.q0)
            b.groundZ = nil
            if b.releaseAt <= S.simT then release(b, true) end
        end
        local counter = 0
        while S.simT < t do
            if counter % 30 == 0 then
                for _, b in ipairs(S.bodies) do
                    if b.released and not b.asleep then rayFor(b) end
                end
            end
            stepAll(dt, S.simT + dt, true)
            counter = counter + 1
            if counter % 240 == 0 then Wait(0) end
        end
        for _, b in ipairs(S.bodies) do b.restRendered = false end
        if S.chunksSpawned then render(t) end
    end

    local function stopFires()
        for _, h in ipairs(S.fires) do
            if h then StopParticleFxLooped(h, false) end
        end
        S.fires = {}
    end

    local function startFires()
        stopFires()
        for _, f in ipairs(def.fires or {}) do
            local x, y, z = toWorldST(f.s, f.t, f.z)
            if f.smoke then
                local s = loopFx('smokeLoop', x, y, z, 1.0)
                if s then S.fires[#S.fires + 1] = s end
                local b = loopFx('bigFire', x, y, z - 0.5, 0.8)
                if b then S.fires[#S.fires + 1] = b end
            elseif def.kind == 'tower' or def.kind == 'roof' then
                local a = loopFx('bigFire', x, y, z, 1.0)
                if a then S.fires[#S.fires + 1] = a end
                local h = loopFx('fire', x, y, z + 0.4, 0.8)
                if h then S.fires[#S.fires + 1] = h end
            else
                local h = loopFx('fire', x, y, z, 1.0)
                if h then S.fires[#S.fires + 1] = h end
            end
        end
        for _, f in ipairs(def.smoke or {}) do
            local x, y, z = toWorldST(f.s, f.t, f.z)
            local s = loopFx('smokeLoop', x, y, z, 1.6)
            if s then S.fires[#S.fires + 1] = s end
        end
    end

    local function setIpl(on)
        local I = def.ipl
        if not I or (S.iplOn or false) == on then return end
        if on then
            for _, n in ipairs(I.remove or {}) do if IsIplActive(n) then RemoveIpl(n) end end
            for _, n in ipairs(I.request or {}) do if not IsIplActive(n) then RequestIpl(n) end end
        else
            for _, n in ipairs(I.request or {}) do if IsIplActive(n) then RemoveIpl(n) end end
            for _, n in ipairs(I.remove or {}) do if not IsIplActive(n) then RequestIpl(n) end end
        end
        S.iplOn = on
    end

    local function shatterRoof()
        local c = BridgeCenter(def)
        local R = def.glassRadius
        CreateThread(function()
            for i = 1, def.glassCount do
                local a = math.random() * math.pi * 2.0
                local d = R * (0.3 + math.random() * 0.7)
                local x, y, z = c.x + math.cos(a) * d, c.y + math.sin(a) * d, c.z + 0.5 + math.random() * 3.0
                fx('glass', x, y, z, 1.0 + math.random())
                if i % 2 == 0 then fx('debris', x, y, z, 1.6) end
                if i % 3 == 0 then fx('concrete', x, y, z, 1.4) end
                PlaySoundFromCoord(-1, 'Glass_Smash', x, y, z, 0, false, 0, false)
                Wait(25 + math.random(0, 70))
            end
        end)
    end

    local function shatter()
        local hole = data.hole
        if not hole and def.glassCount and def.glassRadius then return shatterRoof() end
        if not hole or not def.glassCount then return end
        local hx, hy, hz = O.x + hole.center.x, O.y + hole.center.y, O.z + hole.center.z
        local nx, ny = hole.normal.x, hole.normal.y
        local ux, uy = -ny, nx
        CreateThread(function()
            for i = 1, def.glassCount do
                local a = (math.random() - 0.5) * hole.width * 1.6
                local b = (math.random() - 0.5) * hole.height * 1.6
                local x, y, z = hx + ux * a + nx * 0.6, hy + uy * a + ny * 0.6, hz + b
                fx('glass', x, y, z, 1.0 + math.random())
                if i % 3 == 0 then fx('debris', x, y, z, 1.4) end
                PlaySoundFromCoord(-1, 'Glass_Smash', x, y, z, 0, false, 0, false)
                Wait(30 + math.random(0, 80))
            end
        end)
    end

    local function fireCharge(i, c, silent)
        S.firedCharges[i] = true
        if silent then return end
        local x, y, z = toWorldST(c.s, c.t, c.z)
        local E = Config.Explosion
        local spread = (def.kind == 'tower' and 4.0) or (def.kind == 'roof' and 6.0) or 8.0
        for k = 1, (S.fxHost and E.perCharge or 0) do
            local kind = E.types[((i + k) % #E.types) + 1]
            AddExplosion(x + (math.random() - 0.5) * spread, y + (math.random() - 0.5) * spread, z + (math.random() - 0.2) * 4.0, kind, E.damage, true, false, E.shake)
        end
        fx('smoke', x, y, z, 1.0)
        fx('concrete', x, y, z, 1.5)
        blastShake(x, y, z)
        PbrBoom(x, y, z, i == 1 and 1.0 or 0.75)
        if i == 1 then shatter() end
        if not S.hurt then
            S.hurt = true
            local cx, cy, cz = toWorldST((def.breach.s0 + def.breach.s1) * 0.5, 0.0, 1.5)
            personalDamage(cx, cy, cz)
        end
    end

    local function collapse(silent)
        if S.collapsed then return end
        S.collapsed = true
        setIpl(true)
        despawnDeck()
        if S.near then hideBridge(true) end
        roads(true)
        if S.chunksSpawned then setChunksVisible(true) end
        if not silent then S.rumbleUntil = Config.Shake.rumbleTime end
        debug(def.id .. ' collapsed')
    end

    local function linger(t)
        if t > Config.Fx.lingerTime then return end
        local n = GetGameTimer()
        if n - S.lastLinger < Config.Fx.lingerInterval then return end
        S.lastLinger = n
        local s = def.breach.s0 + math.random() * (def.breach.s1 - def.breach.s0)
        local x, y = toWorldST(s, (math.random() - 0.5) * 20.0, 0.0)
        fx('dust', x, y, def.floorZ + 2.0, 1.6)
        fx('smoke', x, y, def.floorZ + 4.0, 0.8)
    end

    local function restoreChunks()
        for i, d in ipairs(chunks) do
            local e = S.ents[i]
            if e and DoesEntityExist(e) then
                SetEntityCoordsNoOffset(e, O.x + d.off.x, O.y + d.off.y, O.z + d.off.z, false, false, false)
                SetEntityRotation(e, 0.0, 0.0, 0.0, 2, false)
            end
        end
        setChunksVisible(false)
    end

    local function resetAll()
        S.active = false
        S.built = false
        S.collapsed = false
        S.bodies = {}
        S.firedCharges = {}
        S.rumbleUntil = 0.0
        S.hurt = false
        S.firesUntil = 0
        S.settled = false
        S.fxHost = false
        stopFires()
        restoreChunks()
        hideBridge(false)
        roads(false)
        setIpl(false)
        stopShake()
        despawnDeck()
        if S.near then CreateThread(spawnDeck) end
    end

    local function begin(seed, elapsedMs, host)
        resetAll()
        S.fxHost = host ~= nil and host ~= 0 and host == GetPlayerServerId(PlayerId())
        S.seed = seed
        S.localStart = GetGameTimer() - elapsedMs
        S.active = true
        build(seed)
        local t = now()
        if t > 0.0 then
            for i, c in ipairs(def.charges) do
                if c.delay <= t then S.firedCharges[i] = true end
            end
            S.hurt = true
            collapse(true)
            if camDistance() < Config.SimDistance then fastForward(t) end
        end
        local left = (def.fireTime or Config.Fx.fireTime) - max(0.0, t)
        if left > 0 then S.firesUntil = GetGameTimer() + math.floor(left * 1000) end
        debug(('%s start seed %d t=%.2f'):format(def.id, seed, t))
    end

    local function tickStream()
        local near = camDistance() < Config.PreloadDistance
        if near ~= S.near then
            S.near = near
            if near then
                if not S.collapsed then spawnDeck() else hideBridge(true) end
                CreateThread(spawnChunks)
                if S.active and S.collapsed and S.built then
                    CreateThread(function()
                        while S.chunksSpawning do Wait(0) end
                        fastForward(now())
                    end)
                end
            else
                despawnDeck()
                despawnChunks()
                stopFires()
                hideBridge(false)
            end
        elseif near and not S.collapsed and not (S.deck and DoesEntityExist(S.deck)) then
            spawnDeck()
        elseif S.collapsed and S.deck then
            despawnDeck()
        end
        if S.near and S.collapsed and S.firesUntil > GetGameTimer() and #S.fires == 0 then
            startFires()
        elseif #S.fires > 0 and (S.firesUntil <= GetGameTimer() or not S.near) then
            stopFires()
        end
    end

    local function tickSim()
        if not (S.active and S.built) then return false end
        local t = now()
        if t < 0.0 then return true end
        for i, c in ipairs(def.charges) do
            if not S.firedCharges[i] and t >= c.delay then fireCharge(i, c, false) end
        end
        if not S.collapsed then collapse(false) end
        if S.near and not S.settled then
            simulate(t)
            linger(t)
            if t > Config.Fx.lingerTime and S.rumbleUntil <= 0.0 and not S.chunksSpawning then
                local calm = S.chunksSpawned
                for _, b in ipairs(S.bodies) do
                    if not b.static and not (b.released and b.asleep) then
                        calm = false
                        break
                    end
                end
                if calm or (S.chunksSpawned and t > Config.Fx.lingerTime + 45.0) then S.settled = true end
            end
        end
        if S.rumbleUntil > 0.0 then
            if t < S.rumbleUntil then
                local c = BridgeCenter(def)
                rumble(c.x, c.y, c.z, 1.0 - t / S.rumbleUntil)
            else
                S.rumbleUntil = 0.0
                stopShake()
            end
        end
        return S.near and not S.settled or S.rumbleUntil > 0.0
    end

    local function shutdown()
        stopFires()
        despawnChunks()
        despawnDeck()
        hideBridge(false)
        roads(false)
        setIpl(false)
    end

    local function info()
        local p = GetEntityCoords(PlayerPedId())
        local s, t = localS(p.x, p.y)
        return ('%s ped %.2f %.2f %.2f s=%.1f t=%.1f active=%s collapsed=%s near=%s chunks=%s hidden=%s deck=%s'):format(def.id, p.x, p.y, p.z, s, t, tostring(S.active), tostring(S.collapsed), tostring(S.near), tostring(S.chunksSpawned), tostring(S.hidden), tostring(S.deck))
    end

    return {
        def = def,
        state = S,
        begin = begin,
        reset = resetAll,
        tickStream = tickStream,
        tickSim = tickSim,
        shutdown = shutdown,
        info = info,
        toWorldST = toWorldST,
        isBroken = function() return S.active end
    }
end

Bridges = {}

for _, def in ipairs(Config.Bridges) do
    local data = BridgeData[def.id]
    if data and data.chunks then
        Bridges[def.id] = createBridge(def, data)
    else
        print(('^1[PixelDemolition] missing chunk data for bridge %s^7'):format(def.id))
    end
end

RegisterNetEvent('pbr:start', function(id, seed, elapsedMs, host)
    local b = Bridges[id]
    if b then b.begin(seed, elapsedMs, host) end
end)

RegisterNetEvent('pbr:reset', function(id)
    local b = Bridges[id]
    if b then b.reset() end
end)

CreateThread(function()
    for _, f in pairs(Config.Fx) do
        if type(f) == 'table' and f.asset then loadAsset(f.asset) end
    end
    TriggerServerEvent('pbr:requestState')
    while true do
        for _, b in pairs(Bridges) do b.tickStream() end
        Wait(Config.CheckInterval)
    end
end)

CreateThread(function()
    while true do
        local any = false
        for _, b in pairs(Bridges) do
            if b.tickSim() then any = true end
        end
        Wait(any and 0 or 250)
    end
end)

local cam = nil

local function stopCam()
    if cam then
        RenderScriptCams(false, true, 800, true, false)
        DestroyCam(cam, false)
        cam = nil
        ClearFocus()
    end
end

RegisterCommand(Config.Commands.cam, function(_, args)
    local id = args[1]
    local idx = tonumber(args[2])
    if cam and not id then stopCam() return end
    local b = Bridges[id or Config.Bridges[1].id] or Bridges[Config.Bridges[1].id]
    if not b then return end
    local shots = b.def.camera
    local sh = shots[idx or 1] or shots[1]
    local x, y, z = b.toWorldST(sh.pos.x, sh.pos.y, sh.pos.z)
    local lx, ly, lz = b.toWorldST(sh.look.x, sh.look.y, sh.look.z)
    if not cam then cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true) end
    SetCamCoord(cam, x, y, z)
    PointCamAtCoord(cam, lx, ly, lz)
    SetCamFov(cam, sh.fov or 55.0)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 800, true, false)
    SetFocusPosAndVel(x, y, z, 0.0, 0.0, 0.0)
end, false)

RegisterCommand('bridgepos', function()
    for _, b in pairs(Bridges) do print(b.info()) end
end, false)

RegisterCommand('bridgescan', function(_, args)
    local b = Bridges[args[1] or '']
    if not b or b.def.kind == 'tower' or b.def.kind == 'roof' then print('usage: bridgescan <bridge id>') return end
    local def = b.def
    local rows = {}
    local W = (def.roads and def.roads.width or 30.0) * 0.5
    local ped = PlayerPedId()
    local function r2(v) return math.floor(v * 100 + 0.5) / 100 end
    for s = def.breach.s0 - 3.0, def.breach.s1 + 3.0, 1.0 do
        for t = -W, W, 1.0 do
            local x, y, z = b.toWorldST(s, t, 15.0)
            local h = StartExpensiveSynchronousShapeTestLosProbe(x, y, z, x, y, def.floorZ - 3.0, 17, ped, 7)
            local _, hit, pos, _, mat, ent = GetShapeTestResultIncludingMaterial(h)
            if (hit == 1 or hit == true) and pos.z > def.floorZ + 2.0 then
                local model = 0
                if ent and ent ~= 0 and DoesEntityExist(ent) and GetEntityType(ent) ~= 0 then model = GetEntityModel(ent) end
                rows[#rows + 1] = { s = s, t = t, x = r2(pos.x), y = r2(pos.y), z = r2(pos.z), m = mat, e = model }
            end
        end
        Wait(0)
    end
    TriggerServerEvent('pbr:scanResult', def.id, rows)
    print(('bridgescan %s: %d hits sent'):format(def.id, #rows))
end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    stopCam()
    for _, b in pairs(Bridges) do b.shutdown() end
    stopShake()
end)
