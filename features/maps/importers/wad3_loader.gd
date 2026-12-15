class_name Wad3Loader
extends RefCounted

## GoldSrc WAD3 archive and embedded miptex texture decoder.
## Decodes 8-bit indexed miptex images + 256-color RGB palettes into ImageTexture.

const WAD3_MAGIC: String = "WAD3"
const WAD_TYPE_MIPTEX: int = 0x43
const MAX_TEX_DIM: int = 4096

const SKIP_RENDER_NAMES: PackedStringArray = [
	"SKY",
	"CLIP",
	"NULL",
	"AAATRIGGER",
	"ORIGIN",
	"HINT",
	"SKIP",
]

var _textures: Dictionary = {} ## lowercase_name -> ImageTexture

func load_wad_file(path: String) -> Error:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return FileAccess.get_open_error() if FileAccess.get_open_error() != OK else ERR_FILE_CANT_READ
	return load_wad_bytes(bytes)

func load_wad_bytes(bytes: PackedByteArray) -> Error:
	if bytes.size() < 12:
		return ERR_INVALID_DATA
	var magic: String = bytes.slice(0, 4).get_string_from_ascii()
	if magic != WAD3_MAGIC:
		return ERR_INVALID_DATA

	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = bytes
	buf.seek(4)

	var num_lumps: int = buf.get_32()
	var dir_offset: int = buf.get_32()
	if num_lumps < 0 or dir_offset < 12 or dir_offset + num_lumps * 32 > bytes.size():
		return ERR_INVALID_DATA

	for i: int in range(num_lumps):
		buf.seek(dir_offset + i * 32)
		var file_pos: int = buf.get_32()
		var _disk_size: int = buf.get_32()
		var _size: int = buf.get_32()
		var lump_type: int = buf.get_u8()
		var compression: int = buf.get_u8()
		buf.get_u16() # padding
		var raw_name: PackedByteArray = buf.get_data(16)[1]
		var tex_name: String = read_c_string(raw_name)
		if lump_type != WAD_TYPE_MIPTEX or compression != 0:
			continue
		var decoded: Dictionary = decode_miptex(bytes, file_pos)
		if decoded.has("texture") and decoded["texture"] != null:
			var key: String = String(decoded.get("name", tex_name)).to_lower()
			if not key.is_empty():
				_textures[key] = decoded["texture"]
	return OK

func get_texture(tex_name: String) -> ImageTexture:
	return _textures.get(tex_name.to_lower(), null) as ImageTexture

func has_texture(tex_name: String) -> bool:
	return _textures.has(tex_name.to_lower())

## Decodes a GoldSrc miptex structure starting at base_offset inside bytes.
## Returns {"name": String, "width": int, "height": int, "texture": ImageTexture (or null if external)}.
static func decode_miptex(bytes: PackedByteArray, base_offset: int) -> Dictionary:
	if base_offset < 0 or base_offset + 40 > bytes.size():
		return {}

	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = bytes
	buf.seek(base_offset)

	var raw_name: PackedByteArray = buf.get_data(16)[1]
	var tex_name: String = read_c_string(raw_name)
	var width: int = buf.get_u32()
	var height: int = buf.get_u32()
	var off0: int = buf.get_u32()
	var _off1: int = buf.get_u32()
	var _off2: int = buf.get_u32()
	var off3: int = buf.get_u32()

	var result := {
		"name": tex_name,
		"width": width,
		"height": height,
		"texture": null,
	}

	if off0 == 0 or width == 0 or height == 0 or width > MAX_TEX_DIM or height > MAX_TEX_DIM:
		return result

	var mip0_pos: int = base_offset + off0
	var pixel_count: int = width * height
	var mip3_w: int = maxi(1, width >> 3)
	var mip3_h: int = maxi(1, height >> 3)
	var palette_header_pos: int = base_offset + off3 + mip3_w * mip3_h
	if mip0_pos + pixel_count > bytes.size() or palette_header_pos + 2 > bytes.size():
		return result

	buf.seek(palette_header_pos)
	var palette_colors: int = buf.get_u16()
	var palette_pos: int = palette_header_pos + 2
	var palette_bytes: int = palette_colors * 3
	if palette_colors <= 0 or palette_pos + palette_bytes > bytes.size():
		return result

	var is_alpha_test: bool = tex_name.begins_with("{")
	var rgba := PackedByteArray()
	rgba.resize(pixel_count * 4)

	for i: int in range(pixel_count):
		var idx: int = bytes[mip0_pos + i]
		var dst: int = i * 4
		if is_alpha_test and idx == 255:
			rgba[dst] = 0
			rgba[dst + 1] = 0
			rgba[dst + 2] = 0
			rgba[dst + 3] = 0
		elif idx < palette_colors:
			var p: int = palette_pos + idx * 3
			rgba[dst] = bytes[p]
			rgba[dst + 1] = bytes[p + 1]
			rgba[dst + 2] = bytes[p + 2]
			rgba[dst + 3] = 255
		else:
			rgba[dst] = 255
			rgba[dst + 1] = 0
			rgba[dst + 2] = 255
			rgba[dst + 3] = 255

	var img: Image = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, rgba)
	img.generate_mipmaps()
	result["texture"] = ImageTexture.create_from_image(img)
	return result

static func create_material(tex_name: String, tex: ImageTexture) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.85
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if tex != null:
		mat.albedo_texture = tex
	else:
		# Deterministic muted fallback color when an external WAD is missing.
		var h: int = abs(tex_name.hash())
		mat.albedo_color = Color.from_hsv(float(h % 360) / 360.0, 0.25, 0.65)
	if tex_name.begins_with("{"):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif is_water_texture(tex_name):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.65
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

static func is_skip_render_texture(tex_name: String) -> bool:
	var upper: String = tex_name.to_upper()
	for s: String in SKIP_RENDER_NAMES:
		if upper == s:
			return true
	return false

static func is_clip_texture(tex_name: String) -> bool:
	return tex_name.to_upper() == "CLIP"

static func is_water_texture(tex_name: String) -> bool:
	return tex_name.begins_with("!") or tex_name.begins_with("*")

static func read_c_string(raw: PackedByteArray) -> String:
	var end_idx: int = raw.find(0)
	if end_idx >= 0:
		return raw.slice(0, end_idx).get_string_from_ascii()
	return raw.get_string_from_ascii()
