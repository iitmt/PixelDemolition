local IC = Config.Interact

Interact = {}

local points = {}
local current = nil
local selected = 1
local holdStart = nil
local lastSent = nil
local locked = false

function Interact.Add(id, data)
    points[id] = data
end

function Interact.Remove(id)
    points[id] = nil
    if current == id then current = nil end
end

function Interact.Lock(on)
    locked = on and true or false
end

local function coordsOf(p)
    if type(p.coords) == 'function' then return p.coords() end
    return p.coords
end

local function enabledOptions(p)
    local list = {}
    for _, o in ipairs(p.options) do
        if not o.canInteract or o.canInteract() then list[#list + 1] = o end
    end
    return list
end

local function send(msg)
    local key = json.encode(msg)
    if key == lastSent then return end
    lastSent = key
    SendNUIMessage(msg)
end

local function hide()
    if lastSent ~= nil then
        lastSent = nil
        SendNUIMessage({ action = 'interact', visible = false })
    end
    current = nil
    holdStart = nil
end

CreateThread(function()
    while true do
        if locked or IsPauseMenuActive() or IsNuiFocused() then
            hide()
            Wait(250)
        else
            local ped = PlayerPedId()
            local pc = GetEntityCoords(ped)
            local best, bd, bc, bo, bs
            for id, p in pairs(points) do
                local c = coordsOf(p)
                if c then
                    local d = #(pc - c)
                    if d < (p.showDistance or IC.showDistance) then
                        local opts = enabledOptions(p)
                        if #opts > 0 then
                            local on, sx, sy = GetScreenCoordFromWorldCoord(c.x, c.y, c.z)
                            local off = on and math.sqrt((sx - 0.5) ^ 2 + (sy - 0.5) ^ 2) or 1.5
                            local score = d * (1.0 + off * 4.0)
                            if id == current then score = score * 0.85 end
                            if not bs or score < bs then best, bd, bc, bo, bs = id, d, c, opts, score end
                        end
                    end
                end
            end
            if not best or IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) then
                hide()
                Wait(300)
            else
                if best ~= current then
                    current = best
                    selected = 1
                    holdStart = nil
                end
                if selected > #bo then selected = 1 end
                local p = points[best]
                local inRange = bd <= (p.useDistance or IC.useDistance)
                local ok, sx, sy = GetScreenCoordFromWorldCoord(bc.x, bc.y, bc.z)
                if not ok then
                    send({ action = 'interact', visible = false })
                else
                    local progress = 0
                    if inRange then
                        DisableControlAction(0, IC.key, true)
                        if #bo > 1 then
                            DisableControlAction(0, 14, true)
                            DisableControlAction(0, 15, true)
                            DisableControlAction(0, 16, true)
                            DisableControlAction(0, 17, true)
                            if IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 17) or IsControlJustPressed(0, 172) then
                                selected = selected - 1
                                if selected < 1 then selected = #bo end
                                holdStart = nil
                            elseif IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 16) or IsControlJustPressed(0, 173) then
                                selected = selected % #bo + 1
                                holdStart = nil
                            end
                        end
                        local o = bo[selected]
                        local hold = o.hold or 0
                        if IsDisabledControlPressed(0, IC.key) then
                            if hold <= 0 then
                                if IsDisabledControlJustPressed(0, IC.key) then
                                    hide()
                                    CreateThread(o.action)
                                    Wait(500)
                                end
                            else
                                holdStart = holdStart or GetGameTimer()
                                progress = math.min(1.0, (GetGameTimer() - holdStart) / hold)
                                if progress >= 1.0 then
                                    holdStart = nil
                                    hide()
                                    CreateThread(o.action)
                                    Wait(500)
                                end
                            end
                        else
                            holdStart = nil
                        end
                    end
                    if current then
                        local labels = {}
                        for i, o in ipairs(bo) do labels[i] = { label = o.label, hold = (o.hold or 0) > 0 } end
                        send({
                            action = 'interact',
                            visible = true,
                            full = inRange,
                            x = math.floor(sx * 1000) / 1000,
                            y = math.floor(sy * 1000) / 1000,
                            key = IC.keyLabel,
                            title = p.title,
                            options = labels,
                            selected = selected,
                            progress = math.floor(progress * 100) / 100
                        })
                    end
                end
                Wait(0)
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SendNUIMessage({ action = 'interact', visible = false })
end)
