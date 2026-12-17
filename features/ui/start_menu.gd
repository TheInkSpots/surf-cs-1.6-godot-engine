class_name StartMenu
extends Control

## Starting Menu for selecting maps, team, bot roster, single-player death restart,
## and Source physics ConVars before launching into gameplay.

signal game_launch_requested(config: Dictionary)

var _selected_map: StringName = &"surf_sandbox_04"
var _selected_team: int = SourceConstants.Team.TERRORIST
var _map_catalog: Dictionary = {}
var _map_order: Array[StringName] = []

var _map_desc_label: Label
var _map_list: VBoxContainer
var _upload_dialog: FileDialog
var _map_buttons: Dictionary = {}
var _t_btn: Button
var _ct_btn: Button
var _bots_check: CheckBox
var _sp_restart_check: CheckBox
var _medieval_check: CheckBox
var _t_bots_spin: SpinBox
var _ct_bots_spin: SpinBox
var _acc_slider: HSlider
var _acc_val_label: Label
var _airaccel_spin: SpinBox
var _maxvel_spin: SpinBox
var _gravity_spin: SpinBox
var _sens_slider: HSlider
var _fov_spin: SpinBox

const MAP_INFO: Dictionary = {
	&"surf_sandbox_05": {
		"label": "surf_sandbox_05 — Grand 5-Stage Surf & Summit",
		"desc": "Long 5-stage CS 1.6 surf gauntlet: Ice slide-in, Stair & Ladder Tower, Swimmable Water Canyon + Updraft, S-Curve & Summit Combat/Buggy Arena.",
		"default_bots": false,
		"airaccel": 150.0,
		"maxvel": 5000.0,
	},
	&"surf_sandbox_04": {
		"label": "surf_sandbox_04 — Feature Testing Lab",
		"desc": "All-in-one proving ground: Gravity Gun + Buoyancy Pool, Ragdoll Blast Stage, 4WD Buggy Track & Ladder/Multiply Surf Bay.",
		"default_bots": false,
		"airaccel": 150.0,
		"maxvel": 5000.0,
	},
	&"surf_sandbox_01": {
		"label": "surf_sandbox_01 — Skill Surf Course",
		"desc": "3-stage CS 1.6 skill surf course with 50°-52° ramps, multiply surf boosters, run timer/PB & VPhysics bay.",
		"default_bots": false,
		"airaccel": 150.0,
		"maxvel": 5000.0,
	},
	&"de_dust2": {
		"label": "de_dust2 — Bomb Defusal (T vs CT)",
		"desc": "Classic CS 1.6 de_dust2 with Buy Zones, Bombsites A & B, C4 plant/defuse, CS economy & smart PODBot AI.",
		"default_bots": true,
		"default_medieval": false,
		"airaccel": 10.0,
		"maxvel": 3500.0,
	},
	&"medieval_keep": {
		"label": "medieval_keep — TF2 Medieval Castle",
		"desc": "TF2 Medieval Mode: Bans firearms & explosives! Battle with Longbows, War Shields (Charge), Claymore Broadswords & War Banners.",
		"default_bots": true,
		"default_medieval": true,
		"airaccel": 10.0,
		"maxvel": 3500.0,
	},
}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_map_catalog()
	_build_ui()
	_select_map(&"surf_sandbox_04")
	_select_team(SourceConstants.Team.TERRORIST)

func _build_map_catalog() -> void:
	_map_catalog = MAP_INFO.duplicate(true)
	_map_order = [&"surf_sandbox_05", &"surf_sandbox_04", &"surf_sandbox_01", &"de_dust2", &"medieval_keep"]
	var discovered: Dictionary = DualMapLoader.discover_maps_in_dir("res://features/maps")
	for mid_var: Variant in discovered.keys():
		var mid: StringName = mid_var
		if _map_catalog.has(mid):
			continue
		var path: String = String(discovered[mid])
		var ext: String = path.get_extension().to_upper()
		var base: String = path.get_file().get_basename()
		var is_comp: bool = base.to_lower().begins_with("de_") or base.to_lower().begins_with("cs_")
		_map_catalog[mid] = {
			"label": "%s [%s]" % [base, ext],
			"desc": "Imported %s map (%s)." % [ext, path.get_file()],
			"default_bots": is_comp,
			"airaccel": 10.0 if is_comp else 150.0,
			"maxvel": 3500.0 if is_comp else 5000.0,
			"path": path,
		}
		_map_order.append(mid)

