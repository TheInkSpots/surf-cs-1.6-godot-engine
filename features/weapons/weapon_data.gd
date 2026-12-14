class_name WeaponData
extends Resource

## Data-driven CS 1.6 Weapon specification Resource.
## Always duplicate() if mutating runtime state; static catalog entries are read-only.

enum Slot {
	PRIMARY = 1,
	SECONDARY = 2,
	MELEE = 3,
	UTILITY = 4,
	GRENADE = 5,
	BOMB = 6,
}

enum FireKind {
	HITSCAN = 0,
	MELEE = 1,
	GRENADE = 2,
	BOMB = 3,
	GRAVGUN = 4,
	BOW = 5,
	SHIELD = 6,
	BANNER = 7,
}

@export var weapon_id: StringName = &"usp"
@export var display_name: String = "USP .45"
@export var slot: int = Slot.SECONDARY
@export var fire_kind: int = FireKind.HITSCAN
@export var category: StringName = &"pistols"

# --- Economy ---
@export var price: int = 500
@export var kill_reward: int = 300
@export var team_restriction: int = 0 ## 0 = Both, 1 = T only, 2 = CT only

# --- Movement & Ballistics ---
@export var max_speed_hu: float = 250.0
@export var damage: float = 34.0
@export var armor_ratio: float = 0.505 ## Fraction of damage penetrating Kevlar
@export var fire_interval: float = 0.17
@export var automatic: bool = false
@export var pellets: int = 1
@export var range_m: float = 160.0
@export var penetration_count: int = 1
@export var penetration_max_thickness_m: float = 0.6
@export var penetration_damage_retain: float = 0.45

# --- Magazine & Reload ---
@export var clip_size: int = 12
@export var max_reserve: int = 100
@export var reload_time: float = 2.7

# --- Accuracy & Recoil ---
@export var base_spread: float = 0.008
@export var moving_spread: float = 0.035
@export var scoped_spread: float = 0.0005
@export var recoil_pitch_deg: float = 1.6
@export var recoil_yaw_deg: float = 0.45
@export var recoil_pattern: PackedVector2Array = PackedVector2Array()

# --- Special Modes ---
@export var has_silencer: bool = false
@export var has_burst: bool = false
@export var has_zoom: bool = false
@export var zoom_fov_1: float = 40.0
@export var zoom_fov_2: float = 15.0
@export var sfx_id: StringName = &"shot_pistol"
@export var body_color: Color = Color(0.18, 0.19, 0.22)
