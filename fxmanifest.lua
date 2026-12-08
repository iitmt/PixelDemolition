fx_version 'cerulean'
game 'gta5'
lua54 'yes'
this_is_a_map 'yes'

name 'PixelDemolition'
author 'TMT'
description 'Bridge, tower and dam demolition: wall C4 charges, laptop detonation, wire-cut defuse, breach collapse, dam flood, persistent state'
version '1.4.0'

ui_page 'html/index.html'

files {
    'stream/pbr_chunks.ytyp',
    'stream/pbr_vw.ytyp',
    'stream/pbr_oc.ytyp',
    'stream/pbr_fib.ytyp',
    'stream/pbr_dam.ytyp',
    'stream/pbr_flood.ytyp',
    'data/water_dam1.xml',
    'html/index.html',
    'html/bomb.html',
    'html/laptop.html'
}

data_file 'DLC_ITYP_REQUEST' 'stream/pbr_chunks.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_vw.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_oc.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_fib.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_dam.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_flood.ytyp'

shared_scripts {
    'config.lua',
    'shared/chunks_*.lua',
    'shared/flood_*.lua',
    'shared/bridges.lua'
}

client_scripts {
    'client/flood.lua',
    'client/main.lua',
    'client/interact.lua',
    'client/heist.lua'
}

server_scripts {
    'server/main.lua'
}

dependencies {
    'qb-core'
}
