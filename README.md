# PixelDemolition

Bridge, tower and dam demolition for FiveM (QBCore). Players plant C4 charges, detonate them remotely from a laptop, and the middle span of the bridge breaks apart into physically simulated pieces with fire, smoke, dust and camera shake. Charges stick to the bridge walls and show their timer on the bomb itself; defusing means cutting one of five coloured wires directly on the bomb. The destroyed state is saved and survives server restarts until an admin restores it.

## Sites

| id | Location | Type |
|---|---|---|
| `river1` | LS River bridge (Olympic Fwy / Mission Row) | Bridge collapse |
| `vinewood1` | East Vinewood overpass over the freeway | Bridge collapse |
| `ocean1` | Zancudo river bridge (Route 1) | Bridge collapse |
| `tower1` | FIB tower, top floors | Glass shatters, the damaged building shows, fire and smoke |
| `dam1` | Land Act Dam | The middle of the dam face blows out, a flood runs down the valley and runs about 2.7 km down the LS river channel to La Mesa, filling it over the streets, then drains away |

## Requirements
- qb-core
- Items `c4_bomb`, `hack_laptop` and `bolt_cutter` (definitions in `install/qb-core_items.lua`)
- Server build 3258 or newer recommended

## Installation
1. Copy the `PixelDemolition` folder into your `resources` folder.
2. Add `ensure PixelDemolition` to `server.cfg` after `qb-core`.
3. Paste the three items from `install/qb-core_items.lua` into `qb-core/shared/items.lua`, and copy the pictures from `images/` (`c4_bomb.png`, `hack_laptop.png`, `bolt_cutter.png`) into your inventory's image folder (for qb-inventory: `qb-inventory/html/images`).
4. Restart the whole server (not just `ensure`). The resource is flagged `this_is_a_map` because it replaces map collision, so clients also need a full reconnect after installing or updating it.

## Player flow
1. Bring `c4_bomb` items to a site. Armed charges beep and blink, and every player near them hears the beep. Each bridge and the dam have two demolition points, the tower has one. The dam points are on the top of the dam, above the breach.
2. Hold **E** at a demolition point to plant and wire the charge.
3. When every point is armed, use `hack_laptop` within range. The laptop is placed on the ground and the camera moves onto its screen, which works like a small desktop with a mouse and keyboard:
   - **Terminal**: type `scan`, `connect <id>`, `status`, then `detonate` and `CONFIRM`. A countdown starts with blinking lights and beeps. `help` lists every command.
   - **Guide**: explains the steps and every command.
   - **Shut down** (desktop icon, Start menu or the `shutdown` command) turns the laptop off and puts it away. **Esc** also puts it away.
4. Anyone with a `bolt_cutter` can hold **E** on a charge. The camera zooms onto the bomb and you click a wire on it. The right wire removes the charge and aborts the countdown; a wrong wire (or running out of time) sets off every charge and brings the bridge down.

## Admin commands
- `/bridgeboom <id>`: destroy a site immediately
- `/bridgereset <id|all>`: restore a site
- `/bridgecam <id> [shot]`: cinematic camera, run again without arguments to exit
- `/bridgepos`: prints your position on every site (`s`, `t`) in the F8 console, handy for moving demolition points
- `/bridgescan <id>`: samples the collision over a broken span and saves it to `data/scan_<id>.json`

Permission: QBCore `god` or `admin`, or the ace `pbr.admin`.

## Persistence
State is stored in `data/state.json`: planted charges before detonation, and the destroyed flag and seed after it. Every client rebuilds the same collapse from the shared seed, including players who join later.

## Configuration
Everything is in `config.lua`:
- `Config.Bridges`: per-site origin, axis, breach band, models to hide, demolition points, charge layout, fires and camera shots. Positions use `s` (along the bridge) and `t` (across it).
- `Config.Heist`: items, models, timings, countdown, laptop range, wire colours, defuse time, the defuse camera, the bomb face (`face`), the laptop screen and camera (`laptopScreen`, `laptopCam`) and the bomb beep (`beep`: sound, range, interval).
- `Config.Flood`: the dam flood. `speed` is how fast the water front moves down the valley (m/s), `rise` how long each stretch takes to fill, `surge` how much the front overshoots, `peak` when the water starts to go down and `recede` how long that takes. `jets`, `base` and `splashFx` are the water particles, `push` sets how hard the current pushes players and cars, and `soundRange`/`soundVolume` set the rushing water sound. In the dam entry, `reservoir` sets the full level, the `dry` level and how long draining takes.
- `Config.Physics`, `Config.Collapse`, `Config.Fx`, `Config.Shake`: simulation and effects tuning.

## Dam flood
The C4 opens a tunnel straight through the dam. The flood is real game water from `data/water_dam1.xml`: about 1,200 water tiles along the valley and the LS river channel, each raised from below ground as the water front passes and lowered again later. Because it is the game's own water it reflects, has waves, and players can swim and dive in it. The current pushes players and cars downstream, and the reservoir drains until it is dry. The reservoir stays dry until `/bridgereset dam1`. Positions and timing are in `shared/flood_dam1.lua`, generated by `tools/mkwater.js`.

## Reset
`/bridgereset <id>` puts everything back: the original bridge models, the road and its collision, traffic paths, the tower IPL, and the dam water. Planted charges on that site are cleared.

## Tools
`tools/` holds the build pipeline used to make the streamed assets. It isn't needed at runtime; build output goes to `tools/build/`, which is ignored by git.
- `fracture_bridge.py`: Blender (Sollumz) script that cuts the bridge span into chunks with rebar, collision and remnants. Run with `blender --background --python tools/fracture_bridge.py -- tools/sites/<id>.json`.
- `fracture_box.py`: same idea for a wall breach (used for the FIB tower).
- `cwtool.cs` and `cwrun.ps1`: CodeWalker based helpers to extract assets, clip the map collision in the breach band, build texture dictionaries and convert XML to binary.
