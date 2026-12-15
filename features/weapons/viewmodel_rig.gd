class_name ViewmodelRig
extends Node3D

## Detailed Procedural 3D PBR First-Person Weapon Viewmodel Rig.
## Builds distinct multi-part silhouettes (cylindrical barrels, scopes with lenses,
## curved mags, tritium sights, muzzle brakes, wood/steel/polymer PBR materials,
## medieval bow/arrow/shield/broadsword/banner, and tactical glove anchor)
## with bob, look sway, recoil kick, 3-phase mag/bolt reload, melee slash/stab, and bow draw.

var _weapon_pivot: Node3D
var _mesh_root: Node3D
var _muzzle_flash: MeshInstance3D
var _silencer_mesh: MeshInstance3D
var _mag_mesh: Node3D
var _arrow_mesh: Node3D
var _offhand_shield: Node3D
var _has_offhand_shield: bool = false
var _mag_base_pos: Vector3 = Vector3.ZERO
var _bow_draw: float = 0.0

var _base_offset := Vector3(0.24, -0.22, -0.44)
var _bob_phase: float = 0.0
var _recoil_offset: float = 0.0
var _recoil_pitch: float = 0.0
var _melee_offset: Vector3 = Vector3.ZERO
var _melee_rot: Vector3 = Vector3.ZERO
var _sway_offset: Vector2 = Vector2.ZERO
var _equip_dip: float = 0.0
var _breath_phase: float = 0.0
var _ladder_phase: float = 0.0
var _flash_timer: float = 0.0
var _current_weapon_id: StringName = &""

func _ready() -> void:
	_weapon_pivot = Node3D.new()
	_weapon_pivot.name = "WeaponPivot"
	_weapon_pivot.position = _base_offset
	add_child(_weapon_pivot)

	_mesh_root = Node3D.new()
	_mesh_root.name = "MeshRoot"
	_weapon_pivot.add_child(_mesh_root)

	_muzzle_flash = MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.055
	flash_mesh.height = 0.11
	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1.0, 0.90, 0.48)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.72, 0.22)
	flash_mat.emission_energy_multiplier = 4.2
	flash_mesh.material = flash_mat
	_muzzle_flash.mesh = flash_mesh
	_muzzle_flash.visible = false
	_weapon_pivot.add_child(_muzzle_flash)

func set_weapon(data: WeaponData, silenced: bool = false, offhand_shield: bool = false) -> void:
	if data == null:
		return
	var want_offhand: bool = offhand_shield and data.weapon_id == &"sword"
	if _current_weapon_id == data.weapon_id and _has_offhand_shield == want_offhand:
		if _silencer_mesh != null:
			_silencer_mesh.visible = silenced
		return

	_current_weapon_id = data.weapon_id
	_has_offhand_shield = want_offhand
	_equip_dip = -0.16
	for child: Node in _mesh_root.get_children():
		child.queue_free()
	_silencer_mesh = null
	_mag_mesh = null
	_arrow_mesh = null
	_offhand_shield = null

	# Shared PBR palette
	var primary_mat: StandardMaterial3D = _mat(data.body_color, 0.40, 0.50)
	var steel_mat: StandardMaterial3D = _mat(Color(0.24, 0.26, 0.29), 0.32, 0.78)
	var dark_mat: StandardMaterial3D = _mat(Color(0.10, 0.11, 0.13), 0.58, 0.42)
	var chrome_mat: StandardMaterial3D = _mat(Color(0.78, 0.81, 0.85), 0.20, 0.90)
	var wood_mat: StandardMaterial3D = _mat(Color(0.45, 0.27, 0.13), 0.72, 0.05)
	var gold_mat: StandardMaterial3D = _mat(Color(0.86, 0.68, 0.22), 0.28, 0.80)
	var glove_mat: StandardMaterial3D = _mat(Color(0.14, 0.15, 0.14), 0.85, 0.05)
	var lens_mat: StandardMaterial3D = _mat(Color(0.14, 0.36, 0.58), 0.08, 0.35, Color(0.12, 0.32, 0.55), 0.6)
	var sight_glow: StandardMaterial3D = _mat(Color(0.35, 1.0, 0.45), 0.2, 0.0, Color(0.35, 1.0, 0.45), 2.2)

	# Tactical gloved hand anchor
	_add_box(Vector3(0.068, 0.068, 0.13), Vector3(0.0, -0.095, 0.075), glove_mat)

	match data.weapon_id:
		&"ak47":
			_build_ak47(steel_mat, dark_mat, wood_mat, sight_glow)
		&"m4a1":
			_build_m4a1(steel_mat, dark_mat, sight_glow, silenced)
		&"awp":
			_build_awp(primary_mat, steel_mat, dark_mat, lens_mat)
		&"scout":
			_build_scout(primary_mat, steel_mat, dark_mat, lens_mat)
		&"famas":
			_build_famas(primary_mat, steel_mat, dark_mat, sight_glow)
		&"mp5":
			_build_mp5(steel_mat, dark_mat, sight_glow)
		&"m3":
			_build_m3(steel_mat, dark_mat, wood_mat, gold_mat)
		&"m249":
			_build_m249(primary_mat, steel_mat, dark_mat, gold_mat)
		&"deagle":
			_build_deagle(chrome_mat, dark_mat, sight_glow)
		&"usp":
			_build_usp(steel_mat, dark_mat, sight_glow, silenced)
		&"glock":
			_build_glock(dark_mat, steel_mat, sight_glow)
		&"knife":
			_build_knife(chrome_mat, dark_mat, steel_mat)
		&"sword":
			_build_sword(chrome_mat, wood_mat, gold_mat, steel_mat)
			if want_offhand:
				_build_offhand_shield(wood_mat, gold_mat, steel_mat)
		&"longbow":
			_build_longbow(wood_mat, dark_mat, chrome_mat, gold_mat)
		&"shield":
			_build_shield(wood_mat, gold_mat, steel_mat)
		&"banner":
			_build_banner(wood_mat, gold_mat, primary_mat)
		&"gravgun":
			_build_gravgun(steel_mat, dark_mat, primary_mat)
		&"hegrenade":
			_build_grenade(primary_mat, steel_mat, gold_mat)
		&"c4":
			_build_c4(primary_mat, dark_mat, steel_mat)
		_:
			_build_glock(dark_mat, steel_mat, sight_glow)

