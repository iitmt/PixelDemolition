# PixelDemolition

A demolition heist for QBCore servers. Plant C4 on a bridge, set it off from a laptop, and watch the span come apart. Pieces fall with physics, there's fire, smoke and dust, and the bridge stays broken (even through restarts) until an admin puts it back.

[![Watch the demo](docs/thumb.jpg)](https://iitmt.github.io/PixelDemolition/)

▶ [Watch the demo (1:19)](https://iitmt.github.io/PixelDemolition/)

## What's in it

- 5 sites: three bridges, the FIB tower and a rooftop in Alta
- C4 that sticks to the wall, with its own timer on the bomb face (18h fuse per charge)
- A laptop with a little desktop and a terminal for the detonation
- Defusing by cutting the right wire, right on the bomb
- Police get a blip and a danger zone when a charge goes down
- Deployable police barriers with a placement preview
- Everything is saved: charges, broken bridges, barriers

## Sites

| id | Where | What happens |
|---|---|---|
| `river1` | LS River bridge (Olympic Fwy / Mission Row) | Bridge collapse |
| `vinewood1` | East Vinewood overpass | Bridge collapse |
| `ocean1` | Zancudo river bridge, Route 1 | Bridge collapse |
| `tower1` | FIB tower, top floors | Glass blows out, fire and smoke, damaged floors |
| `tower2` | Alta tower roof (232, -420) | Chain of blasts on the roof, the building stays up |

## Install

You need qb-core. Server build 3258 or newer works best.

1. Drop `PixelDemolition` into `resources` and add `ensure PixelDemolition` after qb-core in `server.cfg`.
2. Add the items from `install/qb-core_items.lua` to `qb-core/shared/items.lua`: `c4_bomb`, `hack_laptop`, `bolt_cutter`, `police_barrier`.
3. Copy the pictures from `images/` into your inventory's image folder (`qb-inventory/html/images` for qb-inventory).
4. Restart the whole server, not just the resource. It replaces map collision (`this_is_a_map`), so players need to reconnect after an install or update too.

## How it plays

**Planting.** Carry C4 and you get a duffel bag on your back. Free demolition points within 250 m show up with a small marker and distance. Walk up and hold **E**. Your character puts the bag down, takes the charge out, sticks it on the wall and wires it. Bridges have two points; the towers have one each.

Every charge starts an 18-hour fuse, shown on the bomb as `HH:MM:SS`. If the time runs out it goes off on its own, and if every point on the site is armed, the site comes down.

**Detonating.** Once all points are armed, use the `hack_laptop` nearby. It goes on the ground and the camera moves onto the screen. Open the terminal and run `scan`, `connect <id>`, `detonate`, then type `CONFIRM`. `help` lists everything, and the Guide app explains it step by step. Shut down or press Esc to put it away.

**Defusing.** With a `bolt_cutter`, hold **E** on a charge and the camera zooms onto the bomb. Pick a wire. The right one removes that charge and cancels any countdown. The wrong one sets off every charge on the site. There's no time limit on the cut (`cutTime = 0`).

**Police.** Officers see a C4 blip and a red zone on the map for every site with charges on it, and get a message when one is planted. The zone flashes during a countdown.

## Police barriers

Only police can use `police_barrier` (the jobs in `Config.Barrier.jobs`, or any `leo` job). Using it shows a see-through preview where you aim. The ring is green when it can go there.

| Key | Action |
|---|---|
| Left click | Place |
| Right click / Backspace | Cancel |
| Scroll | Rotate (hold Shift for small steps) |
| Left / Right arrow | Change model: barrier, police line, road closed, arrow board, concrete block, cone |
| G | Face me |

Hold **E** on a barrier to pick it back up. They're saved to `data/barriers.json`, and `/clearbarriers` (admin) removes all of them.

## Admin commands

| Command | |
|---|---|
| `/bridgeboom <id>` | Destroy a site right away |
| `/bridgereset <id\|all>` | Put a site back, charges included |
| `/bridgecam <id> [shot]` | Cinematic camera, run it again to leave |
| `/bridgepos` | Print your `s`/`t` position on each site (F8), useful when moving points |
| `/bridgescan <id>` | Sample the collision over a broken span into `data/scan_<id>.json` |

Admins are QBCore `god`/`admin`, or anyone with the ace `pbr.admin`.

## Config

It's all in `config.lua`.

- `Config.Bridges`: per site: position and axis, the break zone, models to hide, demolition points, charges, fires and camera shots. Positions are `s` (along the bridge) and `t` (across).
- `Config.Heist`: items, models, timings, laptop range, wire colours, the bomb face, laptop screen and camera, beeps. `fuseHours` sets the fuse (18 by default), and `spotMarker` sets how far the plant markers show.
- `Config.Alert`: who sees the blip and zone, its icon and radius.
- `Config.Barrier`: barrier models, placement range, rotation steps, limit per officer.
- `Config.Physics`, `Config.Collapse`, `Config.Fx`, `Config.Shake`: tuning for the collapse and effects.

State lives in `data/state.json`. Every client rebuilds the same collapse from a shared seed, so people who join later see the same wreck.

## Tools

`tools/` has the pipeline that built the streamed assets. You don't need it to run the resource.

- `fracture_bridge.py`: Blender + Sollumz script that cuts a span into chunks with rebar, collision and remnants (`blender --background --python tools/fracture_bridge.py -- tools/sites/<id>.json`)
- `fracture_box.py`: the same for a wall breach (FIB tower)
- `cwtool.cs` / `cwrun.ps1`: CodeWalker helpers to extract assets, cut map collision, build texture dictionaries and convert XML to binary

## Credits

Made by [iitmt](https://github.com/iitmt), with help from [Claude](https://claude.ai).
