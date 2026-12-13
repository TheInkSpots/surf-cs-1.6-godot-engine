class_name GameHUD
extends Control

## Stateless Signal-Driven CS 1.6 & Surf HUD.
## Listens to EventBus signals, never mutates gameplay state directly.
## Passive overlays use MOUSE_FILTER_IGNORE so mouse clicks are never eaten.

var _match_label: Label
var _round_banner: Label
var _vitals_label: Label
var _weapon_label: Label
var _speed_label: Label
var _surf_timer_label: Label
var _bomb_bar: ProgressBar
var _bomb_label: Label
var _toast_label: Label
var _kill_feed_box: VBoxContainer
var _crosshair: Control
var _scope_overlay: ColorRect
var _hitmarker: Label
var _scoreboard_panel: PanelContainer
var _scoreboard_text: Label

var _hitmarker_timer: float = 0.0
var _banner_timer: float = 0.0
var _toast_timer: float = 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()

	EventBus.round_phase_changed.connect(_on_round_phase_changed)
	EventBus.round_ended.connect(_on_round_ended)
	EventBus.player_vitals_changed.connect(_on_vitals_changed)
	EventBus.player_weapon_changed.connect(_on_weapon_changed)
	EventBus.hitmarker_triggered.connect(_on_hitmarker)
	EventBus.actor_killed.connect(_on_actor_killed)
	EventBus.bomb_status_changed.connect(_on_bomb_status)
	EventBus.surf_telemetry_updated.connect(_on_surf_telemetry)
	EventBus.toast_requested.connect(_on_toast)

func _process(delta: float) -> void:
	if _hitmarker_timer > 0.0:
		_hitmarker_timer -= delta
		if _hitmarker_timer <= 0.0:
			_hitmarker.visible = false
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_round_banner.visible = false
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

func set_scoreboard_visible(show_board: bool, rows_text: String = "") -> void:
	_scoreboard_panel.visible = show_board
	if show_board:
		_scoreboard_text.text = rows_text

func _on_round_phase_changed(phase: int, time_left: float, t_score: int, ct_score: int) -> void:
	var mins: int = int(time_left) / 60
	var secs: int = int(time_left) % 60
	var phase_str: String = "LIVE"
	match phase:
		SourceConstants.RoundPhase.INVULNERABLE_TIME:
			phase_str = "SPAWN PROTECT"
		SourceConstants.RoundPhase.BOMB_PLANTED:
			phase_str = "C4 PLANTED"
		SourceConstants.RoundPhase.ROUND_END:
			phase_str = "ROUND END"
	_match_label.text = "T %d   |   %d:%02d  [%s]   |   CT %d" % [t_score, mins, secs, phase_str, ct_score]

func _on_round_ended(winner_team: int, reason: StringName, _t_score: int, _ct_score: int) -> void:
	var title: String = "TERRORISTS WIN!" if winner_team == SourceConstants.Team.TERRORIST else "COUNTER-TERRORISTS WIN!"
	if reason == &"c4_detonated":
		title = "TARGET DESTROYED — TERRORISTS WIN!"
	elif reason == &"c4_defused":
		title = "BOMB DEFUSED — COUNTER-TERRORISTS WIN!"
	_round_banner.text = title
	_round_banner.modulate = Color(1.0, 0.45, 0.30) if winner_team == SourceConstants.Team.TERRORIST else Color(0.35, 0.78, 1.0)
	_round_banner.visible = true
	_banner_timer = 4.5

func _on_vitals_changed(health: int, armor: int, has_helmet: bool, has_kit: bool, cash: int, in_buy: bool, buy_time: float) -> void:
	var helm: String = "+H" if has_helmet else ""
	var kit: String = "  [KIT]" if has_kit else ""
	var buy_str: String = "  [B: BUY %.0fs]" % buy_time if (in_buy and buy_time > 0.0) else ""
	_vitals_label.text = "HP %d   |   ARMOR %d%s%s   |   $%d%s" % [health, armor, helm, kit, cash, buy_str]

