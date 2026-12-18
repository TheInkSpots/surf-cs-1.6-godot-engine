# CS 1.6 Surf & `de_dust2` (Godot 4.8+)

Gameplay demo: https://theinkspots.github.io/surf-cs-1.6-godot-engine/

## 1. Project Overview
A Counter-Strike 1.6 Surf & `de_dust2` tactical FPS built in **Godot 4.8+** (**GDScript 2.0**, **Forward Plus**, **Jolt Physics**) with **zero required external art/audio assets** (100% procedural textures, meshes, and 16-bit WAV audio) plus a **Dual Map Importer** for loading classic **CS 1.6 / GoldSrc v30 `.bsp` + `.wad`** maps and **`.glb` / `.gltf`** scenes at runtime (both Desktop and Web).

It pairs a deterministic **100 Hz (`physics_ticks_per_second = 100`) GoldSrc/Source `CGameMovement` solver** (with Rapier-inspired numerical optimizations) with **Godot Jolt `RigidBody3D` dynamics**, organized by feature folders and decoupled via the `EventBus` autoload.

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --export-release "Web" docs/index.html
```

---

## 2. Architecture & File Map

```text
project.godot                        # Godot 4.8+, Forward Plus, Jolt Physics, 100 Hz tick, InputMap, EventBus autoload
main.tscn / main.gd                  # Root orchestrator: maps, round rules, bots, economy, single-C4, dropped weapons, damage/assists, HUD/menus

common/
├── event_bus.gd                     # Autoload signal bus + summarize_damage_ledger() for Major/Minor kill damage
├── source_constants.gd              # Source ConVars, Hammer<->meters (0.01905), collision layer bitmasks, Team/HitGroup enums
├── procedural_textures.gd           # Cached procedural PBR materials (dev grid, surf ramps, alpha surf boosters, water, dust2)
└── procedural_audio.gd              # Cached 16-bit mono WAV synth (per-weapon shots, reload click, knife, alternating footsteps, splash, explosion, prop break)

