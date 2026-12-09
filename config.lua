Config = {}

Config.Debug = false

Config.Permission = 'qbcore'
Config.AcePermission = 'pbr.admin'

Config.Commands = {
    start = 'bridgeboom',
    reset = 'bridgereset',
    cam = 'bridgecam'
}

Config.Items = {
    c4 = 'c4_bomb',
    laptop = 'hack_laptop'
}

Config.Heist = {
    c4Model = 'prop_ld_bomb',
    wallReach = 6.0,
    wallHeight = 0.8,
    wallBack = 0.08,
    wallRot = vector3(0.0, 0.0, 0.0),
    defuseItem = 'bolt_cutter',
    cutterModel = 'h4_prop_h4_bolt_cutter_01a',
    cutterAttach = { bone = 57005, pos = vector3(0.12, 0.02, -0.03), rot = vector3(-70.0, 0.0, 100.0) },
    consumeDefuseItem = false,
    wireColors = {
        { name = 'Red', hex = '#e63232' },
        { name = 'Blue', hex = '#2f6fe6' },
        { name = 'Yellow', hex = '#f2c418' },
        { name = 'Green', hex = '#2fbf4f' },
        { name = 'White', hex = '#f2f2f2' }
    },
    cutTime = 54000,
    wrongWireDestroys = true,
    defuseCam = { distance = 0.55, height = 0.0, side = 0.0, fov = 40.0, ease = 700 },
    face = { out = nil, up = 0.0, width = nil, fill = 0.92, minWidth = 0.22, maxWidth = 0.42, drawDistance = 35.0 },
    laptopModel = 'prop_laptop_01a',
    laptopScreen = { tl = vector3(-0.16797, 0.09424, 0.23340), tr = vector3(0.16504, 0.09424, 0.23340), bl = vector3(-0.16797, 0.04297, 0.04150), normal = vector3(0.0, -0.96484, 0.25781), lift = 0.0015 },
    laptopCam = { fov = 40.0, margin = 1.12, ease = 600 },
    beep = { volume = 0.6, range = 35.0, armedInterval = 1500, pitch = 2350 },
    placeTime = 4500,
    wireTime = 5000,
    countdown = 12,
    laptopRange = 350.0,
    laptopAnim = { dict = 'amb@medic@standing@kneel@base', name = 'base' },
    placeAnim = { dict = 'anim@heists@ornate_bank@thermal_charge', name = 'thermal_charge' },
    wireAnim = { dict = 'amb@medic@standing@tendtodead@idle_a', name = 'idle_a' },
    defuseAnim = { dict = 'mini@repair', name = 'fixing_a_ped' },
    returnC4OnDefuse = false,
    blinkInterval = 1000
}

Config.Interact = {
    key = 38,
    keyLabel = 'E',
    showDistance = 7.0,
    useDistance = 1.8
}

Config.Damage = {
    killRadius = 14.0,
    hurtRadius = 40.0,
    hurtAmount = 60,
    ragdollRadius = 70.0
}

Config.StartDelay = 1.0
Config.SimDistance = 900.0
Config.PreloadDistance = 700.0
Config.CheckInterval = 1000
Config.FxHostDistance = 350.0