func _build_ak47(steel: Material, dark: Material, wood: Material, sight: Material) -> void:
	# Stock, receiver, ribbed dust cover & wood handguard
	_add_box(Vector3(0.044, 0.085, 0.19), Vector3(0.0, -0.025, 0.16), wood)
	_add_box(Vector3(0.052, 0.068, 0.24), Vector3(0.0, 0.0, -0.04), steel)
	_add_box(Vector3(0.046, 0.022, 0.21), Vector3(0.0, 0.042, -0.04), dark)
	_add_box(Vector3(0.054, 0.052, 0.20), Vector3(0.0, -0.004, -0.26), wood)
	_add_box(Vector3(0.044, 0.028, 0.16), Vector3(0.0, 0.032, -0.25), wood)
	# Gas tube, cylindrical barrel & slanted muzzle brake
	_add_cyl(0.011, 0.16, Vector3(0.0, 0.032, -0.34), steel)
	_add_cyl(0.013, 0.34, Vector3(0.0, 0.008, -0.44), steel)
	_add_cyl(0.017, 0.055, Vector3(0.0, 0.008, -0.62), dark)
	# Hooded front sight + rear leaf sight + charging handle
	_add_box(Vector3(0.018, 0.048, 0.022), Vector3(0.0, 0.036, -0.56), dark)
	_add_box(Vector3(0.006, 0.012, 0.006), Vector3(0.0, 0.052, -0.56), sight)
	_add_box(Vector3(0.036, 0.014, 0.014), Vector3(0.036, 0.018, -0.08), steel)
	# Angled wooden pistol grip & trigger guard
	var grip := _add_box(Vector3(0.036, 0.11, 0.046), Vector3(0.0, -0.075, 0.02), wood)
	grip.rotation_degrees.x = 16.0
	_add_box(Vector3(0.026, 0.010, 0.065), Vector3(0.0, -0.050, -0.04), dark)
	# Iconic curved AK banana magazine (grouped so reload animates it as one piece)
	var mag_root := Node3D.new()
	_mag_base_pos = Vector3(0.0, -0.08, -0.155)
	mag_root.position = _mag_base_pos
	_mesh_root.add_child(mag_root)
	var m1 := _add_box_to(mag_root, Vector3(0.034, 0.095, 0.052), Vector3(0.0, 0.015, 0.0), wood)
	m1.rotation_degrees.x = 12.0
	var m2 := _add_box_to(mag_root, Vector3(0.034, 0.095, 0.050), Vector3(0.0, -0.065, -0.028), wood)
	m2.rotation_degrees.x = 28.0
	_mag_mesh = mag_root
	_muzzle_flash.position = Vector3(0.0, 0.008, -0.68)

