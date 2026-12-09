local resName = GetCurrentResourceName()
local stateFile = 'data/state.json'
local H = Config.Heist
local IT = Config.Items

local bridges = {}
local hacking = {}

for _, b in ipairs(Config.Bridges) do
    bridges[b.id] = { def = b, active = false, seed = 0, startTimer = 0, charges = {}, countdownEnd = nil, countdownToken = 0 }
end

local QBCore
if GetResourceState('qb-core') ~= 'missing' then
    local ok, obj = pcall(function() return exports['qb-core']:GetCoreObject() end)
    if ok then QBCore = obj end
end

local function debug(...)
    if Config.Debug then print('[PixelDemolition]', ...) end
end

local function save()
    local data = {}
    for id, s in pairs(bridges) do
        local charges = {}
        for spot, c in pairs(s.charges) do
            charges[#charges + 1] = { spot = spot, x = c.x, y = c.y, z = c.z, h = c.h, nx = c.nx, ny = c.ny, nz = c.nz, wire = c.wire, owner = c.owner, fuseEnd = c.fuseEnd }
        end
        data[id] = { broken = s.active, seed = s.seed, charges = charges }
    end
    SaveResourceFile(resName, stateFile, json.encode(data), -1)
end

local function load()
    local raw = LoadResourceFile(resName, stateFile)
    if not raw or raw == '' then return end
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= 'table' then return end
    for id, d in pairs(data) do
        local s = bridges[id]
        if s and type(d) == 'table' then
            if d.broken then
                s.active = true
                s.seed = tonumber(d.seed) or math.random(1, 1073741823)
                s.startTimer = GetGameTimer() - 600000
            end
            for _, c in ipairs(d.charges or {}) do
                local spot = tonumber(c.spot)
                if spot and s.def.spots[spot] and tonumber(c.x) then
                    s.charges[spot] = {
                        x = c.x + 0.0, y = c.y + 0.0, z = c.z + 0.0, h = (c.h or 0.0) + 0.0,
                        nx = tonumber(c.nx), ny = tonumber(c.ny), nz = tonumber(c.nz),
                        wire = tonumber(c.wire) or math.random(1, #H.wireColors),
                        owner = c.owner,
                        fuseEnd = tonumber(c.fuseEnd) or (os.time() + math.floor(H.fuseHours * 3600))
                    }
                end
            end
            print(("[PixelDemolition] " .. '%s loaded: broken=%s charges=%d'):format(id, tostring(s.active), #(d.charges or {})))
        end
    end
end

local function payload()
    local out = {}
    local nowMs = GetGameTimer()
    for id, s in pairs(bridges) do
        local charges = {}
        for spot, c in pairs(s.charges) do
            charges[tostring(spot)] = { x = c.x, y = c.y, z = c.z, h = c.h, nx = c.nx, ny = c.ny, nz = c.nz, fuse = math.max(0, (c.fuseEnd or os.time()) - os.time()) * 1000 }
        end
        out[id] = { broken = s.active, charges = charges, countdown = s.countdownEnd and (s.countdownEnd - nowMs) or nil }
    end
    return out
end

local function sync(target)
    TriggerClientEvent('pbr:heist', target or -1, payload())
end

local function isAdmin(src)
    if src == 0 then return true end
    if Config.Permission == 'none' then return true end
    if Config.Permission == 'qbcore' and QBCore then
        if QBCore.Functions.HasPermission(src, 'god') or QBCore.Functions.HasPermission(src, 'admin') then return true end
    end
    return IsPlayerAceAllowed(src, Config.AcePermission)
end

function PbrIsLeo(src, rules)
    if not QBCore then return true end
    local P = QBCore.Functions.GetPlayer(src)
    if not P then return false end
    local job = P.PlayerData.job or {}
    local ok = (rules.jobs and rules.jobs[job.name]) or (rules.leoType and job.type == 'leo')
    if not ok then return false end
    if rules.requireDuty and not job.onduty then return false end
    return true
end

local function alertPolice(msg)
    if not QBCore then return end
    for _, src in pairs(QBCore.Functions.GetPlayers()) do
        if PbrIsLeo(src, Config.Alert) then
            TriggerClientEvent('QBCore:Notify', src, msg, 'error', 8000)
        end
    end
end

local function notify(src, msg, kind)
    if src <= 0 then print('[PixelDemolition] ' .. msg) return end
    if QBCore then
        TriggerClientEvent('QBCore:Notify', src, msg, kind or 'primary')
    else
        TriggerClientEvent('chat:addMessage', src, { args = { 'Bridge', msg } })
    end
end

local function chargeCount(s)
    local n = 0
    for _ in pairs(s.charges) do n = n + 1 end
    return n
end

local function nearestPlayer(coords, maxDist)
    local best, bd = 0, maxDist
    for _, p in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(p)
        if ped and ped ~= 0 then
            local d = #(GetEntityCoords(ped) - coords)
            if d < bd then best, bd = tonumber(p), d end
        end
    end
    return best
end

local function startBreak(id, host)
    local s = bridges[id]
    if not s then return false end
    local center = BridgeCenter(s.def)
    if not host or host == 0 or not GetPlayerPed(host) or GetPlayerPed(host) == 0 or #(GetEntityCoords(GetPlayerPed(host)) - center) > Config.FxHostDistance then
        host = nearestPlayer(center, Config.FxHostDistance)
    end
    s.active = true
    s.seed = math.random(1, 1073741823)
    s.startTimer = GetGameTimer() + math.floor(Config.StartDelay * 1000)
    s.charges = {}
    s.countdownEnd = nil
    save()
    sync()
    TriggerClientEvent('pbr:start', -1, id, s.seed, GetGameTimer() - s.startTimer, host)
    print(('[PixelDemolition] %s demolished (seed %d)'):format(id, s.seed))
    return true
end

local function resetBridge(id)
    local s = bridges[id]
    if not s then return false end
    s.active = false
    s.charges = {}
    s.countdownEnd = nil
    s.countdownToken = s.countdownToken + 1
    save()
    TriggerClientEvent('pbr:reset', -1, id)
    sync()
    print(('[PixelDemolition] %s reset'):format(id))
    return true
end

local function playerCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function getPlayer(src)
    return QBCore and QBCore.Functions.GetPlayer(src) or nil
end

local function citizenId(src)
    local P = getPlayer(src)
    return P and P.PlayerData.citizenid or tostring(src)
end

local function hasItem(src, item)
    if not QBCore then return true end
    local P = getPlayer(src)
    if not P then return false end
    local it = P.Functions.GetItemByName(item)
    return it ~= nil and (it.amount or 0) > 0
end

local function takeItem(src, item, amount)
    if not QBCore then return true end
    local P = getPlayer(src)
    if not P then return false end
    local it = P.Functions.GetItemByName(item)
    if not it or (it.amount or 0) < amount then return false end
    if not P.Functions.RemoveItem(item, amount, it.slot) then return false end
    TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[item], 'remove', amount)
    return true
end

local function giveItem(src, item, amount)
    if not QBCore then return end
    local P = getPlayer(src)
    if P and P.Functions.AddItem(item, amount) then
        TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[item], 'add', amount)
    end
end

local function spotWorld(b, i)
    local sp = b.spots[i]
    local x, y = BridgeWorld(b, sp.s, sp.t, 0.0)
    return vector2(x, y)
end

local function bridgeArg(args)
    local id = args[1]
    if id and bridges[id] then return id end
    if not id and #Config.Bridges == 1 then return Config.Bridges[1].id end
    return nil
end

local function bridgeList()
    local ids = {}
    for _, b in ipairs(Config.Bridges) do ids[#ids + 1] = b.id end
    return table.concat(ids, ', ')
end

RegisterCommand(Config.Commands.start, function(src, args)
    if not isAdmin(src) then return notify(src, 'You do not have permission.', 'error') end
    local id = bridgeArg(args)
    if not id then return notify(src, 'Usage: /' .. Config.Commands.start .. ' [bridge]  (' .. bridgeList() .. ')', 'error') end
    startBreak(id)
    notify(src, 'Bridge ' .. id .. ' demolished.', 'success')
end, false)

RegisterCommand(Config.Commands.reset, function(src, args)
    if not isAdmin(src) then return notify(src, 'You do not have permission.', 'error') end
    local id = bridgeArg(args)
    if args[1] == 'all' then
        for bid in pairs(bridges) do resetBridge(bid) end
        return notify(src, 'All bridges restored.', 'success')
    end
    if not id then return notify(src, 'Usage: /' .. Config.Commands.reset .. ' [bridge|all]  (' .. bridgeList() .. ')', 'error') end
    resetBridge(id)
    notify(src, 'Bridge ' .. id .. ' restored.', 'success')
end, false)

RegisterNetEvent('pbr:requestState', function()
    local src = source
    for id, s in pairs(bridges) do
        if s.active then TriggerClientEvent('pbr:start', src, id, s.seed, GetGameTimer() - s.startTimer, 0) end
    end
    sync(src)
end)

RegisterNetEvent('pbr:plant', function(id, spot, coords, heading, normal)
    local src = source
    local s = bridges[id]
    local function reject(msg, why)
        print(('[PixelDemolition] plant rejected: %s spot %s by %s: %s'):format(tostring(id), tostring(spot), tostring(src), why))
        notify(src, msg, 'error')
    end
    if not s then return reject('Unknown demolition site.', 'no site') end
    if s.active then return reject('This site is already destroyed.', 'site broken') end
    if s.countdownEnd then return reject('Detonation already in progress.', 'countdown running') end
    spot = tonumber(spot)
    if not spot or not s.def.spots[spot] then return reject('Unknown demolition point.', 'bad spot') end
    if s.charges[spot] then
        sync(src)
        return reject('A charge is already planted here.', 'spot taken')
    end
    if type(coords) ~= 'table' or not tonumber(coords.x) or not tonumber(coords.y) or not tonumber(coords.z) then return reject('Placement failed.', 'bad coords') end
    local pc = playerCoords(src)
    local sw = spotWorld(s.def, spot)
    local reach = H.wallReach + 3.5
    if not pc or #(vector2(pc.x, pc.y) - sw) > reach then return reject('You are too far from the demolition point.', ('player %.1f m from spot'):format(pc and #(vector2(pc.x, pc.y) - sw) or -1)) end
    local cd = #(vector3(coords.x, coords.y, coords.z) - pc)
    if #(vector2(coords.x, coords.y) - sw) > reach or cd > 7.0 then return reject('Placement failed, move closer to the wall.', ('charge %.1f m from spot, %.1f m from player'):format(#(vector2(coords.x, coords.y) - sw), cd)) end
    local nx, ny, nz
    if type(normal) == 'table' and tonumber(normal.x) and tonumber(normal.y) then
        nx, ny, nz = tonumber(normal.x) + 0.0, tonumber(normal.y) + 0.0, (tonumber(normal.z) or 0.0) + 0.0
    end
    if not takeItem(src, IT.c4, 1) then return notify(src, 'You need a C4 Bomb.', 'error') end
    s.charges[spot] = {
        x = coords.x + 0.0, y = coords.y + 0.0, z = coords.z + 0.0, h = (tonumber(heading) or 0.0) + 0.0,
        nx = nx, ny = ny, nz = nz,
        wire = math.random(1, #H.wireColors),
        owner = citizenId(src),
        fuseEnd = os.time() + math.floor(H.fuseHours * 3600)
    }
    save()
    sync()
    local n, total = chargeCount(s), #s.def.spots
    notify(src, ('C4 armed (%d/%d). Fuse: %d hours.%s'):format(n, total, H.fuseHours, n >= total and ' Detonate it from a laptop.' or ''), 'success')
    alertPolice(('Explosive charge detected at %s. Danger zone marked on the map.'):format(s.def.label or id))
    print(("[PixelDemolition] " .. '%s charge %d planted by %s (%d/%d)'):format(id, spot, citizenId(src), n, total))
end)

RegisterNetEvent('pbr:detonate', function(id)
    local src = source
    local s = bridges[id]
    if not s then return end
    if s.active then return notify(src, 'This bridge is already destroyed.', 'error') end
    if s.countdownEnd then return notify(src, 'Detonation already in progress.', 'error') end
    if not hasItem(src, IT.laptop) then return notify(src, 'You need a laptop.', 'error') end
    if chargeCount(s) < #s.def.spots then return notify(src, ('Not all charges are armed (%d/%d).'):format(chargeCount(s), #s.def.spots), 'error') end
    local pc = playerCoords(src)
    if not pc or #(pc - BridgeCenter(s.def)) > H.laptopRange + 10.0 then return notify(src, 'No signal. Move closer to the bridge.', 'error') end
    s.countdownEnd = GetGameTimer() + H.countdown * 1000
    s.countdownToken = s.countdownToken + 1
    local token = s.countdownToken
    sync()
    notify(src, ('Detonation sequence started: %d seconds.'):format(H.countdown), 'success')
    debug(('%s countdown started by %s'):format(id, citizenId(src)))
    SetTimeout(H.countdown * 1000, function()
        if s.countdownToken ~= token or not s.countdownEnd or s.active then return end
        if chargeCount(s) < #s.def.spots then
            s.countdownEnd = nil
            sync()
            return
        end
        startBreak(id)
    end)
end)

local function sessionBusy(id, spot, except)
    for other, h in pairs(hacking) do
        if other ~= except and h.id == id and h.spot == spot then return true end
    end
    return false
end

local function blowCharge(id, spot, src)
    local s = bridges[id]
    local c = s.charges[spot]
    if not c then return end
    s.charges[spot] = nil
    save()
    sync()
    TriggerClientEvent('pbr:chargeBlast', -1, c.x, c.y, c.z, src)
    print(("[PixelDemolition] " .. '%s charge %d detonated by a wrong wire (%s)'):format(id, spot, citizenId(src)))
    if H.wrongWireDestroys then
        local others = {}
        for _, o in pairs(s.charges) do others[#others + 1] = o end
        for k, o in ipairs(others) do
            SetTimeout(250 + k * 180, function()
                TriggerClientEvent('pbr:chargeBlast', -1, o.x, o.y, o.z, src)
            end)
        end
        SetTimeout(600, function()
            if not s.active then startBreak(id, src) end
        end)
    end
end

RegisterNetEvent('pbr:defuseStart', function(id, spot)
    local src = source
    local s = bridges[id]
    spot = tonumber(spot)
    if not s or s.active or not spot or not s.charges[spot] then return end
    if H.defuseItem and not hasItem(src, H.defuseItem) then return notify(src, 'You need a bolt cutter.', 'error') end
    local c = s.charges[spot]
    local pc = playerCoords(src)
    if not pc or #(pc - vector3(c.x, c.y, c.z)) > 5.0 then return notify(src, 'You are too far from the charge.', 'error') end
    if sessionBusy(id, spot, src) then return notify(src, 'Someone is already working on this charge.', 'error') end
    hacking[src] = { id = id, spot = spot, started = GetGameTimer() }
    local left = s.countdownEnd and math.max(0, s.countdownEnd - GetGameTimer()) or nil
    TriggerClientEvent('pbr:wiresStart', src, id, spot, H.wireColors, H.cutTime, left)
end)

RegisterNetEvent('pbr:cutWire', function(id, spot, wire)
    local src = source
    local h = hacking[src]
    hacking[src] = nil
    spot = tonumber(spot)
    wire = tonumber(wire)
    if not h or h.id ~= id or h.spot ~= spot then return end
    local s = bridges[id]
    if not s or s.active or not s.charges[spot] then return end
    local c = s.charges[spot]
    local late = (H.cutTime or 0) > 0 and GetGameTimer() - h.started > (H.cutTime + 3) * 1000
    if wire and wire == c.wire and not late then
        if GetGameTimer() - h.started < 1500 then return end
        s.charges[spot] = nil
        local cancelled = s.countdownEnd ~= nil
        if cancelled then
            s.countdownEnd = nil
            s.countdownToken = s.countdownToken + 1
        end
        TriggerClientEvent('pbr:wiresResult', src, true)
        save()
        sync()
        if H.returnC4OnDefuse then giveItem(src, IT.c4, 1) end
        notify(src, cancelled and 'Charge defused. Detonation aborted!' or 'Charge defused.', 'success')
        print(("[PixelDemolition] " .. '%s charge %d defused by %s'):format(id, spot, citizenId(src)))
    else
        TriggerClientEvent('pbr:wiresResult', src, false)
        if H.consumeDefuseItem and H.defuseItem then takeItem(src, H.defuseItem, 1) end
        SetTimeout(350, function() blowCharge(id, spot, src) end)
    end
end)

RegisterNetEvent('pbr:wiresCancel', function()
    hacking[source] = nil
end)

RegisterNetEvent('pbr:scanResult', function(id, rows)
    local src = source
    if not isAdmin(src) or not bridges[id] or type(rows) ~= 'table' then return end
    SaveResourceFile(resName, ('data/scan_%s.json'):format(id), json.encode(rows), -1)
    notify(src, ('Scan saved: %d hits for %s.'):format(#rows, id), 'success')
    print(('[PixelDemolition] scan for %s saved (%d hits)'):format(id, #rows))
end)

AddEventHandler('playerDropped', function()
    hacking[source] = nil
end)

if QBCore then
    QBCore.Functions.CreateUseableItem(IT.laptop, function(src)
        TriggerClientEvent('pbr:openLaptop', src)
    end)
    QBCore.Functions.CreateUseableItem(IT.c4, function(src)
        notify(src, 'Go to a demolition point on a bridge and hold E to plant it.', 'primary')
    end)
end

load()

CreateThread(function()
    while true do
        Wait(1000)
        local now = os.time()
        for id, s in pairs(bridges) do
            if not s.active and not s.countdownEnd then
                local expired = false
                for _, c in pairs(s.charges) do
                    if c.fuseEnd and c.fuseEnd <= now then expired = true break end
                end
                if expired then
                    local list = {}
                    for _, c in pairs(s.charges) do list[#list + 1] = c end
                    local full = chargeCount(s) >= #s.def.spots
                    local host = nearestPlayer(BridgeCenter(s.def), Config.FxHostDistance)
                    if full then
                        s.countdownEnd = GetGameTimer() + 2000
                        sync()
                    else
                        s.charges = {}
                        save()
                        sync()
                    end
                    for k, c in ipairs(list) do
                        SetTimeout((k - 1) * 200, function()
                            TriggerClientEvent('pbr:chargeBlast', -1, c.x, c.y, c.z, host)
                        end)
                    end
                    if full then
                        SetTimeout(600, function()
                            if not s.active then startBreak(id, host) end
                        end)
                    end
                    print(('[PixelDemolition] %s fuse expired (%s)'):format(id, full and 'demolished' or 'charges blew'))
                end
            end
        end
    end
end)

exports('StartDemolition', function(id) return startBreak(id or Config.Bridges[1].id) end)
exports('ResetBridge', function(id) return resetBridge(id or Config.Bridges[1].id) end)
exports('IsBridgeBroken', function(id)
    local s = bridges[id or Config.Bridges[1].id]
    return s and s.active or false
end)