Config.Bridges = {
    {
        id = 'river1',
        label = 'LS River Bridge',
        origin = vector3(592.74, -1029.36, 35.0),
        axisHeading = 6.67,
        breach = { s0 = -27.5, s1 = 10.5 },
        floorZ = 9.0,
        hide = {
            { model = 'hei_id2_14_brga', pos = vector3(677.155, -1016.430, 35.593) },
            { model = 'id2_14_brga', pos = vector3(677.155, -1016.430, 35.593) },
            { model = 'id2_14_brgb', pos = vector3(498.140, -1037.365, 37.664) },
            { model = 'hei_id2_14_brg_ov_a', pos = vector3(676.578, -1015.400, 33.436) },
            { model = 'id2_14_brg_ov_a', pos = vector3(676.578, -1015.400, 33.436) },
            { model = 'id2_14_brga_lod', pos = vector3(676.769, -1015.955, 36.016) },
            { model = 'id2_14_brgb_lod', pos = vector3(498.163, -1037.505, 36.068) },
            { model = 'id2_14_slod1', pos = vector3(587.953, -1025.616, 36.017) },
            { model = 'id2_lod_id2_brg_slod2', pos = vector3(587.825, -1025.995, 35.604) },
            { model = 'id2_rd_r4_03', pos = vector3(508.422, -1036.608, 32.383) },
            { model = 'id2_rd_r4_03_o', pos = vector3(506.041, -1037.028, 32.454) },
            { model = 'id2_rd_r4_03_lod', pos = vector3(508.514, -1036.580, 32.363) },
            { model = 'id2_rd_r4d_slod1', pos = vector3(508.056, -1036.615, 32.329) },
            { model = 'prop_streetlight_10', pos = vector3(599.425, -1009.702, 37.670), radius = 2.0 },
            { model = 'prop_streetlight_10', pos = vector3(586.277, -1011.298, 37.742), radius = 2.0 },
            { model = 'prop_streetlight_10', pos = vector3(573.259, -1013.068, 37.735), radius = 2.0 },
            { model = 'prop_streetlight_10', pos = vector3(602.584, -1040.208, 37.718), radius = 2.0 },
            { model = 'prop_streetlight_10', pos = vector3(586.896, -1042.161, 37.865), radius = 2.0 },
            { model = 'prop_streetlight_10', pos = vector3(570.672, -1044.303, 37.718), radius = 2.0 },
            { model = 'prop_elecbox_07a', pos = vector3(565.389, -1015.591, 35.980), radius = 1.0 },
            { model = 'prop_elecbox_05a', pos = vector3(563.837, -1015.789, 35.986), radius = 1.0 }
        },
        hideRadius = 4.0,
        roads = { sFrom = -110.0, sTo = 100.0, width = 46.0, zMin = 25.0, zMax = 50.0 },
        spots = {
            { s = -1.6, t = -11.5 },
            { s = -14.0, t = 16.9 }
        },
        charges = {
            { s = -8.5, t = 0.0, z = 2.0, delay = 0.00 },
            { s = -16.0, t = 5.0, z = 1.5, delay = 0.10 },
            { s = 0.0, t = -5.0, z = 1.5, delay = 0.18 },
            { s = -8.5, t = 0.0, z = -8.0, delay = 0.30 },
            { s = -23.0, t = -4.0, z = 1.0, delay = 0.42 },
            { s = 6.0, t = 4.0, z = 1.0, delay = 0.50 }
        },
        fires = {
            { s = -29.0, t = -6.0, z = 1.5 },
            { s = -29.5, t = 5.0, z = 1.5 },
            { s = -30.5, t = 0.0, z = 1.0, smoke = true },
            { s = 11.5, t = 6.0, z = 1.5 },
            { s = 12.0, t = -4.0, z = 1.5 },
            { s = 12.5, t = 1.0, z = 1.0, smoke = true },
            { s = -8.0, t = -2.0, z = -24.0, smoke = true }
        },
        camera = {
            { pos = vector3(-10.0, -150.0, 12.0), look = vector3(-5.0, 0.0, -4.0), fov = 55.0 },
            { pos = vector3(30.0, -70.0, -18.0), look = vector3(-5.0, 0.0, 0.0), fov = 60.0 },
            { pos = vector3(-140.0, -60.0, 25.0), look = vector3(-5.0, 0.0, -6.0), fov = 50.0 },
            { pos = vector3(0.0, 120.0, 30.0), look = vector3(-5.0, 0.0, -8.0), fov = 55.0 }
        }
    },
    {
        id = 'vinewood1',
        label = 'Vinewood Overpass',
        origin = vector3(747.5, -23.9, 81.5),
        axisHeading = -31.3,
        breach = { s0 = -18.5, s1 = 18.5 },
        floorZ = 60.5,
        hide = {
            { model = 'hw1_10_bridge01', pos = vector3(747.465, -23.367, 73.308) },
            { model = 'hw1_10_bridge01_lod', pos = vector3(751.544, -23.496, 70.357) },
            { model = 'hw1_10_bridge01_sd', pos = vector3(762.946, -32.638, 81.495) },
            { model = 'hw1_rd_02_17', pos = vector3(724.708, -7.761, 81.466) },
            { model = 'hw1_rd_02_17_ovly', pos = vector3(724.708, -7.761, 81.466) },
            { model = 0xE7268276, pos = vector3(723.894, -7.761, 81.290) },
            { model = 'hw1_rd_d4_slod1', pos = vector3(725.381, -7.992, 80.611) },
            { model = 'prop_streetlight_01', pos = vector3(752.729, -44.464, 80.516), radius = 2.0 },
            { model = 'prop_streetlight_01', pos = vector3(728.731, -29.907, 81.721), radius = 2.0 },
            { model = 'prop_streetlight_01', pos = vector3(767.651, -19.144, 80.519), radius = 2.0 },
            { model = 'prop_streetlight_01', pos = vector3(744.274, -4.713, 81.697), radius = 2.0 },
            { model = 'prop_bin_05a', pos = vector3(767.487, -18.029, 80.591), radius = 1.5 }
        },
        hideRadius = 4.0,
        roads = { sFrom = -90.0, sTo = 90.0, width = 40.0, zMin = 74.0, zMax = 92.0 },
        spots = {
            { s = -6.0, t = 20.0 },
            { s = 6.0, t = -19.0 }
        },
        charges = {
            { s = 0.0, t = 0.0, z = 2.0, delay = 0.00 },
            { s = -8.0, t = 5.0, z = 1.5, delay = 0.10 },
            { s = 8.0, t = -5.0, z = 1.5, delay = 0.18 },
            { s = 0.0, t = 0.0, z = -6.0, delay = 0.30 },
            { s = -15.0, t = -4.0, z = 1.0, delay = 0.42 },
            { s = 15.0, t = 4.0, z = 1.0, delay = 0.50 }
        },
        fires = {
            { s = -20.0, t = -6.0, z = 1.5 },
            { s = -20.5, t = 5.0, z = 1.5 },
            { s = -21.0, t = 0.0, z = 1.0, smoke = true },
            { s = 20.0, t = 6.0, z = 1.5 },
            { s = 20.5, t = -4.0, z = 1.5 },
            { s = 21.0, t = 1.0, z = 1.0, smoke = true },
            { s = 0.0, t = 0.0, z = -20.0, smoke = true }
        },
        camera = {
            { pos = vector3(0.0, -110.0, 10.0), look = vector3(0.0, 0.0, -4.0), fov = 55.0 },
            { pos = vector3(40.0, -50.0, -16.0), look = vector3(0.0, 0.0, 0.0), fov = 60.0 },
            { pos = vector3(-120.0, -40.0, 20.0), look = vector3(0.0, 0.0, -6.0), fov = 50.0 },
            { pos = vector3(0.0, 100.0, 25.0), look = vector3(0.0, 0.0, -8.0), fov = 55.0 }
        }
    },
    {
        id = 'ocean1',
        label = 'Zancudo River Bridge',
        origin = vector3(-1974.7, 4544.0, 56.1),
        axisHeading = 45.0,
        breach = { s0 = -19.5, s1 = 19.5 },
        floorZ = 5.0,
        hide = {
            { model = 'cs1_roadsa06', pos = vector3(-1963.158, 4555.562, 26.963) },
            { model = 'cs1_roadsa06_d', pos = vector3(-1963.158, 4555.562, 26.963) },
            { model = 'cs1_roadsa06_lod', pos = vector3(-1963.209, 4555.693, 26.868) },
            { model = 'cs1_roadsa01', pos = vector3(-1959.329, 4559.314, 56.078) },
            { model = 'cs1_roadsa01_lod', pos = vector3(-1959.613, 4558.981, 55.870) },
            { model = 'cs1_roadsa06_side01', pos = vector3(-2012.382, 4506.481, 56.642) },
            { model = 'cs1_roadsa06_side01_lod', pos = vector3(-2012.382, 4506.481, 56.642), radius = 8.0 },
            { model = 'cs1_roadsa06_side02', pos = vector3(-1970.025, 4548.873, 56.642) },
            { model = 'cs1_roadsa06_side02_lod', pos = vector3(-1970.044, 4548.884, 56.634) },
            { model = 'cs1_roadsa00_slod1', pos = vector3(-1980.697, 4571.258, 29.605) },
            { model = 'prop_streetlight_03b', pos = vector3(-1959.025, 4544.446, 55.998), radius = 2.0 },
            { model = 'prop_telegraph_05b', pos = vector3(-1987.604, 4546.712, 56.005), radius = 2.0 },
            { model = 'prop_wall_light_09b', pos = vector3(-1987.852, 4546.287, 63.840), radius = 2.0 }
        },
        hideRadius = 4.0,
        roads = { sFrom = -90.0, sTo = 90.0, width = 34.0, zMin = 48.0, zMax = 66.0 },
        spots = {
            { s = -6.0, t = 9.3, h = 0.55 },
            { s = 6.0, t = -9.1, h = 0.55 }
        },
        charges = {
            { s = 0.0, t = 0.0, z = 2.0, delay = 0.00 },
            { s = -8.0, t = 4.0, z = 1.5, delay = 0.10 },
            { s = 8.0, t = -4.0, z = 1.5, delay = 0.18 },
            { s = 0.0, t = 0.0, z = -6.0, delay = 0.30 },
            { s = -16.0, t = -3.0, z = 1.0, delay = 0.42 },
            { s = 16.0, t = 3.0, z = 1.0, delay = 0.50 }
        },
        fires = {
            { s = -21.0, t = -5.0, z = 1.5 },
            { s = -21.5, t = 4.0, z = 1.5 },
            { s = -22.0, t = 0.0, z = 1.0, smoke = true },
            { s = 21.0, t = 5.0, z = 1.5 },
            { s = 21.5, t = -4.0, z = 1.5 },
            { s = 22.0, t = 0.0, z = 1.0, smoke = true },
            { s = 0.0, t = 0.0, z = -48.0, smoke = true }
        },
        camera = {
            { pos = vector3(0.0, -120.0, 10.0), look = vector3(0.0, 0.0, -10.0), fov = 55.0 },
            { pos = vector3(40.0, -60.0, -35.0), look = vector3(0.0, 0.0, -10.0), fov = 60.0 },
            { pos = vector3(-130.0, -50.0, 15.0), look = vector3(0.0, 0.0, -15.0), fov = 50.0 },
            { pos = vector3(0.0, 110.0, 20.0), look = vector3(0.0, 0.0, -15.0), fov = 55.0 }
        }
    },
    {
        id = 'tower1',
        kind = 'tower',
        label = 'FIB Tower',
        origin = vector3(152.877, -734.912, 250.152),
        axisHeading = 53.09,
        breach = { s0 = -60.0, s1 = 60.0 },
        floorZ = 30.2,
        hide = {
            { model = 'dt1_05_build1_h', pos = vector3(136.004, -749.287, 153.302) },
            { model = 'dt1_05_build1dt', pos = vector3(136.004, -749.287, 153.302) },
            { model = 0xF9526184, pos = vector3(136.004, -749.287, 153.302) }
        },
        hideRadius = 3.0,
        spots = {
            { s = 0.0, t = 0.0 }
        },
        charges = {
            { s = 0.5, t = 0.0, z = 0.0, delay = 0.00 },
            { s = 4.5, t = 2.5, z = 1.5, delay = 0.15 },
            { s = 4.5, t = -2.5, z = 0.5, delay = 0.30 },
            { s = 5.5, t = 0.0, z = 3.0, delay = 0.45 },
            { s = -4.0, t = 3.0, z = 0.0, delay = 0.70 }
        },
        glassCount = 22,
        outward = 9.0,
        fires = {
            { s = 0.5, t = 0.0, z = -0.9 },
            { s = 3.5, t = 3.0, z = -0.9 },
            { s = 3.5, t = -3.0, z = -0.9 },
            { s = -3.0, t = 2.0, z = -0.9 },
            { s = 1.5, t = -5.0, z = -0.9 }
        },
        smoke = {
            { s = 6.0, t = 0.0, z = 1.5 },
            { s = 6.5, t = 2.5, z = 3.0 },
            { s = 2.0, t = 0.0, z = 0.5 }
        },
        ipl = {
            remove = { 'fbi_repair', 'fbi_repair_lod' },
            request = { 'fib_heist_dmg', 'fib_heist_lights', 'fib_heist_lights_lod' }
        },
        fireTime = 600.0,
        camera = {
            { pos = vector3(60.0, -10.0, 4.0), look = vector3(5.0, 0.0, 1.0), fov = 45.0 },
            { pos = vector3(25.0, 20.0, 10.0), look = vector3(5.0, 0.0, 0.0), fov = 55.0 }
        }
    },
    {
        id = 'dam1',
        kind = 'dam',
        label = 'Land Act Dam',
        origin = vector3(1648.0, -20.0, 150.0),
        axisHeading = 22.1,
        breach = { s0 = 8.0, s1 = 32.0 },
        floorZ = 134.0,
        outward = -12.0,
        hide = {
            { model = 'ch3_08_dam_mp003', pos = vector3(1657.831, -23.454, 163.905) },
            { model = 'ch3_08_dam_mp003_lod', pos = vector3(1659.507, -23.455, 163.891) },
            { model = 'ch3_08_dam_mp2_o001', pos = vector3(1660.898, -20.365, 157.246) },
            { model = 'ch3_08_dam_mp2_01_lod', pos = vector3(1660.898, -20.365, 157.246) },
            { model = 'ch3_08_dec90', pos = vector3(1658.741, -17.467, 153.025) }
        },
        hideRadius = 4.0,
        spots = {
            { s = 16.5, t = -5.0, z = 24.0 },
            { s = 16.5, t = 5.0, z = 24.0 }
        },
        charges = {
            { s = 11.5, t = 0.0, z = 5.0, delay = 0.00 },
            { s = 11.5, t = -5.0, z = 8.0, delay = 0.10 },
            { s = 11.5, t = 5.0, z = 8.0, delay = 0.18 },
            { s = 11.5, t = -4.0, z = 1.5, delay = 0.30 },
            { s = 11.5, t = 4.0, z = 1.5, delay = 0.42 },
            { s = 13.0, t = 0.0, z = 9.5, delay = 0.50 }
        },
        fires = {},
        smoke = {
            { s = 10.0, t = -6.0, z = 10.5 },
            { s = 10.0, t = 6.0, z = 10.5 }
        },
        fireTime = 45.0,
        waterFile = 'data/water_dam1.xml',
        reservoir = {
            level = 160.339,
            dry = 139.5,
            time = 150.0,
            area = { vector2(1652.0, -116.0), vector2(2092.0, 808.0) },
            points = {
                vector2(1960.0, 300.0), vector2(1800.0, 300.0), vector2(1720.0, 0.0), vector2(1672.0, 20.0),
                vector2(1674.0, -30.0), vector2(1666.0, 20.0), vector2(1662.0, 20.0), vector2(1658.0, 20.0)
            }
        },
        camera = {
            { pos = vector3(-110.0, 35.0, 8.0), look = vector3(12.0, 0.0, 4.0), fov = 50.0 },
            { pos = vector3(-45.0, -40.0, -8.0), look = vector3(12.0, 0.0, 2.0), fov = 60.0 },
            { pos = vector3(-40.0, 10.0, 40.0), look = vector3(-120.0, 0.0, -15.0), fov = 55.0 },
            { pos = vector3(-260.0, 30.0, 10.0), look = vector3(-80.0, 0.0, -12.0), fov = 55.0 }
        }
    }
}

