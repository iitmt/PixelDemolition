fx_version 'cerulean'
game 'gta5'
lua54 'yes'
this_is_a_map 'yes'

name 'PixelDemolition'
author 'TMT'
description 'Bridge and tower demolition: C4 charges, laptop detonation, wire-cut defuse, breach collapse, rooftop blast, 18h fuses, police alerts and barriers, persistent state'
version '1.6.1'

ui_page 'html/index.html'

files {
    'stream/pbr_chunks.ytyp',
    'stream/pbr_vw.ytyp',
    'stream/pbr_oc.ytyp',
    'stream/pbr_fib.ytyp',
    'html/index.html',
    'html/bomb.html',
    'html/laptop.html'
}

data_file 'DLC_ITYP_REQUEST' 'stream/pbr_chunks.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_vw.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_oc.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/pbr_fib.ytyp'

shared_scripts {
    'config.lua',
    'shared/chunks_*.lua',
    'shared/bridges.lua'
}

client_scripts {
    'client/main.lua',
    'client/interact.lua',
    'client/heist.lua',
    'client/barrier.lua'
    'client/iconshot.lua'
}

server_scripts {
    'server/main.lua',
    'server/barrier.lua'
}

dependencies {
    'qb-core'
}
