class_name ViewmodelRig
extends Node3D

## Procedural 3D PBR first-person weapon viewmodel rig.
## Renders distinct silhouettes for all CS 1.6 weapons + Gravity Gun + C4 + HE,
## with procedural movement bob, mouse look sway, recoil kick, reload dip, and muzzle flash.

var _weapon_pivot: Node3D
var _mesh_root: Node3D
var _muzzle_flash: MeshInstance3D
var _silencer_mesh: MeshInstance3D
var _mag_mesh: MeshInstance3D
var _arrow_mesh: MeshInstance3D
var _mag_base_pos: Vector3 = Vector3.ZERO
var _bow_draw: float = 0.0

var _base_offset := Vector3(0.24, -0.22, -0.44)
var _bob_phase: float = 0.0
var _recoil_offset: float = 0.0
var _recoil_pitch: float = 0.0
var _melee_offset: Vector3 = Vector3.ZERO
var _melee_rot: Vector3 = Vector3.ZERO
var _sway_offset: Vector2 = Vector2.ZERO
var _reload_dip: float = 0.0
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
	flash_mat.albedo_color = Color(1.0, 0.88, 0.45)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.72, 0.22)
	flash_mat.emission_energy_multiplier = 4.0
	flash_mesh.material = flash_mat
	_muzzle_flash.mesh = flash_mesh
	_muzzle_flash.visible = false
	_weapon_pivot.add_child(_muzzle_flash)

func set_weapon(data: WeaponData, silenced: bool = false) -> void:
	if data == null:
		return
	if _current_weapon_id == data.weapon_id:
		if _silencer_mesh != null:
			_silencer_mesh.visible = silenced
		return

	_current_weapon_id = data.weapon_id
	for child: Node in _mesh_root.get_children():
		child.queue_free()
	_silencer_mesh = null
	_mag_mesh = null
	_arrow_mesh = null

	var primary_mat := StandardMaterial3D.new()
	primary_mat.albedo_color = data.body_color
	primary_mat.roughness = 0.42
	primary_mat.metallic = 0.45

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.11, 0.12, 0.14)
	dark_mat.roughness = 0.55
	dark_mat.metallic = 0.5

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.45, 0.28, 0.14)
	accent_mat.roughness = 0.7

	match data.fire_kind:
		WeaponData.FireKind.MELEE:
			if data.weapon_id == &"sword":
				# Claymore Broadsword (pommel, grip, crossguard, long steel blade)
				_add_box(Vector3(0.032, 0.032, 0.16), Vector3(0.0, -0.05, 0.04), accent_mat)
				_add_box(Vector3(0.18, 0.028, 0.03), Vector3(0.0, 0.0, -0.04), dark_mat)
				_add_box(Vector3(0.045, 0.016, 0.52), Vector3(0.0, 0.04, -0.30), primary_mat)
			else:
				_add_box(Vector3(0.03, 0.03, 0.12), Vector3(0.0, -0.02, 0.02), dark_mat)
				_add_box(Vector3(0.012, 0.035, 0.22), Vector3(0.0, 0.0, -0.14), primary_mat)
			_muzzle_flash.position = Vector3(0.0, 0.0, -0.25)
		WeaponData.FireKind.BOW:
			# Curved Wooden Longbow + Nocked Arrow
			_add_box(Vector3(0.028, 0.22, 0.032), Vector3(-0.08, 0.0, -0.14), primary_mat)
			var top_limb := _add_box(Vector3(0.024, 0.24, 0.026), Vector3(-0.08, 0.19, -0.10), primary_mat)
			top_limb.rotation_degrees.x = 22.0
			var bot_limb := _add_box(Vector3(0.024, 0.24, 0.026), Vector3(-0.08, -0.19, -0.10), primary_mat)
			bot_limb.rotation_degrees.x = -22.0
			_arrow_mesh = _add_box(Vector3(0.018, 0.018, 0.44), Vector3(-0.04, 0.01, -0.18), dark_mat)
		WeaponData.FireKind.SHIELD:
			# Heraldic War Shield with gold border trim
			var gold_mat := StandardMaterial3D.new()
			gold_mat.albedo_color = Color(0.85, 0.68, 0.22)
			gold_mat.metallic = 0.65
			gold_mat.roughness = 0.35
			_add_box(Vector3(0.32, 0.38, 0.035), Vector3(-0.08, -0.02, -0.10), primary_mat)
			_add_box(Vector3(0.35, 0.035, 0.042), Vector3(-0.08, 0.16, -0.10), gold_mat)
			_add_box(Vector3(0.08, 0.08, 0.055), Vector3(-0.08, 0.0, -0.11), gold_mat)
		WeaponData.FireKind.BANNER:
			# War Horn & Team Banner Pole
			_add_box(Vector3(0.026, 0.44, 0.026), Vector3(0.0, 0.04, -0.10), accent_mat)
			_add_box(Vector3(0.18, 0.22, 0.014), Vector3(0.09, 0.14, -0.10), primary_mat)
		WeaponData.FireKind.GRENADE:
			var sp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.065
			sm.height = 0.13
			sm.material = primary_mat
			sp.mesh = sm
			_mesh_root.add_child(sp)
			_add_box(Vector3(0.025, 0.04, 0.025), Vector3(0.0, 0.075, 0.0), dark_mat)
		WeaponData.FireKind.BOMB:
			_add_box(Vector3(0.16, 0.07, 0.12), Vector3(0.0, -0.02, -0.02), primary_mat)
			var led_mat := StandardMaterial3D.new()
			led_mat.albedo_color = Color(1.0, 0.15, 0.12)
			led_mat.emission_enabled = true
			led_mat.emission = Color(1.0, 0.15, 0.12)
			led_mat.emission_energy_multiplier = 2.0
			_add_box(Vector3(0.05, 0.015, 0.03), Vector3(0.0, 0.02, -0.02), led_mat)
		WeaponData.FireKind.GRAVGUN:
			_add_box(Vector3(0.10, 0.10, 0.34), Vector3(0.0, 0.0, -0.08), dark_mat)
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(1.0, 0.55, 0.15)
			glow.emission_enabled = true
			glow.emission = Color(1.0, 0.55, 0.15)
			glow.emission_energy_multiplier = 2.5
			_add_box(Vector3(0.05, 0.05, 0.14), Vector3(0.0, 0.01, -0.20), glow)
			_add_box(Vector3(0.02, 0.02, 0.14), Vector3(-0.06, 0.05, -0.26), primary_mat)
			_add_box(Vector3(0.02, 0.02, 0.14), Vector3(0.06, 0.05, -0.26), primary_mat)
			_add_box(Vector3(0.02, 0.02, 0.14), Vector3(0.0, -0.06, -0.26), primary_mat)
		_:
			var is_pistol: bool = data.slot == WeaponData.Slot.SECONDARY
			var body_len: float = 0.24 if is_pistol else 0.52
			var barrel_len: float = 0.12 if is_pistol else 0.28
			_add_box(Vector3(0.055, 0.07, body_len), Vector3(0.0, 0.0, -body_len * 0.35), primary_mat)
			_add_box(Vector3(0.026, 0.026, barrel_len), Vector3(0.0, 0.015, -body_len * 0.8 - barrel_len * 0.3), dark_mat)
			_add_box(Vector3(0.04, 0.11, 0.05), Vector3(0.0, -0.07, 0.02), dark_mat)
			if not is_pistol:
				_mag_base_pos = Vector3(0.0, -0.08, -0.16)
				_mag_mesh = _add_box(Vector3(0.038, 0.13, 0.055), _mag_base_pos, accent_mat if data.weapon_id == &"ak47" else dark_mat)
			else:
				_mag_base_pos = Vector3(0.0, -0.095, 0.02)
				_mag_mesh = _add_box(Vector3(0.028, 0.08, 0.036), _mag_base_pos, dark_mat)
			if data.has_zoom:
				_add_box(Vector3(0.04, 0.04, 0.20), Vector3(0.0, 0.065, -0.14), dark_mat)
			if data.has_silencer:
				_silencer_mesh = _add_box(Vector3(0.034, 0.034, 0.18), Vector3(0.0, 0.015, -body_len * 0.85 - barrel_len * 0.7), dark_mat)
				_silencer_mesh.visible = silenced
			_muzzle_flash.position = Vector3(0.0, 0.015, -body_len * 0.85 - barrel_len * 0.65)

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

