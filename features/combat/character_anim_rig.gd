class_name CharacterAnimRig
extends Node3D

## Procedural 3D Articulated Character Locomotion Rig (Godot 4.8+ / godot-master).
## Hierarchical limbs (Pelvis -> Torso -> Head / Arms, Left/Right Hip -> Knee) driven by
## local-space velocity projection (PlayerAnimBridge pattern), with upper-body recoil/melee
## layering, zero per-frame allocations, and 45m LOD culling.

var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _leg_l: Node3D
var _knee_l: Node3D
var _leg_r: Node3D
var _knee_r: Node3D
var _body_mat: StandardMaterial3D

var _stride_phase: float = 0.0
var _breath_phase: float = 0.0
var _recoil_kick: float = 0.0
var _melee_swing: float = 0.0

func build_rig(base_color: Color, weapon_id: StringName = &"m4a1") -> void:
	for c: Node in get_children():
		c.queue_free()

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = base_color
	_body_mat.roughness = 0.72

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.15, 0.16, 0.19)
	dark_mat.roughness = 0.80

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.68, 0.56)
	skin_mat.roughness = 0.75

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.72, 0.76, 0.82)
	steel_mat.metallic = 0.75
	steel_mat.roughness = 0.30

	# Pelvis root at hip height (0.58m)
	_pelvis = Node3D.new()
	_pelvis.position = Vector3(0.0, 0.58, 0.0)
	add_child(_pelvis)

	# Torso & Head
	_torso = Node3D.new()
	_pelvis.add_child(_torso)
	_add_box(_torso, Vector3(0.42, 0.50, 0.24), Vector3(0.0, 0.26, 0.0), _body_mat)

	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.54, 0.0)
	_torso.add_child(_head)
	_add_box(_head, Vector3(0.23, 0.23, 0.23), Vector3(0.0, 0.12, 0.0), skin_mat)
	_add_box(_head, Vector3(0.25, 0.11, 0.25), Vector3(0.0, 0.21, 0.0), _body_mat)

	# Right Arm + Weapon Silhouette
	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.26, 0.44, 0.0)
	_torso.add_child(_arm_r)
	_add_box(_arm_r, Vector3(0.12, 0.12, 0.34), Vector3(0.0, -0.04, -0.15), _body_mat)
	if weapon_id == &"sword":
		_add_box(_arm_r, Vector3(0.05, 0.02, 0.68), Vector3(0.0, -0.02, -0.58), steel_mat)
		_add_box(_arm_r, Vector3(0.18, 0.03, 0.03), Vector3(0.0, -0.02, -0.28), dark_mat)
	elif weapon_id == &"longbow":
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.46, 0.28, 0.14)
		_add_box(_arm_r, Vector3(0.04, 0.66, 0.04), Vector3(-0.04, 0.04, -0.34), wood)
	else:
		_add_box(_arm_r, Vector3(0.06, 0.08, 0.58), Vector3(0.0, -0.02, -0.38), dark_mat)

	# Left Arm (forend support, or off-hand Chargin' Shield for Medieval Sword Knights)
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.26, 0.44, 0.0)
	_torso.add_child(_arm_l)
	_add_box(_arm_l, Vector3(0.12, 0.12, 0.34), Vector3(0.06, -0.05, -0.16), _body_mat)
	if weapon_id == &"sword":
		var sh_wood := StandardMaterial3D.new()
		sh_wood.albedo_color = Color(0.38, 0.24, 0.13)
		var sh_gold := StandardMaterial3D.new()
		sh_gold.albedo_color = Color(0.85, 0.68, 0.22)
		sh_gold.metallic = 0.75
		_add_box(_arm_l, Vector3(0.34, 0.42, 0.05), Vector3(-0.04, -0.04, -0.34), sh_wood)
		_add_box(_arm_l, Vector3(0.07, 0.34, 0.065), Vector3(-0.04, -0.04, -0.345), sh_gold)
		_add_box(_arm_l, Vector3(0.26, 0.07, 0.065), Vector3(-0.04, 0.0, -0.345), sh_gold)

	# Left & Right Articulated Legs (Hip -> Upper Leg -> Knee -> Lower Leg)
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.12, 0.0, 0.0)
	_pelvis.add_child(_leg_l)
	_add_box(_leg_l, Vector3(0.16, 0.30, 0.18), Vector3(0.0, -0.15, 0.0), dark_mat)
	_knee_l = Node3D.new()
	_knee_l.position = Vector3(0.0, -0.30, 0.0)
	_leg_l.add_child(_knee_l)
	_add_box(_knee_l, Vector3(0.15, 0.28, 0.17), Vector3(0.0, -0.14, 0.0), dark_mat)

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.12, 0.0, 0.0)
	_pelvis.add_child(_leg_r)
	_add_box(_leg_r, Vector3(0.16, 0.30, 0.18), Vector3(0.0, -0.15, 0.0), dark_mat)
	_knee_r = Node3D.new()
	_knee_r.position = Vector3(0.0, -0.30, 0.0)
	_leg_r.add_child(_knee_r)
	_add_box(_knee_r, Vector3(0.15, 0.28, 0.17), Vector3(0.0, -0.14, 0.0), dark_mat)

