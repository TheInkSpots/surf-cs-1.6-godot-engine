# CONTEXT.md — Godot 4.8+ CS 1.6 Surf & `de_dust2` Source/Rapier Hybrid Physics Game

## 1. Project Overview
A Counter-Strike 1.6 Surf & `de_dust2` tactical FPS built in **Godot 4.8+** (**GDScript 2.0**, **Forward Plus**, **Jolt Physics**). It pairs a deterministic **100 Hz (`FIXED_DT = 0.01`, `physics/common/physics_ticks_per_second = 100`) GoldSrc/Source `CGameMovement` analytical player movement solver** (augmented with **Rapier-inspired numerical optimizations**) with **Godot Jolt rigid-body dynamics** (`RigidBody3D`, TGS/NGS-equivalent impulse & position solving), organized strictly by **feature folders** and decoupled via a tiered **Signal Bus (`EventBus` autoload)**.

### Core Capabilities
- **Hybrid Source + Rapier Player Movement (`SourceMovementSolver` + `PlayerController`):**
  - **Exact Source `CGameMovement` Velocity Math:** Preserves GoldSrc/Source `AngleVectors`, `Accelerate`, `AirAccelerate` (with the iconic $30\text{ u/s}$ dot-product cap for orthogonal air-strafe speed gain), Velocity-Verlet half-step gravity (`StartGravity` / `FinishGravity`), energy-conserving jump impulse ($v_y = \sqrt{2 \cdot g \cdot h_{\text{jump}}} \approx 268.33\text{ u/s}$ at $g=800\text{ u/s}^2, h=45\text{ u}$), `ClipVelocity` with walkable slope threshold $n_y \ge 0.7$ ($\le 45.57^\circ$) vs. airborne frictionless surf ramps ($n_y < 0.7$), `StepMove` ($18\text{ u}$ stair step-up), and dynamic hull ducking ($72\text{ u} \rightarrow 54\text{ u}$ with $+9\text{ u}$ mid-air crouch-jump center lift and ceiling clearance check).
  - **Rapier-Inspired Optimizations:**
    1. **Tickrate-Invariant Hybrid Exponential Ground Friction:** Exact analytical exponential decay $\mathbf{v}' = \mathbf{v} \cdot e^{-k_{\text{friction}}\mu\Delta t}$ above `sv_stopspeed` ($75\text{–}100\text{ u/s}$) for tickrate-independent stopping distances, with linear snap-to-zero decay below `sv_stopspeed`.
    2. **Sub-Tick Midpoint Yaw Integration:** Subdivides `AirAccelerate` into $N_{\text{sub}} = 4$ micro-substeps interpolating yaw $\psi$ across the tick ($\psi_{\text{eff}}$) so fast mouse turns during high-speed air-strafing do not waste orthogonal acceleration.
    3. **Surf Ramp Seam Deduplication & Recovery:** Duplicate plane normal clamping ($\mathbf{n}_i \cdot \mathbf{n}_j > 0.999$) prevents false 3-plane dead-stops on dense seams, and a seam-recovery pass re-projects velocity onto the previous tick's dominant surf ramp normal if a tiny displacement ($< 2\epsilon$) abruptly drops horizontal speed by $> 25\%$.
    4. **Continuous Swept Trigger Queries:** High-speed surf players ($> 3500\text{ u/s}$) sweep segment tests against thin `trigger_teleport`, `trigger_push`, checkpoint, and finish volumes to prevent tunneling.
    5. **`StepMove` Overhang Early-Out:** Skips Path B step-up whenever the initial wall normal is an overhang ($n_y < -0.1$) or horizontal velocity is near zero.