func _build_m4a1(steel: Material, dark: Material, sight: Material, silenced: bool) -> void:
	# Buffer tube + collapsible stock, flat-top receiver, carry handle
	_add_cyl(0.020, 0.18, Vector3(0.0, 0.005, 0.16), dark)
	_add_box(Vector3(0.042, 0.095, 0.09), Vector3(0.0, -0.02, 0.22), dark)
	_add_box(Vector3(0.052, 0.072, 0.24), Vector3(0.0, 0.002, -0.05), dark)
	_add_box(Vector3(0.028, 0.024, 0.15), Vector3(0.0, 0.058, -0.05), steel)
	_add_box(Vector3(0.010, 0.010, 0.010), Vector3(0.0, 0.065, 0.01), sight)
	# Ribbed tactical handguard, A2 triangle front sight, barrel & flash hider
	_add_cyl(0.030, 0.22, Vector3(0.0, 0.008, -0.28), dark)
	_add_box(Vector3(0.016, 0.058, 0.032), Vector3(0.0, 0.042, -0.44), steel)
	_add_cyl(0.012, 0.26, Vector3(0.0, 0.010, -0.48), steel)
	_add_cyl(0.016, 0.05, Vector3(0.0, 0.010, -0.62), dark)
	# Pistol grip & STANAG magazine
	var grip := _add_box(Vector3(0.036, 0.11, 0.046), Vector3(0.0, -0.075, 0.02), dark)
	grip.rotation_degrees.x = 18.0
	_mag_base_pos = Vector3(0.0, -0.095, -0.125)
	var mag := _add_box(Vector3(0.030, 0.145, 0.056), _mag_base_pos, steel)
	mag.rotation_degrees.x = 8.0
	_mag_mesh = mag
	# Detachable suppressor
	_silencer_mesh = _add_cyl(0.021, 0.22, Vector3(0.0, 0.010, -0.73), dark)
	_silencer_mesh.visible = silenced
	_muzzle_flash.position = Vector3(0.0, 0.010, -0.68)

func _build_awp(chassis: Material, steel: Material, dark: Material, lens: Material) -> void:
	# Iconic olive-drab thumbhole chassis + cheek rest
	_add_box(Vector3(0.054, 0.078, 0.48), Vector3(0.0, -0.012, -0.08), chassis)
	_add_box(Vector3(0.046, 0.032, 0.12), Vector3(0.0, 0.032, 0.12), dark)
	_add_box(Vector3(0.058, 0.048, 0.26), Vector3(0.0, 0.024, -0.04), steel)
	# Heavy fluted barrel + rectangular AWP muzzle brake
	_add_cyl(0.016, 0.50, Vector3(0.0, 0.024, -0.48), steel)
	_add_box(Vector3(0.034, 0.030, 0.075), Vector3(0.0, 0.024, -0.75), dark)
	# Bolt handle + spherical bolt knob
	_add_box(Vector3(0.042, 0.012, 0.012), Vector3(0.042, 0.016, -0.01), steel)
	_add_sphere(0.014, Vector3(0.064, 0.008, -0.01), dark)
	# Elevated sniper scope with rings, front/rear bells & tinted glass lenses
	_add_box(Vector3(0.022, 0.036, 0.016), Vector3(0.0, 0.060, -0.02), dark)
	_add_box(Vector3(0.022, 0.036, 0.016), Vector3(0.0, 0.060, -0.14), dark)
	_add_cyl(0.018, 0.24, Vector3(0.0, 0.082, -0.08), dark)
	_add_cyl(0.026, 0.07, Vector3(0.0, 0.082, -0.21), dark)
	_add_cyl(0.022, 0.05, Vector3(0.0, 0.082, 0.04), dark)
	_add_cyl(0.020, 0.01, Vector3(0.0, 0.082, 0.062), lens)
	# Grip, bipod & box mag
	_add_box(Vector3(0.038, 0.10, 0.046), Vector3(0.0, -0.075, 0.03), chassis)
	_add_cyl(0.008, 0.22, Vector3(-0.034, -0.032, -0.34), dark)
	_add_cyl(0.008, 0.22, Vector3(0.034, -0.032, -0.34), dark)
	_mag_base_pos = Vector3(0.0, -0.072, -0.11)
	_mag_mesh = _add_box(Vector3(0.034, 0.085, 0.068), _mag_base_pos, dark)
	_muzzle_flash.position = Vector3(0.0, 0.024, -0.82)

func _build_scout(chassis: Material, steel: Material, dark: Material, lens: Material) -> void:
	_add_box(Vector3(0.046, 0.068, 0.44), Vector3(0.0, -0.012, -0.06), chassis)
	_add_cyl(0.013, 0.44, Vector3(0.0, 0.018, -0.44), steel)
	_add_box(Vector3(0.034, 0.010, 0.010), Vector3(0.036, 0.016, -0.02), steel)
	# Forward-mounted Scout scope
	_add_cyl(0.015, 0.20, Vector3(0.0, 0.066, -0.14), dark)
	_add_cyl(0.021, 0.05, Vector3(0.0, 0.066, -0.24), dark)
	_add_cyl(0.017, 0.01, Vector3(0.0, 0.066, -0.038), lens)
	_add_box(Vector3(0.034, 0.095, 0.044), Vector3(0.0, -0.07, 0.03), chassis)
	_mag_base_pos = Vector3(0.0, -0.055, -0.10)
	_mag_mesh = _add_box(Vector3(0.030, 0.065, 0.058), _mag_base_pos, dark)
	_muzzle_flash.position = Vector3(0.0, 0.018, -0.69)

