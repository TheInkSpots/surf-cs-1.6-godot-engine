class_name MapBase
extends Node3D

## Base class for procedural CS 1.6 Surf and Bomb Defusal maps.
## Stores spawn points, NavGraph waypoints, Jolt dynamic props, and continuous
## swept-AABB trigger volumes (preventing tunneling at 3500+ u/s surf speeds).

var map_id: StringName = &"surf_sandbox_01"
var map_title: String = "Surf Sandbox 01"
var map_type: int = SourceConstants.MapType.SURF
var default_bots_enabled: bool = false
var footstep_sfx_id: StringName = &"step_concrete"

var t_spawns: Array[Dictionary] = []
var ct_spawns: Array[Dictionary] = []
var checkpoints: Dictionary = {} ## stage_int -> {"pos": Vector3, "yaw": float}
var triggers: Array[Dictionary] = [] ## {"kind": StringName, "aabb": AABB, "data": Dictionary}
var nav_graph: Dictionary = {"nodes": {}, "edges": {}}
var bomb_site_centers: Dictionary = {} ## &"A" / &"B" -> Vector3
var dynamic_props: Array[Dictionary] = [] ## {"body": RigidBody3D, "spawn": Vector3, "half_h": float}
var water_volumes: Array[Dictionary] = [] ## {"aabb": AABB, "surface_y": float}
var vehicles: Array[BuggyVehicle] = []
var ragdoll_spawns: Array[Dictionary] = [] ## {"pos": Vector3, "yaw": float, "color": Color}
var active_ragdolls: Array[RagdollActor] = []
var weapon_spawns: Array[Dictionary] = [] ## {"weapon_id": StringName, "pos": Vector3}

func build_map() -> void:
	pass

func reset_dynamic_props() -> void:
	for entry: Dictionary in dynamic_props:
		var rb: RigidBody3D = entry["body"]
		if rb != null and is_instance_valid(rb):
			rb.visible = true
			rb.freeze = false
			rb.collision_layer = SourceConstants.LAYER_PROPS
			rb.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS | SourceConstants.LAYER_PLAYER_HULL
			rb.set_meta(&"prop_hp", entry.get("max_hp", 40.0))
			rb.set_meta(&"prop_destroyed", false)
			rb.global_position = entry["spawn"]
			rb.global_rotation = Vector3.ZERO
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
	for v: BuggyVehicle in vehicles:
		if v != null and is_instance_valid(v):
			v.reset_to_spawn()
	reset_sandbox_ragdolls()

## Applies bullet/melee impact and damage to a dynamic prop.
## Returns &"barrel_exploded", &"crate_broken", or &"" if still intact.
func damage_prop(rb: RigidBody3D, dmg: float, hit_pos: Vector3, impulse_dir: Vector3) -> StringName:
	if rb == null or not is_instance_valid(rb) or rb.get_meta(&"prop_destroyed", false):
		return &""
	var push: float = clampf(dmg * 0.42, 4.5, 28.0)
	rb.apply_impulse(impulse_dir.normalized() * push, hit_pos - rb.global_position)
	if not rb.has_meta(&"prop_hp"):
		return &""
	var hp: float = float(rb.get_meta(&"prop_hp")) - dmg
	rb.set_meta(&"prop_hp", hp)
	if hp > 0.0:
		return &""
	rb.set_meta(&"prop_destroyed", true)
	var kind: StringName = rb.get_meta(&"prop_kind", &"crate")
	var break_pos: Vector3 = rb.global_position
	rb.visible = false
	rb.freeze = true
	rb.collision_layer = 0
	rb.collision_mask = 0
	_spawn_prop_debris(break_pos, kind)
	return &"barrel_exploded" if kind == &"barrel" else &"crate_broken"

func _spawn_prop_debris(origin: Vector3, kind: StringName) -> void:
	var col: Color = Color(0.75, 0.20, 0.14) if kind == &"barrel" else Color(0.55, 0.40, 0.24)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.75
	for i: int in range(5):
		var chunk := RigidBody3D.new()
		chunk.collision_layer = 0
		chunk.collision_mask = SourceConstants.LAYER_WORLD
		chunk.mass = 1.2
		chunk.global_position = origin + Vector3(randf_range(-0.25, 0.25), randf_range(0.05, 0.35), randf_range(-0.25, 0.25))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.22, 0.16, 0.22)
		cs.shape = bs
		chunk.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.16, 0.22)
		bm.material = mat
		mi.mesh = bm
		chunk.add_child(mi)
		add_child(chunk)
		chunk.apply_central_impulse(Vector3(randf_range(-4.5, 4.5), randf_range(2.5, 6.0), randf_range(-4.5, 4.5)))
		get_tree().create_timer(2.2).timeout.connect(chunk.queue_free)