- **VPhysics / Rapier-Aligned Rigid-Body Subsystems (`VPhysicsHelpers` + Jolt `RigidBody3D`):**
  - Replaces legacy Havok Baumgarte penetration bounce with **Jolt Physics** (substepped velocity solver + separate position stabilization, sleeping islands, warm-starting) plus custom **implicit linear/angular damping** ($\mathbf{v}_{t+\Delta t} = \frac{\mathbf{v}_t + \mathbf{a}\Delta t}{1 + c\Delta t}$), **radial explosion impulses** ($I_{\text{mag}} = D_{\max} \max(0, 1 - d/R) k_{\text{push}}$), **velocity-level critically damped PD/PID Gravity Gun carrying** ($\mathbf{v}_{\text{cmd}} = K_p \mathbf{e}_p + K_d \dot{\mathbf{e}}_p$), and **Archimedes buoyancy** applied at the submerged centroid.
- **Round Loop, Game Modes, Bots & CS 1.6 Economy (`GameRulesEngine`, `EconomySystem`, `BotController`):**
  - **4-Phase Round State Machine:**
    1. `INVULNERABLE_TIME` (`4.0s`): Spawn-protection grace period where players can move, orient, and buy while invulnerable.
    2. `LIVE_ROUND` (`115s` / `1:55`): Standard combat and objective clock.
    3. `BOMB_PLANTED` (`45s`): Overrides round clock with C4 countdown until CT defusal or detonation.
    4. `ROUND_END` (`5.0s`): Displays centered win banner, settles CS 1.6 cash payouts, resets world/actors, and starts the next round.
  - **Map Types & Defaults:**
    - `surf_sandbox_01` (`MapType.SURF`): Defaults to **no bots** so solo surfing is unobstructed (bots can still be enabled in the pause menu). Includes multi-stage surf ramps ($45^\circ\text{–}52^\circ$), speed boosters, fail-floor teleporters, run timer with checkpoint splits/PB, and a Jolt physics prop bay.
    - `de_dust2` (`MapType.BOMB`): Defaults to **bots enabled** (e.g., 4v4 / configurable up to 15 bots) and arms Terrorists with Slot 6 C4. Features authentic `de_dust2` callout geometry (T Spawn, CT Spawn, Long A, Pit, Catwalk/Short A, Mid & Mid Doors, B Tunnels, Bombsite A, Bombsite B, $16\text{ u}$ stairs, BuyZones, BombTarget A/B triggers, and a 24-node A* `NavGraph`).
  - **CS 1.6 Economy:** Integer dollar accounting (`int`, never `float`) — `$800` start, `$16,000` cap, `$300` standard / `$1,500` Knife kill rewards, `$3,250` elimination / `$3,500` C4 objective win payouts, consecutive loss bonus scaling `$1400 → $1900 → $2400 → $2900 → $3400`, `BuyZone` + `25s` buy-window enforcement.
- **Authentic CS 1.6 Arsenal (`WeaponData`, `WeaponCatalog`, `WeaponSystem`, `ViewmodelRig`):**
  - Resource-driven `WeaponData` (`Resource`) catalog keyed by `StringName` (`&"ak47"`, `&"m4a1"`, `&"awp"`, `&"scout"`, `&"famas"`, `&"deagle"`, `&"usp"`, `&"glock"`, `&"mp5"`, `&"m3"`, `&"m249"`, `&"knife"`, `&"hegrenade"`, `&"c4"`, `&"gravgun"`).
  - Authentic CS 1.6 `maxspeed` caps (`250 u/s` Knife/Scout/Pistols/MP5/HE/C4, `240 u/s` FAMAS, `230 u/s` M4A1/M3, `221 u/s` AK-47, `220 u/s` M249, `210 u/s` AWP), deterministic recoil spray patterns, **post-raycast recoil kick** (preserving exact crosshair-aligned first shots), 1-tap helmet lethality (`AK-47`, `Deagle`, `AWP`), RMB silencer (`M4A1`, `USP`), RMB 3-round burst (`Glock-18`, `FAMAS`), dual-stage sniper zoom (`Scout`, `AWP`), 4-zone hitboxes (`Head 4.0x`, `Stomach 1.25x`, `Chest 1.0x`, `Legs 0.75x`) via nodeless `PhysicsDirectSpaceState3D.intersect_ray()`, tick-fused `HEGrenade`, and Slot 6 `C4` (`3.2s` plant in `BombTarget A/B`, `45s` fuse, `10s` / `5s` CT defuse with `HOLD E`).
