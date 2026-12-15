class_name BspV30Parser
extends RefCounted

## GoldSrc v30 .bsp binary parser and MapBase scene builder.
## Converts Z-up Hammer units to Godot Y-up meters, builds a multi-surface ArrayMesh
## (1 surface per unique miptex) with Jolt BVH trimesh collision, and populates MapBase
## spawns, triggers, water volumes, bomb sites, checkpoints, and breakables.

const BSP_VERSION: int = 30
const HEADER_LUMPS: int = 15

const LUMP_ENTITIES: int = 0
const LUMP_PLANES: int = 1
const LUMP_TEXTURES: int = 2
const LUMP_VERTICES: int = 3
const LUMP_TEXINFO: int = 6
const LUMP_FACES: int = 7
const LUMP_CLIPNODES: int = 9
const LUMP_EDGES: int = 12
const LUMP_SURFEDGES: int = 13
const LUMP_MODELS: int = 14

static func goldsrc_to_godot(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y) * SourceConstants.HAMMER_TO_METERS

static func goldsrc_dir_to_godot(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y)

static func goldsrc_yaw_to_godot(yaw_deg: float) -> float:
	# GoldSrc yaw 0 = +X, 90 = +Y (-Z in Godot); Godot yaw 0 = -Z.
	return deg_to_rad(yaw_deg - 90.0)

static func load_from_file(path: String, wad_loader: Wad3Loader = null) -> MapBase:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		push_error("BspV30Parser: failed to read file: %s" % path)
		return null
	var map_name: String = path.get_file().get_basename()
	return load_from_bytes(bytes, map_name, wad_loader)

static func load_from_bytes(bytes: PackedByteArray, map_name: String = "custom_bsp", wad_loader: Wad3Loader = null) -> MapBase:
	var header_size: int = 4 + HEADER_LUMPS * 8
	if bytes.size() < header_size:
		push_error("BspV30Parser: buffer too small (%d bytes)" % bytes.size())
		return null

	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = bytes

	var version: int = buf.get_32()
	if version != BSP_VERSION:
		push_error("BspV30Parser: unsupported BSP version %d (expected 30)" % version)
		return null

	var lumps: Array[Dictionary] = []
	for i: int in range(HEADER_LUMPS):
		var off: int = buf.get_32()
		var length: int = buf.get_32()
		if off < 0 or length < 0 or off + length > bytes.size():
			push_error("BspV30Parser: lump %d out of bounds (off=%d len=%d size=%d)" % [i, off, length, bytes.size()])
			return null
		lumps.append({"offset": off, "length": length})

	var wad: Wad3Loader = wad_loader if wad_loader != null else Wad3Loader.new()
	var entities: Array[Dictionary] = _parse_entities(bytes, lumps[LUMP_ENTITIES])
	var planes: Array[Dictionary] = _parse_planes(buf, lumps[LUMP_PLANES])
	var textures: Array[Dictionary] = _parse_textures(bytes, buf, lumps[LUMP_TEXTURES], wad)
	var vertices: PackedVector3Array = _parse_vertices(buf, lumps[LUMP_VERTICES])
	var texinfos: Array[Dictionary] = _parse_texinfo(buf, lumps[LUMP_TEXINFO])
	var faces: Array[Dictionary] = _parse_faces(buf, lumps[LUMP_FACES])
	var clipnodes: Array[Dictionary] = _parse_clipnodes(buf, lumps[LUMP_CLIPNODES])
	var edges: PackedInt32Array = _parse_edges(buf, lumps[LUMP_EDGES])
	var surfedges: PackedInt32Array = _parse_surfedges(buf, lumps[LUMP_SURFEDGES])
	var models: Array[Dictionary] = _parse_models(buf, lumps[LUMP_MODELS])

	var map := MapBase.new()
	map.name = map_name
	map.map_id = StringName(map_name.to_lower())
	map.map_title = map_name
	map.set_meta(&"bsp_clipnodes", clipnodes)

	var materials: Array[StandardMaterial3D] = []
	for td: Dictionary in textures:
		materials.append(Wad3Loader.create_material(String(td["name"]), td["texture"] as ImageTexture))

	var bsp_ctx := {
		"planes": planes,
		"textures": textures,
		"materials": materials,
		"vertices": vertices,
		"texinfos": texinfos,
		"faces": faces,
		"edges": edges,
		"surfedges": surfedges,
		"models": models,
	}

	# Build *0 worldspawn geometry + Jolt BVH trimesh collision (including CLIP faces).
	if not models.is_empty():
		var world_built: Dictionary = _build_model_geometry(bsp_ctx, 0, Vector3.ZERO, true)
		var world_mesh: ArrayMesh = world_built["mesh"]
		var col_faces: PackedVector3Array = world_built["collision_faces"]
		var world_body := StaticBody3D.new()
		world_body.name = "WorldSpawn"
		world_body.collision_layer = SourceConstants.LAYER_WORLD
		world_body.collision_mask = 0
		if world_mesh != null and world_mesh.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.name = "WorldMesh"
			mi.mesh = world_mesh
			world_body.add_child(mi)
		if not col_faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(col_faces)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			world_body.add_child(cs)
		map.add_child(world_body)

	_apply_entities(map, entities, bsp_ctx)
	_finalize_map_defaults(map)
	return map