features/
├── physics/
│   ├── source_movement_solver.gd    # Pure RefCounted Source CGameMovement + Rapier autostep/snap_to_ground (2^-9m skin margin), ladder climb, Source WaterMove + CheckWaterJump
│   └── vphysics_helpers.gd          # Implicit damping, radial blast impulses, velocity-PID Gravity Gun, CPhysicsFluidController submerged-centroid buoyancy
├── weapons/
│   ├── weapon_data.gd               # Resource: stats, CS 1.6 maxspeed, economy, recoil pattern, spread, zoom
│   ├── weapon_catalog.gd            # StringName-keyed catalog (15 weapons/items: AK-47, M4A1, AWP, Scout, FAMAS, Deagle, USP, Glock, MP5, M3, M249, Knife, HE, C4, GravGun)
│   ├── weapon_system.gd             # DirectSpaceState3D hitscan, post-raycast recoil kick, LMB/RMB knife slash+backstab, HE throw, C4 plant/defuse, drop/pickup, prop damage
│   ├── dropped_weapon.gd            # Physical RigidBody3D world weapon/C4 pickup (preserves clip/reserve, 0.65s dropper cooldown)
│   ├── viewmodel_rig.gd             # Procedural 3D PBR viewmodels (bob, sway, recoil, 3-phase mag/bolt reload anim, slash/stab melee anim, muzzle flash)
│   ├── bullet_tracer.gd             # 3D bullet tracer + impact spark + 64-cap ring-buffered bullet-hole decals (parented to moving RigidBody3D props)
│   ├── explosion_vfx.gd             # Multi-layered fireball, smoke, dynamic light & debris VFX
│   └── he_grenade.gd                # Tick-fused Jolt RigidBody3D HE grenade
├── player/
│   ├── player.tscn / player_controller.gd  # CharacterBody3D + BoxShape3D hull, 6-voice SFX pool, alternating footsteps, water physics, C4 crouch/movement lock, [G] drop, GravGun, vehicle driving
├── combat/
│   ├── game_rules_engine.gd         # 4-phase round state machine (INVULNERABLE_TIME -> LIVE_ROUND -> BOMB_PLANTED -> ROUND_END)
│   ├── economy_system.gd            # Integer-dollar CS 1.6 economy ($800 start, $16k cap, kill/win/loss payouts, BuyZone + 25s window)
│   ├── hitbox_zone.gd               # 4-zone Area3D hitboxes (Head 4.0x, Stomach 1.25x, Chest 1.0x, Legs 0.75x)
│   ├── ragdoll_actor.gd             # 6-body articulated Jolt ragdoll (ConeTwistJoint3D)
│   └── bot_actor.tscn / bot_controller.gd  # PODBot/ZBot AI (A* NavGraph, aim cone, sound alertness, spatial 3D gunshot audio, C4 carry/plant/drop, damage ledger, ragdoll death)
├── vehicles/
│   └── buggy_vehicle.gd             # 4-wheel raycast suspension buggy ([E] enter/exit, [V] Chase/Cockpit camera)
├── maps/
│   ├── map_base.gd                  # Spawns, swept triggers, water volumes (query_water_at + prop buoyancy), destructible props + round reset, NavGraph
│   ├── map_builder_helpers.gd       # Static builders: boxes, ConvexPolygonShape3D surf ramps, stairs, ladders, destructible crates/barrels, buggies
│   ├── surf_sandbox_05.gd           # Grand 5-stage surf course & summit combat/buggy arena
│   ├── surf_sandbox_04.gd           # Feature testing lab (GravGun + water buoyancy pool, ragdoll blast stage, buggy track, ladder tower + transparent 1.65x booster)
│   ├── surf_sandbox_01.gd           # 3-stage surf course, run timer/PB, transparent boosters, fail teleporters, VPhysics bay
│   ├── de_dust2.gd                  # CS 1.6 de_dust2 (T/CT BuyZones, Sites A/B, Long A, Catwalk, Mid, B Tunnels, 24-node NavGraph)
│   ├── medieval_keep.gd             # TF2-style Medieval Mode castle map
│   └── importers/
│       ├── dual_map_loader.gd       # Recursive map discovery, .bsp/.glb dispatcher, Web JavaScriptBridge multi-file picker
│       ├── bsp_v30_parser.gd        # GoldSrc v30 .bsp binary parser (15 lumps, Z-up->Y-up, multi-surface ArrayMesh, Jolt BVH, entities)
│       ├── wad3_loader.gd           # Embedded miptex + external WAD3 palette -> ImageTexture decoder ({ alpha-scissor, ! water, CLIP/SKY)
│       ├── glb_map_importer.gd      # Runtime GLTFDocument loader + Jolt BVH trimesh + node-prefix spawns/triggers
│       └── test_importers.gd        # Headless self-test for WAD3, BSP v30, and GLB round-trip import
└── ui/
    ├── start_menu.gd                # 2-column tactical Start Menu (auto-discovered maps, + Upload Map (.bsp/.wad/.glb), team, bots, Source ConVars)
    ├── hud.gd                       # Radar, HP/AP/Ammo/Speed cards, circular black-masked sniper scope + mil-dot crosshair, underwater tint, fading Kill Feed + Death Recap (Major/Minor dmg), split CT/T Tab Scoreboard
    ├── buy_menu.gd                  # Category sidebar + weapon cards (live $, owned badge, team locks, DMG/ROF/CLIP bars)
    └── pause_menu.gd                # [ESC] Pause & live ConVar/bot settings menu