func _build_famas(body_mat: Material, steel: Material, dark: Material, sight: Material) -> void:
	# Compact bullpup chassis + iconic arched carry handle
	_add_box(Vector3(0.056, 0.088, 0.36), Vector3(0.0, -0.008, -0.06), body_mat)
	_add_box(Vector3(0.026, 0.020, 0.28), Vector3(0.0, 0.072, -0.08), dark)
	_add_box(Vector3(0.026, 0.042, 0.028), Vector3(0.0, 0.052, 0.04), dark)
	_add_box(Vector3(0.026, 0.042, 0.028), Vector3(0.0, 0.052, -0.20), dark)
	_add_box(Vector3(0.008, 0.010, 0.008), Vector3(0.0, 0.086, -0.20), sight)
	_add_cyl(0.012, 0.24, Vector3(0.0, 0.012, -0.34), steel)
	_add_box(Vector3(0.036, 0.10, 0.044), Vector3(0.0, -0.075, -0.08), dark)
	# Rear bullpup magazine behind grip
	_mag_base_pos = Vector3(0.0, -0.088, 0.06)
	_mag_mesh = _add_box(Vector3(0.032, 0.125, 0.052), _mag_base_pos, steel)
	_muzzle_flash.position = Vector3(0.0, 0.012, -0.49)

func _build_mp5(steel: Material, dark: Material, sight: Material) -> void:
	# Tubular upper receiver + cocking tube + ergonomic forend
	_add_box(Vector3(0.046, 0.064, 0.26), Vector3(0.0, -0.004, -0.07), dark)
	_add_cyl(0.016, 0.28, Vector3(0.0, 0.028, -0.14), steel)
	_add_box(Vector3(0.048, 0.044, 0.14), Vector3(0.0, -0.008, -0.22), dark)
	_add_cyl(0.011, 0.12, Vector3(0.0, 0.006, -0.34), steel)
	_add_cyl(0.014, 0.016, Vector3(0.0, 0.044, -0.30), dark)
	_add_box(Vector3(0.006, 0.010, 0.006), Vector3(0.0, 0.046, -0.30), sight)
	var grip := _add_box(Vector3(0.034, 0.10, 0.044), Vector3(0.0, -0.072, 0.02), dark)
	grip.rotation_degrees.x = 16.0
	_mag_base_pos = Vector3(0.0, -0.105, -0.13)
	var mag := _add_box(Vector3(0.024, 0.15, 0.036), _mag_base_pos, steel)
	mag.rotation_degrees.x = 14.0
	_mag_mesh = mag
	_muzzle_flash.position = Vector3(0.0, 0.006, -0.43)

func _build_m3(steel: Material, dark: Material, wood: Material, brass: Material) -> void:
	_add_box(Vector3(0.044, 0.080, 0.20), Vector3(0.0, -0.028, 0.15), wood)
	_add_box(Vector3(0.052, 0.068, 0.22), Vector3(0.0, 0.0, -0.04), dark)
	# Long cylindrical barrel + under-barrel tube magazine + brass front bead
	_add_cyl(0.016, 0.50, Vector3(0.0, 0.022, -0.38), steel)
	_add_cyl(0.014, 0.44, Vector3(0.0, -0.010, -0.35), dark)
	_add_sphere(0.007, Vector3(0.0, 0.042, -0.61), brass)
	# Ribbed pump forend (animates during reload)
	_mag_base_pos = Vector3(0.0, -0.012, -0.32)
	_mag_mesh = _add_cyl(0.025, 0.17, _mag_base_pos, wood)
	_muzzle_flash.position = Vector3(0.0, 0.022, -0.66)

func _build_m249(body_mat: Material, steel: Material, dark: Material, brass: Material) -> void:
	# Bulky SAW receiver, perforated heat shield, heavy barrel, brass ammo belt & box drum
	_add_box(Vector3(0.076, 0.095, 0.34), Vector3(0.0, 0.005, -0.08), dark)
	_add_box(Vector3(0.068, 0.028, 0.24), Vector3(0.0, 0.062, -0.08), steel)
	_add_box(Vector3(0.058, 0.054, 0.24), Vector3(0.0, 0.012, -0.34), body_mat)
	_add_cyl(0.016, 0.38, Vector3(0.0, 0.018, -0.48), steel)
	_add_cyl(0.022, 0.055, Vector3(0.0, 0.018, -0.67), dark)
	# Brass ammo belt entering left side of feed tray
	_add_box(Vector3(0.042, 0.022, 0.065), Vector3(-0.048, -0.012, -0.14), brass)
	_add_box(Vector3(0.038, 0.105, 0.048), Vector3(0.0, -0.078, 0.03), dark)
	# Large 100-round green box drum magazine
	_mag_base_pos = Vector3(-0.015, -0.095, -0.15)
	_mag_mesh = _add_box(Vector3(0.095, 0.115, 0.115), _mag_base_pos, body_mat)
	_muzzle_flash.position = Vector3(0.0, 0.018, -0.73)