static func _parse_entities(bytes: PackedByteArray, lump: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var length: int = int(lump["length"])
	if length <= 0:
		return out
	var off: int = int(lump["offset"])
	var text: String = bytes.slice(off, off + length).get_string_from_ascii()
	var n: int = text.length()
	var i: int = 0
	var current: Dictionary = {}
	var in_ent: bool = false
	var pending_key: String = ""

	while i < n:
		var ch: String = text[i]
		if ch == " " or ch == "\t" or ch == "\r" or ch == "\n" or ch.unicode_at(0) == 0:
			i += 1
			continue
		if ch == "/" and i + 1 < n and text[i + 1] == "/":
			while i < n and text[i] != "\n":
				i += 1
			continue
		if ch == "{":
			current = {}
			in_ent = true
			pending_key = ""
			i += 1
			continue
		if ch == "}":
			if in_ent and not current.is_empty():
				out.append(current)
			in_ent = false
			pending_key = ""
			i += 1
			continue
		if ch == "\"":
			i += 1
			var start: int = i
			while i < n and text[i] != "\"":
				i += 1
			var token: String = text.substr(start, i - start)
			if i < n:
				i += 1
			if in_ent:
				if pending_key.is_empty():
					pending_key = token
				else:
					current[pending_key] = token
					pending_key = ""
			continue
		i += 1
	return out

static func _parse_planes(buf: StreamPeerBuffer, lump: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count: int = int(lump["length"]) / 20
	buf.seek(int(lump["offset"]))
	for _i: int in range(count):
		var nx: float = buf.get_float()
		var ny: float = buf.get_float()
		var nz: float = buf.get_float()
		var dist: float = buf.get_float()
		var ptype: int = buf.get_32()
		out.append({"normal": Vector3(nx, ny, nz), "dist": dist, "type": ptype})
	return out

static func _parse_textures(bytes: PackedByteArray, buf: StreamPeerBuffer, lump: Dictionary, wad: Wad3Loader) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lump_off: int = int(lump["offset"])
	var lump_len: int = int(lump["length"])
	if lump_len < 4:
		return out
	buf.seek(lump_off)
	var num_miptex: int = buf.get_32()
	if num_miptex <= 0 or 4 + num_miptex * 4 > lump_len:
		return out

	var offsets: PackedInt32Array = PackedInt32Array()
	offsets.resize(num_miptex)
	for i: int in range(num_miptex):
		offsets[i] = buf.get_32()

	for i: int in range(num_miptex):
		var rel: int = offsets[i]
		if rel < 0:
			out.append({"name": "", "width": 64, "height": 64, "texture": null})
			continue
		var decoded: Dictionary = Wad3Loader.decode_miptex(bytes, lump_off + rel)
		if decoded.is_empty():
			out.append({"name": "", "width": 64, "height": 64, "texture": null})
			continue
		if decoded["texture"] == null:
			var ext_tex: ImageTexture = wad.get_texture(String(decoded["name"]))
			if ext_tex != null:
				decoded["texture"] = ext_tex
		out.append(decoded)
	return out

static func _parse_vertices(buf: StreamPeerBuffer, lump: Dictionary) -> PackedVector3Array:
	var count: int = int(lump["length"]) / 12
	var out := PackedVector3Array()
	out.resize(count)
	buf.seek(int(lump["offset"]))
	for i: int in range(count):
		out[i] = Vector3(buf.get_float(), buf.get_float(), buf.get_float())
	return out

static func _parse_texinfo(buf: StreamPeerBuffer, lump: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count: int = int(lump["length"]) / 40
	buf.seek(int(lump["offset"]))
	for _i: int in range(count):
		var s_vec := Vector3(buf.get_float(), buf.get_float(), buf.get_float())
		var s_shift: float = buf.get_float()
		var t_vec := Vector3(buf.get_float(), buf.get_float(), buf.get_float())
		var t_shift: float = buf.get_float()
		var miptex_id: int = buf.get_32()
		var flags: int = buf.get_32()
		out.append({
			"s_vec": s_vec,
			"s_shift": s_shift,
			"t_vec": t_vec,
			"t_shift": t_shift,
			"miptex_id": miptex_id,
			"flags": flags,
		})
	return out

static func _parse_faces(buf: StreamPeerBuffer, lump: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count: int = int(lump["length"]) / 20
	buf.seek(int(lump["offset"]))
	for _i: int in range(count):
		var plane_id: int = buf.get_u16()
		var side: int = buf.get_u16()
		var first_edge: int = buf.get_32()
		var num_edges: int = buf.get_u16()
		var texinfo_id: int = buf.get_u16()
		buf.get_32() # 4 lightmap style bytes
		var lightmap_offset: int = buf.get_32()
		out.append({
			"plane_id": plane_id,
			"side": side,
			"first_edge": first_edge,
			"num_edges": num_edges,
			"texinfo_id": texinfo_id,
			"lightmap_offset": lightmap_offset,
		})
	return out

static func _parse_clipnodes(buf: StreamPeerBuffer, lump: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count: int = int(lump["length"]) / 8
	buf.seek(int(lump["offset"]))
	for _i: int in range(count):
		var plane_num: int = buf.get_32()
		var c0: int = buf.get_16()
		var c1: int = buf.get_16()
		out.append({"plane_num": plane_num, "children": [c0, c1]})
	return out

static func _parse_edges(buf: StreamPeerBuffer, lump: Dictionary) -> PackedInt32Array:
	var count: int = int(lump["length"]) / 4
	var out := PackedInt32Array()
	out.resize(count * 2)
	buf.seek(int(lump["offset"]))
	for i: int in range(count):
		out[i * 2] = buf.get_u16()
		out[i * 2 + 1] = buf.get_u16()
	return out

static func _parse_surfedges(buf: StreamPeerBuffer, lump: Dictionary) -> PackedInt32Array:
	var count: int = int(lump["length"]) / 4
	var out := PackedInt32Array()
	out.resize(count)
	buf.seek(int(lump["offset"]))
	for i: int in range(count):
		out[i] = buf.get_32()
	return out

static func _parse_models(buf: StreamPeerBuffer, lump: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count: int = int(lump["length"]) / 64
	buf.seek(int(lump["offset"]))
	for _i: int in range(count):
		var mins := Vector3(buf.get_float(), buf.get_float(), buf.get_float())
		var maxs := Vector3(buf.get_float(), buf.get_float(), buf.get_float())
		var origin := Vector3(buf.get_float(), buf.get_float(), buf.get_float())
		var headnode: Array[int] = [buf.get_32(), buf.get_32(), buf.get_32(), buf.get_32()]
		var visleafs: int = buf.get_32()
		var first_face: int = buf.get_32()
		var num_faces: int = buf.get_32()
		out.append({
			"mins": mins,
			"maxs": maxs,
			"origin": origin,
			"headnode": headnode,
			"visleafs": visleafs,
			"first_face": first_face,
			"num_faces": num_faces,
		})
	return out

static func _build_model_geometry(
	ctx: Dictionary,
	model_idx: int,
	origin_offset_gs: Vector3,
	include_collision: bool
) -> Dictionary:
	var models: Array = ctx["models"]
	if model_idx < 0 or model_idx >= models.size():
		return {"mesh": null, "collision_faces": PackedVector3Array(), "has_water": false}

	var model: Dictionary = models[model_idx]
	var first_face: int = int(model["first_face"])
	var num_faces: int = int(model["num_faces"])
	var faces: Array = ctx["faces"]
	var texinfos: Array = ctx["texinfos"]
	var textures: Array = ctx["textures"]
	var materials: Array = ctx["materials"]
	var vertices: PackedVector3Array = ctx["vertices"]
	var edges: PackedInt32Array = ctx["edges"]
	var surfedges: PackedInt32Array = ctx["surfedges"]

	var groups: Dictionary = {} ## miptex_id -> Array[Dictionary] (faces)
	var col_faces := PackedVector3Array()
	var has_water: bool = false

	for fi: int in range(first_face, mini(first_face + num_faces, faces.size())):
		var face: Dictionary = faces[fi]
		var ti_id: int = int(face["texinfo_id"])
		if ti_id < 0 or ti_id >= texinfos.size():
			continue
		var ti: Dictionary = texinfos[ti_id]
		var mt_id: int = int(ti["miptex_id"])
		var tex_name: String = String(textures[mt_id]["name"]) if (mt_id >= 0 and mt_id < textures.size()) else ""
		var is_water: bool = Wad3Loader.is_water_texture(tex_name)
		if is_water:
			has_water = true

		var skip_render: bool = Wad3Loader.is_skip_render_texture(tex_name)
		var is_clip: bool = Wad3Loader.is_clip_texture(tex_name)

		if not skip_render:
			if not groups.has(mt_id):
				groups[mt_id] = []
			(groups[mt_id] as Array).append(face)

		if include_collision and (not skip_render or is_clip) and not is_water:
			var poly_gs: PackedVector3Array = _face_vertices_gs(face, vertices, edges, surfedges, origin_offset_gs)
			for k: int in range(1, poly_gs.size() - 1):
				# GoldSrc surfedges are already CW from the front, and goldsrc_to_godot is a proper rotation (det=+1).
				col_faces.append(goldsrc_to_godot(poly_gs[0]))
				col_faces.append(goldsrc_to_godot(poly_gs[k]))
				col_faces.append(goldsrc_to_godot(poly_gs[k + 1]))

	var mesh := ArrayMesh.new()
	for mt_key: Variant in groups.keys():
		var mt_id: int = int(mt_key)
		var tex_w: float = maxf(1.0, float(textures[mt_id]["width"])) if (mt_id >= 0 and mt_id < textures.size()) else 64.0
		var tex_h: float = maxf(1.0, float(textures[mt_id]["height"])) if (mt_id >= 0 and mt_id < textures.size()) else 64.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if mt_id >= 0 and mt_id < materials.size():
			st.set_material(materials[mt_id])

		for face_var: Variant in groups[mt_key]:
			var face: Dictionary = face_var
			var ti: Dictionary = texinfos[int(face["texinfo_id"])]
			var s_vec: Vector3 = ti["s_vec"]
			var s_shift: float = float(ti["s_shift"])
			var t_vec: Vector3 = ti["t_vec"]
			var t_shift: float = float(ti["t_shift"])
			var poly_gs: PackedVector3Array = _face_vertices_gs(face, vertices, edges, surfedges, origin_offset_gs)
			if poly_gs.size() < 3:
				continue
			for k: int in range(1, poly_gs.size() - 1):
				for idx: int in [0, k, k + 1]:
					var v_gs: Vector3 = poly_gs[idx]
					var u: float = (v_gs.dot(s_vec) + s_shift) / tex_w
					var v_coord: float = (v_gs.dot(t_vec) + t_shift) / tex_h
					st.set_uv(Vector2(u, v_coord))
					st.add_vertex(goldsrc_to_godot(v_gs))

		st.generate_normals()
		st.commit(mesh)

	return {"mesh": mesh, "collision_faces": col_faces, "has_water": has_water}

static func _face_vertices_gs(
	face: Dictionary,
	vertices: PackedVector3Array,
	edges: PackedInt32Array,
	surfedges: PackedInt32Array,
	origin_offset_gs: Vector3
) -> PackedVector3Array:
	var first_edge: int = int(face["first_edge"])
	var num_edges: int = int(face["num_edges"])
	var poly := PackedVector3Array()
	if first_edge < 0 or first_edge + num_edges > surfedges.size():
		return poly
	poly.resize(num_edges)
	for i: int in range(num_edges):
		var se: int = surfedges[first_edge + i]
		var v_idx: int = edges[se * 2] if se >= 0 else edges[(-se) * 2 + 1]
		if v_idx >= 0 and v_idx < vertices.size():
			poly[i] = vertices[v_idx] + origin_offset_gs
	return poly

static func _apply_entities(map: MapBase, entities: Array[Dictionary], ctx: Dictionary) -> void:
	# Pass 1: index info_teleport_destination & info_target (GoldSrc CS 1.6) by targetname.
	var teleport_dests: Dictionary = {}
	for ent: Dictionary in entities:
		var dest_cls: String = String(ent.get("classname", ""))
		if dest_cls == "info_teleport_destination" or dest_cls == "info_target":
			var tname: String = String(ent.get("targetname", "")).to_lower()
			if not tname.is_empty():
				var pos: Vector3 = goldsrc_to_godot(_parse_vec3(String(ent.get("origin", "0 0 0"))))
				var yaw: float = _parse_entity_yaw(ent)
				teleport_dests[tname] = {"pos": pos, "yaw": yaw}

	# Pass 2: map spawns, triggers, water, ladders, breakables, and solid brush entities.
	var bomb_site_idx: int = 0
	for ent: Dictionary in entities:
		var cls: String = String(ent.get("classname", ""))
		var model_str: String = String(ent.get("model", ""))
		var model_idx: int = int(model_str.substr(1)) if model_str.begins_with("*") else -1
		var origin_gs: Vector3 = _parse_vec3(String(ent.get("origin", "0 0 0")))

		match cls:
			"info_player_deathmatch":
				map.t_spawns.append({
					"pos": goldsrc_to_godot(origin_gs),
					"yaw": _parse_entity_yaw(ent),
				})
			"info_player_start":
				map.ct_spawns.append({
					"pos": goldsrc_to_godot(origin_gs),
					"yaw": _parse_entity_yaw(ent),
				})
			"func_buyzone":
				if model_idx > 0:
					var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
					var team: int = int(ent.get("team", "0"))
					map.triggers.append({"kind": &"buy_zone", "aabb": aabb, "data": {"team": team}})
			"func_bomb_target":
				if model_idx > 0:
					var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
					var tname: String = String(ent.get("targetname", "")).to_upper()
					var site: StringName = &"B" if ("B" in tname or bomb_site_idx == 1) else &"A"
					bomb_site_idx += 1
					map.triggers.append({"kind": &"bomb_site", "aabb": aabb, "data": {"site": site}})
					map.bomb_site_centers[site] = aabb.get_center()
			"trigger_teleport":
				if model_idx > 0:
					var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
					var target: String = String(ent.get("target", ""))
					var target_key: String = target.to_lower()
					var data: Dictionary = {"target": target}
					if teleport_dests.has(target_key):
						var dest: Dictionary = teleport_dests[target_key]
						data["dest_pos"] = dest["pos"]
						data["dest_yaw"] = dest["yaw"]
					map.triggers.append({"kind": &"teleport", "aabb": aabb, "data": data})
			"trigger_push":
				if model_idx > 0:
					var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
					var push_dir: Vector3 = _parse_push_dir_godot(ent)
					var speed: float = float(ent.get("speed", "500"))
					map.triggers.append({"kind": &"trigger_push", "aabb": aabb, "data": {"accel_hu": push_dir * speed}})
			"trigger_hurt":
				if model_idx > 0:
					var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
					map.triggers.append({"kind": &"trigger_hurt", "aabb": aabb, "data": {"dmg": float(ent.get("dmg", "100"))}})
			"func_ladder":
				if model_idx > 0:
					var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
					# Climbable face is perpendicular to the thin horizontal axis; main.gd picks the sign facing the player.
					var ladder_axis: Vector3 = Vector3(0.0, 0.0, 1.0) if aabb.size.x > aabb.size.z else Vector3(1.0, 0.0, 0.0)
					map.triggers.append({
						"kind": &"ladder",
						"aabb": aabb,
						"data": {"normal": ladder_axis, "bidirectional": true, "climb_speed": 210.0, "top_y": aabb.end.y},
					})
			"func_water":
				if model_idx > 0:
					var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
					map.water_volumes.append({"aabb": aabb, "surface_y": aabb.end.y})
					_add_brush_visual(map, ctx, model_idx, origin_gs, "Water_%d" % model_idx)
			"func_breakable":
				if model_idx > 0:
					var built: Dictionary = _build_model_geometry(ctx, model_idx, origin_gs, true)
					var body := StaticBody3D.new()
					body.name = "Breakable_%d" % model_idx
					body.collision_layer = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS
					body.collision_mask = 0
					body.set_meta(&"prop_hp", float(ent.get("health", "30")))
					body.set_meta(&"prop_destroyed", false)
					var bmesh: ArrayMesh = built["mesh"]
					if bmesh != null and bmesh.get_surface_count() > 0:
						var mi := MeshInstance3D.new()
						mi.mesh = bmesh
						body.add_child(mi)
					var col_faces: PackedVector3Array = built["collision_faces"]
					if not col_faces.is_empty():
						var shape := ConcavePolygonShape3D.new()
						shape.set_faces(col_faces)
						var cs := CollisionShape3D.new()
						cs.shape = shape
						body.add_child(cs)
					map.add_child(body)
			"func_wall", "func_detail", "func_illusionary":
				if model_idx > 0:
					var is_solid: bool = cls != "func_illusionary"
					var built: Dictionary = _build_model_geometry(ctx, model_idx, origin_gs, is_solid)
					if bool(built["has_water"]):
						var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
						map.water_volumes.append({"aabb": aabb, "surface_y": aabb.end.y})
						_add_mesh_only(map, built["mesh"], "Water_%d" % model_idx)
					elif is_solid:
						_add_static_brush(map, built, "%s_%d" % [cls, model_idx])
					else:
						_add_mesh_only(map, built["mesh"], "%s_%d" % [cls, model_idx])
			_:
				# Any other *N brush model using a '!' water texture still registers as water.
				if model_idx > 0 and cls != "worldspawn":
					var built: Dictionary = _build_model_geometry(ctx, model_idx, origin_gs, false)
					if bool(built["has_water"]):
						var aabb: AABB = _model_aabb_godot(ctx["models"], model_idx, origin_gs)
						map.water_volumes.append({"aabb": aabb, "surface_y": aabb.end.y})
						_add_mesh_only(map, built["mesh"], "Water_%d" % model_idx)

static func _add_brush_visual(map: MapBase, ctx: Dictionary, model_idx: int, origin_gs: Vector3, node_name: String) -> void:
	var built: Dictionary = _build_model_geometry(ctx, model_idx, origin_gs, false)
	_add_mesh_only(map, built["mesh"], node_name)

static func _add_mesh_only(map: MapBase, mesh: ArrayMesh, node_name: String) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	map.add_child(mi)

static func _add_static_brush(map: MapBase, built: Dictionary, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = SourceConstants.LAYER_WORLD
	body.collision_mask = 0
	var mesh: ArrayMesh = built["mesh"]
	if mesh != null and mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		body.add_child(mi)
	var col_faces: PackedVector3Array = built["collision_faces"]
	if not col_faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(col_faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
	map.add_child(body)

static func _model_aabb_godot(models: Array, model_idx: int, origin_gs: Vector3) -> AABB:
	var m: Dictionary = models[model_idx]
	var a: Vector3 = goldsrc_to_godot(m["mins"] + origin_gs)
	var b: Vector3 = goldsrc_to_godot(m["maxs"] + origin_gs)
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	return AABB(lo, hi - lo)

static func _parse_vec3(s: String) -> Vector3:
	var parts: PackedStringArray = s.strip_edges().split(" ", false)
	if parts.size() < 3:
		return Vector3.ZERO
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))

static func _parse_entity_yaw(ent: Dictionary) -> float:
	if ent.has("angles"):
		var parts: PackedStringArray = String(ent["angles"]).strip_edges().split(" ", false)
		if parts.size() >= 2:
			return goldsrc_yaw_to_godot(float(parts[1]))
	if ent.has("angle"):
		return goldsrc_yaw_to_godot(float(ent["angle"]))
	return 0.0

static func _parse_push_dir_godot(ent: Dictionary) -> Vector3:
	var raw_angles: String = String(ent.get("angles", ent.get("movedir", "0 0 0")))
	var parts: PackedStringArray = raw_angles.strip_edges().split(" ", false)
	var pitch_deg: float = float(parts[0]) if parts.size() >= 1 else 0.0
	var yaw_deg: float = float(parts[1]) if parts.size() >= 2 else float(ent.get("angle", "0"))
	# GoldSrc special angles: -1 = straight UP, -2 = straight DOWN.
	if is_equal_approx(pitch_deg, -1.0) or is_equal_approx(yaw_deg, -1.0):
		return Vector3.UP
	if is_equal_approx(pitch_deg, -2.0) or is_equal_approx(yaw_deg, -2.0):
		return Vector3.DOWN
	var p: float = deg_to_rad(pitch_deg)
	var y: float = deg_to_rad(yaw_deg)
	var gs_dir := Vector3(cos(p) * cos(y), cos(p) * sin(y), -sin(p))
	return goldsrc_dir_to_godot(gs_dir).normalized()

static func _finalize_map_defaults(map: MapBase) -> void:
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
	MapBuilderHelpers.add_sky_and_sun(map, Color(0.24, 0.48, 0.78), Color(0.75, 0.84, 0.92), -48.0, 35.0)