- **Procedural Visuals, Audio & Responsive UI:**
  - Zero external asset dependencies: procedural `ImageTexture` materials (dev grids, surf chevrons, `de_dust2` sandstone/crates/bombsite decals), procedural `AudioStreamWAV` sound synthesis, procedural 3D PBR weapon viewmodels with bob/sway/recoil, and stateless signal-driven HUD, numeric CS 1.6 VGUI Buy Menu (`[B]`), Scoreboard (`[TAB]`/`[F3]`), and Pause/Settings Menu (`[ESC]`).

---

## 2. Physics Mathematical Specification (Source + Rapier Hybrid in Godot Y-Up)

### A. Coordinate System & Unit Scaling
Godot 3D uses a **right-handed, Y-up** coordinate system (`+X` Right, `+Y` Up, `-Z` Forward) in **meters**, whereas Hammer/Source uses **right-handed, Z-up** (`+X` Forward, `+Y` Left, `+Z` Up) in **Hammer units** (`1 u = 0.01905 m`).
- **Simulation Space:** `SourceMovementSolver` performs all Source velocity equations in **Hammer units (`u/s`)** using Godot's Y-up axes (`X/Z` horizontal plane, `+Y` up) so every standard Source ConVar (`sv_gravity = 800`, `sv_airaccelerate = 100`, `sv_maxvelocity = 3500`, `30 u/s` air-strafe cap, `18 u` step size, `DIST_EPSILON = 0.03125 u`) matches CS 1.6 bit-for-bit.
- **World Conversion:** Position deltas and velocities convert to Godot meters at the `CharacterBody3D` boundary via `HAMMER_TO_METERS = 0.01905` (`METERS_TO_HAMMER = 1.0 / 0.01905 ≈ 52.4934`).

### B. Core `CGameMovement` Equations (Godot Y-Up)
1. **Horizontal Wish Vector:**
   $$\mathbf{f}_{xz} = \text{normalize}(-\mathbf{b}_z \text{ projected to } y=0), \quad \mathbf{r}_{xz} = \text{normalize}(\mathbf{b}_x \text{ projected to } y=0)$$
   $$\mathbf{w} = f_{\text{move}}\,\mathbf{f}_{xz} + s_{\text{move}}\,\mathbf{r}_{xz}, \quad v_{\text{wish}} = \min(\Vert\mathbf{w}\Vert, v_{\max}), \quad \hat{\mathbf{w}} = \frac{\mathbf{w}}{\Vert\mathbf{w}\Vert}$$
2. **Tickrate-Invariant Hybrid Ground Friction:**
   $$\mathbf{v}' = \begin{cases} \mathbf{v} \cdot e^{-k_{\text{friction}}\,\mu\,\Delta t} & \text{if } v_{\text{horiz}} > v_{\text{stop}} \\ \mathbf{v} \cdot \dfrac{\max(v_{\text{horiz}} - v_{\text{stop}}\,k_{\text{friction}}\,\mu\,\Delta t,\; 0)}{v_{\text{horiz}}} & \text{if } v_{\text{horiz}} \le v_{\text{stop}} \end{cases}$$
3. **Ground Acceleration (`Accelerate`):**
   $$v_{\text{add}} = v_{\text{wish}} - (\mathbf{v} \cdot \hat{\mathbf{w}}), \quad v_{\text{accel}} = \min(a\,\Delta t\,v_{\text{wish}}\,\mu,\; v_{\text{add}}), \quad \mathbf{v}' = \mathbf{v} + v_{\text{accel}}\,\hat{\mathbf{w}}$$