func _select_map(map_id: StringName) -> void:
	_selected_map = map_id
	var info: Dictionary = _map_catalog[map_id]
	_map_desc_label.text = info["desc"]
	_bots_check.button_pressed = info["default_bots"]
	_medieval_check.button_pressed = bool(info.get("default_medieval", false))
	_airaccel_spin.value = info["airaccel"]
	_maxvel_spin.value = info["maxvel"]
	for k: Variant in _map_buttons.keys():
		var btn: Button = _map_buttons[k]
		btn.modulate = Color(0.45, 0.95, 1.0) if k == map_id else Color(0.85, 0.88, 0.92)

func _select_team(team: int) -> void:
	_selected_team = team
	_t_btn.modulate = Color(1.0, 0.55, 0.35) if team == SourceConstants.Team.TERRORIST else Color(0.8, 0.8, 0.85)
	_ct_btn.modulate = Color(0.45, 0.82, 1.0) if team == SourceConstants.Team.COUNTER_TERRORIST else Color(0.8, 0.8, 0.85)

func _on_launch_pressed() -> void:
	visible = false
	var sel_info: Dictionary = _map_catalog[_selected_map]
	var cfg := {
		"map_id": _selected_map,
		"map_path": sel_info.get("path", ""),
		"player_team": _selected_team,
		"bots_enabled": _bots_check.button_pressed,
		"single_player_restart": _sp_restart_check.button_pressed,
		"medieval_mode": _medieval_check.button_pressed,
		"t_bots": int(_t_bots_spin.value),
		"ct_bots": int(_ct_bots_spin.value),
		"bot_accuracy": _acc_slider.value / 100.0,
		"sv_airaccelerate": _airaccel_spin.value,
		"sv_maxvelocity": _maxvel_spin.value,
		"sv_gravity": _gravity_spin.value,
		"sensitivity": _sens_slider.value / 1000.0,
		"fov": _fov_spin.value,
	}
	if sel_info.has("uploaded_map"):
		cfg["uploaded_map"] = sel_info["uploaded_map"]
	game_launch_requested.emit(cfg)

func _on_upload_map_pressed() -> void:
	if OS.has_feature("web"):
		DualMapLoader.open_web_file_picker_raw(_register_uploaded_map)
		return
	if _upload_dialog == null:
		_upload_dialog = FileDialog.new()
		_upload_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		_upload_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_upload_dialog.filters = PackedStringArray(["*.bsp, *.wad, *.glb, *.gltf ; CS 1.6 BSP/WAD or GLB Maps"])
		_upload_dialog.files_selected.connect(_on_desktop_files_selected)
		add_child(_upload_dialog)
	_upload_dialog.popup_centered_ratio(0.65)

func _on_desktop_files_selected(paths: PackedStringArray) -> void:
	var map_name: String = ""
	var map_bytes := PackedByteArray()
	var wad_list: Array[PackedByteArray] = []
	for p: String in paths:
		var ext: String = p.get_extension().to_lower()
		var data: PackedByteArray = FileAccess.get_file_as_bytes(p)
		if data.is_empty():
			continue
		if ext == "wad":
			wad_list.append(data)
		elif ext in DualMapLoader.SUPPORTED_EXTENSIONS:
			map_name = p.get_file()
			map_bytes = data
	if not map_name.is_empty():
		_register_uploaded_map(map_name, map_bytes, wad_list)