Config.Flood = {
    delay = 1.2,
    speed = 14.0,
    rise = 6.0,
    surge = 0.6,
    peak = 140.0,
    recedeLag = 1.0,
    recede = 80.0,
    range = 700.0,
    jetTime = 170.0,
    push = { enabled = true, speed = 11.0, ped = 0.08, vehicle = 0.05, ragdoll = true, range = 250.0, maxVehicles = 25 },
    jetRot = vector3(0.0, 0.0, 0.0),
    jets = {
        { name = 'water_cannon_jet', u = -3.5, out = 0.5, z = -1.5, scale = 3.0 },
        { name = 'water_cannon_jet', u = 0.0, out = 0.5, z = -2.5, scale = 3.5 },
        { name = 'water_cannon_jet', u = 3.5, out = 0.5, z = -1.5, scale = 3.0 }
    },
    base = {
        { name = 'water_cannon_spray', u = -4.0, out = 8.0, z = 1.0, scale = 4.0 },
        { name = 'water_cannon_spray', u = 4.0, out = 8.0, z = 1.0, scale = 4.0 },
        { name = 'water_cannon_spray', u = 0.0, out = 14.0, z = 0.5, scale = 5.0 }
    },
    splashFx = 'exp_water',
    splashScale = 2.5,
    splashInterval = 450,
    splashRange = 160.0,
    splashMax = 3,
    soundRange = 140.0,
    soundVolume = 0.8
}

