class_name DualMapLoader
extends RefCounted

## Unified dispatcher for .bsp (GoldSrc v30 + WAD3) and .glb/.gltf maps.
## Supports both Desktop file paths and Web PackedByteArray uploads via JavaScriptBridge.

# Kept alive across async browser FileReader callbacks.
static var _web_picker_cb: Variant = null
static var _web_pending_wads: Array[PackedByteArray] = []
static var _web_pending_map_name: String = ""
static var _web_pending_map_bytes: PackedByteArray = PackedByteArray()

const SUPPORTED_EXTENSIONS: PackedStringArray = ["bsp", "glb", "gltf"]

static func discover_maps_in_dir(dir_path: String = "res://features/maps") -> Dictionary:
	var found: Dictionary = {} ## StringName(id) -> String(full_path)
	_scan_maps_recursive(dir_path, found)
	return found

static func _scan_maps_recursive(dir_path: String, found: Dictionary) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	var files: PackedStringArray = dir.get_files()
	files.sort()
	for fname: String in files:
		if fname.get_extension().to_lower() in SUPPORTED_EXTENSIONS:
			var mid := StringName(fname.get_basename().to_lower())
			if not found.has(mid):
				found[mid] = dir_path.path_join(fname)
	var subdirs: PackedStringArray = dir.get_directories()
	subdirs.sort()
	for sub: String in subdirs:
		if sub == "importers" or sub.begins_with("."):
			continue
		_scan_maps_recursive(dir_path.path_join(sub), found)

static func load_from_file(path: String, wad_paths: PackedStringArray = PackedStringArray()) -> MapBase:
	var ext: String = path.get_extension().to_lower()
	match ext:
		"bsp":
			var wad := Wad3Loader.new()
			for wp: String in wad_paths:
				wad.load_wad_file(wp)
			if wad_paths.is_empty():
				var dir: DirAccess = DirAccess.open(path.get_base_dir())
				if dir != null:
					for fname: String in dir.get_files():
						if fname.get_extension().to_lower() == "wad":
							wad.load_wad_file(path.get_base_dir().path_join(fname))
			return BspV30Parser.load_from_file(path, wad)
		"glb", "gltf":
			return GlbMapImporter.load_from_file(path)
		_:
			push_error("DualMapLoader: unsupported map extension '.%s' (%s)" % [ext, path])
			return null

static func load_from_bytes(
	filename: String,
	bytes: PackedByteArray,
	wad_bytes_list: Array[PackedByteArray] = []
) -> MapBase:
	var ext: String = filename.get_extension().to_lower()
	var map_name: String = filename.get_file().get_basename()
	match ext:
		"bsp":
			var wad := Wad3Loader.new()
			for wb: PackedByteArray in wad_bytes_list:
				wad.load_wad_bytes(wb)
			return BspV30Parser.load_from_bytes(bytes, map_name, wad)
		"glb", "gltf":
			return GlbMapImporter.load_from_bytes(bytes, map_name)
		_:
			push_error("DualMapLoader: unsupported map extension '.%s' (%s)" % [ext, filename])
			return null

## Opens a browser <input type="file" accept=".bsp,.wad,.glb" multiple> picker on Web builds
## and invokes on_map_loaded.call(map: MapBase) once the selected files finish reading.
static func open_web_file_picker(on_map_loaded: Callable) -> void:
	open_web_file_picker_raw(func(filename: String, map_bytes: PackedByteArray, wad_bytes_list: Array[PackedByteArray]) -> void:
		var map: MapBase = load_from_bytes(filename, map_bytes, wad_bytes_list)
		if on_map_loaded.is_valid():
			on_map_loaded.call(map)
	)

## Opens a browser file picker and returns raw bytes via on_files_ready.call(filename, map_bytes, wad_bytes_list).
## Uses DataURL base64 transport so binary bytes bridge reliably across all Godot 4.x Web builds.
static func open_web_file_picker_raw(on_files_ready: Callable) -> void:
	if not OS.has_feature("web"):
		push_warning("DualMapLoader.open_web_file_picker is only available on Web builds.")
		return

	_web_pending_wads.clear()
	_web_pending_map_name = ""
	_web_pending_map_bytes = PackedByteArray()

	_web_picker_cb = JavaScriptBridge.create_callback(func(args: Array) -> void:
		if args.size() < 3:
			return
		var fname: String = String(args[0])
		var b64: String = String(args[1])
		var is_last: bool = bool(args[2])
		var bytes: PackedByteArray = Marshalls.base64_to_raw(b64) if not b64.is_empty() else PackedByteArray()
		var ext: String = fname.get_extension().to_lower()
		if ext == "wad":
			_web_pending_wads.append(bytes)
		elif ext in SUPPORTED_EXTENSIONS:
			_web_pending_map_name = fname
			_web_pending_map_bytes = bytes
		if is_last and not _web_pending_map_name.is_empty():
			var out_name: String = _web_pending_map_name
			var out_bytes: PackedByteArray = _web_pending_map_bytes
			var out_wads: Array[PackedByteArray] = _web_pending_wads.duplicate()
			_web_pending_wads.clear()
			_web_pending_map_name = ""
			_web_pending_map_bytes = PackedByteArray()
			if on_files_ready.is_valid():
				on_files_ready.call(out_name, out_bytes, out_wads)
	)

	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	window._godotDualMapFileCb = _web_picker_cb
	JavaScriptBridge.eval("""
		(function() {
			var input = document.createElement('input');
			input.type = 'file';
			input.accept = '.bsp,.wad,.glb,.gltf';
			input.multiple = true;
			input.onchange = function(e) {
				var files = Array.from(e.target.files || []);
				var remaining = files.length;
				if (remaining === 0) return;
				files.forEach(function(file) {
					var reader = new FileReader();
					reader.onload = function(ev) {
						remaining -= 1;
						var dataUrl = String(ev.target.result || '');
						var comma = dataUrl.indexOf(',');
						var b64 = comma >= 0 ? dataUrl.slice(comma + 1) : '';
						if (window._godotDualMapFileCb) {
							window._godotDualMapFileCb(file.name, b64, remaining === 0);
						}
					};
					reader.readAsDataURL(file);
				});
			};
			input.click();
		})();
	""", true)