4. **Air Acceleration with Sub-Tick Yaw Integration (`AirAccelerate`):**
   Subdivided into $N_{\text{sub}} = 4$ steps ($\Delta t_{\text{sub}} = \Delta t / N_{\text{sub}}$) with linearly interpolated yaw $\psi_k$:
   $$v_{\text{cap}} = \min(v_{\text{wish}},\; 30), \quad v_{\text{add}} = v_{\text{cap}} - (\mathbf{v} \cdot \hat{\mathbf{w}}(\psi_k))$$
   $$v_{\text{accel}} = \min(a_{\text{air}}\,\Delta t_{\text{sub}}\,v_{\text{wish}}\,\mu,\; v_{\text{add}}), \quad \mathbf{v}' = \mathbf{v} + v_{\text{accel}}\,\hat{\mathbf{w}}(\psi_k)$$
5. **Velocity-Verlet Half-Step Gravity & Jump Impulse:**
   - Pre-move: $v_y \leftarrow v_y - \frac{1}{2} g\,\Delta t$, move & clip, post-move: $v_y \leftarrow v_y - \frac{1}{2} g\,\Delta t$.
   - Jump: $v_y = \sqrt{2 \cdot g \cdot h_{\text{jump}}}$ ($268.33\text{ u/s}$ for $h_{\text{jump}} = 45\text{ u}, g = 800\text{ u/s}^2$).
6. **Velocity Clipping & Surf Ramp Seam Recovery (`ClipVelocity`):**
   $$\mathbf{v}' = \mathbf{v} - (\mathbf{v} \cdot \mathbf{n})\,\beta\,\mathbf{n}$$
   - Walkable ground: $n_y \ge 0.7$ ($\le 45.57^\circ$).
   - Surf ramp: $0.0 < n_y < 0.7$ (stays airborne, bypasses friction, iteratively clips gravity into tangential ramp velocity).
   - Seam recovery: ignores duplicate normals ($\mathbf{n}_i \cdot \mathbf{n}_j > 0.999$); if a surf-ramp clip drops horizontal speed by $> 25\%$ over $< 2\epsilon$ displacement, re-projects onto the previous tick's dominant ramp normal.
7. **VPhysics / Jolt Dynamics (`VPhysicsHelpers`):**
   - Implicit damping: $\mathbf{v}_{t+\Delta t} = \frac{\mathbf{v}_t + \mathbf{a}\Delta t}{1 + c_{\text{lin}}\Delta t}$
   - Radial blast impulse: $I_{\text{mag}} = D_{\max} \max(0, 1 - d / R)\,k_{\text{push}}$
   - Velocity-PID Gravity Gun: $\mathbf{v}_{\text{cmd}} = K_p (\mathbf{x}_{\text{target}} - \mathbf{x}) - K_d \mathbf{v}$ (clamped to safe max speed).

### C. Standard Source Constants (`SourceConstants`)
| Constant | Default | Surf Typical | Units |
| --- | --- | --- | --- |
| `FIXED_DT` | `0.01` (`100 Hz`) | `0.01` | $\text{s}$ |
| `SV_GRAVITY` | `800.0` | `800.0` | $\text{u/s}^2$ |
| `SV_ACCELERATE` | `5.5` | `5.5` – `10.0` | $\text{s}^{-1}$ |
| `SV_AIRACCELERATE` | `150.0` (Surf) / `10.0` (Dust2) | `100.0` – `1000.0` | $\text{s}^{-1}$ |
| `SV_FRICTION` | `4.0` | `4.0` | $\text{s}^{-1}$ |
| `SV_STOPSPEED` | `75.0` | `75.0` – `100.0` | $\text{u/s}$ |
| `SV_MAXVELOCITY` | `3500.0` | `3500.0` – `10000.0` | $\text{u/s}$ |
| `SV_STEPSIZE` | `18.0` | `18.0` | $\text{u}$ |
| `DIST_EPSILON` | `0.03125` ($1/32$) | `0.03125` | $\text{u}$ |
| `WALKABLE_NORMAL_Y` | `0.7` | `0.7` | dimensionless |
| `HAMMER_TO_METERS` | `0.01905` | `0.01905` | $\text{m/u}$ |

---

## 3. Directory & File Structure (Feature-Based Godot Architecture)