func set_body_color(col: Color) -> void:
	if _body_mat != null:
		_body_mat.albedo_color = col

func set_hit_flash(active: bool) -> void:
	if _body_mat == null:
		return
	_body_mat.emission_enabled = active
	if active:
		_body_mat.emission = Color(1.0, 0.15, 0.12)
		_body_mat.emission_energy_multiplier = 1.8

func trigger_fire_kick() -> void:
	_recoil_kick = minf(_recoil_kick + 0.22, 0.38)

func trigger_melee_swing() -> void:
	_melee_swing = 1.0

func update_locomotion(
	delta: float,
	actor_yaw: float,
	actor_pitch: float,
	vel_hu: Vector3,
	on_ground: bool,
	is_ducking: bool,
	skip_subjoints: bool = false
) -> void:
	rotation.y = actor_yaw
	if skip_subjoints or _pelvis == null:
		return

	_breath_phase += delta * 2.5
	_recoil_kick = lerpf(_recoil_kick, 0.0, minf(delta * 14.0, 1.0))
	_melee_swing = lerpf(_melee_swing, 0.0, minf(delta * 9.0, 1.0))

	# PlayerAnimBridge local-space velocity projection
	var yaw_basis := Basis(Vector3.UP, actor_yaw)
	var local_vel_hu: Vector3 = yaw_basis.inverse() * vel_hu
	var horiz_hu: float = Vector2(vel_hu.x, vel_hu.z).length()
	var fwd_ratio: float = clampf(-local_vel_hu.z / 240.0, -1.0, 1.5)
	var strafe_ratio: float = clampf(local_vel_hu.x / 240.0, -1.0, 1.0)

	var target_pelvis_y: float = 0.36 if is_ducking else 0.58
	var target_torso_pitch: float = -0.24 if is_ducking else 0.0
	var target_torso_yaw: float = 0.0
	var target_torso_roll: float = -0.10 * strafe_ratio

	if not on_ground:
		# CS 1.6 airborne tucked-knees jump pose
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.52, minf(delta * 12.0, 1.0))
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.36, minf(delta * 12.0, 1.0))
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.85, minf(delta * 12.0, 1.0))
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.65, minf(delta * 12.0, 1.0))
	elif horiz_hu > 15.0:
		var dir_sign: float = -1.0 if fwd_ratio < -0.1 else 1.0
		var speed_m: float = SourceConstants.hu_to_m(horiz_hu)
		_stride_phase += (speed_m / 0.42) * delta * dir_sign
		var amp: float = clampf(horiz_hu / 230.0, 0.0, 1.0) * (0.38 if is_ducking else 0.68)
		var s: float = sin(_stride_phase)
		var c: float = cos(_stride_phase)
		_leg_l.rotation.x = s * amp
		_leg_r.rotation.x = -s * amp
		_knee_l.rotation.x = -maxf(0.0, -c) * amp * 1.15 - (0.65 if is_ducking else 0.0)
		_knee_r.rotation.x = -maxf(0.0, c) * amp * 1.15 - (0.65 if is_ducking else 0.0)
		target_pelvis_y += absf(s) * 0.035 * clampf(horiz_hu / 220.0, 0.0, 1.0)
		target_torso_yaw = -s * 0.10 * clampf(horiz_hu / 220.0, 0.0, 1.0)
	else:
		# Idle / crouched idle
		var idle_hip: float = 0.48 if is_ducking else 0.0
		var idle_knee: float = -0.92 if is_ducking else 0.0
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, idle_hip, minf(delta * 10.0, 1.0))
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, idle_hip, minf(delta * 10.0, 1.0))
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, idle_knee, minf(delta * 10.0, 1.0))
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, idle_knee, minf(delta * 10.0, 1.0))
		target_pelvis_y += sin(_breath_phase) * 0.008

	_pelvis.position.y = lerpf(_pelvis.position.y, target_pelvis_y, minf(delta * 14.0, 1.0))
	_torso.rotation = Vector3(
		lerpf(_torso.rotation.x, target_torso_pitch + actor_pitch * 0.35, minf(delta * 12.0, 1.0)),
		lerpf(_torso.rotation.y, target_torso_yaw, minf(delta * 12.0, 1.0)),
		lerpf(_torso.rotation.z, target_torso_roll, minf(delta * 12.0, 1.0))
	)
	_head.rotation.x = actor_pitch * 0.55
	# Upper-body weapon recoil & melee slash layering
	_arm_r.rotation = Vector3(actor_pitch * 0.45 + _recoil_kick - _melee_swing * 0.55, _melee_swing * 0.85, 0.0)
	_arm_l.rotation = Vector3(actor_pitch * 0.40 + _recoil_kick * 0.5, 0.0, 0.0)

static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
