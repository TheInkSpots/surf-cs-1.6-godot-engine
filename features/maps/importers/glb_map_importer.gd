class_name GlbMapImporter
extends RefCounted

## Runtime .glb/.gltf scene importer using GLTFDocument + GLTFState.
## Builds Jolt BVH trimesh collision on LAYER_WORLD for solid meshes and extracts
## spawns, triggers, water volumes, and bomb sites by node name prefix.

static func load_from_file(path: String) -> MapBase:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		push_error("GlbMapImporter: failed to read file: %s" % path)
		return null
	return load_from_bytes(bytes, path.get_file().get_basename())

static func load_from_bytes(glb_bytes: PackedByteArray, map_name: String = "custom_glb") -> MapBase:
	if glb_bytes.is_empty():
		push_error("GlbMapImporter: empty buffer")
		return null

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: Error = doc.append_from_buffer(glb_bytes, "", state)
	if err != OK:
		push_error("GlbMapImporter: GLTFDocument.append_from_buffer failed (%s)" % error_string(err))
		return null

	var root_node: Node = doc.generate_scene(state)
	if not (root_node is Node3D):
		if root_node != null:
			root_node.free()
		push_error("GlbMapImporter: generated scene root is not Node3D")
		return null

	var root := root_node as Node3D
	var map := MapBase.new()
	map.name = map_name
	map.map_id = StringName(map_name.to_lower())
	map.map_title = map_name

	var nodes_to_remove: Array[Node] = []
	var has_light: Array[bool] = [false]
	_walk_node(root, Transform3D.IDENTITY, map, nodes_to_remove, has_light)

	for n: Node in nodes_to_remove:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()

	map.add_child(root)
	_finalize_map_defaults(map, has_light[0])
	return map

static func _walk_node(
	node: Node,
	parent_xf: Transform3D,
	map: MapBase,
	nodes_to_remove: Array[Node],
	has_light: Array[bool]
) -> void:
	var world_xf: Transform3D = parent_xf * (node as Node3D).transform if node is Node3D else parent_xf
	if node is DirectionalLight3D:
		has_light[0] = true

	var lname: String = node.name.to_lower()
	if _try_register_convention_node(node, lname, world_xf, map):
		nodes_to_remove.append(node)
		return

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and not _has_static_body_child(mi):
			var shape: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
			if shape != null:
				var body := StaticBody3D.new()
				body.name = "TrimeshCollider"
				body.collision_layer = SourceConstants.LAYER_WORLD
				body.collision_mask = 0
				var cs := CollisionShape3D.new()
				cs.shape = shape
				body.add_child(cs)
				mi.add_child(body)

	for child: Node in node.get_children():
		_walk_node(child, world_xf, map, nodes_to_remove, has_light)

