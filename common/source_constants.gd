class_name SourceConstants
extends RefCounted

## GoldSrc / Source Engine physics constants and Hammer <-> Godot Y-up conversions.
## 1 Hammer unit = 0.01905 meters (0.75 inches).

const FIXED_DT: float = 0.01 ## 100 Hz deterministic tick
const HAMMER_TO_METERS: float = 0.01905
const METERS_TO_HAMMER: float = 1.0 / HAMMER_TO_METERS

# --- Standard Source ConVars (Hammer units) ---
const SV_GRAVITY: float = 800.0
const SV_ACCELERATE: float = 5.5
const SV_AIRACCELERATE_SURF: float = 150.0
const SV_AIRACCELERATE_COMP: float = 10.0
const SV_FRICTION: float = 4.0
const SV_STOPSPEED: float = 75.0
const SV_MAXVELOCITY: float = 3500.0
const SV_MAXVELOCITY_SURF: float = 5000.0
const SV_STEPSIZE: float = 18.0
const AIR_SPEED_CAP: float = 30.0 ## Iconic 30 u/s dot-product cap for air-strafing
const JUMP_HEIGHT_HU: float = 45.0 ## sqrt(2 * 800 * 45) ~= 268.328 u/s
const DIST_EPSILON: float = 0.03125 ## 1/32 Hammer unit (2^-5)
const WALKABLE_NORMAL_Y: float = 0.7 ## <= 45.57 deg walkable; < 0.7 = surf ramp
const DUPLICATE_NORMAL_DOT: float = 0.999
const SUBTICK_YAW_STEPS: int = 4

# --- Player Hull Dimensions (Hammer units) ---
const HULL_WIDTH_HU: float = 32.0
const HULL_STAND_HEIGHT_HU: float = 72.0
const HULL_DUCK_HEIGHT_HU: float = 54.0
const EYE_STAND_HEIGHT_HU: float = 64.0
const EYE_DUCK_HEIGHT_HU: float = 46.0
const CROUCH_AIR_SHIFT_HU: float = 9.0

# --- Collision Layer Bitmasks ---
const LAYER_WORLD: int = 1 << 0       ## Layer 1: Static brushes, ramps, stairs
const LAYER_PLAYER_HULL: int = 1 << 1 ## Layer 2: Player & Bot movement hulls
const LAYER_HITBOX: int = 1 << 2      ## Layer 3: 4-zone Area3D hitboxes
const LAYER_PROPS: int = 1 << 3       ## Layer 4: Dynamic Jolt RigidBody3D props & grenades
const LAYER_TRIGGERS: int = 1 << 4    ## Layer 5: BuyZones, BombTargets, Surf triggers

# --- Enums ---
enum Team {
	SPECTATOR = 0,
	TERRORIST = 1,
	COUNTER_TERRORIST = 2,
}

enum MapType {
	SURF = 0,
	BOMB = 1,
	MEDIEVAL = 2,
}

enum HitGroup {
	CHEST = 0,
	HEAD = 1,
	STOMACH = 2,
	LEGS = 3,
}

enum RoundPhase {
	INVULNERABLE_TIME = 0,
	LIVE_ROUND = 1,
	BOMB_PLANTED = 2,
	ROUND_END = 3,
}

static func hitgroup_multiplier(hit_group: int) -> float:
	match hit_group:
		HitGroup.HEAD:
			return 4.0
		HitGroup.STOMACH:
			return 1.25
		HitGroup.LEGS:
			return 0.75
		_:
			return 1.0

static func hu_to_m(hammer_units: float) -> float:
	return hammer_units * HAMMER_TO_METERS

static func m_to_hu(meters: float) -> float:
	return meters * METERS_TO_HAMMER

static func hu_vec_to_m(v_hu: Vector3) -> Vector3:
	return v_hu * HAMMER_TO_METERS

static func m_vec_to_hu(v_m: Vector3) -> Vector3:
	return v_m * METERS_TO_HAMMER
