# Player Movement Animation Design (Godot 4.8+ / `godot-master`)

## 1. Architecture Overview (Who Owns What)
Following the `godot-master` Layer Cake and Signal-Up / Call-Down architecture, animation is split into two clean, read-only presentation layers driven by `SourceMovementSolver` telemetry — **never** mutating physics state or scaling `CollisionShape3D`:

1. **First-Person Feel Layer (`PlayerController` + `ViewmodelRig`)** — camera roll, landing dip, step smoothing, surf/air banking, swim bob, ladder rung climb sway, and layered weapon bob/sway/recoil.
2. **Third-Person Articulated Character Layer (`CharacterAnimRig` on `BotController` / future remote players)** — procedural hierarchical limbs (pelvis, torso, head, left/right upper+lower legs, left/right arms) driven by local-space velocity projection (`basis.inverse() * vel`), matching CS 1.6 locomotion poses and handing off seamlessly to `RagdollActor` on death.

Both layers run in `_process(delta)` (render-rate smooth interpolation) reading immutable state from the `100 Hz` `_physics_process` `SourceMovementSolver`.

---

## 2. Locomotion State Machine (`StringName` States)

| State (`StringName`) | Trigger Condition (from `SourceMovementSolver`) | 1P Camera / Viewmodel | 3P Articulated Rig |
| --- | --- | --- | --- |
| `&"idle"` | `on_ground` & `horiz_speed < 15 u/s` | Gentle breathing sway (`0.002m` @ `0.45 Hz`) | Upright stance, subtle torso breathing, arms aiming weapon |
| `&"walk"` | `on_ground` & `walk_held` or `15..140 u/s` | Reduced bob amplitude (`0.55x`), slower phase | Short stride cycle (`±18°` hip swing), upright torso |
| `&"run"` | `on_ground` & `horiz_speed >= 140 u/s` | Figure-8 Lissajous bob (`cos(t)`, `abs(sin(t))`) scaled by `speed / 250`, subtle strafe roll (`±1.2°`) | Full stride (`±36°` hip swing, knee bend on back-swing), counter-swinging torso twist (`±6°`), speed-synced cadence |
| `&"crouch_idle"` / `&"crouch_move"` | `is_ducking` & `on_ground` | Eye height lerp (`64u -> 46u`), tight low bob (`0.4x`), slight weapon cant (`-6°` roll) | Pelvis drops `-0.34m`, knees bent `55°`, torso leans forward `16°`, duck-walk shuffle |
| `&"air_jump"` / `&"air_fall"` | `not on_ground` & `not on_surf_ramp` & `water_level < 2` | Viewmodel lags vertically opposite `vel.y` (`clamp(-vel.y * 0.00015, -0.05, 0.05)`), landing camera dip on touchdown | CS 1.6 tucked-knees jump pose (`hip +28°`, `knee -45°`), arms steady on weapon |
| `&"surf"` | `on_surf_ramp` | Camera banks subtly into ramp normal (`±3.5°` roll), weapon tilts slightly into carve direction, zero ground bob | Body leans into ramp slope normal, knees crouched/tucked, aerodynamic forward pitch (`+12°`) |
| `&"ladder"` | `on_ladder` | Rhythmic alternating left/right climb sway synced to `abs(vel.y)` | Alternating arm reach & knee climb cycle driven by vertical displacement `pos.y * 4.5` |
| `&"swim"` | `water_level >= 2` | Slow buoyant roll (`±2.0°` @ `0.8 Hz`) + soft vertical float bob, weapon dips slightly when diving | Breaststroke/kick leg flutter (`±24°` @ `4.2 Hz`), torso pitches along 3D swim velocity |
| `&"shield_charge"` | Medieval Shield Charge active | FOV punch (`+12°`), aggressive forward camera shake + shield raised center | Deep forward sprint lean (`+25°`), shield braced forward, fast leg cadence (`1.6x`) |

---

## 3. Local-Space Velocity Projection (`PlayerAnimBridge` Pattern)
Per `godot-master` (`genre_shooter_fps_player_anim_bridge.gd`), convert world horizontal velocity into actor-local space before driving strafe/run blends:

```gdscript
var yaw_basis := Basis(Vector3.UP, actor_yaw)
var local_vel_hu: Vector3 = yaw_basis.inverse() * solver.velocity_hu
# local_vel_hu.z < 0 => moving forward, > 0 => backpedaling
# local_vel_hu.x > 0 => strafing right, < 0 => strafing left
var fwd_ratio: float = clampf(-local_vel_hu.z / 250.0, -1.0, 1.5)
var strafe_ratio: float = clampf(local_vel_hu.x / 250.0, -1.0, 1.0)
```

- **Strafe bank / lean**: Drive 1P camera roll (`camera.rotation.z`) and 3P torso roll from `strafe_ratio` (`-1.5° * strafe_ratio` in 1P, smoothed with `lerpf(..., minf(delta * 10.0, 1.0))`).
- **Backpedal inversion**: When `fwd_ratio < -0.1`, reverse the 3P leg phase direction so legs step backward cleanly instead of moonwalking.

---