Config.Explosion = {
    types = { 29, 37, 8, 31 },
    damage = 0.0,
    shake = 2.0,
    perCharge = 3
}

Config.Collapse = {
    spreadSpeed = 60.0,
    jitter = 0.25,
    baseDelay = 0.10,
    push = 10.0,
    pushRadius = 30.0,
    upKick = 6.0,
    inward = 1.5,
    spin = 1.2,
    shake = 0.12
}

Config.Physics = {
    gravity = 9.81,
    fixedDt = 1.0 / 60.0,
    maxSteps = 4,
    restitution = 0.15,
    friction = 0.55,
    linearDamping = 0.998,
    angularDamping = 0.985,
    topple = 14.0,
    toppleCos = 0.93,
    sink = 0.35,
    sleepSpeed = 0.35,
    sleepTime = 1.2,
    raysPerFrame = 6,
    rayFlags = 1,
    rayLength = 80.0,
    rayInterval = 140,
    chunkCollisions = true,
    collisionRadiusScale = 0.8,
    impactFx = 5.0,
    density = 900.0,
    waterDrag = 2.2,
    fastForwardCap = 60.0
}

Config.Fx = {
    smoke = { asset = 'core', name = 'exp_grd_grenade_smoke', scale = 8.0 },
    dust = { asset = 'core', name = 'exp_grd_bzgas_smoke', scale = 4.0 },
    debris = { asset = 'core', name = 'ent_dst_rocks', scale = 2.5 },
    concrete = { asset = 'core', name = 'ent_dst_concrete_large', scale = 2.0 },
    splash = { asset = 'core', name = 'ent_sht_water', scale = 6.0 },
    fire = { asset = 'core', name = 'fire_wrecked_plane_cockpit', scale = 2.5 },
    smokeLoop = { asset = 'core', name = 'ent_amb_smoke_foundry', scale = 1.4 },
    bigFire = { asset = 'core', name = 'ent_ray_heli_aprtmnt_l_fire', scale = 1.2 },
    glass = { asset = 'scr_jewelheist', name = 'scr_jewel_cab_smash', scale = 4.0 },
    fireTime = 240.0,
    lingerTime = 14.0,
    lingerInterval = 900
}

Config.Shake = {
    enabled = true,
    distance = 900.0,
    blast = 'LARGE_EXPLOSION_SHAKE',
    rumble = 'ROAD_VIBRATION_SHAKE',
    jolt = 'SMALL_EXPLOSION_SHAKE',
    blastPower = 1.8,
    rumblePower = 0.9,
    rumbleTime = 5.0,
    impactJolt = 0.4,
    impactRadius = 140.0,
    pad = true
}