func _build_deagle(chrome: Material, dark: Material, sight: Material) -> void:
	# Heavy triangular-profile chrome slide & ribbed barrel
	_add_box(Vector3(0.048, 0.062, 0.28), Vector3(0.0, 0.012, -0.08), chrome)
	_add_box(Vector3(0.034, 0.020, 0.22), Vector3(0.0, 0.048, -0.11), chrome)
	_add_cyl(0.013, 0.16, Vector3(0.0, 0.022, -0.20), dark)
	_add_box(Vector3(0.008, 0.012, 0.010), Vector3(0.0, 0.062, -0.20), sight)
	_add_box(Vector3(0.032, 0.012, 0.010), Vector3(0.0, 0.060, 0.04), dark)
	var grip := _add_box(Vector3(0.040, 0.115, 0.056), Vector3(0.0, -0.068, 0.02), dark)
	grip.rotation_degrees.x = 14.0
	_mag_base_pos = Vector3(0.0, -0.10, 0.024)
	_mag_mesh = _add_box(Vector3(0.030, 0.085, 0.042), _mag_base_pos, chrome)
	_muzzle_flash.position = Vector3(0.0, 0.022, -0.29)

func _build_usp(steel: Material, dark: Material, sight: Material, silenced: bool) -> void:
	_add_box(Vector3(0.038, 0.044, 0.23), Vector3(0.0, 0.018, -0.06), steel)
	_add_box(Vector3(0.036, 0.028, 0.21), Vector3(0.0, -0.014, -0.05), dark)
	_add_box(Vector3(0.006, 0.010, 0.008), Vector3(0.0, 0.044, -0.16), sight)
	var grip := _add_box(Vector3(0.034, 0.105, 0.048), Vector3(0.0, -0.068, 0.02), dark)
	grip.rotation_degrees.x = 14.0
	_mag_base_pos = Vector3(0.0, -0.095, 0.024)
	_mag_mesh = _add_box(Vector3(0.026, 0.08, 0.036), _mag_base_pos, steel)
	_silencer_mesh = _add_cyl(0.017, 0.18, Vector3(0.0, 0.016, -0.26), dark)
	_silencer_mesh.visible = silenced
	_muzzle_flash.position = Vector3(0.0, 0.016, -0.22)

func _build_glock(dark: Material, steel: Material, sight: Material) -> void:
	_add_box(Vector3(0.038, 0.042, 0.22), Vector3(0.0, 0.016, -0.05), dark)
	_add_box(Vector3(0.036, 0.026, 0.20), Vector3(0.0, -0.014, -0.04), steel)
	_add_box(Vector3(0.006, 0.009, 0.008), Vector3(0.0, 0.041, -0.145), sight)
	var grip := _add_box(Vector3(0.034, 0.105, 0.048), Vector3(0.0, -0.066, 0.02), dark)
	grip.rotation_degrees.x = 17.0
	_mag_base_pos = Vector3(0.0, -0.094, 0.025)
	_mag_mesh = _add_box(Vector3(0.026, 0.082, 0.036), _mag_base_pos, dark)
	_muzzle_flash.position = Vector3(0.0, 0.016, -0.21)

func _build_knife(chrome: Material, dark: Material, steel: Material) -> void:
	_add_cyl(0.018, 0.13, Vector3(0.0, -0.02, 0.03), dark)
	_add_box(Vector3(0.016, 0.068, 0.016), Vector3(0.0, -0.01, -0.04), steel)
	_add_box(Vector3(0.009, 0.038, 0.21), Vector3(0.0, 0.004, -0.15), chrome)
	_add_box(Vector3(0.011, 0.010, 0.17), Vector3(0.0, 0.018, -0.13), steel)
	var tip := _add_box(Vector3(0.008, 0.026, 0.055), Vector3(0.0, -0.002, -0.27), chrome)
	tip.rotation_degrees.x = -18.0
	_muzzle_flash.position = Vector3(0.0, 0.0, -0.28)

func _build_sword(chrome: Material, wood: Material, gold: Material, steel: Material) -> void:
	# Two-handed leather grip, brass pommel, wide angled Claymore crossguard, fullered steel blade
	_add_sphere(0.026, Vector3(0.0, -0.075, 0.11), gold)
	_add_cyl(0.018, 0.19, Vector3(0.0, -0.045, 0.02), wood)
	_add_box(Vector3(0.24, 0.024, 0.028), Vector3(0.0, -0.005, -0.07), gold)
	_add_sphere(0.018, Vector3(-0.125, -0.005, -0.07), gold)
	_add_sphere(0.018, Vector3(0.125, -0.005, -0.07), gold)
	_add_box(Vector3(0.052, 0.014, 0.56), Vector3(0.0, 0.012, -0.36), chrome)
	_add_box(Vector3(0.018, 0.018, 0.42), Vector3(0.0, 0.012, -0.30), steel)
	var tip := _add_box(Vector3(0.034, 0.012, 0.10), Vector3(0.0, 0.012, -0.66), chrome)
	tip.rotation_degrees.y = 45.0
	_muzzle_flash.position = Vector3(0.0, 0.01, -0.65)

