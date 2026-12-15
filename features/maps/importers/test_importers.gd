extends SceneTree

## Headless self-test for Wad3Loader, BspV30Parser, GlbMapImporter, and DualMapLoader.
## Run: /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://features/maps/importers/test_importers.gd

func _init() -> void:
	_test_wad3()
	_test_bsp_v30()
	_test_glb_importer()
	print("ALL DUAL MAP IMPORTER TESTS PASSED")
	quit(0)

func _check(cond: bool, msg: String) -> void:
	if not cond:
		printerr("TEST FAILED: " + msg)
		quit(1)

func _make_miptex(tex_name: String, w: int, h: int, fill_idx: int, embedded: bool) -> PackedByteArray:
	var sp := StreamPeerBuffer.new()
	sp.big_endian = false
	var name_bytes: PackedByteArray = tex_name.to_ascii_buffer()
	name_bytes.resize(16)
	sp.put_data(name_bytes)
	sp.put_u32(w)
	sp.put_u32(h)
	if not embedded:
		for _i: int in range(4):
			sp.put_u32(0)
		return sp.data_array

	var m0: int = w * h
	var m1: int = maxi(1, w >> 1) * maxi(1, h >> 1)
	var m2: int = maxi(1, w >> 2) * maxi(1, h >> 2)
	var m3: int = maxi(1, w >> 3) * maxi(1, h >> 3)
	var off0: int = 40
	var off1: int = off0 + m0
	var off2: int = off1 + m1
	var off3: int = off2 + m2
	sp.put_u32(off0)
	sp.put_u32(off1)
	sp.put_u32(off2)
	sp.put_u32(off3)

	var pix := PackedByteArray()
	pix.resize(m0 + m1 + m2 + m3)
	pix.fill(fill_idx)
	if m0 > 1:
		pix[0] = 1
	sp.put_data(pix)
	sp.put_u16(256)
	var pal := PackedByteArray()
	pal.resize(768)
	pal[3] = 10
	pal[4] = 200
	pal[5] = 40
	pal[255 * 3] = 0
	pal[255 * 3 + 1] = 0
	pal[255 * 3 + 2] = 255
	sp.put_data(pal)
	return sp.data_array

func _make_wad3(entries: Array[Dictionary]) -> PackedByteArray:
	var data_buf := PackedByteArray()
	var dir_entries: Array[Dictionary] = []
	var base_data_off: int = 12
	for e: Dictionary in entries:
		var blob: PackedByteArray = e["data"]
		dir_entries.append({
			"name": String(e["name"]),
			"pos": base_data_off + data_buf.size(),
			"size": blob.size(),
		})
		data_buf.append_array(blob)

	var sp := StreamPeerBuffer.new()
	sp.big_endian = false
	sp.put_data("WAD3".to_ascii_buffer())
	sp.put_32(dir_entries.size())
	sp.put_32(base_data_off + data_buf.size())
	sp.put_data(data_buf)
	for de: Dictionary in dir_entries:
		sp.put_32(int(de["pos"]))
		sp.put_32(int(de["size"]))
		sp.put_32(int(de["size"]))
		sp.put_u8(Wad3Loader.WAD_TYPE_MIPTEX)
		sp.put_u8(0)
		sp.put_u16(0)
		var nb: PackedByteArray = String(de["name"]).to_ascii_buffer()
		nb.resize(16)
		sp.put_data(nb)
	return sp.data_array

func _test_wad3() -> void:
	var wad := Wad3Loader.new()
	_check(wad.load_wad_bytes(PackedByteArray([1, 2, 3])) == ERR_INVALID_DATA, "WAD3 rejects short buffer")

	var wad_bytes: PackedByteArray = _make_wad3([
		{"name": "brick01", "data": _make_miptex("brick01", 8, 8, 1, true)},
		{"name": "{fence", "data": _make_miptex("{fence", 8, 8, 255, true)},
	])
	_check(wad.load_wad_bytes(wad_bytes) == OK, "WAD3 loads valid archive")
	var fence_tex: ImageTexture = wad.get_texture("{FENCE")
	_check(fence_tex != null, "WAD3 case-insensitive texture lookup")
	var img: Image = fence_tex.get_image()
	_check(is_zero_approx(img.get_pixel(1, 0).a), "{fence index 255 is transparent")
	_check(is_equal_approx(img.get_pixel(0, 0).a, 1.0), "{fence index 1 is opaque")
	var mat: StandardMaterial3D = Wad3Loader.create_material("{fence", fence_tex)
	_check(mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, "{fence enables ALPHA_SCISSOR")

