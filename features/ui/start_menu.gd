class_name StartMenu
extends Control

## Starting Menu for selecting maps, team, bot roster, single-player death restart,
## and Source physics ConVars before launching into gameplay.

signal game_launch_requested(config: Dictionary)

var _selected_map: StringName = &"surf_sandbox_04"
var _selected_team: int = SourceConstants.Team.TERRORIST

var _map_desc_label: Label
var _map_buttons: Dictionary = {}
var _t_btn: Button
var _ct_btn: Button
var _bots_check: CheckBox
var _sp_restart_check: CheckBox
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
		"airaccel": 10.0,
		"maxvel": 3500.0,
	},
}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_select_map(&"surf_sandbox_04")
	_select_team(SourceConstants.Team.TERRORIST)

func _select_map(map_id: StringName) -> void:
	_selected_map = map_id
	var info: Dictionary = MAP_INFO[map_id]
	_map_desc_label.text = info["desc"]
	_bots_check.button_pressed = info["default_bots"]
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
	game_launch_requested.emit({
		"map_id": _selected_map,
		"player_team": _selected_team,
		"bots_enabled": _bots_check.button_pressed,
		"single_player_restart": _sp_restart_check.button_pressed,
		"t_bots": int(_t_bots_spin.value),
		"ct_bots": int(_ct_bots_spin.value),
		"bot_accuracy": _acc_slider.value / 100.0,
		"sv_airaccelerate": _airaccel_spin.value,
		"sv_maxvelocity": _maxvel_spin.value,
		"sv_gravity": _gravity_spin.value,
		"sensitivity": _sens_slider.value / 1000.0,
		"fov": _fov_spin.value,
	})

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.07, 0.11, 0.92)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -360
	panel.offset_right = 360
	panel.offset_top = -300
	panel.offset_bottom = 300
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.12, 0.17, 0.96)
	sb.border_color = Color(0.24, 0.65, 0.88, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "CS 1.6 SURF & DE_DUST2 — GODOT 4.8+ SOURCE/RAPIER ENGINE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.modulate = Color(0.38, 0.92, 1.0)
	vbox.add_child(title)

	# --- Map Selection ---
	var map_hdr := Label.new()
	map_hdr.text = "1. SELECT MAP"
	map_hdr.modulate = Color(1.0, 0.85, 0.35)
	vbox.add_child(map_hdr)

	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	vbox.add_child(map_row)
	for mid: StringName in [&"surf_sandbox_04", &"surf_sandbox_01", &"de_dust2"]:
		var btn := Button.new()
		btn.text = MAP_INFO[mid]["label"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_select_map.bind(mid))
		map_row.add_child(btn)
		_map_buttons[mid] = btn

	_map_desc_label = Label.new()
	_map_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_desc_label.modulate = Color(0.78, 0.84, 0.90)
	vbox.add_child(_map_desc_label)

	# --- Team & Mode ---
	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	vbox.add_child(team_row)
	_t_btn = Button.new()
	_t_btn.text = "Join Terrorists (T)"
	_t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_t_btn.pressed.connect(_select_team.bind(SourceConstants.Team.TERRORIST))
	team_row.add_child(_t_btn)
	_ct_btn = Button.new()
	_ct_btn.text = "Join Counter-Terrorists (CT)"
	_ct_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ct_btn.pressed.connect(_select_team.bind(SourceConstants.Team.COUNTER_TERRORIST))
	team_row.add_child(_ct_btn)

	# --- Bots & Single-Player Options ---
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 14)
	vbox.add_child(opt_row)
	_bots_check = CheckBox.new()
	_bots_check.text = "Enable Bots"
	opt_row.add_child(_bots_check)
	_sp_restart_check = CheckBox.new()
	_sp_restart_check.text = "Single-Player: Auto-Restart on Death"
	_sp_restart_check.button_pressed = true
	opt_row.add_child(_sp_restart_check)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	vbox.add_child(bot_row)
	bot_row.add_child(_make_lbl("T Bots:"))
	_t_bots_spin = _make_spin(0, 7, 3, 1)
	bot_row.add_child(_t_bots_spin)
	bot_row.add_child(_make_lbl("CT Bots:"))
	_ct_bots_spin = _make_spin(0, 7, 4, 1)
	bot_row.add_child(_ct_bots_spin)
	_acc_val_label = _make_lbl("Bot Accuracy: 55%")
	bot_row.add_child(_acc_val_label)

	_acc_slider = HSlider.new()
	_acc_slider.min_value = 10.0
	_acc_slider.max_value = 100.0
	_acc_slider.step = 5.0
	_acc_slider.value = 55.0
	_acc_slider.value_changed.connect(func(v: float) -> void: _acc_val_label.text = "Bot Accuracy: %d%%" % int(v))
	vbox.add_child(_acc_slider)

	# --- Source Physics ConVars ---
	var phys_hdr := Label.new()
	phys_hdr.text = "2. SOURCE PHYSICS VARIABLES & CONTROLS"
	phys_hdr.modulate = Color(1.0, 0.85, 0.35)
	vbox.add_child(phys_hdr)

	var phys_row := HBoxContainer.new()
	phys_row.add_theme_constant_override("separation", 8)
	vbox.add_child(phys_row)
	phys_row.add_child(_make_lbl("airaccel:"))
	_airaccel_spin = _make_spin(10, 1000, 150, 10)
	phys_row.add_child(_airaccel_spin)
	phys_row.add_child(_make_lbl("maxvel:"))
	_maxvel_spin = _make_spin(1000, 10000, 5000, 250)
	phys_row.add_child(_maxvel_spin)
	phys_row.add_child(_make_lbl("gravity:"))
	_gravity_spin = _make_spin(200, 1600, 800, 50)
	phys_row.add_child(_gravity_spin)

	var cam_row := HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 10)
	vbox.add_child(cam_row)
	cam_row.add_child(_make_lbl("FOV:"))
	_fov_spin = _make_spin(75, 115, 90, 1)
	cam_row.add_child(_fov_spin)
	cam_row.add_child(_make_lbl("Mouse Sensitivity:"))
	_sens_slider = HSlider.new()
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.min_value = 0.5
	_sens_slider.max_value = 6.0
	_sens_slider.step = 0.1
	_sens_slider.value = 2.2
	cam_row.add_child(_sens_slider)

	# --- Launch Button ---
	var launch_btn := Button.new()
	launch_btn.text = "PLAY / LAUNCH MAP"
	launch_btn.custom_minimum_size = Vector2(0, 46)
	launch_btn.add_theme_font_size_override("font_size", 19)
	launch_btn.modulate = Color(0.35, 1.0, 0.55)
	launch_btn.pressed.connect(_on_launch_pressed)
	vbox.add_child(launch_btn)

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