func _on_weapon_changed(_wid: StringName, display_name: String, clip: int, reserve: int, zoom: int, silenced: bool, burst: bool) -> void:
	var tags: String = ""
	if silenced:
		tags += " [SILENCED]"
	if burst:
		tags += " [BURST]"
	if zoom > 0:
		tags += " [%dX]" % zoom
	_weapon_label.text = "%s%s   |   %d / %d" % [display_name, tags, clip, reserve]
	_scope_overlay.visible = zoom > 0
	_crosshair.visible = zoom == 0

func _on_hitmarker(is_headshot: bool, is_kill: bool) -> void:
	_hitmarker.visible = true
	_hitmarker.modulate = Color(1.0, 0.2, 0.2) if (is_headshot or is_kill) else Color(1.0, 1.0, 1.0)
	_hitmarker_timer = 0.16

func _on_actor_killed(_kid: int, kname: String, _vid: int, vname: String, wid: StringName, hs: bool) -> void:
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hs_tag: String = " [HS]" if hs else ""
	lbl.text = "%s  [%s%s]  %s" % [kname, String(wid).to_upper(), hs_tag, vname]
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.modulate = Color(1.0, 0.85, 0.45) if hs else Color(0.92, 0.94, 0.96)
	_kill_feed_box.add_child(lbl)
	if _kill_feed_box.get_child_count() > 5:
		_kill_feed_box.get_child(0).queue_free()

func _on_bomb_status(state: StringName, site: StringName, progress: float, time_left: float) -> void:
	match state:
		&"planting":
			_bomb_bar.visible = true
			_bomb_bar.value = progress * 100.0
			_bomb_label.visible = true
			_bomb_label.text = "PLANTING C4 AT SITE %s..." % String(site).to_upper()
		&"defusing":
			_bomb_bar.visible = true
			_bomb_bar.value = progress * 100.0
			_bomb_label.visible = true
			_bomb_label.text = "DEFUSING C4..."
		&"planted":
			_bomb_bar.visible = false
			_bomb_label.visible = true
			_bomb_label.text = "C4 ARMED AT SITE %s — %.1fs (CT: HOLD E TO DEFUSE)" % [String(site).to_upper(), time_left]
		_:
			_bomb_bar.visible = false
			_bomb_label.visible = false

func _on_surf_telemetry(speed_hu: float, strafe_sync: float, on_ramp: bool, run_time: float, pb_time: float, stage: int) -> void:
	var ramp_tag: String = "  [SURF]" if on_ramp else ""
	_speed_label.text = "%4.0f u/s   |   SYNC %.0f%%%s" % [speed_hu, strafe_sync, ramp_tag]
	var pb_str: String = ("PB %.2fs" % pb_time) if pb_time > 0.0 else "PB --"
	_surf_timer_label.text = "STAGE %d   |   TIME %.2fs   |   %s" % [stage, run_time, pb_str]

func _on_toast(msg: String, color: Color) -> void:
	_toast_label.text = msg
	_toast_label.modulate = color
	_toast_label.visible = true
	_toast_timer = 3.2

