local resName = GetCurrentResourceName()
local file = 'data/barriers.json'
local BC = Config.Barrier
local item = Config.Items.barrier

local QBCore
if GetResourceState('qb-core') ~= 'missing' then
    local ok, obj = pcall(function() return exports['qb-core']:GetCoreObject() end)
    if ok then QBCore = obj end
end

local barriers = {}
local nextId = 1

local function save()
    local list = {}
    for _, b in pairs(barriers) do list[#list + 1] = b end
    SaveResourceFile(resName, file, json.encode(list), -1)
end

local function load()
    local raw = LoadResourceFile(resName, file)
    if not raw or raw == '' then return end
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= 'table' then return end
    for _, b in ipairs(data) do
        local id = tonumber(b.id)
        if id and tonumber(b.m) and BC.models[tonumber(b.m)] and tonumber(b.x) then
            barriers[id] = { id = id, m = tonumber(b.m), x = b.x + 0.0, y = b.y + 0.0, z = b.z + 0.0, h = (b.h or 0.0) + 0.0, owner = b.owner }
            if id >= nextId then nextId = id + 1 end
        end
    end
end

local function sync(target)
    local list = {}
    for _, b in pairs(barriers) do list[#list + 1] = { id = b.id, m = b.m, x = b.x, y = b.y, z = b.z, h = b.h } end
    TriggerClientEvent('pbr:barriers', target or -1, list)
end

local function notify(src, msg, kind)
    TriggerClientEvent('QBCore:Notify', src, msg, kind or 'primary')
end

local function player(src)
    return QBCore and QBCore.Functions.GetPlayer(src) or nil
end

local function citizenId(src)
    local P = player(src)
    return P and P.PlayerData.citizenid or tostring(src)
end

local function ownedBy(cid)
    local n = 0
    for _, b in pairs(barriers) do
        if b.owner == cid then n = n + 1 end
    end
    return n
end

RegisterNetEvent('pbr:barrierRequest', function()
    sync(source)
end)

RegisterNetEvent('pbr:barrierPlace', function(m, coords, heading)
    local src = source
    if not PbrIsLeo(src, BC) then return notify(src, 'Only police can place barriers.', 'error') end
    m = tonumber(m)
    if not m or not BC.models[m] then return end
    if type(coords) ~= 'table' or not tonumber(coords.x) or not tonumber(coords.y) or not tonumber(coords.z) then return end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return end
    local pos = vector3(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0)
    if #(GetEntityCoords(ped) - pos) > BC.maxDistance + 3.0 then return notify(src, 'Too far away.', 'error') end
    local cid = citizenId(src)
    if ownedBy(cid) >= BC.maxPerPlayer then return notify(src, ('You already placed %d barriers.'):format(BC.maxPerPlayer), 'error') end
    local P = player(src)
    if P then
        local it = P.Functions.GetItemByName(item)
        if not it or (it.amount or 0) < 1 or not P.Functions.RemoveItem(item, 1, it.slot) then return notify(src, 'You need a police barrier.', 'error') end
        TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[item], 'remove', 1)
    end
    local id = nextId
    nextId = nextId + 1
    barriers[id] = { id = id, m = m, x = pos.x, y = pos.y, z = pos.z, h = ((tonumber(heading) or 0.0) % 360.0) + 0.0, owner = cid }
    save()
    sync()
end)

RegisterNetEvent('pbr:barrierRemove', function(id)
    local src = source
    if not PbrIsLeo(src, BC) then return end
    id = tonumber(id)
    local b = id and barriers[id]
    if not b then return end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or #(GetEntityCoords(ped) - vector3(b.x, b.y, b.z)) > 5.0 then return notify(src, 'Too far away.', 'error') end
    barriers[id] = nil
    save()
    sync()
    local P = player(src)
    if P and P.Functions.AddItem(item, 1) then
        TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[item], 'add', 1)
    end
end)

RegisterCommand('clearbarriers', function(src)
    if src ~= 0 and not IsPlayerAceAllowed(src, Config.AcePermission) and not (QBCore and (QBCore.Functions.HasPermission(src, 'admin') or QBCore.Functions.HasPermission(src, 'god'))) then return end
    barriers = {}
    save()
    sync()
    if src ~= 0 then notify(src, 'All barriers removed.', 'success') end
end, false)

if QBCore then
    QBCore.Functions.CreateUseableItem(item, function(src)
        if not PbrIsLeo(src, BC) then return notify(src, 'Only police can place barriers.', 'error') end
        TriggerClientEvent('pbr:barrierMode', src)
    end)
end

load()