func _build_longbow(wood: Material, dark: Material, chrome: Material, gold: Material) -> void:
	# Sculpted wooden riser + leather wrap + recurved limbs + bowstring
	_add_box(Vector3(0.032, 0.18, 0.036), Vector3(-0.09, 0.0, -0.15), dark)
	var top1 := _add_box(Vector3(0.024, 0.22, 0.026), Vector3(-0.09, 0.17, -0.12), wood)
	top1.rotation_degrees.x = 20.0
	var top2 := _add_box(Vector3(0.018, 0.14, 0.020), Vector3(-0.09, 0.32, -0.06), wood)
	top2.rotation_degrees.x = 34.0
	var bot1 := _add_box(Vector3(0.024, 0.22, 0.026), Vector3(-0.09, -0.17, -0.12), wood)
	bot1.rotation_degrees.x = -20.0
	var bot2 := _add_box(Vector3(0.018, 0.14, 0.020), Vector3(-0.09, -0.32, -0.06), wood)
	bot2.rotation_degrees.x = -34.0
	# Taut string
	_add_box(Vector3(0.004, 0.68, 0.004), Vector3(-0.09, 0.0, -0.01), gold)
	# Detailed nocked arrow group (pulls back with _bow_draw)
	var arrow_root := Node3D.new()
	arrow_root.position = Vector3(-0.04, 0.01, -0.18)
	_mesh_root.add_child(arrow_root)
	_add_box_to(arrow_root, Vector3(0.014, 0.014, 0.48), Vector3.ZERO, wood)
	_add_box_to(arrow_root, Vector3(0.032, 0.012, 0.08), Vector3(0.0, 0.0, -0.25), chrome)
	var fletch_mat: StandardMaterial3D = _mat(Color(0.90, 0.22, 0.18), 0.7, 0.0)
	_add_box_to(arrow_root, Vector3(0.055, 0.008, 0.09), Vector3(0.0, 0.0, 0.20), fletch_mat)
	_arrow_mesh = arrow_root

func _build_shield(wood: Material, gold: Material, steel: Material) -> void:
	# Oak kite shield with steel border, embossed gold cross & central boss dome
	_add_shield_parts(_mesh_root, Vector3(-0.08, -0.02, -0.11), wood, gold, steel)

func _build_offhand_shield(wood: Material, gold: Material, steel: Material) -> void:
	# TF2 Demoknight left-arm off-hand shield worn simultaneously with Claymore Broadsword
	_offhand_shield = Node3D.new()
	_offhand_shield.position = Vector3(-0.46, -0.03, 0.02)
	_offhand_shield.rotation_degrees = Vector3(6.0, 26.0, -8.0)
	_mesh_root.add_child(_offhand_shield)
	_add_shield_parts(_offhand_shield, Vector3.ZERO, wood, gold, steel)

func _add_shield_parts(parent: Node3D, base: Vector3, wood: Material, gold: Material, steel: Material) -> void:
	_add_box_to(parent, Vector3(0.34, 0.40, 0.034), base, wood)
	_add_box_to(parent, Vector3(0.37, 0.032, 0.044), base + Vector3(0.0, 0.19, 0.0), steel)
	_add_box_to(parent, Vector3(0.37, 0.032, 0.044), base + Vector3(0.0, -0.19, 0.0), steel)
	_add_box_to(parent, Vector3(0.032, 0.41, 0.044), base + Vector3(-0.17, 0.0, 0.0), steel)
	_add_box_to(parent, Vector3(0.032, 0.41, 0.044), base + Vector3(0.17, 0.0, 0.0), steel)
	_add_box_to(parent, Vector3(0.055, 0.34, 0.042), base + Vector3(0.0, 0.0, -0.005), gold)
	_add_box_to(parent, Vector3(0.28, 0.055, 0.042), base + Vector3(0.0, 0.04, -0.005), gold)
	var boss := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.058
	sm.height = 0.116
	sm.radial_segments = 12
	sm.rings = 6
	sm.material = gold
	boss.mesh = sm
	boss.position = base + Vector3(0.0, 0.04, -0.02)
	parent.add_child(boss)

func _build_banner(wood: Material, gold: Material, cloth: Material) -> void:
	_add_cyl(0.015, 0.52, Vector3(0.0, 0.06, -0.10), wood, true)
	_add_sphere(0.026, Vector3(0.0, 0.34, -0.10), gold)
	_add_box(Vector3(0.22, 0.022, 0.022), Vector3(0.11, 0.28, -0.10), gold)
	_add_box(Vector3(0.20, 0.25, 0.012), Vector3(0.11, 0.14, -0.10), cloth)
	_add_box(Vector3(0.20, 0.026, 0.016), Vector3(0.11, 0.02, -0.10), gold)