func _build_ui() -> void:
	# Sniper scope darkened border overlay
	_scope_overlay = ColorRect.new()
	_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.color = Color(0.0, 0.0, 0.0, 0.55)
	_scope_overlay.visible = false
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scope_overlay)

	# Crosshair (+)
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)
	for rect_def: Array in [
		[Vector2(-10, -1), Vector2(7, 2)],
		[Vector2(3, -1), Vector2(7, 2)],
		[Vector2(-1, -10), Vector2(2, 7)],
		[Vector2(-1, 3), Vector2(2, 7)],
	]:
		var cr := ColorRect.new()
		cr.position = rect_def[0]
		cr.size = rect_def[1]
		cr.color = Color(0.25, 1.0, 0.35, 0.92)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair.add_child(cr)

	# Hitmarker X
	_hitmarker = Label.new()
	_hitmarker.set_anchors_preset(Control.PRESET_CENTER)
	_hitmarker.offset_left = -12
	_hitmarker.offset_top = -16
	_hitmarker.text = "X"
	_hitmarker.add_theme_font_size_override("font_size", 24)
	_hitmarker.visible = false
	_hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hitmarker)

	# Top-center Match Bar
	_match_label = _make_label(Control.PRESET_CENTER_TOP, Vector2(0, 14), 18, Color(0.95, 0.96, 0.98))
	_match_label.text = "T 0   |   0:00 [SURF]   |   CT 0"

	# Centered Round Banner
	_round_banner = _make_label(Control.PRESET_CENTER, Vector2(0, -90), 34, Color(1.0, 0.85, 0.3))
	_round_banner.visible = false

	# Toast Notification
	_toast_label = _make_label(Control.PRESET_CENTER_TOP, Vector2(0, 52), 18, Color(0.5, 1.0, 0.6))
	_toast_label.visible = false

	# C4 Status & Progress Bar
	_bomb_label = _make_label(Control.PRESET_CENTER, Vector2(0, 72), 16, Color(1.0, 0.45, 0.3))
	_bomb_label.visible = false
	_bomb_bar = ProgressBar.new()
	_bomb_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bomb_bar.offset_left = -130
	_bomb_bar.offset_right = 130
	_bomb_bar.offset_top = 98
	_bomb_bar.offset_bottom = 118
	_bomb_bar.visible = false
	_bomb_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bomb_bar)

	# Bottom-center Surf Speedometer & Timer
	_speed_label = _make_label(Control.PRESET_CENTER_BOTTOM, Vector2(0, -56), 22, Color(0.35, 0.95, 1.0))
	_surf_timer_label = _make_label(Control.PRESET_CENTER_BOTTOM, Vector2(0, -28), 15, Color(0.85, 0.90, 0.95))

	# Bottom-left Vitals
	_vitals_label = Label.new()
	_vitals_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_vitals_label.offset_left = 20
	_vitals_label.offset_top = -42
	_vitals_label.add_theme_font_size_override("font_size", 20)
	_vitals_label.modulate = Color(1.0, 0.85, 0.35)
	_vitals_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vitals_label)

	# Bottom-right Weapon & Ammo
	_weapon_label = Label.new()
	_weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_weapon_label.offset_left = -380
	_weapon_label.offset_right = -20
	_weapon_label.offset_top = -42
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_font_size_override("font_size", 20)
	_weapon_label.modulate = Color(0.95, 0.96, 1.0)
	_weapon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_weapon_label)

	# Controls hint (top-left)
	var hint := Label.new()
	hint.position = Vector2(16, 14)
	hint.text = "[WASD] Move  [Space/Wheel] Jump  [Ctrl] Duck  [1-6] Weapons  [B] Buy  [Shift+B] Checkpoint  [TAB] Score  [ESC] Menu"
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(0.8, 0.85, 0.9, 0.78)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

	# Top-right Kill Feed
	_kill_feed_box = VBoxContainer.new()
	_kill_feed_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kill_feed_box.offset_left = -360
	_kill_feed_box.offset_right = -16
	_kill_feed_box.offset_top = 42
	_kill_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kill_feed_box)

	# Scoreboard Panel
	_scoreboard_panel = PanelContainer.new()
	_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER)
	_scoreboard_panel.offset_left = -280
	_scoreboard_panel.offset_right = 280
	_scoreboard_panel.offset_top = -180
	_scoreboard_panel.offset_bottom = 180
	_scoreboard_panel.visible = false
	_scoreboard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scoreboard_panel)

	_scoreboard_text = Label.new()
	_scoreboard_text.add_theme_font_size_override("font_size", 15)
	_scoreboard_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_panel.add_child(_scoreboard_text)

func _make_label(preset: Control.LayoutPreset, offset: Vector2, font_sz: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.set_anchors_preset(preset)
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl.offset_left = -260 + offset.x
	lbl.offset_right = 260 + offset.x
	lbl.offset_top = offset.y
	lbl.offset_bottom = offset.y + 36
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.modulate = color
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)
	return lbl