```

---

## 3. Key Systems & Invariants

- **Physics & Units:** `SourceMovementSolver` runs in **Hammer units (`u/s`)** on Godot Y-up (`X/Z` horizontal, `+Y` up) and converts at the `CharacterBody3D` boundary via `HAMMER_TO_METERS = 0.01905`. Sweeps use an exact binary power-of-two skin margin (`SAFE_MARGIN_M = 2^-9 m = 0.001953125 m`, `recovery_as_collision = false`).
- **Stair Stepping:** `_step_move()` combines Source dual-trajectory `StepMove` (`sv_stepsize = 18u`) with Rapier's min-clearance forward nudge (`1.5 cm`) and `snap_to_ground`.
- **Water Physics:** `MapBase.query_water_at()` computes 3 water levels (`1` ankle, `2` waist/surface, `3` submerged). Players float at chest level, swim in 3D along look pitch with linear + quadratic drag, hop on the surface (`Space`), and vault ledges (`CheckWaterJump`). Dynamic props & dropped weapons use `VPhysicsHelpers.apply_buoyancy()` (submerged-centroid force + implicit damping).
- **Destructible Props:** Crates (`45 HP`) shatter into temporary debris; red barrels (`35 HP`) detonate with `ExplosionVFX` and radial blast damage; all props restore intact on round reset.
- **Single-C4 Objective Rules:** Exactly 1 Terrorist carries C4 per round (player on T; random T bot when player is CT). Drops on carrier death for T pickup. Planting locks horizontal movement/jump while allowing crouch (`Ctrl` + LMB or `E`) and mouse look.
- **Damage & Assists:** Every actor tracks `damage_taken_by` (clamped to actual HP removed, cleared on respawn). On death, `EventBus.summarize_damage_ledger()` computes **Major** (highest damage) and **Minor** (second-highest `>= 15 HP`), crediting assists and displaying on the Kill Feed, Death Recap card, and Tab Scoreboard (`K | A | D | DMG | $`).
- **Collision Layers (`SourceConstants`):** `1 WORLD`, `2 PLAYER_HULL`, `3 HITBOX`, `4 PROPS`, `5 TRIGGERS`. Never scale `CollisionShape3D` (resize `BoxShape3D.size` directly).
- **Signal Bus Rule:** UI (`features/ui/*`) never mutates player/economy state directly — it listens to `EventBus` and emits request signals.
- **Preload Note:** `main.gd` preloads `features/weapons/dropped_weapon.gd` directly (`DROPPED_WEAPON_SCRIPT`) so headless CLI runs do not depend on a pre-warmed `.godot/global_script_class_cache.cfg`.

---

## 4. Controls Quick Reference
| Key | Action |
| --- | --- |
| `WASD` / `Space` / `Scroll` | Move / Jump / Bhop (`Space` rise & water-jump in water) |
| `Ctrl` / `Shift` | Crouch (dive in water, crouch-plant C4) / Walk |
| `LMB` / `RMB` | Primary fire (Knife fast slash) / Secondary (Zoom, Silencer, Burst, Knife heavy/backstab, GravGun hold) |
| `1`–`6` | Primary, Pistol, Knife, Gravity Gun, HE Grenade, C4 |
| `R` / `G` / `E` | Reload / Drop active weapon or C4 / Interact (Buggy, Defuse C4, Plant C4) |
| `B` / `Shift+B` | Buy Menu / Surf checkpoint respawn |
| `TAB` or `F3` / `ESC` | Split-team Scoreboard / Pause Menu |

---

## 5. Importing Old CS 1.6 (`.bsp` / `.wad`) & `.glb` Maps
See [doc/DUAL_MAP_IMPORTER_GUIDE.md](doc/DUAL_MAP_IMPORTER_GUIDE.md) for full details.

- **Drop-in Discovery (Desktop / Bundled):** Place `.bsp` (+ sibling `.wad` files) or `.glb`/`.gltf` files anywhere under `features/maps/` (including subfolders). `StartMenu` and `main.gd` auto-discover them on launch.
- **Client-Side Upload (Web & Desktop):** Click **`+ Upload Map (.bsp / .wad / .glb)...`** in the Start Menu and multi-select a `.bsp` together with any external `.wad` files (e.g. `halflife.wad`, `cstrike.wad`), or a `.glb`/`.gltf` file.
- **Supported GoldSrc v30 Features:** `*0` world geometry + `CLIP` collision in Jolt BVH, embedded `miptex` & external `WAD3` textures (`{` alpha-scissor, `!` water), `info_player_deathmatch` / `info_player_start`, `func_buyzone`, `func_bomb_target`, `trigger_teleport` (`info_teleport_destination` / `info_target`), `trigger_push`, `trigger_hurt`, `func_ladder`, `func_water`, `func_breakable`, and `func_wall`/`func_detail`/`func_illusionary`.
- **Web PCK Note:** Client-side upload works out of the box on Web without bundling maps. To bake `.bsp`/`.wad` files directly into `docs/index.pck`, add `include_filter="*.bsp, *.wad, *.glb, *.gltf"` in `export_presets.cfg`.

---

## 6. Verification Commands
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://features/maps/importers/test_importers.gd
```
