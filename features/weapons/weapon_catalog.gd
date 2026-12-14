class_name WeaponCatalog
extends RefCounted

## Static O(1) StringName-keyed catalog of authentic CS 1.6 weapons & items.

static var _weapons: Dictionary = {}

static func get_weapon(weapon_id: StringName) -> WeaponData:
	_ensure_initialized()
	if _weapons.has(weapon_id):
		return _weapons[weapon_id] as WeaponData
	return _weapons[&"knife"] as WeaponData

static func get_all_ids() -> Array[StringName]:
	_ensure_initialized()
	var ids: Array[StringName] = []
	for key: Variant in _weapons.keys():
		ids.append(key as StringName)
	return ids

static func get_buyable_by_category(category: StringName) -> Array[WeaponData]:
	_ensure_initialized()
	var list: Array[WeaponData] = []
	for data: Variant in _weapons.values():
		var w := data as WeaponData
		if w != null and w.category == category and w.price > 0:
			list.append(w)
	return list

static func _ensure_initialized() -> void:
	if not _weapons.is_empty():
		return

	# --- PISTOLS (Slot 2) ---
	_register(_make(
		&"glock", "Glock-18", WeaponData.Slot.SECONDARY, WeaponData.FireKind.HITSCAN, &"pistols",
		400, 300, 0, 250.0, 25.0, 0.47, 0.15, false, 1, 140.0, 20, 120, 2.2,
		0.010, 0.032, 0.010, 1.3, 0.35, false, true, false, &"shot_pistol", Color(0.16, 0.17, 0.19)
	))
	_register(_make(
		&"usp", "USP .45", WeaponData.Slot.SECONDARY, WeaponData.FireKind.HITSCAN, &"pistols",
		500, 300, 0, 250.0, 34.0, 0.505, 0.17, false, 1, 145.0, 12, 100, 2.7,
		0.007, 0.030, 0.007, 1.5, 0.30, true, false, false, &"shot_pistol", Color(0.22, 0.23, 0.26)
	))
	_register(_make(
		&"deagle", "Desert Eagle", WeaponData.Slot.SECONDARY, WeaponData.FireKind.HITSCAN, &"pistols",
		650, 300, 0, 250.0, 54.0, 0.93, 0.28, false, 1, 160.0, 7, 35, 2.2,
		0.006, 0.048, 0.006, 3.2, 0.65, false, false, false, &"shot_deagle", Color(0.68, 0.70, 0.74)
	))

	# --- SHOTGUNS (Slot 1) ---
	_register(_make(
		&"m3", "M3 Super 90", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"shotguns",
		1700, 300, 0, 230.0, 20.0, 0.50, 0.88, false, 9, 45.0, 8, 32, 2.8,
		0.055, 0.075, 0.055, 4.2, 0.9, false, false, false, &"shot_shotgun", Color(0.20, 0.20, 0.22)
	))

	# --- SMGS (Slot 1) ---
	var mp5 := _make(
		&"mp5", "MP5 Navy", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"smgs",
		1500, 300, 0, 250.0, 26.0, 0.50, 0.08, true, 1, 130.0, 30, 120, 2.6,
		0.012, 0.032, 0.012, 1.1, 0.45, false, false, false, &"shot_smg", Color(0.15, 0.16, 0.18)
	)
	mp5.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.8), Vector2(0.1, 1.0), Vector2(-0.2, 1.1), Vector2(0.35, 1.1),
		Vector2(-0.4, 0.9), Vector2(0.45, 0.8), Vector2(-0.35, 0.7), Vector2(0.2, 0.6)
	])
	_register(mp5)

	# --- RIFLES & SNIPERS (Slot 1) ---
	var famas := _make(
		&"famas", "FAMAS", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"rifles",
		2250, 300, SourceConstants.Team.COUNTER_TERRORIST, 240.0, 30.0, 0.70, 0.09, true, 1, 165.0, 25, 90, 3.0,
		0.007, 0.045, 0.007, 1.5, 0.55, false, true, false, &"shot_rifle", Color(0.22, 0.24, 0.26)
	)
	famas.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 1.1), Vector2(-0.15, 1.4), Vector2(0.25, 1.5), Vector2(-0.35, 1.3),
		Vector2(0.45, 1.1), Vector2(0.3, 0.9), Vector2(-0.4, 0.8)
	])
	_register(famas)

	var ak47 := _make(
		&"ak47", "AK-47", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"rifles",
		2500, 300, SourceConstants.Team.TERRORIST, 221.0, 36.0, 0.775, 0.0955, true, 1, 180.0, 30, 90, 2.5,
		0.005, 0.055, 0.005, 2.1, 0.65, false, false, false, &"shot_ak", Color(0.42, 0.26, 0.14)
	)
	ak47.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 1.4), Vector2(0.15, 1.9), Vector2(-0.2, 2.2), Vector2(0.4, 2.3),
		Vector2(0.65, 1.8), Vector2(-0.85, 1.5), Vector2(-1.1, 1.1), Vector2(0.95, 0.9),
		Vector2(0.7, 0.7), Vector2(-0.6, 0.6)
	])
	_register(ak47)

	var m4a1 := _make(
		&"m4a1", "M4A1 Carbine", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"rifles",
		3100, 300, SourceConstants.Team.COUNTER_TERRORIST, 230.0, 33.0, 0.70, 0.0875, true, 1, 180.0, 30, 90, 3.0,
		0.0045, 0.048, 0.0045, 1.65, 0.50, true, false, false, &"shot_m4", Color(0.18, 0.19, 0.21)
	)
	m4a1.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 1.2), Vector2(-0.1, 1.5), Vector2(0.2, 1.7), Vector2(0.35, 1.6),
		Vector2(-0.55, 1.3), Vector2(-0.7, 1.0), Vector2(0.6, 0.8), Vector2(0.5, 0.7)
	])
	_register(m4a1)

	var scout := _make(
		&"scout", "Steyr Scout", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"rifles",
		2750, 300, 0, 250.0, 75.0, 0.85, 1.25, false, 1, 220.0, 10, 90, 2.0,
		0.048, 0.065, 0.0004, 2.6, 0.30, false, false, true, &"shot_rifle", Color(0.32, 0.35, 0.30)
	)
	scout.zoom_fov_1 = 40.0
	scout.zoom_fov_2 = 15.0
	_register(scout)

	var awp := _make(
		&"awp", "AWP Magnum", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"rifles",
		4750, 300, 0, 210.0, 115.0, 0.975, 1.45, false, 1, 240.0, 10, 30, 3.6,
		0.080, 0.110, 0.0002, 4.5, 0.45, false, false, true, &"shot_awp", Color(0.22, 0.34, 0.22)
	)
	awp.zoom_fov_1 = 40.0
	awp.zoom_fov_2 = 12.0
	_register(awp)

	# --- MACHINE GUNS (Slot 1) ---
	var m249 := _make(
		&"m249", "M249 PARA", WeaponData.Slot.PRIMARY, WeaponData.FireKind.HITSCAN, &"mgs",
		5750, 300, 0, 220.0, 32.0, 0.80, 0.10, true, 1, 165.0, 100, 200, 4.5,
		0.014, 0.068, 0.014, 2.0, 0.95, false, false, false, &"shot_rifle", Color(0.24, 0.25, 0.23)
	)
	_register(m249)

	# --- MELEE (Slot 3) ---
	_register(_make(
		&"knife", "Tactical Knife", WeaponData.Slot.MELEE, WeaponData.FireKind.MELEE, &"melee",
		0, 1500, 0, 250.0, 30.0, 0.85, 0.40, false, 1, 2.35, 0, 0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, &"knife_swing", Color(0.72, 0.76, 0.80)
	))

	# --- GRAVITY GUN (Slot 4 — Sandbox VPhysics tool) ---
	_register(_make(
		&"gravgun", "Gravity Gun", WeaponData.Slot.UTILITY, WeaponData.FireKind.GRAVGUN, &"utility",
		0, 300, 0, 250.0, 0.0, 1.0, 0.35, false, 1, 12.0, 0, 0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, &"knife_swing", Color(0.82, 0.45, 0.12)
	))

	# --- HE GRENADE (Slot 5) ---
	_register(_make(
		&"hegrenade", "HE Grenade", WeaponData.Slot.GRENADE, WeaponData.FireKind.GRENADE, &"equipment",
		300, 300, 0, 250.0, 98.0, 0.60, 1.0, false, 1, 30.0, 1, 0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, &"knife_swing", Color(0.24, 0.34, 0.20)
	))

	# --- C4 EXPLOSIVE (Slot 6 — Terrorist only on BOMB maps) ---
	_register(_make(
		&"c4", "C4 Explosive", WeaponData.Slot.BOMB, WeaponData.FireKind.BOMB, &"bomb",
		0, 0, SourceConstants.Team.TERRORIST, 250.0, 0.0, 1.0, 0.5, false, 1, 0.0, 1, 0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, &"c4_beep", Color(0.32, 0.30, 0.24)
	))

	# --- TF2 MEDIEVAL MODE ARSENAL ---
	_register(_make(
		&"longbow", "Huntsman Longbow", WeaponData.Slot.PRIMARY, WeaponData.FireKind.BOW, &"medieval",
		0, 300, 0, 240.0, 115.0, 0.85, 0.75, false, 1, 120.0, 1, 24, 0.9,
		0.0, 0.0, 0.0, 0.8, 0.15, false, false, false, &"bow_release", Color(0.46, 0.28, 0.14)
	))
	_register(_make(
		&"shield", "Chargin' Shield", WeaponData.Slot.SECONDARY, WeaponData.FireKind.SHIELD, &"medieval",
		0, 300, 0, 245.0, 55.0, 0.90, 0.65, false, 1, 2.4, 0, 0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, &"shield_charge", Color(0.36, 0.24, 0.14)
	))
	_register(_make(
		&"sword", "Claymore Broadsword", WeaponData.Slot.MELEE, WeaponData.FireKind.MELEE, &"medieval",
		0, 600, 0, 250.0, 55.0, 0.90, 0.60, false, 1, 3.0, 0, 0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, &"sword_swing", Color(0.76, 0.80, 0.86)
	))
	_register(_make(
		&"banner", "Buff War Banner", WeaponData.Slot.UTILITY, WeaponData.FireKind.BANNER, &"medieval",
		0, 300, 0, 250.0, 0.0, 1.0, 1.0, false, 1, 0.0, 1, 0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, &"war_horn", Color(0.82, 0.22, 0.18)
	))

