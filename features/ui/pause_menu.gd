class_name PauseMenu
extends Control

## [ESC] Pause & Settings Overlay:
## - Map selector (surf_sandbox_01 / de_dust2)
## - Team selector (T / CT)
## - BotMatchConfig (Bots toggle, CT/T counts, Accuracy %)
## - Source ConVars (sv_airaccelerate, sv_maxvelocity, Sensitivity, FOV)

signal resumed()

var _bots_check: CheckBox
var _sp_restart_check: CheckBox
var _medieval_check: CheckBox
var _t_bots_spin: SpinBox
var _ct_bots_spin: SpinBox
var _acc_slider: HSlider
var _airaccel_spin: SpinBox
var _sens_slider: HSlider
var _fov_spin: SpinBox

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

func open_menu(config: Dictionary) -> void:
	_bots_check.button_pressed = config.get("bots_enabled", false)
	_sp_restart_check.button_pressed = config.get("single_player_restart", true)
	_medieval_check.button_pressed = config.get("medieval_mode", false)
	_t_bots_spin.value = config.get("t_bots", 3)
	_ct_bots_spin.value = config.get("ct_bots", 4)
	_acc_slider.value = config.get("bot_accuracy", 0.55) * 100.0
	_airaccel_spin.value = config.get("sv_airaccelerate", 150.0)
	_sens_slider.value = config.get("sensitivity", 0.0022) * 1000.0
	_fov_spin.value = config.get("fov", 90.0)
	visible = true

func close_menu() -> void:
	visible = false
	resumed.emit()