## 4. First-Person Movement Polish (`PlayerController` + `ViewmodelRig`)

1. **Landing Impact Dip (`_land_dip_y`)**:
   - On `on_ground` transition when `_prev_vel_y_hu < -180.0`:
     - `_land_dip_y = clampf(_prev_vel_y_hu * 0.00028, -0.14, 0.0)`
     - Spring-decay `_land_dip_y` back to `0.0` at `delta * 14.0` and apply to `head_pivot.position.y` (layered cleanly with `_stair_smooth_y`).
   - Pass `_land_dip_y` to `ViewmodelRig` so the weapon dips and rebounds slightly after landing.
2. **Strafe & Surf Camera Roll (`camera.rotation.z`)**:
   - Ground strafe: `-deg_to_rad(1.2) * strafe_ratio`
   - Surf ramp: `clampf(last_surf_normal.dot(right_xz) * deg_to_rad(3.5), -0.07, 0.07)`
   - Smoothly lerp at `delta * 9.0` (never rotates `head_pivot` yaw/pitch!).
3. **Airborne Vertical Weapon Lag**:
   - Offset `_weapon_pivot.position.y += clampf(-vel_y_hu * 0.00012, -0.045, 0.045)` when airborne so jumps and drops feel weighted.
4. **Equip / Draw Dip**:
   - On weapon switch (`set_weapon`), trigger `_equip_dip = -0.16` and lerp to `0.0` at `delta * 12.0` for a crisp CS 1.6 draw-up feel.

---

## 5. Third-Person Procedural Rig (`features/combat/character_anim_rig.gd`)
Upgrade `BotController._build_visuals_and_hitboxes()` from static child boxes to a hierarchical pivot rig (zero extra physics bodies, keeping existing 4-zone `HitboxZone` Area3Ds aligned):

```text
VisualRoot (rotates by _yaw)
├── PelvisPivot (y = 0.56m; drops to 0.24m when ducking, bobs during run)
│   ├── TorsoPivot (pitch lean + strafe roll + upper-body aim pitch * 0.45)
│   │   ├── HeadPivot (rotates by _pitch * 0.55)
│   │   ├── ArmRightPivot (aims weapon forward, recoil kick & melee slash swing)
│   │   └── ArmLeftPivot (supports forend / holds shield in Medieval Mode)
│   ├── LegLeftPivot (hip pitch = +sin(stride_phase) * amp)
│   │   └── KneeLeftPivot (knee bend = max(0, -cos(stride_phase)) * amp * 1.1)
│   └── LegRightPivot (hip pitch = -sin(stride_phase) * amp)
│       └── KneeRightPivot (knee bend = max(0, cos(stride_phase)) * amp * 1.1)
```

### Key Formulas
- **Stride phase**: `stride_phase += (horiz_speed_m / 0.42) * delta * signf(fwd_ratio if absf(fwd_ratio) > 0.1 else 1.0)`
- **Hip swing amplitude**: `amp = clampf(horiz_speed_hu / 240.0, 0.0, 1.0) * (0.35 if is_ducking else 0.68)` radians.
- **Upper-body action layering**: Fire recoil kicks `ArmRightPivot.rotation.x += 0.18`; melee slash sweeps `ArmRightPivot.rotation` (`+0.8 rad` yaw / `-0.5 rad` pitch) independent of lower-body running!
- **Ragdoll Handoff**: On death, `BotController` already spawns `RagdollActor` at `global_position` and `_yaw` with linear velocity + hit impulse — the rig simply hides cleanly as `RagdollActor` takes over.

---

## 6. Performance & `godot-master` Guardrails
- **Zero per-frame allocations**: All pivots cached as typed `Node3D` references in `_ready()`; zero `new()` calls inside `_process` / `_physics_process`.
- **LOD / Distance Culling**: Skip leg/arm sub-joint updates on bots farther than `45m` from camera (`dist_sq > 2025.0`), updating only root yaw.
- **No `AnimationPlayer` / `AnimationTree` bloat**: Because our rigs are 100% procedural (no imported `.glb` skeletons), direct trigonometric + critically-damped `lerpf` transforms in a dedicated `CharacterAnimRig` script are faster, deterministic, and require zero external `.tres`/`.glb` animation clips. If imported GLB characters are added later, swap `CharacterAnimRig` internals to `AnimationTree` (`BlendSpace2D` + upper-body `BoneMask` filter) without changing `BotController` or `PlayerController` interfaces.

---

## 7. Implementation Checklist
- [x] Add landing impact dip (`_land_dip_y`), strafe/surf camera roll, and airborne weapon lag to `PlayerController` & `ViewmodelRig`.
- [x] Add weapon draw/equip dip (`_equip_dip`) to `ViewmodelRig.set_weapon()`.
- [x] Create `features/combat/character_anim_rig.gd` (hierarchical procedural limbs + state-driven idle/walk/run/crouch/jump/ladder/swim + upper-body recoil/melee layering).
- [x] Wire `CharacterAnimRig` into `BotController` (replacing static visual boxes while keeping 4-zone `HitboxZone` Area3Ds intact).
- [x] Verify with `Godot --headless --path . --quit` (0 errors).