static func _try_register_convention_node(node: Node, lname: String, world_xf: Transform3D, map: MapBase) -> bool:
	if lname.begins_with("spawn_t_"):
		map.t_spawns.append({"pos": world_xf.origin, "yaw": world_xf.basis.get_euler().y})
		return true
	if lname.begins_with("spawn_ct_"):
		map.ct_spawns.append({"pos": world_xf.origin, "yaw": world_xf.basis.get_euler().y})
		return true
	if lname.begins_with("trigger_teleport_"):
		map.triggers.append({"kind": &"teleport", "aabb": _compute_world_aabb(node, world_xf), "data": {}})
		return true
	if lname.begins_with("trigger_push_"):
		var dir: Vector3 = (-world_xf.basis.z).normalized()
		map.triggers.append({"kind": &"trigger_push", "aabb": _compute_world_aabb(node, world_xf), "data": {"accel_hu": dir * 1200.0}})
		return true
	if lname.begins_with("trigger_boost_"):
		var dir: Vector3 = (-world_xf.basis.z).normalized()
		map.triggers.append({"kind": &"booster", "aabb": _compute_world_aabb(node, world_xf), "data": {"id": StringName(node.name), "dir": dir}})
		return true
	if lname.begins_with("trigger_water_"):
		var aabb: AABB = _compute_world_aabb(node, world_xf)
		map.water_volumes.append({"aabb": aabb, "surface_y": aabb.end.y})
		return true
	if lname.begins_with("trigger_buyzone_"):
		var team: int = 0
		if lname.ends_with("_t") or "_t_" in lname:
			team = SourceConstants.Team.TERRORIST
		elif lname.ends_with("_ct") or "_ct_" in lname:
			team = SourceConstants.Team.COUNTER_TERRORIST
		map.triggers.append({"kind": &"buy_zone", "aabb": _compute_world_aabb(node, world_xf), "data": {"team": team}})
		return true
	if lname == "trigger_site_a" or lname.begins_with("trigger_site_a_"):
		var aabb: AABB = _compute_world_aabb(node, world_xf)
		map.triggers.append({"kind": &"bomb_site", "aabb": aabb, "data": {"site": &"A"}})
		map.bomb_site_centers[&"A"] = aabb.get_center()
		return true
	if lname == "trigger_site_b" or lname.begins_with("trigger_site_b_"):
		var aabb: AABB = _compute_world_aabb(node, world_xf)
		map.triggers.append({"kind": &"bomb_site", "aabb": aabb, "data": {"site": &"B"}})
		map.bomb_site_centers[&"B"] = aabb.get_center()
		return true
	return false

static func _compute_world_aabb(node: Node, world_xf: Transform3D) -> AABB:
	var has_bounds: Array[bool] = [false]
	var acc: Array[AABB] = [AABB()]
	_collect_aabb(node, world_xf, true, has_bounds, acc)
	if has_bounds[0]:
		return acc[0]
	return AABB(world_xf.origin - Vector3.ONE, Vector3.ONE * 2.0)

static func _collect_aabb(node: Node, xf: Transform3D, is_root: bool, has_bounds: Array[bool], acc: Array[AABB]) -> void:
	var cur_xf: Transform3D = xf if is_root else (xf * (node as Node3D).transform if node is Node3D else xf)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var local_aabb: AABB = mi.mesh.get_aabb()
			var world_aabb: AABB = cur_xf * local_aabb
			if not has_bounds[0]:
				acc[0] = world_aabb
				has_bounds[0] = true
			else:
				acc[0] = acc[0].merge(world_aabb)
	for child: Node in node.get_children():
		_collect_aabb(child, cur_xf, false, has_bounds, acc)

static func _has_static_body_child(node: Node) -> bool:
	for child: Node in node.get_children():
		if child is StaticBody3D:
			return true
	return false

static func _finalize_map_defaults(map: MapBase, has_light: bool) -> void:
	map.map_type = SourceConstants.MapType.BOMB if not map.bomb_site_centers.is_empty() else SourceConstants.MapType.SURF
	map.default_bots_enabled = map.map_type == SourceConstants.MapType.BOMB
	if map.t_spawns.is_empty() and not map.ct_spawns.is_empty():
		map.t_spawns.append(map.ct_spawns[0].duplicate())
	elif map.ct_spawns.is_empty() and not map.t_spawns.is_empty():
		map.ct_spawns.append(map.t_spawns[0].duplicate())
	elif map.t_spawns.is_empty() and map.ct_spawns.is_empty():
		var fallback := {"pos": Vector3(0.0, 2.0, 0.0), "yaw": 0.0}
		map.t_spawns.append(fallback)
		map.ct_spawns.append(fallback.duplicate())
	if map.checkpoints.is_empty():
		map.checkpoints[1] = map.t_spawns[0].duplicate()
	if not has_light:
		MapBuilderHelpers.add_sky_and_sun(map, Color(0.24, 0.48, 0.78), Color(0.75, 0.84, 0.92), -48.0, 35.0)
