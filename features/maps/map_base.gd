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

func build_map() -> void:
	pass

func reset_dynamic_props() -> void:
	for entry: Dictionary in dynamic_props:
		var rb: RigidBody3D = entry["body"]
		if rb != null and is_instance_valid(rb):
			rb.global_position = entry["spawn"]
			rb.global_rotation = Vector3.ZERO
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
	for v: BuggyVehicle in vehicles:
		if v != null and is_instance_valid(v):
			v.reset_to_spawn()
	reset_sandbox_ragdolls()

func reset_sandbox_ragdolls() -> void:
	for r: RagdollActor in active_ragdolls:
		if r != null and is_instance_valid(r):
			r.queue_free()
	active_ragdolls.clear()
	for sp: Dictionary in ragdoll_spawns:
		var rag: RagdollActor = RagdollActor.spawn(self, sp["pos"], sp["yaw"], sp["color"], Vector3.ZERO, Vector3.ZERO, -1.0)
		active_ragdolls.append(rag)

func step_water_buoyancy() -> void:
	if water_volumes.is_empty():
		return
	for entry: Dictionary in dynamic_props:
		var rb: RigidBody3D = entry["body"]
		if rb == null or not is_instance_valid(rb):
			continue
		for wv: Dictionary in water_volumes:
			var aabb: AABB = wv["aabb"]
			if aabb.has_point(rb.global_position):
				VPhysicsHelpers.apply_buoyancy(rb, wv["surface_y"], entry["half_h"])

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