static func _register(data: WeaponData) -> void:
	# Assign CS 1.6 wallbang penetration tiers by weapon type
	match data.weapon_id:
		&"awp":
			data.penetration_count = 3
			data.penetration_max_thickness_m = 2.2
			data.penetration_damage_retain = 0.75
		&"ak47", &"m249", &"scout", &"deagle":
			data.penetration_count = 2
			data.penetration_max_thickness_m = 1.5
			data.penetration_damage_retain = 0.65
		&"m4a1", &"famas":
			data.penetration_count = 2
			data.penetration_max_thickness_m = 1.4
			data.penetration_damage_retain = 0.60
		&"mp5", &"usp", &"glock":
			data.penetration_count = 1
			data.penetration_max_thickness_m = 0.6
			data.penetration_damage_retain = 0.45
		_:
			data.penetration_count = 0
			data.penetration_max_thickness_m = 0.0
			data.penetration_damage_retain = 0.0
	_weapons[data.weapon_id] = data

static func _make(
	id: StringName,
	label: String,
	slot: int,
	kind: int,
	cat: StringName,
	price: int,
	reward: int,
	team_only: int,
	max_spd: float,
	dmg: float,
	armor_rat: float,
	interval: float,
	is_auto: bool,
	pellets: int,
	rng_m: float,
	clip: int,
	reserve: int,
	reload_t: float,
	spread_base: float,
	spread_move: float,
	spread_scope: float,
	rec_pitch: float,
	rec_yaw: float,
	silencer: bool,
	burst: bool,
	zoom: bool,
	sfx: StringName,
	col: Color
) -> WeaponData:
	var w := WeaponData.new()
	w.weapon_id = id
	w.display_name = label
	w.slot = slot
	w.fire_kind = kind
	w.category = cat
	w.price = price
	w.kill_reward = reward
	w.team_restriction = team_only
	w.max_speed_hu = max_spd
	w.damage = dmg
	w.armor_ratio = armor_rat
	w.fire_interval = interval
	w.automatic = is_auto
	w.pellets = pellets
	w.range_m = rng_m
	w.clip_size = clip
	w.max_reserve = reserve
	w.reload_time = reload_t
	w.base_spread = spread_base
	w.moving_spread = spread_move
	w.scoped_spread = spread_scope
	w.recoil_pitch_deg = rec_pitch
	w.recoil_yaw_deg = rec_yaw
	w.has_silencer = silencer
	w.has_burst = burst
	w.has_zoom = zoom
	w.sfx_id = sfx
	w.body_color = col
	return w
