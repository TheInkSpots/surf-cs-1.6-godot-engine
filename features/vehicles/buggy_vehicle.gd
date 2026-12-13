class_name BuggyVehicle
extends RigidBody3D

## 4-Wheel Raycast Suspension Buggy (Source CFourWheelVehiclePhysics + Rapier DynamicRayCastVehicle style).
## - Hookean spring-damper suspension rays at all 4 wheel corners
## - Lateral grip friction + handbrake drift + throttle/reverse + speed-scaled steering
## - Switchable View Camera: [V] / [C] toggles 3rd-Person Spring-Arm Chase <-> 1st-Person Cockpit

enum CameraView {
	CHASE_THIRD_PERSON = 0,
	COCKPIT_FIRST_PERSON = 1,
}

const WHEEL_OFFSETS: Array[Vector3] = [
	Vector3(-0.85, 0.0, -1.30), # Front-Left
	Vector3(0.85, 0.0, -1.30),  # Front-Right
	Vector3(-0.85, 0.0, 1.25),  # Rear-Left
	Vector3(0.85, 0.0, 1.25),   # Rear-Right
]

const SUSPENSION_REST_LEN: float = 0.62
const WHEEL_RADIUS: float = 0.34
const SPRING_STIFFNESS: float = 13500.0
const SPRING_DAMPING: float = 1650.0
const ENGINE_FORCE: float = 6800.0
const MAX_SPEED_MS: float = 28.0
const LATERAL_GRIP: float = 9.5

var is_occupied: bool = false
var camera_view: int = CameraView.CHASE_THIRD_PERSON
var spawn_pos: Vector3 = Vector3.ZERO
var spawn_yaw: float = 0.0

var chase_camera: Camera3D
var cockpit_camera: Camera3D
var _wheel_meshes: Array[MeshInstance3D] = []
var _steer_angle: float = 0.0
var _wheel_spin: float = 0.0
var _chase_rig: Node3D
var _chase_yaw_offset: float = 0.0

func _ready() -> void:
	mass = 520.0
	linear_damp = 0.18
	angular_damp = 0.55
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.22, 0.0)
	collision_layer = SourceConstants.LAYER_PROPS
	collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS

	_build_chassis_and_cameras()