func _build_gravgun(steel: Material, dark: Material, orange: Material) -> void:
	var glow: StandardMaterial3D = _mat(Color(1.0, 0.62, 0.18), 0.15, 0.0, Color(1.0, 0.55, 0.12), 3.2)
	_add_box(Vector3(0.11, 0.10, 0.32), Vector3(0.0, 0.0, -0.06), dark)
	_add_cyl(0.052, 0.16, Vector3(0.0, 0.01, -0.22), steel)
	_add_sphere(0.048, Vector3(0.0, 0.01, -0.25), glow)
	# 3 articulated claw prongs around plasma core
	for ang_deg: float in [90.0, 210.0, 330.0]:
		var rad: float = deg_to_rad(ang_deg)
		var ox: float = cos(rad) * 0.072
		var oy: float = sin(rad) * 0.072 + 0.01
		_add_box(Vector3(0.022, 0.022, 0.17), Vector3(ox, oy, -0.28), orange)
		_add_box(Vector3(0.016, 0.016, 0.05), Vector3(ox * 0.72, oy * 0.72, -0.37), glow)

func _build_grenade(olive: Material, steel: Material, brass: Material) -> void:
	_add_sphere(0.062, Vector3(0.0, 0.0, -0.02), olive)
	_add_cyl(0.064, 0.025, Vector3(0.0, 0.0, -0.02), steel, true)
	_add_cyl(0.020, 0.042, Vector3(0.0, 0.065, -0.02), steel, true)
	_add_box(Vector3(0.014, 0.075, 0.012), Vector3(0.045, 0.030, -0.02), steel)
	_add_sphere(0.016, Vector3(-0.032, 0.072, -0.02), brass)

func _build_c4(tan_mat: Material, dark: Material, steel: Material) -> void:
	var led: StandardMaterial3D = _mat(Color(1.0, 0.16, 0.12), 0.2, 0.0, Color(1.0, 0.15, 0.12), 2.5)
	_add_box(Vector3(0.18, 0.068, 0.13), Vector3(0.0, -0.01, -0.04), tan_mat)
	_add_box(Vector3(0.185, 0.072, 0.024), Vector3(0.0, -0.01, -0.075), dark)
	_add_box(Vector3(0.185, 0.072, 0.024), Vector3(0.0, -0.01, -0.005), dark)
	_add_box(Vector3(0.085, 0.016, 0.055), Vector3(0.0, 0.030, -0.04), steel)
	_add_box(Vector3(0.042, 0.010, 0.020), Vector3(-0.018, 0.040, -0.052), led)

func trigger_fire_kick(strength: float, show_flash: bool) -> void:
	_recoil_offset = clampf(_recoil_offset + 0.035 * strength, 0.0, 0.09)
	_recoil_pitch = clampf(_recoil_pitch + 0.07 * strength, 0.0, 0.22)
	if show_flash:
		_flash_timer = 0.045
		_muzzle_flash.visible = true

func trigger_melee_anim(is_stab: bool) -> void:
	if is_stab:
		_melee_offset = Vector3(-0.04, 0.02, -0.22)
		_melee_rot = Vector3(-0.28, 0.12, 0.08)
	else:
		_melee_offset = Vector3(-0.16, -0.04, -0.10)
		_melee_rot = Vector3(-0.12, 0.72, -0.45)

func add_look_sway(delta_xy: Vector2) -> void:
	_sway_offset.x = clampf(_sway_offset.x - delta_xy.x * 0.00025, -0.035, 0.035)
	_sway_offset.y = clampf(_sway_offset.y + delta_xy.y * 0.00025, -0.03, 0.03)

func set_bow_draw(draw_frac: float) -> void:
	_bow_draw = clampf(draw_frac, 0.0, 1.0)
	if _arrow_mesh != null:
		_arrow_mesh.position.z = -0.18 + _bow_draw * 0.16