func update_visuals(delta: float, horiz_speed_hu: float, on_ground: bool, is_reloading: bool, is_scoped: bool, reload_progress: float = 0.0) -> void:
	visible = not is_scoped
	_recoil_offset = lerpf(_recoil_offset, 0.0, minf(delta * 16.0, 1.0))
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(delta * 14.0, 1.0))
	_melee_offset = _melee_offset.lerp(Vector3.ZERO, minf(delta * 13.0, 1.0))
	_melee_rot = _melee_rot.lerp(Vector3.ZERO, minf(delta * 13.0, 1.0))
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, minf(delta * 10.0, 1.0))

	# 3-phase procedural CS 1.6 reload animation (tilt + mag drop -> mag insert -> bolt rack)
	var reload_pos := Vector3.ZERO
	var reload_rot := Vector3.ZERO
	if is_reloading:
		var p: float = clampf(reload_progress, 0.0, 1.0)
		var tilt_amt: float = sin(minf(p / 0.85, 1.0) * PI)
		reload_pos = Vector3(-0.045 * tilt_amt, -0.095 * tilt_amt, 0.03 * tilt_amt)
		reload_rot = Vector3(-0.28 * tilt_amt, 0.22 * tilt_amt, 0.52 * tilt_amt)
		# Bolt/slide rack kick in final 25% of reload
		if p > 0.72:
			var rack: float = sin(((p - 0.72) / 0.28) * PI)
			reload_pos.z += 0.065 * rack
			reload_rot.x += 0.12 * rack
		# Animate magazine ejecting down and reinserting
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
	if on_ground and horiz_speed_hu > 25.0:
		var speed_factor: float = clampf(horiz_speed_hu / 250.0, 0.0, 1.4)
		_bob_phase += delta * 9.5 * speed_factor
		bob_x = cos(_bob_phase) * 0.012 * speed_factor
		bob_y = absf(sin(_bob_phase)) * 0.012 * speed_factor

	_weapon_pivot.position = _base_offset + _melee_offset + reload_pos + Vector3(
		_sway_offset.x + bob_x,
		_sway_offset.y - bob_y,
		_recoil_offset
	)
	_weapon_pivot.rotation = _melee_rot + reload_rot + Vector3(_recoil_pitch, -_sway_offset.x * 1.6, 0.0)

func _add_box(size: Vector3, offset: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = offset
	_mesh_root.add_child(mi)
	return mi