func _register_uploaded_map(filename: String, map_bytes: PackedByteArray, wad_list: Array[PackedByteArray]) -> void:
	var base: String = filename.get_file().get_basename()
	var ext: String = filename.get_extension().to_upper()
	var mid := StringName("upload_" + base.to_lower())
	var is_comp: bool = base.to_lower().begins_with("de_") or base.to_lower().begins_with("cs_")
	_map_catalog[mid] = {
		"label": "%s [UPLOAD %s]" % [base, ext],
		"desc": "Client-uploaded %s (%d KB, %d WADs)." % [filename, map_bytes.size() / 1024, wad_list.size()],
		"default_bots": is_comp,
		"airaccel": 10.0 if is_comp else 150.0,
		"maxvel": 3500.0 if is_comp else 5000.0,
		"uploaded_map": {"filename": filename, "bytes": map_bytes, "wads": wad_list},
	}
	if not _map_buttons.has(mid):
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(_select_map.bind(mid))
		_map_list.add_child(btn)
		_map_buttons[mid] = btn
	(_map_buttons[mid] as Button).text = _map_catalog[mid]["label"]
	_select_map(mid)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.06, 0.10, 0.93)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -440
	panel.offset_right = 440
	panel.offset_top = -285
	panel.offset_bottom = 285
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.16, 0.97)
	sb.border_color = Color(0.24, 0.68, 0.92, 0.88)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	panel.add_child(root_vbox)

	var title := Label.new()
	title.text = "CS 1.6 SURF & DE_DUST2"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.modulate = Color(0.38, 0.92, 1.0)
	root_vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Source/Rapier 100 Hz Movement  •  Tactical Bomb Defusal  •  VPhysics Sandbox"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.modulate = Color(0.68, 0.76, 0.86)
	root_vbox.add_child(subtitle)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(cols)

	# --- Left Column: Map Cards + Team Selector ---
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	var map_hdr := Label.new()
	map_hdr.text = "1. SELECT MAP"
	map_hdr.modulate = Color(1.0, 0.85, 0.35)
	left_col.add_child(map_hdr)

	var map_scroll := ScrollContainer.new()
	map_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_scroll.custom_minimum_size = Vector2(0, 210)
	map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_col.add_child(map_scroll)

	_map_list = VBoxContainer.new()
	_map_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_list.add_theme_constant_override("separation", 6)
	map_scroll.add_child(_map_list)

	for mid: StringName in _map_order:
		var btn := Button.new()
		btn.text = _map_catalog[mid]["label"]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(_select_map.bind(mid))
		_map_list.add_child(btn)
		_map_buttons[mid] = btn

	var upload_btn := Button.new()
	upload_btn.text = "+ Upload Map (.bsp / .wad / .glb)..."
	upload_btn.custom_minimum_size = Vector2(0, 34)
	upload_btn.modulate = Color(0.55, 1.0, 0.72)
	upload_btn.pressed.connect(_on_upload_map_pressed)
	left_col.add_child(upload_btn)

	_map_desc_label = Label.new()
	_map_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_desc_label.custom_minimum_size = Vector2(0, 68)
	_map_desc_label.modulate = Color(0.78, 0.84, 0.90)
	left_col.add_child(_map_desc_label)

	var team_hdr := Label.new()
	team_hdr.text = "2. SELECT TEAM"
	team_hdr.modulate = Color(1.0, 0.85, 0.35)
	left_col.add_child(team_hdr)

	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	left_col.add_child(team_row)
	_t_btn = Button.new()
	_t_btn.text = "Terrorists (T)"
	_t_btn.custom_minimum_size = Vector2(0, 38)
	_t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_t_btn.pressed.connect(_select_team.bind(SourceConstants.Team.TERRORIST))
	team_row.add_child(_t_btn)
	_ct_btn = Button.new()
	_ct_btn.text = "Counter-Terrorists (CT)"
	_ct_btn.custom_minimum_size = Vector2(0, 38)
	_ct_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ct_btn.pressed.connect(_select_team.bind(SourceConstants.Team.COUNTER_TERRORIST))
	team_row.add_child(_ct_btn)

	# --- Right Column: Bots, Physics & Controls ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	var match_hdr := Label.new()
	match_hdr.text = "3. MATCH & BOTS"
	match_hdr.modulate = Color(1.0, 0.85, 0.35)
	right_col.add_child(match_hdr)

	_bots_check = CheckBox.new()
	_bots_check.text = "Enable Bots"
	right_col.add_child(_bots_check)
	_sp_restart_check = CheckBox.new()
	_sp_restart_check.text = "Single-Player: Auto-Restart on Death"
	_sp_restart_check.button_pressed = true
	right_col.add_child(_sp_restart_check)
	_medieval_check = CheckBox.new()
	_medieval_check.text = "TF2 Medieval Mode (Melee / Bows / Shields Only)"
	right_col.add_child(_medieval_check)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 8)
	right_col.add_child(bot_row)
	bot_row.add_child(_make_lbl("T Bots:"))
	_t_bots_spin = _make_spin(0, 7, 3, 1)
	bot_row.add_child(_t_bots_spin)
	bot_row.add_child(_make_lbl("CT Bots:"))
	_ct_bots_spin = _make_spin(0, 7, 4, 1)
	bot_row.add_child(_ct_bots_spin)

	_acc_val_label = _make_lbl("Bot Accuracy: 55%")
	right_col.add_child(_acc_val_label)
	_acc_slider = HSlider.new()
	_acc_slider.min_value = 10.0
	_acc_slider.max_value = 100.0
	_acc_slider.step = 5.0
	_acc_slider.value = 55.0
	_acc_slider.value_changed.connect(func(v: float) -> void: _acc_val_label.text = "Bot Accuracy: %d%%" % int(v))
	right_col.add_child(_acc_slider)

	var phys_hdr := Label.new()
	phys_hdr.text = "4. SOURCE PHYSICS & CONTROLS"
	phys_hdr.modulate = Color(1.0, 0.85, 0.35)
	right_col.add_child(phys_hdr)

	var phys_row := HBoxContainer.new()
	phys_row.add_theme_constant_override("separation", 6)
	right_col.add_child(phys_row)
	phys_row.add_child(_make_lbl("airaccel:"))
	_airaccel_spin = _make_spin(10, 1000, 150, 10)
	phys_row.add_child(_airaccel_spin)
	phys_row.add_child(_make_lbl("maxvel:"))
	_maxvel_spin = _make_spin(1000, 10000, 5000, 250)
	phys_row.add_child(_maxvel_spin)

	var grav_row := HBoxContainer.new()
	grav_row.add_theme_constant_override("separation", 8)
	right_col.add_child(grav_row)
	grav_row.add_child(_make_lbl("gravity:"))
	_gravity_spin = _make_spin(200, 1600, 800, 50)
	grav_row.add_child(_gravity_spin)
	grav_row.add_child(_make_lbl("FOV:"))
	_fov_spin = _make_spin(75, 115, 90, 1)
	grav_row.add_child(_fov_spin)

	var cam_row := HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 8)
	right_col.add_child(cam_row)
	cam_row.add_child(_make_lbl("Sensitivity:"))
	_sens_slider = HSlider.new()
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.min_value = 0.5
	_sens_slider.max_value = 6.0
	_sens_slider.step = 0.1
	_sens_slider.value = 2.2
	cam_row.add_child(_sens_slider)

	# --- Footer: Launch + Quit ---
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(foot_row)
	var launch_btn := Button.new()
	launch_btn.text = "PLAY / LAUNCH MAP"
	launch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	launch_btn.custom_minimum_size = Vector2(0, 46)
	launch_btn.add_theme_font_size_override("font_size", 19)
	launch_btn.modulate = Color(0.35, 1.0, 0.55)
	launch_btn.pressed.connect(_on_launch_pressed)
	foot_row.add_child(launch_btn)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT"
	quit_btn.custom_minimum_size = Vector2(110, 46)
	quit_btn.add_theme_font_size_override("font_size", 16)
	quit_btn.modulate = Color(1.0, 0.45, 0.40)
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	quit_btn.visible = not OS.has_feature("web")
	foot_row.add_child(quit_btn)

func _make_lbl(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _make_spin(mn: float, mx: float, val: float, stp: float) -> SpinBox:
	var sp := SpinBox.new()
	sp.min_value = mn
	sp.max_value = mx
	sp.value = val
	sp.step = stp
	return sp