func _build_synthetic_bsp() -> Dictionary:
	var ent_text: String = """
{
"classname" "worldspawn"
}
{
"classname" "info_player_deathmatch"
"origin" "64 128 32"
"angles" "0 90 0"
}
{
"classname" "info_player_start"
"origin" "-64 -128 32"
"angles" "0 270 0"
}
{
"classname" "info_teleport_destination"
"targetname" "dest_a"
"origin" "0 0 128"
"angles" "0 0 0"
}
{
"classname" "func_buyzone"
"model" "*1"
"team" "1"
}
{
"classname" "func_bomb_target"
"model" "*1"
"targetname" "site_a"
}
{
"classname" "trigger_teleport"
"model" "*1"
"target" "dest_a"
}
{
"classname" "trigger_push"
"model" "*1"
"angles" "0 -1 0"
"speed" "800"
}
{
"classname" "func_ladder"
"model" "*1"
}
{
"classname" "func_water"
"model" "*1"
}
{
"classname" "func_breakable"
"model" "*1"
"health" "75"
}
"""
	var lump_data: Array[PackedByteArray] = []
	for _i: int in range(15):
		lump_data.append(PackedByteArray())

	lump_data[BspV30Parser.LUMP_ENTITIES] = ent_text.to_ascii_buffer()

	# Planes: plane 0 = +Z (floor), plane 1 = +X (vertical ladder face)
	var sp := StreamPeerBuffer.new()
	sp.put_float(0.0); sp.put_float(0.0); sp.put_float(1.0); sp.put_float(0.0); sp.put_32(2)
	sp.put_float(1.0); sp.put_float(0.0); sp.put_float(0.0); sp.put_float(0.0); sp.put_32(0)
	lump_data[BspV30Parser.LUMP_PLANES] = sp.data_array

	# Textures: 0=embedded concrete, 1=external brick01, 2=CLIP, 3=SKY
	var mt0: PackedByteArray = _make_miptex("concrete", 8, 8, 1, true)
	var mt1: PackedByteArray = _make_miptex("brick01", 8, 8, 0, false)
	var mt2: PackedByteArray = _make_miptex("CLIP", 8, 8, 0, false)
	var mt3: PackedByteArray = _make_miptex("SKY", 8, 8, 0, false)
	sp = StreamPeerBuffer.new()
	sp.put_32(4)
	var hdr_len: int = 4 + 4 * 4
	sp.put_32(hdr_len)
	sp.put_32(hdr_len + mt0.size())
	sp.put_32(hdr_len + mt0.size() + mt1.size())
	sp.put_32(hdr_len + mt0.size() + mt1.size() + mt2.size())
	sp.put_data(mt0); sp.put_data(mt1); sp.put_data(mt2); sp.put_data(mt3)
	lump_data[BspV30Parser.LUMP_TEXTURES] = sp.data_array

	# Vertices: quad in GoldSrc XY plane at Z=0
	sp = StreamPeerBuffer.new()
	for v: Vector3 in [Vector3(0, 0, 0), Vector3(128, 0, 0), Vector3(128, 128, 0), Vector3(0, 128, 0)]:
		sp.put_float(v.x); sp.put_float(v.y); sp.put_float(v.z)
	lump_data[BspV30Parser.LUMP_VERTICES] = sp.data_array

	# Texinfo: 0->mt0, 1->mt2(CLIP), 2->mt3(SKY), 3->mt1(external brick01)
	sp = StreamPeerBuffer.new()
	for mt_id: int in [0, 2, 3, 1]:
		sp.put_float(1.0); sp.put_float(0.0); sp.put_float(0.0); sp.put_float(0.0)
		sp.put_float(0.0); sp.put_float(1.0); sp.put_float(0.0); sp.put_float(0.0)
		sp.put_32(mt_id); sp.put_32(0)
	lump_data[BspV30Parser.LUMP_TEXINFO] = sp.data_array

	# Edges (0..3) and Surfedges (0,1,2,3)
	sp = StreamPeerBuffer.new()
	sp.put_u16(0); sp.put_u16(1)
	sp.put_u16(1); sp.put_u16(2)
	sp.put_u16(2); sp.put_u16(3)
	sp.put_u16(3); sp.put_u16(0)
	lump_data[BspV30Parser.LUMP_EDGES] = sp.data_array

	sp = StreamPeerBuffer.new()
	for se: int in [0, 1, 2, 3]:
		sp.put_32(se)
	lump_data[BspV30Parser.LUMP_SURFEDGES] = sp.data_array

	# Faces: 0=world concrete, 1=world CLIP, 2=world SKY, 3=submodel *1 vertical face (brick01)
	sp = StreamPeerBuffer.new()
	for f: Array in [[0, 0, 0, 4, 0], [0, 0, 0, 4, 1], [0, 0, 0, 4, 2], [1, 0, 0, 4, 3]]:
		sp.put_u16(f[0]); sp.put_u16(f[1]); sp.put_32(f[2]); sp.put_u16(f[3]); sp.put_u16(f[4])
		sp.put_32(0); sp.put_32(-1)
	lump_data[BspV30Parser.LUMP_FACES] = sp.data_array

	# Models: *0 (faces 0..2), *1 (face 3, mins/maxs)
	sp = StreamPeerBuffer.new()
	# Model *0
	for val: float in [0.0, 0.0, 0.0, 128.0, 128.0, 64.0, 0.0, 0.0, 0.0]:
		sp.put_float(val)
	sp.put_32(0); sp.put_32(0); sp.put_32(0); sp.put_32(0)
	sp.put_32(1); sp.put_32(0); sp.put_32(3)
	# Model *1
	for val: float in [0.0, 0.0, 0.0, 64.0, 64.0, 128.0, 0.0, 0.0, 0.0]:
		sp.put_float(val)
	sp.put_32(0); sp.put_32(0); sp.put_32(0); sp.put_32(0)
	sp.put_32(1); sp.put_32(3); sp.put_32(1)
	lump_data[BspV30Parser.LUMP_MODELS] = sp.data_array

	# Assemble BSP v30 file
	var out := StreamPeerBuffer.new()
	out.put_32(BspV30Parser.BSP_VERSION)
	var cur_off: int = 4 + 15 * 8
	for i: int in range(15):
		out.put_32(cur_off)
		out.put_32(lump_data[i].size())
		cur_off += lump_data[i].size()
	for i: int in range(15):
		out.put_data(lump_data[i])

	var wad_bytes: PackedByteArray = _make_wad3([{"name": "brick01", "data": _make_miptex("brick01", 8, 8, 1, true)}])
	return {"bsp": out.data_array, "wad": wad_bytes}