```text
project.godot                        # Godot 4.8+ Forward Plus, Jolt Physics, 100 Hz physics tick, InputMap, EventBus autoload
main.tscn                            # Root scene: GameApp, WorldContainer, HUD CanvasLayer
main.gd                              # Top-level game orchestrator: map switching, GameRulesEngine, Bot roster, Economy, C4 orchestration

common/
├── event_bus.gd                     # Autoload (EventBus): <15 strongly-typed global signals (StringName keys, zero Node refs)
├── source_constants.gd              # Source ConVars, Hammer<->Godot meters conversion, collision layer bitmasks, Team/HitGroup enums
├── procedural_textures.gd           # Procedural ImageTexture materials (dev grid, surf chevrons, dust2 sandstone/crates/decals)
└── procedural_audio.gd              # Procedural AudioStreamWAV synthesizer (weapons, silencers, knife, C4 beeps, footsteps, hitmarkers, cash)

features/
├── physics/
│   ├── source_movement_solver.gd    # Pure RefCounted Source CGameMovement + Rapier optimizations (exponential friction, sub-tick yaw, seam recovery, StepMove, ducking)
│   └── vphysics_helpers.gd          # Implicit damping, radial blast impulses, velocity-PID Gravity Gun, buoyancy centroid helper
├── weapons/
│   ├── weapon_data.gd               # Resource (class_name WeaponData): stats, maxspeed, economy, recoil pattern, spread, zoom
│   ├── weapon_catalog.gd            # O(1) StringName-keyed CS 1.6 arsenal catalog (15 weapons/items)
│   ├── weapon_system.gd             # DirectSpaceState3D hitscan, post-raycast recoil kick, tracers, 4-zone hitboxes, Kevlar/helmet, C4 plant/defuse, HE throw
│   ├── viewmodel_rig.gd             # Procedural 3D PBR weapon viewmodels with bob, look sway, recoil kick, reload dip, muzzle flash
│   ├── bullet_tracer.gd             # 3D bullet trajectory beam + impact spark flash
│   ├── explosion_vfx.gd             # Multi-layered 3D fireball, smoke, dynamic light & flying debris explosion VFX
│   └── he_grenade.gd                # Tick-fused Jolt RigidBody3D HE grenade with radial blast damage, VFX & VPhysics knockback
├── vehicles/
│   └── buggy_vehicle.gd             # 4-wheel raycast suspension Buggy (Hookean spring-damper, drift, [V] Chase <-> Cockpit camera toggle)
├── player/
│   ├── player.tscn                  # CharacterBody3D + BoxShape3D hull + HeadPivot + Camera3D + ViewmodelRig + WeaponSystem
│   └── player_controller.gd         # Connects SourceMovementSolver to CharacterBody3D, raw _unhandled_input yaw/pitch, ladder climbing, footsteps, fixed GravGun PID + beam, vehicle driving, StrafeSync
├── combat/
│   ├── game_rules_engine.gd         # 4-phase Round State Machine (INVULNERABLE_TIME -> LIVE_ROUND -> BOMB_PLANTED -> ROUND_END) & MapType defaults
│   ├── economy_system.gd            # CS 1.6 integer-dollar economy ($800 start, $16k cap, kill/win/loss payouts, BuyZone & 25s window)
│   ├── hitbox_zone.gd               # 4-zone segmented Area3D hitbox forwarding damage multipliers
│   ├── ragdoll_actor.gd             # 6-body articulated Jolt ragdoll (ConeTwistJoint3D) for bot deaths & sandbox testing
│   ├── bot_actor.tscn               # Bot CharacterBody3D with 4-zone hitbox Area3Ds, T/CT articulated mesh, overhead teammate nameplate
│   └── bot_controller.gd            # PODBot/ZBot AI: calibrated aim cone, reaction delay, target memory, sound alertness, burst counter-strafe, unstuck crouch-jump, tracers & ragdoll death
├── maps/
│   ├── map_base.gd                  # Base map Node3D: spawn markers, BuyZones, BombTarget A/B, surf/ladder/booster triggers, NavGraph, vehicles, ragdolls, Jolt props
│   ├── map_builder_helpers.gd       # Static builders for brushes, 45°-52° surf ramps (ConvexPolygonShape3D), 16u stairs, ladders, buggies, triggers, Jolt props
│   ├── surf_sandbox_04.gd           # Full feature testing lab (Bay 1 GravGun/Buoyancy, Bay 2 Ragdoll/Blast, Bay 3 4WD Buggy Track, Bay 4 Ladder Tower + Multiply Surf Booster)
│   ├── surf_sandbox_01.gd           # 3-stage CS 1.6 surf course + multiply surf boosters + run timer/checkpoints + fail teleporters + Jolt prop bay
│   └── de_dust2.gd                  # CS 1.6 de_dust2 bomb defusal map (T/CT spawns, Long A, Catwalk, Mid, B Tunnels, Sites A & B, sand footsteps, 24-node NavGraph)
└── ui/
    ├── start_menu.gd                # Pre-game Starting Menu (map selector, team, single-player death restart, bots & Source ConVars)
    ├── hud.gd                       # Advanced stateless HUD: Tactical Radar, Speed/HP/Armor/Ammo bars, dynamic crosshair, damage flash, vehicle cluster, kill feed, scoreboard
    ├── buy_menu.gd                  # CS 1.6 numeric VGUI Buy Menu ([B] -> 1..6)
    └── pause_menu.gd                # [ESC] Pause menu: map selector, BotMatchConfig, single-player restart, physics ConVars
```

