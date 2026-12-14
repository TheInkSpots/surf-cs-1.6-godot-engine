class_name ProceduralTextures
extends RefCounted

## Generates crisp procedural StandardMaterial3D & ImageTexture surfaces
## for Surf dev grids, chevrons, and de_dust2 sandstone/crates/metal/decals
## with zero external asset dependencies.

static var _cache: Dictionary = {}

static func get_material(mat_id: StringName) -> StandardMaterial3D:
	if _cache.has(mat_id):
		return _cache[mat_id] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	match mat_id:
		&"dev_floor":
			mat.albedo_texture = _make_grid_texture(Color(0.20, 0.22, 0.26), Color(0.32, 0.36, 0.42), 128, 16)
			mat.roughness = 0.75
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
		&"dev_wall":
			mat.albedo_texture = _make_grid_texture(Color(0.28, 0.30, 0.34), Color(0.45, 0.48, 0.54), 128, 16)
			mat.roughness = 0.80
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
		&"surf_ramp":
			mat.albedo_texture = _make_chevron_texture(Color(0.11, 0.38, 0.55), Color(0.24, 0.78, 0.96), 128)
			mat.roughness = 0.25
			mat.metallic = 0.15
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
		&"surf_ramp_gold":
			mat.albedo_texture = _make_chevron_texture(Color(0.50, 0.34, 0.08), Color(0.95, 0.76, 0.22), 128)
			mat.roughness = 0.22
			mat.metallic = 0.25
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
		&"surf_booster":
			mat.albedo_texture = _make_chevron_texture(Color(0.12, 0.55, 0.25), Color(0.35, 0.98, 0.52), 128)
			mat.albedo_color = Color(1.0, 1.0, 1.0, 0.32)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.emission_enabled = true
			mat.emission = Color(0.12, 0.72, 0.32)
			mat.emission_energy_multiplier = 0.35
			mat.roughness = 0.3
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
		&"surf_fail":
			mat.albedo_texture = _make_grid_texture(Color(0.35, 0.08, 0.08), Color(0.85, 0.20, 0.16), 128, 16)
			mat.emission_enabled = true
			mat.emission = Color(0.6, 0.1, 0.1)
			mat.emission_energy_multiplier = 0.35
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
		&"dust_sand":
			mat.albedo_texture = _make_noise_texture(Color(0.76, 0.65, 0.48), Color(0.68, 0.56, 0.40), 128, 42)
			mat.roughness = 0.92
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
		&"dust_wall":
			mat.albedo_texture = _make_brick_texture(Color(0.78, 0.68, 0.52), Color(0.62, 0.52, 0.38), 128)
			mat.roughness = 0.85
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
		&"dust_wall_dark":
			mat.albedo_texture = _make_brick_texture(Color(0.54, 0.46, 0.36), Color(0.40, 0.33, 0.26), 128)
			mat.roughness = 0.88
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
		&"dust_crate":
			mat.albedo_texture = _make_crate_texture(Color(0.52, 0.38, 0.22), Color(0.36, 0.25, 0.14), 128)
			mat.roughness = 0.78
		&"dust_door":
			mat.albedo_texture = _make_grid_texture(Color(0.26, 0.34, 0.24), Color(0.18, 0.24, 0.17), 128, 32)
			mat.roughness = 0.6
			mat.metallic = 0.35
		&"site_a_zone":
			mat.albedo_color = Color(0.95, 0.25, 0.20, 0.22)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.emission_enabled = true
			mat.emission = Color(0.95, 0.25, 0.20)
			mat.emission_energy_multiplier = 0.5
		&"site_b_zone":
			mat.albedo_color = Color(0.20, 0.62, 0.98, 0.22)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.emission_enabled = true
			mat.emission = Color(0.20, 0.62, 0.98)
			mat.emission_energy_multiplier = 0.5
		&"buy_zone":
			mat.albedo_color = Color(0.22, 0.88, 0.44, 0.16)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		&"prop_barrel":
			mat.albedo_color = Color(0.75, 0.18, 0.14)
			mat.roughness = 0.45
			mat.metallic = 0.55
		&"water":
			mat.albedo_color = Color(0.10, 0.48, 0.68, 0.54)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 0.12
		&"surf_ice":
			mat.albedo_texture = _make_grid_texture(Color(0.58, 0.86, 0.98), Color(0.84, 0.96, 1.0), 128, 32)
			mat.roughness = 0.08
			mat.metallic = 0.18
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
		&"wind_push":
			mat.albedo_color = Color(0.32, 0.88, 1.0, 0.18)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.emission_enabled = true
			mat.emission = Color(0.25, 0.82, 1.0)
			mat.emission_energy_multiplier = 0.45
		&"castle_stone":
			mat.albedo_texture = _make_brick_texture(Color(0.44, 0.43, 0.41), Color(0.28, 0.27, 0.26), 128)
			mat.roughness = 0.90
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
		&"castle_floor":
			mat.albedo_texture = _make_noise_texture(Color(0.34, 0.42, 0.28), Color(0.42, 0.38, 0.30), 128, 77)
			mat.roughness = 0.92
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.30, 0.30, 0.30)
		&"castle_wood":
			mat.albedo_texture = _make_crate_texture(Color(0.40, 0.26, 0.14), Color(0.26, 0.16, 0.08), 128)
			mat.roughness = 0.82
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
		_:
			mat.albedo_color = Color(0.6, 0.6, 0.6)

	_cache[mat_id] = mat
	return mat

static func _make_grid_texture(bg: Color, line: Color, size: int, step: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	for y: int in range(size):
		for x: int in range(size):
			if x % step == 0 or y % step == 0 or x == size - 1 or y == size - 1:
				img.set_pixel(x, y, line)
	return ImageTexture.create_from_image(img)

static func _make_chevron_texture(bg: Color, stripe: Color, size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	for y: int in range(size):
		for x: int in range(size):
			var band: int = (x + y) % 32
			if band < 6:
				img.set_pixel(x, y, stripe)
			elif x < 2 or y < 2:
				img.set_pixel(x, y, stripe.darkened(0.35))
	return ImageTexture.create_from_image(img)

static func _make_noise_texture(c1: Color, c2: Color, size: int, seed_val: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for y: int in range(size):
		for x: int in range(size):
			var t: float = rng.randf()
			img.set_pixel(x, y, c1.lerp(c2, t * 0.6))
	return ImageTexture.create_from_image(img)

static func _make_brick_texture(brick: Color, mortar: Color, size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(brick)
	var row_h: int = 16
	var col_w: int = 32
	for y: int in range(size):
		var row: int = y / row_h
		var offset: int = (row % 2) * (col_w / 2)
		for x: int in range(size):
			if y % row_h < 2 or (x + offset) % col_w < 2:
				img.set_pixel(x, y, mortar)
	return ImageTexture.create_from_image(img)

static func _make_crate_texture(wood: Color, trim: Color, size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(wood)
	for y: int in range(size):
		for x: int in range(size):
			var border: bool = x < 10 or x >= size - 10 or y < 10 or y >= size - 10
			var diag: bool = absi(x - y) < 6 or absi((size - 1 - x) - y) < 6
			var plank: bool = y % 24 == 0
			if border or diag:
				img.set_pixel(x, y, trim)
			elif plank:
				img.set_pixel(x, y, trim.lightened(0.15))
	return ImageTexture.create_from_image(img)