func _test_bsp_v30() -> void:
	var synth: Dictionary = _build_synthetic_bsp()
	var map: MapBase = DualMapLoader.load_from_bytes("de_test.bsp", synth["bsp"], [synth["wad"]])
	_check(map != null, "DualMapLoader loads synthetic .bsp")
	_check(map.t_spawns.size() == 1, "BSP parsed t_spawns")
	_check(map.ct_spawns.size() == 1, "BSP parsed ct_spawns")
	_check(is_equal_approx(float(map.t_spawns[0]["yaw"]), 0.0), "GoldSrc yaw 90 -> Godot yaw 0")
	_check(map.bomb_site_centers.has(&"A"), "BSP parsed func_bomb_target into bomb_site_centers")
	_check(map.water_volumes.size() == 1, "BSP parsed func_water into water_volumes")
	_check(map.map_type == SourceConstants.MapType.BOMB, "BSP with bomb site sets MapType.BOMB")

	var kinds: Dictionary = {}
	for trig: Dictionary in map.triggers:
		kinds[trig["kind"]] = trig["data"]
	_check(kinds.has(&"buy_zone") and int(kinds[&"buy_zone"]["team"]) == 1, "BSP parsed func_buyzone")
	_check(kinds.has(&"teleport") and kinds[&"teleport"].has("dest_pos"), "BSP resolved trigger_teleport target")
	_check(kinds.has(&"trigger_push") and (kinds[&"trigger_push"]["accel_hu"] as Vector3).y > 700.0, "BSP parsed trigger_push UP")
	_check(kinds.has(&"ladder") and is_equal_approx((kinds[&"ladder"]["normal"] as Vector3).x, 1.0), "BSP derived func_ladder normal")

	var world_body: StaticBody3D = map.get_node("WorldSpawn") as StaticBody3D
	_check(world_body != null and world_body.collision_layer == SourceConstants.LAYER_WORLD, "WorldSpawn on LAYER_WORLD")
	var world_mi: MeshInstance3D = world_body.get_node("WorldMesh") as MeshInstance3D
	_check(world_mi.mesh.get_surface_count() == 1, "SKY and CLIP skipped from render (only 1 visible surface)")
	var world_cs: CollisionShape3D = world_body.get_child(1) as CollisionShape3D
	var col_faces: PackedVector3Array = (world_cs.shape as ConcavePolygonShape3D).get_faces()
	# 2 faces collide (concrete + CLIP) = 4 triangles = 12 vertices; SKY excluded.
	_check(col_faces.size() == 12, "Concrete + CLIP in collision, SKY excluded (got %d verts)" % col_faces.size())

	var breakable: StaticBody3D = map.get_node("Breakable_1") as StaticBody3D
	_check(breakable != null and is_equal_approx(float(breakable.get_meta(&"prop_hp")), 75.0), "func_breakable tagged with prop_hp")
	map.free()