func update_visuals(
	delta: float,
	horiz_speed_hu: float,
	on_ground: bool,
	is_reloading: bool,
	is_scoped: bool,
	reload_progress: float = 0.0,
	vel_y_hu: float = 0.0,
	is_ducking: bool = false,
	on_ladder: bool = false,
	water_level: int = 0,
	land_dip: float = 0.0,
	is_charging: bool = false
) -> void:
	visible = not is_scoped
	_recoil_offset = lerpf(_recoil_offset, 0.0, minf(delta * 16.0, 1.0))
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(delta * 14.0, 1.0))
	_melee_offset = _melee_offset.lerp(Vector3.ZERO, minf(delta * 13.0, 1.0))
	_melee_rot = _melee_rot.lerp(Vector3.ZERO, minf(delta * 13.0, 1.0))
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, minf(delta * 10.0, 1.0))
	_equip_dip = lerpf(_equip_dip, 0.0, minf(delta * 12.0, 1.0))

	# 3-phase procedural CS 1.6 reload animation (tilt + mag drop -> mag insert -> bolt rack)
	var reload_pos := Vector3.ZERO
	var reload_rot := Vector3.ZERO
	if is_reloading:
		var p: float = clampf(reload_progress, 0.0, 1.0)
		var tilt_amt: float = sin(minf(p / 0.85, 1.0) * PI)
		reload_pos = Vector3(-0.045 * tilt_amt, -0.095 * tilt_amt, 0.03 * tilt_amt)
		reload_rot = Vector3(-0.28 * tilt_amt, 0.22 * tilt_amt, 0.52 * tilt_amt)
		if p > 0.72:
			var rack: float = sin(((p - 0.72) / 0.28) * PI)
			reload_pos.z += 0.065 * rack
			reload_rot.x += 0.12 * rack
		if _mag_mesh != null:
			if p < 0.30:
				var t_out: float = p / 0.30
				_mag_mesh.visible = true
				_mag_mesh.position = _mag_base_pos + Vector3(0.0, -0.18 * t_out, 0.02 * t_out)
			elif p < 0.44:
				_mag_mesh.visible = false
			elif p < 0.72:
				var t_in: float = (p - 0.44) / 0.28
				_mag_mesh.visible = true
				_mag_mesh.position = _mag_base_pos + Vector3(0.0, -0.18 * (1.0 - t_in), 0.02 * (1.0 - t_in))
				if t_in > 0.85:
					reload_pos.y += 0.02 * (1.0 - (t_in - 0.85) / 0.15)
			else:
				_mag_mesh.visible = true
				_mag_mesh.position = _mag_base_pos
	else:
		if _mag_mesh != null:
			_mag_mesh.visible = true
			_mag_mesh.position = _mag_base_pos

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_muzzle_flash.visible = false

	var bob_x: float = 0.0
	var bob_y: float = 0.0
	var move_roll: float = 0.0
	_breath_phase += delta * 2.8
	if on_ladder:
		_ladder_phase += delta * clampf(absf(vel_y_hu) * 0.045, 0.0, 12.0)
		bob_x = sin(_ladder_phase) * 0.018
		bob_y = absf(cos(_ladder_phase)) * 0.012
	elif water_level >= 2:
		bob_x = sin(_breath_phase * 0.9) * 0.010
		bob_y = cos(_breath_phase * 0.9) * 0.014
		move_roll = sin(_breath_phase * 0.9) * 0.045
	elif on_ground and horiz_speed_hu > 20.0:
		var speed_factor: float = clampf(horiz_speed_hu / 250.0, 0.0, 1.4)
		var duck_scale: float = 0.45 if is_ducking else 1.0
		_bob_phase += delta * 9.5 * speed_factor
		bob_x = cos(_bob_phase) * 0.012 * speed_factor * duck_scale
		bob_y = absf(sin(_bob_phase)) * 0.012 * speed_factor * duck_scale
	elif on_ground:
		# Subtle idle breathing sway
		bob_y = sin(_breath_phase) * 0.0025

	var air_lag_y: float = clampf(-vel_y_hu * 0.00012, -0.045, 0.045) if (not on_ground and not on_ladder and water_level < 2) else 0.0
	var crouch_cant: float = -0.10 if (is_ducking and on_ground) else 0.0

	_weapon_pivot.position = _base_offset + _melee_offset + reload_pos + Vector3(
		_sway_offset.x + bob_x,
		_sway_offset.y - bob_y + _equip_dip + air_lag_y + land_dip * 0.35,
		_recoil_offset
	)
	_weapon_pivot.rotation = _melee_rot + reload_rot + Vector3(_recoil_pitch, -_sway_offset.x * 1.6, move_roll + crouch_cant)

	if _offhand_shield != null:
		var target_sp: Vector3 = Vector3(-0.26, 0.04, -0.16) if is_charging else Vector3(-0.46, -0.03, 0.02)
		var target_sr: Vector3 = Vector3(0.0, deg_to_rad(8.0), 0.0) if is_charging else Vector3(deg_to_rad(6.0), deg_to_rad(26.0), deg_to_rad(-8.0))
		_offhand_shield.position = _offhand_shield.position.lerp(target_sp, minf(delta * 14.0, 1.0))
		_offhand_shield.rotation = _offhand_shield.rotation.lerp(target_sr, minf(delta * 14.0, 1.0))

static func _mat(albedo: Color, rough: float, metal: float, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m

func _add_box(size: Vector3, offset: Vector3, mat: Material) -> MeshInstance3D:
	return _add_box_to(_mesh_root, size, offset, mat)

func _add_box_to(parent: Node3D, size: Vector3, offset: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = offset
	parent.add_child(mi)
	return mi

func _add_cyl(radius: float, length: float, offset: Vector3, mat: Material, vertical: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 12
	cm.material = mat
	mi.mesh = cm
	mi.position = offset
	if not vertical:
		mi.rotation_degrees.x = 90.0
	_mesh_root.add_child(mi)
	return mi

func _add_sphere(radius: float, offset: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	sm.material = mat
	mi.mesh = sm
	mi.position = offset
	_mesh_root.add_child(mi)
	return mi