---

## 4. Critical Architectural Rules & Invariants (Godot 4.8+ / `godot-master`)

1. **Layer Cake & Signal Up, Call Down:** Presentation (`features/ui/*`) NEVER mutates player/economy state directly; it listens to `EventBus` signals and emits request signals. `EventBus` stays lean (< 15 lifecycle signals) and uses `StringName` / integer IDs rather than raw `Node` references.
2. **Physics Tick & Input Split:**
   - All movement (`SourceMovementSolver`), hitscan (`PhysicsDirectSpaceState3D.intersect_ray`), and bot AI execute strictly inside `_physics_process(delta)` at `100 Hz`.
   - Mouse look accumulates separate `yaw: float` and `pitch: float` in `_unhandled_input(event)` (never on raw `Transform3D`, never polled in `_physics_process`).
3. **Never Scale `CollisionShape3D`:** Dynamic crouch/uncrouch resizes the `BoxShape3D.size` resource directly (duplicated per instance) and shifts its local `position.y` — never `node.scale`.
4. **Collision Layer Matrix (`SourceConstants.CollisionLayer`):**
   - Layer 1 (`WORLD`): Static BSP brushes, surf ramps, stairs.
   - Layer 2 (`PLAYER_HULL`): Player & Bot movement hulls.
   - Layer 3 (`HITBOX`): 4-zone `Area3D` hitboxes (`Head`, `Chest`, `Stomach`, `Legs`) scanned by weapon hitscan rays (always excluding shooter's own hitbox RIDs).
   - Layer 4 (`PROPS`): Dynamic Jolt `RigidBody3D` crates, barrels, HE grenades.
   - Layer 5 (`TRIGGERS`): Non-blocking `Area3D` volumes (BuyZones, BombTargets A/B, Surf checkpoints/teleports/boosters).
5. **Post-Raycast Recoil Ordering:** `WeaponSystem` executes `intersect_ray()` along the pre-kick aim vector **before** applying camera recoil kick so first-shot accuracy stays pixel-aligned with the crosshair.
6. **Resource Isolation:** Every `WeaponData` or `Shape3D` modified at runtime is `.duplicate()`d so shared resources are never mutated globally.
7. **MapType & Surf Bot Default:** Loading `surf_sandbox_01` (`MapType.SURF`) defaults to `bots_enabled = false` and `sv_airaccelerate = 150.0`; loading `de_dust2` (`MapType.BOMB`) defaults to `bots_enabled = true`, `sv_airaccelerate = 10.0`, and arms Terrorists with Slot 6 `C4`.