func _test_glb_importer() -> void:
	var src := Node3D.new()
	src.name = "TestGlbMap"

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "floor_solid"
	var floor_bm := BoxMesh.new()
	floor_bm.size = Vector3(20.0, 1.0, 20.0)
	floor_mi.mesh = floor_bm
	src.add_child(floor_mi)

	var sp_t := Node3D.new()
	sp_t.name = "spawn_t_01"
	sp_t.position = Vector3(0.0, 2.0, 5.0)
	src.add_child(sp_t)

	var sp_ct := Node3D.new()
	sp_ct.name = "spawn_ct_01"
	sp_ct.position = Vector3(0.0, 2.0, -5.0)
	src.add_child(sp_ct)

	for trig_name: String in [
		"trigger_teleport_fail",
		"trigger_push_up",
		"trigger_boost_01",
		"trigger_water_pool",
		"trigger_buyzone_t",
		"trigger_site_a",
		"trigger_site_b",
	]:
		var tm := MeshInstance3D.new()
		tm.name = trig_name
		var bm := BoxMesh.new()
		bm.size = Vector3(4.0, 2.0, 4.0)
		tm.mesh = bm
		tm.position = Vector3(2.0, 1.0, 0.0)
		src.add_child(tm)

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	_check(doc.append_from_scene(src, state) == OK, "GLTFDocument serialized test scene")
	var glb_bytes: PackedByteArray = doc.generate_buffer(state)
	src.free()
	_check(not glb_bytes.is_empty(), "GLTFDocument generated GLB bytes")

	var map: MapBase = DualMapLoader.load_from_bytes("surf_test.glb", glb_bytes)
	_check(map != null, "DualMapLoader loads .glb bytes")
	_check(map.t_spawns.size() == 1 and map.ct_spawns.size() == 1, "GLB extracted T & CT spawns")
	_check(map.water_volumes.size() == 1, "GLB extracted water volume")
	_check(map.bomb_site_centers.has(&"A") and map.bomb_site_centers.has(&"B"), "GLB extracted sites A & B")
	_check(map.triggers.size() == 6, "GLB extracted 6 triggers (got %d)" % map.triggers.size())
	_check(map.find_child("trigger_teleport_fail", true, false) == null, "GLB removed helper trigger meshes")

	var imported_floor: MeshInstance3D = map.find_child("floor_solid", true, false) as MeshInstance3D
	_check(imported_floor != null, "GLB preserved solid floor mesh")
	var collider: StaticBody3D = imported_floor.find_child("TrimeshCollider", false, false) as StaticBody3D
	_check(collider != null and collider.collision_layer == SourceConstants.LAYER_WORLD, "GLB built trimesh StaticBody3D on LAYER_WORLD")
	map.free()
