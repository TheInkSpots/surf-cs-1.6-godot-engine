class_name MapBuilderHelpers
extends RefCounted

## Static geometry & entity builders for procedural Godot 4.8+ maps.
## Uses exact BoxShape3D and ConvexPolygonShape3D (never scales CollisionShape3D).

static func add_sky_and_sun(parent: Node3D, sky_top: Color, sky_horizon: Color, sun_pitch_deg: float = -48.0, sun_yaw_deg: float = 35.0) -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_bottom_color = sky_horizon.darkened(0.55)
	sky_mat.ground_horizon_color = sky_horizon.darkened(0.25)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	parent.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(sun_pitch_deg, sun_yaw_deg, 0.0)
	parent.add_child(sun)

static func add_box(
	parent: Node3D,
	center_m: Vector3,
	size_m: Vector3,
	mat_id: StringName,
	solid: bool = true
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center_m
	body.set_meta(&"mat_id", mat_id)
	if solid:
		body.collision_layer = SourceConstants.LAYER_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size_m
		cs.shape = bs
		body.add_child(cs)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size_m
	bm.material = ProceduralTextures.get_material(mat_id)
	mi.mesh = bm
	body.add_child(mi)
	parent.add_child(body)
	return body

## Builds a true double-sided triangular prism Surf Ramp aligned along the Z axis
## (optionally rotated around Y by yaw_deg).
## Slope angle = atan2(height, half_width). For 50 deg surf ramp: height / half_width = tan(50 deg) ~= 1.19.
static func add_surf_ramp(
	parent: Node3D,
	center_m: Vector3,
	width_m: float,
	height_m: float,
	length_m: float,
	yaw_deg: float,
	mat_id: StringName,
	pitch_deg: float = 0.0
) -> StaticBody3D:
	var hw: float = width_m * 0.5
	var hl: float = length_m * 0.5
	var hh: float = height_m * 0.5

	# 6 prism vertices (apex at top y=+hh, base at y=-hh)
	var v0 := Vector3(-hw, -hh, -hl)
	var v1 := Vector3(hw, -hh, -hl)
	var v2 := Vector3(0.0, hh, -hl)
	var v3 := Vector3(-hw, -hh, hl)
	var v4 := Vector3(hw, -hh, hl)
	var v5 := Vector3(0.0, hh, hl)

	var body := StaticBody3D.new()
	body.position = center_m
	body.set_meta(&"mat_id", mat_id)
	body.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
	body.collision_layer = SourceConstants.LAYER_WORLD
	body.collision_mask = 0

	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([v0, v1, v2, v3, v4, v5])
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)

	# Build outward-facing SurfaceTool mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat: StandardMaterial3D = ProceduralTextures.get_material(mat_id)
	st.set_material(mat)

	# Left slope (-X facing)
	_tri(st, v0, v3, v5)
	_tri(st, v0, v5, v2)
	# Right slope (+X facing)
	_tri(st, v1, v2, v5)
	_tri(st, v1, v5, v4)
	# Bottom
	_tri(st, v0, v1, v4)
	_tri(st, v0, v4, v3)
	# Back cap (-Z)
	_tri(st, v0, v2, v1)
	# Front cap (+Z)
	_tri(st, v3, v4, v5)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	body.add_child(mi)
	parent.add_child(body)
	return body

## Builds a staircase with crisp visual steps + a smooth CS 1.6 playerclip wedge collider
## (slope <= 45 deg, n_y >= 0.7) so walking forward, backward, or strafing sideways across
## stairs is 100% smooth without catching on step risers.
static func add_stairs(
	parent: Node3D,
	start_bottom_center: Vector3,
	step_dir_xz: Vector3,
	width_m: float,
	total_rise_m: float,
	total_run_m: float,
	steps: int,
	mat_id: StringName
) -> void:
	var dir: Vector3 = Vector3(step_dir_xz.x, 0.0, step_dir_xz.z).normalized()
	var step_rise: float = total_rise_m / float(steps)
	var step_run: float = total_run_m / float(steps)
	var yaw: float = atan2(-dir.x, -dir.z)

	# Visual discrete steps (no individual riser collisions to snag on)
	var mat: StandardMaterial3D = ProceduralTextures.get_material(mat_id)
	for i: int in range(steps):
		var h: float = step_rise * float(i + 1)
		var center: Vector3 = start_bottom_center + dir * (step_run * (float(i) + 0.5)) + Vector3(0.0, h * 0.5, 0.0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width_m, h, step_run)
		bm.material = mat
		mi.mesh = bm
		mi.position = center
		mi.rotation.y = yaw
		parent.add_child(mi)

	# Smooth single-wedge ConvexPolygonShape3D playerclip collider (classic Valve CS mapping)
	var hw: float = width_m * 0.5
	var wedge_body := StaticBody3D.new()
	wedge_body.position = start_bottom_center
	wedge_body.rotation.y = yaw
	wedge_body.collision_layer = SourceConstants.LAYER_WORLD
	wedge_body.collision_mask = 0
	var shape := ConvexPolygonShape3D.new()
	# In local space after yaw = atan2(-dir.x, -dir.z), -Z is along dir (ascending)
	shape.points = PackedVector3Array([
		Vector3(-hw, 0.0, 0.0),
		Vector3(hw, 0.0, 0.0),
		Vector3(-hw, 0.0, -total_run_m),
		Vector3(hw, 0.0, -total_run_m),
		Vector3(-hw, total_rise_m, -total_run_m),
		Vector3(hw, total_rise_m, -total_run_m),
	])
	var cs := CollisionShape3D.new()
	cs.shape = shape
	wedge_body.add_child(cs)
	parent.add_child(wedge_body)

