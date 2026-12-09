# PixelDemolition

Bridge and tower demolition for FiveM (QBCore). Players plant C4 charges, detonate them remotely from a laptop, and the middle span of the bridge breaks apart into physically simulated pieces with fire, smoke, dust and camera shake. Charges stick to the bridge walls and show their timer on the bomb itself; defusing means cutting one of five coloured wires directly on the bomb. The destroyed state is saved and survives server restarts until an admin restores it.

## Sites

| id | Location | Type |
|---|---|---|
| `river1` | LS River bridge (Olympic Fwy / Mission Row) | Bridge collapse |
| `vinewood1` | East Vinewood overpass over the freeway | Bridge collapse |
| `ocean1` | Zancudo river bridge (Route 1) | Bridge collapse |
| `tower1` | FIB tower, top floors | Glass shatters, the damaged building shows, fire and smoke |
| `tower2` | Tower roof in Alta (232, -420) | Rooftop C4 blast: chained explosions, glass and debris, fire and smoke; the building stays whole |

## Requirements
- qb-core
- Items `c4_bomb`, `hack_laptop`, `bolt_cutter` and `police_barrier` (definitions in `install/qb-core_items.lua`)
- Server build 3258 or newer recommended

## Installation
1. Copy the `PixelDemolition` folder into your `resources` folder.
2. Add `ensure PixelDemolition` to `server.cfg` after `qb-core`.
3. Paste the four items from `install/qb-core_items.lua` into `qb-core/shared/items.lua`, and copy the pictures from `images/` (`c4_bomb.png`, `hack_laptop.png`, `bolt_cutter.png`, `police_barrier.png`) into your inventory's image folder (for qb-inventory: `qb-inventory/html/images`).
4. Restart the whole server (not just `ensure`). The resource is flagged `this_is_a_map` because it replaces map collision, so clients also need a full reconnect after installing or updating it.

## Player flow
1. Bring `c4_bomb` items to a site. Anyone carrying C4 wears the heist duffel bag on their back (bag clothing slot, `Config.Heist.backBag`); their own bag comes back when the C4 is gone. While you carry one, every free demolition point within 250 m shows a small marker in the same style as the interact prompt, with the distance, and you get a notification when you get close to a site. Armed charges beep and blink, and every player near them hears the beep. Each bridge has two demolition points, the FIB tower and the Alta tower roof have one each.
2. Hold **E** at a demolition point. Your character drops the bag, takes the C4 out, presses it onto the wall and wires it. Every charge starts an 18-hour fuse: its display shows the time left as `HH:MM:SS`. If a fuse runs out, the charges go off by themselves (with every point armed, the site comes down).
   - Police see a C4 blip and a red danger zone on the map for every site with planted charges, and get a notification when one is planted. The zone flashes during a countdown.
3. When every point is armed, use `hack_laptop` within range. The laptop is placed on the ground and the camera moves onto its screen, which works like a small desktop with a mouse and keyboard:
   - **Terminal**: type `scan`, `connect <id>`, `status`, then `detonate` and `CONFIRM`. A countdown starts with blinking lights and beeps. `help` lists every command.
   - **Guide**: explains the steps and every command.
   - **Shut down** (desktop icon, Start menu or the `shutdown` command) turns the laptop off and puts it away. **Esc** also puts it away.
4. Anyone with a `bolt_cutter` can hold **E** on a charge. The camera zooms onto the bomb and you click a wire on it. The right wire removes the charge and aborts the countdown; a wrong wire sets off every charge. There is no cut timer (`cutTime = 0`); the display keeps showing the fuse and brings the bridge down.

## Police barriers
Only police (jobs in `Config.Barrier.jobs`, or any job of type `leo`) can use `police_barrier`. Using it opens a placement view with a see-through preview:
- **Mouse**: aim where it goes. A green ring means it can be placed, red means it cannot.
- **Left click** places it, **right click** or **Backspace** cancels.
- **Scroll** rotates it; hold **Shift** for fine steps. **G** turns it to face you.
- **Left/Right arrows** switch between police barrier, police line, road closed, arrow board, concrete block and traffic cone.

Barriers are saved in `data/barriers.json` and stay after a restart. Police hold **E** on a barrier to pick it up, which gives the item back. `/clearbarriers` (admin) removes them all.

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
- `Config.Heist.fuseHours`: fuse length per charge (default 18). `spotMarker`: range of the plant-point markers shown to C4 carriers, and the distance where the interact prompt takes over.
- `Config.Alert`: who sees the C4 blip and danger zone (`everyone`, `jobs`, `leoType`, `requireDuty`), its sprite and the zone radius.
- `Config.Barrier`: barrier models, placement distance, rotation steps and the per-officer limit.
- `Config.Physics`, `Config.Collapse`, `Config.Fx`, `Config.Shake`: simulation and effects tuning.

## Rooftop blast
`tower2` (kind `roof`) needs no streamed models. The charge goes on the roof floor, and on detonation the charges in `charges` go off one after another, glass and debris fly out across `glassRadius`, and the fires and smoke in `fires`/`smoke` burn for `fireTime` seconds. Move the effects with `s`/`t`/`z` offsets from `origin`.

## Reset
`/bridgereset <id>` puts everything back: the original bridge models, the road and its collision, traffic paths and the tower IPL. Planted charges on that site are cleared.

## Tools
`tools/` holds the build pipeline used to make the streamed assets. It isn't needed at runtime; build output goes to `tools/build/`, which is ignored by git.
- `fracture_bridge.py`: Blender (Sollumz) script that cuts the bridge span into chunks with rebar, collision and remnants. Run with `blender --background --python tools/fracture_bridge.py -- tools/sites/<id>.json`.
- `fracture_box.py`: same idea for a wall breach (used for the FIB tower).
- `cwtool.cs` and `cwrun.ps1`: CodeWalker based helpers to extract assets, clip the map collision in the breach band, build texture dictionaries and convert XML to binary.
