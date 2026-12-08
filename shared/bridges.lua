BridgeRaw = BridgeRaw or {}
BridgeData = BridgeRaw

BridgeIndex = {}
for i, b in ipairs(Config.Bridges) do
    BridgeIndex[b.id] = i
end

function BridgeAxis(b)
    local a = math.rad(b.axisHeading)
    return math.cos(a), math.sin(a)
end

function BridgeWorld(b, s, t, z)
    local ux, uy = BridgeAxis(b)
    local O = b.origin
    return O.x + s * ux - t * uy, O.y + s * uy + t * ux, O.z + (z or 0.0)
end

function BridgeLocal(b, x, y)
    local ux, uy = BridgeAxis(b)
    local dx, dy = x - b.origin.x, y - b.origin.y
    return dx * ux + dy * uy, -dx * uy + dy * ux
end

function BridgeCenter(b)
    local s = (b.breach.s0 + b.breach.s1) * 0.5
    local x, y, z = BridgeWorld(b, s, 0.0, 0.0)
    return vector3(x, y, z)
end