static func add_trigger_volume(
	map: MapBase,
	kind: StringName,
	center_m: Vector3,
	size_m: Vector3,
	data: Dictionary,
	visual_mat_id: StringName = &""
) -> void:
	var aabb := AABB(center_m - size_m * 0.5, size_m)
	map.triggers.append({"kind": kind, "aabb": aabb, "data": data})
	if visual_mat_id != &"":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size_m
		bm.material = ProceduralTextures.get_material(visual_mat_id)
		mi.mesh = bm
		mi.position = center_m
		map.add_child(mi)

static func add_world_sign(parent: Node3D, pos_m: Vector3, text: String, yaw_deg: float = 0.0, color: Color = Color(1.0, 0.95, 0.75)) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos_m
	lbl.rotation_degrees.y = yaw_deg
	lbl.font_size = 56
	lbl.outline_size = 12
	lbl.modulate = color
	parent.add_child(lbl)

static func add_prop_crate(map: MapBase, pos_m: Vector3, size_m: float = 0.85, prop_mass: float = 14.0) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.position = pos_m
	rb.mass = prop_mass
	rb.collision_layer = SourceConstants.LAYER_PROPS
	rb.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS | SourceConstants.LAYER_PLAYER_HULL
	rb.linear_damp = 0.3
	rb.angular_damp = 0.45

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size_m, size_m, size_m)
	cs.shape = bs
	rb.add_child(cs)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size_m, size_m, size_m)
	bm.material = ProceduralTextures.get_material(&"dust_crate")
	mi.mesh = bm
	rb.add_child(mi)

	rb.set_meta(&"prop_kind", &"crate")
	rb.set_meta(&"prop_hp", 45.0)
	rb.set_meta(&"prop_destroyed", false)
	map.add_child(rb)
	map.dynamic_props.append({"body": rb, "spawn": pos_m, "half_h": size_m * 0.5, "max_hp": 45.0, "kind": &"crate"})
	return rb

static func add_prop_barrel(map: MapBase, pos_m: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.position = pos_m
	rb.mass = 18.0
	rb.collision_layer = SourceConstants.LAYER_PROPS
	rb.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS | SourceConstants.LAYER_PLAYER_HULL
	rb.linear_damp = 0.25
	rb.angular_damp = 0.35

	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.32
	cyl.height = 0.96
	cs.shape = cyl
	rb.add_child(cs)

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.32
	cm.height = 0.96
	cm.material = ProceduralTextures.get_material(&"prop_barrel")
	mi.mesh = cm
	rb.add_child(mi)

	rb.set_meta(&"prop_kind", &"barrel")
	rb.set_meta(&"prop_hp", 35.0)
	rb.set_meta(&"prop_destroyed", false)
	map.add_child(rb)
	map.dynamic_props.append({"body": rb, "spawn": pos_m, "half_h": 0.48, "max_hp": 35.0, "kind": &"barrel"})
	return rb

static func add_ladder(
	map: MapBase,
	bottom_center: Vector3,
	height_m: float,
	width_m: float,
	normal_xz: Vector3,
	climb_speed_hu: float = 210.0
) -> void:
	var n: Vector3 = Vector3(normal_xz.x, 0.0, normal_xz.z).normalized()
	var right: Vector3 = Vector3.UP.cross(n).normalized()
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.85, 0.65, 0.16)
	rail_mat.metallic = 0.55
	rail_mat.roughness = 0.4

	# Left & Right side rails
	for side: float in [-0.5, 0.5]:
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, height_m, 0.06)
		bm.material = rail_mat
		rail.mesh = bm
		rail.position = bottom_center + right * (side * width_m) + n * 0.06 + Vector3(0.0, height_m * 0.5, 0.0)
		map.add_child(rail)

	# Horizontal rungs every 0.36m
	var rung_count: int = maxi(2, int(height_m / 0.36))
	var yaw: float = atan2(-n.x, -n.z)
	for i: int in range(rung_count):
		var y: float = 0.25 + float(i) * (height_m - 0.35) / float(maxi(rung_count - 1, 1))
		var rung := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width_m, 0.045, 0.045)
		bm.material = rail_mat
		rung.mesh = bm
		rung.position = bottom_center + n * 0.06 + Vector3(0.0, y, 0.0)
		rung.rotation.y = yaw
		map.add_child(rung)

	# Swept ladder trigger volume: kept tight to the ladder face (+n side) so walking near
	# the upper deck never drags the player; extends just slightly over the lip for smooth top entry.
	var trig_center: Vector3 = bottom_center + n * 0.34 + Vector3(0.0, height_m * 0.5 + 0.05, 0.0)
	var span_x: float = absf(right.x) * (width_m + 0.15) + absf(n.x) * 0.62
	var span_z: float = absf(right.z) * (width_m + 0.15) + absf(n.z) * 0.62
	add_trigger_volume(
		map,
		&"ladder",
		trig_center,
		Vector3(maxf(span_x, 0.62), height_m + 0.25, maxf(span_z, 0.62)),
		{"normal": n, "climb_speed": climb_speed_hu, "top_y": bottom_center.y + height_m}
	)

static func add_buggy(map: MapBase, pos_m: Vector3, yaw: float = 0.0) -> BuggyVehicle:
	var buggy := BuggyVehicle.new()
	buggy.spawn_pos = pos_m
	buggy.spawn_yaw = yaw
	map.add_child(buggy)
	buggy.reset_to_spawn()
	map.vehicles.append(buggy)
	return buggy

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