func _emit_settings(extra: Dictionary = {}) -> void:
	var cfg: Dictionary = {
		"bots_enabled": _bots_check.button_pressed,
		"single_player_restart": _sp_restart_check.button_pressed,
		"medieval_mode": _medieval_check.button_pressed,
		"t_bots": int(_t_bots_spin.value),
		"ct_bots": int(_ct_bots_spin.value),
		"bot_accuracy": _acc_slider.value / 100.0,
		"sv_airaccelerate": _airaccel_spin.value,
		"sensitivity": _sens_slider.value / 1000.0,
		"fov": _fov_spin.value,
	}
	for k: Variant in extra.keys():
		cfg[k] = extra[k]
	EventBus.settings_changed.emit(cfg)

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.08, 0.72)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = -240
	panel.offset_bottom = 240
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "CS 1.6 SURF & DE_DUST2 — PAUSE MENU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.4, 0.92, 1.0)
	vbox.add_child(title)

	# Map Buttons
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	vbox.add_child(map_row)

	var btn_m5 := Button.new()
	btn_m5.text = "surf_sandbox_05 [5-STG]"
	btn_m5.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_m5.pressed.connect(func() -> void:
		EventBus.map_change_requested.emit(&"surf_sandbox_05")
		close_menu()
	)
	map_row.add_child(btn_m5)

	var btn_lab := Button.new()
	btn_lab.text = "surf_sandbox_04 [LAB]"
	btn_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lab.pressed.connect(func() -> void:
		EventBus.map_change_requested.emit(&"surf_sandbox_04")
		close_menu()
	)
	map_row.add_child(btn_lab)

	var btn_surf := Button.new()
	btn_surf.text = "surf_sandbox_01 [SURF]"
	btn_surf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_surf.pressed.connect(func() -> void:
		EventBus.map_change_requested.emit(&"surf_sandbox_01")
		close_menu()
	)
	map_row.add_child(btn_surf)

	var btn_dust := Button.new()
	btn_dust.text = "de_dust2 [BOMB]"
	btn_dust.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_dust.pressed.connect(func() -> void:
		EventBus.map_change_requested.emit(&"de_dust2")
		close_menu()
	)
	map_row.add_child(btn_dust)

	var btn_med := Button.new()
	btn_med.text = "medieval_keep"
	btn_med.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_med.pressed.connect(func() -> void:
		EventBus.map_change_requested.emit(&"medieval_keep")
		close_menu()
	)
	map_row.add_child(btn_med)

	# Team Switch Buttons
	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	vbox.add_child(team_row)

	var btn_t := Button.new()
	btn_t.text = "Join Terrorists (T)"
	btn_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_t.pressed.connect(func() -> void:
		_emit_settings({"player_team": SourceConstants.Team.TERRORIST})
		close_menu()
	)
	team_row.add_child(btn_t)

	var btn_ct := Button.new()
	btn_ct.text = "Join Counter-Terrorists (CT)"
	btn_ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ct.pressed.connect(func() -> void:
		_emit_settings({"player_team": SourceConstants.Team.COUNTER_TERRORIST})
		close_menu()
	)
	team_row.add_child(btn_ct)

	# Bot & Single-Player Settings
	_bots_check = CheckBox.new()
	_bots_check.text = "Enable Bots (Default OFF on Surf, ON on de_dust2)"
	vbox.add_child(_bots_check)

	_sp_restart_check = CheckBox.new()
	_sp_restart_check.text = "Single-Player: Auto-Restart on Death"
	vbox.add_child(_sp_restart_check)

	_medieval_check = CheckBox.new()
	_medieval_check.text = "TF2 Medieval Mode (Melee / Bows / Shields Only)"
	vbox.add_child(_medieval_check)

	var bot_counts := HBoxContainer.new()
	bot_counts.add_theme_constant_override("separation", 10)
	vbox.add_child(bot_counts)
	var lbl_t := Label.new()
	lbl_t.text = "T Bots:"
	bot_counts.add_child(lbl_t)
	_t_bots_spin = SpinBox.new()
	_t_bots_spin.min_value = 0
	_t_bots_spin.max_value = 7
	bot_counts.add_child(_t_bots_spin)
	var lbl_ct := Label.new()
	lbl_ct.text = "CT Bots:"
	bot_counts.add_child(lbl_ct)
	_ct_bots_spin = SpinBox.new()
	_ct_bots_spin.min_value = 0
	_ct_bots_spin.max_value = 7
	bot_counts.add_child(_ct_bots_spin)

	var acc_lbl := Label.new()
	acc_lbl.text = "Bot Shooting Accuracy (0 - 100%):"
	vbox.add_child(acc_lbl)
	_acc_slider = HSlider.new()
	_acc_slider.min_value = 10.0
	_acc_slider.max_value = 100.0
	_acc_slider.step = 5.0
	vbox.add_child(_acc_slider)

	# Physics ConVars
	var phys_row := HBoxContainer.new()
	phys_row.add_theme_constant_override("separation", 10)
	vbox.add_child(phys_row)
	var lbl_aa := Label.new()
	lbl_aa.text = "sv_airaccelerate:"
	phys_row.add_child(lbl_aa)
	_airaccel_spin = SpinBox.new()
	_airaccel_spin.min_value = 10.0
	_airaccel_spin.max_value = 1000.0
	_airaccel_spin.step = 10.0
	phys_row.add_child(_airaccel_spin)
	var lbl_fov := Label.new()
	lbl_fov.text = "FOV:"
	phys_row.add_child(lbl_fov)
	_fov_spin = SpinBox.new()
	_fov_spin.min_value = 75.0
	_fov_spin.max_value = 115.0
	phys_row.add_child(_fov_spin)

	var sens_lbl := Label.new()
	sens_lbl.text = "Mouse Sensitivity:"
	vbox.add_child(sens_lbl)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.5
	_sens_slider.max_value = 6.0
	_sens_slider.step = 0.1
	vbox.add_child(_sens_slider)

	# Apply & Resume
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	vbox.add_child(actions)

	var btn_apply := Button.new()
	btn_apply.text = "Apply & Respawn"
	btn_apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_apply.pressed.connect(func() -> void:
		_emit_settings({"respawn_bots": true})
		close_menu()
	)
	actions.add_child(btn_apply)

	var btn_resume := Button.new()
	btn_resume.text = "Resume [ESC]"
	btn_resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_resume.pressed.connect(close_menu)
	actions.add_child(btn_resume)