func reset_to_spawn() -> void:
	global_position = spawn_pos
	global_rotation = Vector3(0.0, spawn_yaw, 0.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_steer_angle = 0.0

func set_occupied(occupied: bool) -> void:
	is_occupied = occupied
	if is_occupied:
		_apply_active_camera()
	else:
		chase_camera.current = false
		cockpit_camera.current = false

func toggle_camera_view() -> String:
	camera_view = CameraView.COCKPIT_FIRST_PERSON if camera_view == CameraView.CHASE_THIRD_PERSON else CameraView.CHASE_THIRD_PERSON
	if is_occupied:
		_apply_active_camera()
	return "COCKPIT (1ST PERSON)" if camera_view == CameraView.COCKPIT_FIRST_PERSON else "CHASE (3RD PERSON)"

func add_mouse_orbit(rel_x: float) -> void:
	if camera_view == CameraView.CHASE_THIRD_PERSON:
		_chase_yaw_offset = clampf(_chase_yaw_offset - rel_x * 0.0025, -1.2, 1.2)

func get_speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func get_exit_position() -> Vector3:
	return global_position + global_transform.basis.x * 1.9 + Vector3.UP * 0.4

func _physics_process(delta: float) -> void:
	var throttle: float = 0.0
	var steer_input: float = 0.0
	var handbrake: bool = false

	if is_occupied:
		throttle = Input.get_axis(&"move_back", &"move_forward")
		steer_input = Input.get_axis(&"move_right", &"move_left")
		handbrake = Input.is_action_pressed(&"jump")

	var speed_ms: float = linear_velocity.length()
	var max_steer: float = lerpf(0.52, 0.22, clampf(speed_ms / MAX_SPEED_MS, 0.0, 1.0))
	_steer_angle = lerpf(_steer_angle, steer_input * max_steer, minf(delta * 9.0, 1.0))

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var up_dir: Vector3 = global_transform.basis.y
	var fwd_dir: Vector3 = -global_transform.basis.z
	var right_dir: Vector3 = global_transform.basis.x
	var grounded_wheels: int = 0

	for i: int in range(4):
		var local_w: Vector3 = WHEEL_OFFSETS[i]
		var world_origin: Vector3 = global_transform * local_w
		var ray_len: float = SUSPENSION_REST_LEN + WHEEL_RADIUS
		var ray_end: Vector3 = world_origin - up_dir * ray_len

		var q := PhysicsRayQueryParameters3D.create(world_origin, ray_end)
		q.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS
		q.exclude = [get_rid()]
		var res: Dictionary = space.intersect_ray(q)

		var visual_drop: float = SUSPENSION_REST_LEN
		if not res.is_empty():
			grounded_wheels += 1
			var hit_pos: Vector3 = res["position"]
			var dist: float = world_origin.distance_to(hit_pos)
			var compression: float = clampf(ray_len - dist, 0.0, SUSPENSION_REST_LEN)
			visual_drop = maxf(0.12, dist - WHEEL_RADIUS)

			var r_arm: Vector3 = world_origin - global_position
			var point_vel: Vector3 = linear_velocity + angular_velocity.cross(r_arm)
			var up_vel: float = point_vel.dot(up_dir)
			var spring_f: float = maxf(0.0, compression * SPRING_STIFFNESS - up_vel * SPRING_DAMPING)
			apply_force(up_dir * spring_f, r_arm)

			# Wheel-local forward & right (front wheels steer)
			var wheel_fwd: Vector3 = fwd_dir
			var wheel_right: Vector3 = right_dir
			if i < 2:
				wheel_fwd = fwd_dir.rotated(up_dir, _steer_angle)
				wheel_right = right_dir.rotated(up_dir, _steer_angle)

			# Drive force (AWD)
			var fwd_speed: float = point_vel.dot(wheel_fwd)
			if absf(throttle) > 0.05 and absf(fwd_speed) < MAX_SPEED_MS:
				apply_force(wheel_fwd * (throttle * ENGINE_FORCE * 0.25), r_arm)
			elif handbrake:
				apply_force(-wheel_fwd * fwd_speed * 260.0, r_arm)

			# Lateral tire grip (reduced on rear wheels during handbrake for drifting)
			var lat_speed: float = point_vel.dot(wheel_right)
			var grip: float = LATERAL_GRIP * (0.28 if (handbrake and i >= 2) else 1.0)
			apply_force(-wheel_right * lat_speed * (mass * 0.25) * grip, r_arm)

		# Update wheel visual suspension & spin
		var wm: MeshInstance3D = _wheel_meshes[i]
		wm.position = Vector3(local_w.x, local_w.y - visual_drop, local_w.z)
		if i < 2:
			wm.rotation.y = _steer_angle

	# Spin wheels visually
	var forward_vel: float = linear_velocity.dot(fwd_dir)
	_wheel_spin += (forward_vel / WHEEL_RADIUS) * delta
	for wm: MeshInstance3D in _wheel_meshes:
		wm.rotation.x = -_wheel_spin

	# Gentle self-righting assist if flipped upside down while occupied
	if is_occupied and grounded_wheels == 0 and up_dir.y < 0.2 and Input.is_action_pressed(&"jump"):
		apply_torque(global_transform.basis.z * 900.0)

	# Smooth spring-arm chase camera alignment
	if is_occupied and camera_view == CameraView.CHASE_THIRD_PERSON:
		_chase_yaw_offset = lerpf(_chase_yaw_offset, 0.0, minf(delta * 2.5, 1.0))
		_chase_rig.rotation.y = _chase_yaw_offset

func _apply_active_camera() -> void:
	chase_camera.current = (camera_view == CameraView.CHASE_THIRD_PERSON)
	cockpit_camera.current = (camera_view == CameraView.COCKPIT_FIRST_PERSON)

func _build_chassis_and_cameras() -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.65, 0.62, 3.15)
	cs.shape = bs
	cs.position = Vector3(0.0, 0.25, 0.0)
	add_child(cs)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.86, 0.56, 0.12)
	body_mat.roughness = 0.35
	body_mat.metallic = 0.45

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.14, 0.16, 0.19)
	frame_mat.roughness = 0.5
	frame_mat.metallic = 0.6

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.09, 0.09, 0.10)
	tire_mat.roughness = 0.9

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.95, 0.75)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.92, 0.65)
	lamp_mat.emission_energy_multiplier = 3.0

	# Lower chassis + hood + roll cage
	_add_box(Vector3(1.55, 0.48, 3.05), Vector3(0.0, 0.22, 0.0), body_mat)
	_add_box(Vector3(1.35, 0.14, 1.15), Vector3(0.0, 0.52, -0.75), frame_mat)
	# Roll cage pillars
	_add_box(Vector3(0.08, 0.78, 0.08), Vector3(-0.62, 0.82, -0.35), frame_mat)
	_add_box(Vector3(0.08, 0.78, 0.08), Vector3(0.62, 0.82, -0.35), frame_mat)
	_add_box(Vector3(0.08, 0.78, 0.08), Vector3(-0.62, 0.82, 0.75), frame_mat)
	_add_box(Vector3(0.08, 0.78, 0.08), Vector3(0.62, 0.82, 0.75), frame_mat)
	_add_box(Vector3(1.32, 0.08, 1.18), Vector3(0.0, 1.20, 0.20), frame_mat)
	# Headlights
	_add_box(Vector3(0.26, 0.14, 0.06), Vector3(-0.52, 0.30, -1.54), lamp_mat)
	_add_box(Vector3(0.26, 0.14, 0.06), Vector3(0.52, 0.30, -1.54), lamp_mat)

	# 4 Visual Wheels
	for i: int in range(4):
		var wm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = WHEEL_RADIUS
		cyl.bottom_radius = WHEEL_RADIUS
		cyl.height = 0.28
		cyl.material = tire_mat
		wm.mesh = cyl
		wm.rotation_degrees.z = 90.0
		wm.position = WHEEL_OFFSETS[i] - Vector3(0.0, SUSPENSION_REST_LEN, 0.0)
		add_child(wm)
		_wheel_meshes.append(wm)

	# 3rd-Person Chase Camera Rig
	_chase_rig = Node3D.new()
	_chase_rig.position = Vector3(0.0, 0.8, 0.0)
	add_child(_chase_rig)

	chase_camera = Camera3D.new()
	chase_camera.position = Vector3(0.0, 1.85, 5.2)
	chase_camera.rotation_degrees.x = -14.0
	chase_camera.fov = 85.0
	chase_camera.far = 600.0
	_chase_rig.add_child(chase_camera)

	# 1st-Person Cockpit Camera
	cockpit_camera = Camera3D.new()
	cockpit_camera.position = Vector3(0.0, 0.96, 0.10)
	cockpit_camera.fov = 90.0
	cockpit_camera.far = 600.0
	add_child(cockpit_camera)

func _add_box(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