func reset_sandbox_ragdolls() -> void:
	for r: RagdollActor in active_ragdolls:
		if r != null and is_instance_valid(r):
			r.queue_free()
	active_ragdolls.clear()
	for sp: Dictionary in ragdoll_spawns:
		var rag: RagdollActor = RagdollActor.spawn(self, sp["pos"], sp["yaw"], sp["color"], Vector3.ZERO, Vector3.ZERO, -1.0)
		active_ragdolls.append(rag)

func step_water_buoyancy(dt: float = 0.01, extra_bodies: Array = []) -> void:
	if water_volumes.is_empty():
		return
	for entry: Dictionary in dynamic_props:
		var rb: RigidBody3D = entry["body"]
		if rb == null or not is_instance_valid(rb) or rb.get_meta(&"prop_destroyed", false):
			continue
		var hh: float = float(entry["half_h"])
		_apply_water_to_body(rb, hh, dt)
	for body_var: Variant in extra_bodies:
		if body_var is RigidBody3D and is_instance_valid(body_var):
			_apply_water_to_body(body_var as RigidBody3D, 0.14, dt)

func _apply_water_to_body(rb: RigidBody3D, half_h: float, dt: float) -> void:
	var p: Vector3 = rb.global_position
	for wv: Dictionary in water_volumes:
		var aabb: AABB = wv["aabb"]
		if p.x >= aabb.position.x and p.x <= aabb.end.x and p.z >= aabb.position.z and p.z <= aabb.end.z:
			var surface_y: float = float(wv["surface_y"])
			if p.y - half_h < surface_y and p.y + half_h > aabb.position.y - 0.5:
				VPhysicsHelpers.apply_buoyancy(rb, surface_y, half_h, 1.65, 15.24, dt)
				return

## Returns {"level": 0..3, "surface_y": float} for a standing/ducking player hull.
func query_water_at(feet_pos: Vector3, hull_height_m: float) -> Dictionary:
	for wv: Dictionary in water_volumes:
		var aabb: AABB = wv["aabb"]
		if feet_pos.x >= aabb.position.x and feet_pos.x <= aabb.end.x and feet_pos.z >= aabb.position.z and feet_pos.z <= aabb.end.z:
			var surface_y: float = wv["surface_y"]
			var bottom_y: float = aabb.position.y
			if feet_pos.y >= bottom_y - 0.5 and feet_pos.y <= surface_y + 0.05:
				var depth: float = surface_y - feet_pos.y
				var lvl: int = 0
				if depth >= hull_height_m * 0.82:
					lvl = 3
				elif depth >= hull_height_m * 0.42:
					lvl = 2
				elif depth > 0.05:
					lvl = 1
				return {"level": lvl, "surface_y": surface_y}
	return {"level": 0, "surface_y": 0.0}

## Continuous swept segment-vs-Minkowski-expanded-AABB trigger query (zero tunneling).
func query_swept_triggers(p0: Vector3, p1: Vector3, half_extents: Vector3) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	for trig: Dictionary in triggers:
		var raw_aabb: AABB = trig["aabb"]
		var expanded := AABB(raw_aabb.position - half_extents, raw_aabb.size + half_extents * 2.0)
		if _segment_intersects_aabb(p0, p1, expanded):
			hits.append(trig)
	return hits

static func _segment_intersects_aabb(p0: Vector3, p1: Vector3, aabb: AABB) -> bool:
	var dir: Vector3 = p1 - p0
	var t_min: float = 0.0
	var t_max: float = 1.0
	var bmin: Vector3 = aabb.position
	var bmax: Vector3 = aabb.end

	for axis: int in range(3):
		var d: float = dir[axis]
		var orig: float = p0[axis]
		if absf(d) < 1e-6:
			if orig < bmin[axis] or orig > bmax[axis]:
				return false
		else:
			var inv_d: float = 1.0 / d
			var t1: float = (bmin[axis] - orig) * inv_d
			var t2: float = (bmax[axis] - orig) * inv_d
			if t1 > t2:
				var tmp: float = t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return false
	return true
