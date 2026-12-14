class_name GameHUD
extends Control

## Advanced Stateless Signal-Driven CS 1.6 & Surf HUD:
## - Tactical Radar / Minimap (top-left)
## - Styled dark translucent cards for Match Bar, Vitals + HP/Armor Bars,
##   Weapon + Ammo Bar + Slot Strip, Surf Speedometer + Speed/Sync Bars, and Vehicle Cluster
## - Dynamic expanding crosshair + sniper scope + hitmarkers + red damage vignette flash
## - Kill Feed, Centered Round/Death Banner, and [TAB]/[F3] Scoreboard

var _match_label: Label
var _round_banner: Label
var _hp_bar: ProgressBar
var _armor_bar: ProgressBar
var _vitals_label: Label
var _cash_label: Label
var _weapon_label: Label
var _ammo_bar: ProgressBar
var _speed_label: Label
var _speed_bar: ProgressBar
var _surf_timer_label: Label
var _vehicle_panel: PanelContainer
var _vehicle_label: Label
var _bomb_bar: ProgressBar
var _bomb_label: Label
var _toast_label: Label
var _kill_feed_box: VBoxContainer
var _crosshair_arms: Array[ColorRect] = []
var _crosshair_root: Control
var _scope_overlay: _SniperScopeOverlay
var _damage_vignette: ColorRect
var _underwater_tint: ColorRect
var _hitmarker: Label
var _death_recap_panel: PanelContainer
var _death_recap_label: Label
var _scoreboard_panel: PanelContainer
var _scoreboard_title: Label
var _scoreboard_ct_grid: GridContainer
var _scoreboard_t_grid: GridContainer
var _scoreboard_ct_hdr: Label
var _scoreboard_t_hdr: Label
var _radar: _TacticalRadar

var _hitmarker_timer: float = 0.0
var _banner_timer: float = 0.0
var _toast_timer: float = 0.0
var _death_recap_timer: float = 0.0
var _damage_flash: float = 0.0
var _peak_speed_hu: float = 0.0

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
	if _death_recap_timer > 0.0:
		_death_recap_timer -= delta
		if _death_recap_timer <= 0.0:
			_death_recap_panel.visible = false
	if _damage_flash > 0.0:
		_damage_flash = maxf(_damage_flash - delta * 2.6, 0.0)
		_damage_vignette.color.a = _damage_flash * 0.38

func trigger_damage_flash() -> void:
	_damage_flash = 1.0

func show_banner(text: String, color: Color, duration: float = 3.5) -> void:
	_round_banner.text = text
	_round_banner.modulate = color
	_round_banner.visible = true
	_banner_timer = duration

func update_water_hud(water_level: int) -> void:
	if _underwater_tint != null:
		_underwater_tint.visible = water_level >= 3
	if water_level >= 2:
		_surf_timer_label.text = "SWIMMING — [WASD] SWIM   |   [SPACE] RISE / JUMP LEDGE   |   [CTRL] DIVE"

func set_scoreboard_visible(show_board: bool, data: Dictionary = {}) -> void:
	_scoreboard_panel.visible = show_board
	if not show_board or data.is_empty():
		return
	_scoreboard_title.text = "%s   —   CT %d  :  T %d" % [
		String(data.get("map_title", "")),
		int(data.get("ct_score", 0)),
		int(data.get("t_score", 0)),
	]
	_scoreboard_ct_hdr.text = "COUNTER-TERRORISTS  (%d)" % int(data.get("ct_score", 0))
	_scoreboard_t_hdr.text = "TERRORISTS  (%d)" % int(data.get("t_score", 0))
	_populate_team_grid(_scoreboard_ct_grid, data.get("ct_rows", []), Color(0.45, 0.80, 1.0))
	_populate_team_grid(_scoreboard_t_grid, data.get("t_rows", []), Color(1.0, 0.62, 0.35))

func _populate_team_grid(grid: GridContainer, rows: Array, team_col: Color) -> void:
	for c: Node in grid.get_children():
		c.queue_free()
	var headers: Array[String] = ["PLAYER", "K", "A", "D", "DMG", "$", "STATUS"]
	for h: String in headers:
		var hl := Label.new()
		hl.text = h
		hl.add_theme_font_size_override("font_size", 12)
		hl.modulate = Color(0.65, 0.72, 0.80)
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL if h == "PLAYER" else Control.SIZE_SHRINK_CENTER
		hl.custom_minimum_size = Vector2(180 if h == "PLAYER" else 56, 0)
		hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(hl)
	for row: Dictionary in rows:
		var alive: bool = bool(row.get("alive", true))
		var is_local: bool = bool(row.get("is_local", false))
		var c4_tag: String = " [C4]" if bool(row.get("has_c4", false)) else ""
		var col: Color = Color(1.0, 0.95, 0.45) if is_local else (team_col if alive else team_col.darkened(0.45))
		var vals: Array[String] = [
			String(row.get("name", "?")) + c4_tag,
			str(int(row.get("kills", 0))),
			str(int(row.get("assists", 0))),
			str(int(row.get("deaths", 0))),
			str(int(row.get("damage", 0))),
			"$%d" % int(row.get("cash", 0)),
			"ALIVE" if alive else "DEAD",
		]
		for i: int in range(vals.size()):
			var lbl := Label.new()
			lbl.text = vals[i]
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.modulate = col
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL if i == 0 else Control.SIZE_SHRINK_CENTER
			lbl.custom_minimum_size = Vector2(180 if i == 0 else 56, 0)
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_child(lbl)

func update_vehicle_hud(in_vehicle: bool, speed_kmh: float = 0.0, cam_mode: String = "CHASE") -> void:
	_vehicle_panel.visible = in_vehicle
	if in_vehicle:
		_vehicle_label.text = "4WD BUGGY   |   %3.0f km/h   |   CAM: %s [V]   |   EXIT [E]" % [speed_kmh, cam_mode]

func update_radar_state(player_pos: Vector3, player_yaw: float, blips: Array[Dictionary]) -> void:
	if _radar != null:
		_radar.set_radar_data(player_pos, player_yaw, blips)

func update_mode_tag(on_ladder: bool) -> void:
	if on_ladder:
		_surf_timer_label.text = "LADDER CLIMB — [W/S] CLIMB   |   [SPACE] JUMP OFF"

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
	show_banner(title, Color(1.0, 0.45, 0.30) if winner_team == SourceConstants.Team.TERRORIST else Color(0.35, 0.78, 1.0), 4.5)

func _on_vitals_changed(health: int, armor: int, has_helmet: bool, has_kit: bool, cash: int, in_buy: bool, buy_time: float) -> void:
	_hp_bar.value = health
	_armor_bar.value = armor
	var helm: String = "+HELM" if has_helmet else ""
	var kit: String = " [DEFUSE KIT]" if has_kit else ""
	_vitals_label.text = "HP %d   |   AP %d%s%s" % [health, armor, helm, kit]
	var buy_str: String = "   [B: BUY %.0fs]" % buy_time if (in_buy and buy_time > 0.0) else ""
	_cash_label.text = "$%d%s" % [cash, buy_str]

func _on_weapon_changed(wid: StringName, display_name: String, clip: int, reserve: int, zoom: int, silenced: bool, burst: bool) -> void:
	var tags: String = ""
	if silenced:
		tags += " [SIL]"
	if burst:
		tags += " [BURST]"
	if zoom > 0:
		tags += " [%dX]" % zoom
	_weapon_label.text = "%s%s   |   %d / %d" % [display_name, tags, clip, reserve]
	var max_clip: int = maxi(1, WeaponCatalog.get_weapon(wid).clip_size)
	_ammo_bar.value = clampf((float(clip) / float(max_clip)) * 100.0, 0.0, 100.0)
	_scope_overlay.visible = zoom > 0
	_crosshair_root.visible = zoom == 0

func _on_hitmarker(is_headshot: bool, is_kill: bool) -> void:
	_hitmarker.visible = true
	_hitmarker.modulate = Color(1.0, 0.2, 0.2) if (is_headshot or is_kill) else Color(1.0, 1.0, 1.0)
	_hitmarker_timer = 0.16

func _on_actor_killed(kid: int, kname: String, vid: int, vname: String, wid: StringName, hs: bool, dmg_info: Dictionary) -> void:
	var k_team: int = int(dmg_info.get("killer_team", 0))
	var v_team: int = int(dmg_info.get("victim_team", 0))
	var k_col: String = "#ff8a5b" if k_team == SourceConstants.Team.TERRORIST else "#69c4ff"
	var v_col: String = "#ff8a5b" if v_team == SourceConstants.Team.TERRORIST else "#69c4ff"

	var major_id: int = int(dmg_info.get("major_id", -1))
	var major_name: String = String(dmg_info.get("major_name", ""))
	var major_dmg: int = int(dmg_info.get("major_dmg", 0))
	var minor_id: int = int(dmg_info.get("minor_id", -1))
	var minor_name: String = String(dmg_info.get("minor_name", ""))
	var minor_dmg: int = int(dmg_info.get("minor_dmg", 0))

	var dmg_tags: PackedStringArray = PackedStringArray()
	if major_id >= 0 and major_name != "":
		dmg_tags.append("MAJ %s(%d)" % [major_name, major_dmg])
	if minor_id >= 0 and minor_name != "":
		dmg_tags.append("MIN %s(%d)" % [minor_name, minor_dmg])
	var dmg_str: String = ("  [color=#b8c6d8]| %s[/color]" % " / ".join(dmg_tags)) if not dmg_tags.is_empty() else ""
	var is_wall: bool = bool(dmg_info.get("wallbang", false))
	var wall_tag: String = " [color=#90cdf4][WALL][/color]" if is_wall else ""
	var hs_tag: String = " [color=#ffd54f][HS][/color]" if hs else ""

	var card := _make_card(Color(1.0, 0.78, 0.28, 0.85) if hs else Color(0.32, 0.42, 0.56, 0.75))
	var rlbl := RichTextLabel.new()
	rlbl.bbcode_enabled = true
	rlbl.fit_content = true
	rlbl.scroll_active = false
	rlbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	rlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rlbl.add_theme_font_size_override("normal_font_size", 13)
	rlbl.text = "[right][color=%s]%s[/color]  [color=#e2e8f0][%s][/color]%s%s  [color=%s]%s[/color]%s[/right]" % [
		k_col, kname, String(wid).to_upper(), wall_tag, hs_tag, v_col, vname, dmg_str
	]
	card.add_child(rlbl)
	_kill_feed_box.add_child(card)
	if _kill_feed_box.get_child_count() > 6:
		_kill_feed_box.get_child(0).queue_free()
	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		if is_instance_valid(card):
			card.queue_free()
	)

	# Show Death Recap card when local player (actor_id == 0) is killed
	if vid == 0:
		var lines: PackedStringArray = PackedStringArray()
		var wb_txt: String = " WALLBANG" if is_wall else ""
		lines.append("ELIMINATED BY %s  [%s%s%s]" % [kname.to_upper(), String(wid).to_upper(), wb_txt, " HEADSHOT" if hs else ""])
		if major_id >= 0 and major_name != "":
			lines.append("MAJOR DAMAGE: %s (%d HP)" % [major_name, major_dmg])
		if minor_id >= 0 and minor_name != "":
			lines.append("MINOR DAMAGE: %s (%d HP)" % [minor_name, minor_dmg])
		_death_recap_label.text = "\n".join(lines)
		_death_recap_panel.visible = true
		_death_recap_timer = 4.5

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
	_peak_speed_hu = maxf(_peak_speed_hu, speed_hu) if speed_hu > 20.0 else 0.0
	var ramp_tag: String = "  [SURF]" if on_ramp else ""
	_speed_label.text = "%4.0f u/s  (PEAK %.0f)  |  SYNC %.0f%%%s" % [speed_hu, _peak_speed_hu, strafe_sync, ramp_tag]
	_speed_bar.value = clampf(speed_hu / 22.0, 0.0, 100.0)
	if speed_hu > 1100.0:
		_speed_label.modulate = Color(1.0, 0.55, 0.22)
	elif speed_hu > 500.0:
		_speed_label.modulate = Color(1.0, 0.88, 0.30)
	else:
		_speed_label.modulate = Color(0.35, 0.95, 1.0)
	var pb_str: String = ("PB %.2fs" % pb_time) if pb_time > 0.0 else "PB --"
	_surf_timer_label.text = "STAGE %d   |   TIME %.2fs   |   %s" % [stage, run_time, pb_str]

	# Dynamic expanding crosshair based on movement speed
	var gap: float = 4.0 + clampf(speed_hu / 95.0, 0.0, 10.0)
	if _crosshair_arms.size() == 4:
		_crosshair_arms[0].position = Vector2(-gap - 7.0, -1.0)
		_crosshair_arms[1].position = Vector2(gap, -1.0)
		_crosshair_arms[2].position = Vector2(-1.0, -gap - 7.0)
		_crosshair_arms[3].position = Vector2(-1.0, gap)

func _on_toast(msg: String, color: Color) -> void:
	_toast_label.text = msg
	_toast_label.modulate = color
	_toast_label.visible = true
	_toast_timer = 3.2

func _make_card(accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.12, 0.78)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _build_ui() -> void:
	# Underwater tint overlay
	_underwater_tint = ColorRect.new()
	_underwater_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_underwater_tint.color = Color(0.06, 0.34, 0.48, 0.36)
	_underwater_tint.visible = false
	_underwater_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_underwater_tint)

	# Damage red flash overlay
	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.color = Color(0.9, 0.08, 0.06, 0.0)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_vignette)

	# Sniper scope overlay (circular black mask + CS 1.6 mil-dot crosshair)
	_scope_overlay = _SniperScopeOverlay.new()
	_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.visible = false
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scope_overlay)

	# Tactical Radar (top-left)
	_radar = _TacticalRadar.new()
	_radar.position = Vector2(16, 16)
	_radar.size = Vector2(138, 138)
	add_child(_radar)

	# Dynamic Crosshair
	_crosshair_root = Control.new()
	_crosshair_root.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair_root)
	for sz: Vector2 in [Vector2(7, 2), Vector2(7, 2), Vector2(2, 7), Vector2(2, 7)]:
		var cr := ColorRect.new()
		cr.size = sz
		cr.color = Color(0.25, 1.0, 0.35, 0.92)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair_root.add_child(cr)
		_crosshair_arms.append(cr)

	# Hitmarker
	_hitmarker = Label.new()
	_hitmarker.set_anchors_preset(Control.PRESET_CENTER)
	_hitmarker.offset_left = -10
	_hitmarker.offset_top = -16
	_hitmarker.text = "X"
	_hitmarker.add_theme_font_size_override("font_size", 24)
	_hitmarker.visible = false
	_hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hitmarker)

	# Top-center Match Card
	var match_card := _make_card(Color(0.35, 0.72, 0.95, 0.65))
	match_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	match_card.offset_left = -210
	match_card.offset_right = 210
	match_card.offset_top = 12
	match_card.offset_bottom = 48
	add_child(match_card)
	_match_label = Label.new()
	_match_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_match_label.add_theme_font_size_override("font_size", 17)
	_match_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match_card.add_child(_match_label)

	# Centered Round / Death Banner
	_round_banner = _make_label(Control.PRESET_CENTER, Vector2(0, -100), 34, Color(1.0, 0.85, 0.3))
	_round_banner.visible = false

	# Toast Notification
	_toast_label = _make_label(Control.PRESET_CENTER_TOP, Vector2(0, 58), 17, Color(0.5, 1.0, 0.6))
	_toast_label.visible = false

	# C4 Status & Progress Bar
	_bomb_label = _make_label(Control.PRESET_CENTER, Vector2(0, 74), 16, Color(1.0, 0.45, 0.3))
	_bomb_label.visible = false
	_bomb_bar = ProgressBar.new()
	_bomb_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bomb_bar.offset_left = -130
	_bomb_bar.offset_right = 130
	_bomb_bar.offset_top = 100
	_bomb_bar.offset_bottom = 120
	_bomb_bar.visible = false
	_bomb_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bomb_bar)

	# Vehicle HUD Card (bottom-center above surf card)
	_vehicle_panel = _make_card(Color(1.0, 0.78, 0.25, 0.8))
	_vehicle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_vehicle_panel.offset_left = -240
	_vehicle_panel.offset_right = 240
	_vehicle_panel.offset_top = -136
	_vehicle_panel.offset_bottom = -96
	_vehicle_panel.visible = false
	add_child(_vehicle_panel)
	_vehicle_label = Label.new()
	_vehicle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vehicle_label.modulate = Color(1.0, 0.88, 0.35)
	_vehicle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vehicle_panel.add_child(_vehicle_label)

	# Bottom-center Surf Speedometer Card
	var surf_card := _make_card(Color(0.28, 0.85, 0.98, 0.65))
	surf_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	surf_card.offset_left = -215
	surf_card.offset_right = 215
	surf_card.offset_top = -86
	surf_card.offset_bottom = -12
	add_child(surf_card)
	var surf_box := VBoxContainer.new()
	surf_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surf_card.add_child(surf_box)
	_speed_label = Label.new()
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.add_theme_font_size_override("font_size", 18)
	_speed_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surf_box.add_child(_speed_label)
	_speed_bar = ProgressBar.new()
	_speed_bar.show_percentage = false
	_speed_bar.custom_minimum_size = Vector2(0, 7)
	_speed_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surf_box.add_child(_speed_bar)
	_surf_timer_label = Label.new()
	_surf_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_surf_timer_label.add_theme_font_size_override("font_size", 13)
	_surf_timer_label.modulate = Color(0.82, 0.88, 0.94)
	_surf_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surf_box.add_child(_surf_timer_label)

	# Bottom-left Vitals Card
	var vitals_card := _make_card(Color(1.0, 0.80, 0.25, 0.65))
	vitals_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vitals_card.offset_left = 16
	vitals_card.offset_right = 290
	vitals_card.offset_top = -94
	vitals_card.offset_bottom = -12
	add_child(vitals_card)
	var vbox_v := VBoxContainer.new()
	vbox_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_card.add_child(vbox_v)
	_vitals_label = Label.new()
	_vitals_label.add_theme_font_size_override("font_size", 16)
	_vitals_label.modulate = Color(1.0, 0.88, 0.40)
	_vitals_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_v.add_child(_vitals_label)
	var bars_row := HBoxContainer.new()
	bars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_v.add_child(bars_row)
	_hp_bar = ProgressBar.new()
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 8)
	_hp_bar.modulate = Color(0.28, 0.95, 0.45)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_row.add_child(_hp_bar)
	_armor_bar = ProgressBar.new()
	_armor_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_armor_bar.show_percentage = false
	_armor_bar.custom_minimum_size = Vector2(0, 8)
	_armor_bar.modulate = Color(0.32, 0.72, 1.0)
	_armor_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_row.add_child(_armor_bar)
	_cash_label = Label.new()
	_cash_label.add_theme_font_size_override("font_size", 15)
	_cash_label.modulate = Color(0.42, 0.96, 0.52)
	_cash_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_v.add_child(_cash_label)

	# Bottom-right Weapon Card
	var wep_card := _make_card(Color(0.75, 0.82, 0.92, 0.55))
	wep_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	wep_card.offset_left = -310
	wep_card.offset_right = -16
	wep_card.offset_top = -86
	wep_card.offset_bottom = -12
	add_child(wep_card)
	var vbox_w := VBoxContainer.new()
	vbox_w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wep_card.add_child(vbox_w)
	_weapon_label = Label.new()
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_font_size_override("font_size", 17)
	_weapon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_w.add_child(_weapon_label)
	_ammo_bar = ProgressBar.new()
	_ammo_bar.show_percentage = false
	_ammo_bar.custom_minimum_size = Vector2(0, 7)
	_ammo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_w.add_child(_ammo_bar)
	var slots_hint := Label.new()
	slots_hint.text = "[1]Prim [2]Pist [3]Knife [4]Grav [5]HE [6]C4 [G]Drop"
	slots_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slots_hint.add_theme_font_size_override("font_size", 11)
	slots_hint.modulate = Color(0.70, 0.76, 0.84)
	slots_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_w.add_child(slots_hint)

	# Top-right Kill Feed
	_kill_feed_box = VBoxContainer.new()
	_kill_feed_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kill_feed_box.offset_left = -520
	_kill_feed_box.offset_right = -16
	_kill_feed_box.offset_top = 16
	_kill_feed_box.add_theme_constant_override("separation", 4)
	_kill_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kill_feed_box)

	# Death Recap Card (local player killed)
	_death_recap_panel = _make_card(Color(1.0, 0.30, 0.26, 0.90))
	_death_recap_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_death_recap_panel.offset_left = -250
	_death_recap_panel.offset_right = 250
	_death_recap_panel.offset_top = -188
	_death_recap_panel.offset_bottom = -96
	_death_recap_panel.visible = false
	add_child(_death_recap_panel)
	_death_recap_label = Label.new()
	_death_recap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_recap_label.add_theme_font_size_override("font_size", 15)
	_death_recap_label.modulate = Color(1.0, 0.90, 0.85)
	_death_recap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_recap_panel.add_child(_death_recap_label)

	# Advanced Split-Team Scoreboard Panel ([TAB] / [F3])
	_scoreboard_panel = _make_card(Color(0.35, 0.85, 1.0, 0.88))
	_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER)
	_scoreboard_panel.offset_left = -380
	_scoreboard_panel.offset_right = 380
	_scoreboard_panel.offset_top = -230
	_scoreboard_panel.offset_bottom = 230
	_scoreboard_panel.visible = false
	add_child(_scoreboard_panel)
	var sb_vbox := VBoxContainer.new()
	sb_vbox.add_theme_constant_override("separation", 8)
	sb_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_panel.add_child(sb_vbox)
	_scoreboard_title = Label.new()
	_scoreboard_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scoreboard_title.add_theme_font_size_override("font_size", 18)
	_scoreboard_title.modulate = Color(0.92, 0.96, 1.0)
	_scoreboard_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vbox.add_child(_scoreboard_title)

	_scoreboard_ct_hdr = Label.new()
	_scoreboard_ct_hdr.add_theme_font_size_override("font_size", 14)
	_scoreboard_ct_hdr.modulate = Color(0.45, 0.80, 1.0)
	_scoreboard_ct_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vbox.add_child(_scoreboard_ct_hdr)
	_scoreboard_ct_grid = GridContainer.new()
	_scoreboard_ct_grid.columns = 7
	_scoreboard_ct_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vbox.add_child(_scoreboard_ct_grid)

	sb_vbox.add_child(HSeparator.new())

	_scoreboard_t_hdr = Label.new()
	_scoreboard_t_hdr.add_theme_font_size_override("font_size", 14)
	_scoreboard_t_hdr.modulate = Color(1.0, 0.62, 0.35)
	_scoreboard_t_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vbox.add_child(_scoreboard_t_hdr)
	_scoreboard_t_grid = GridContainer.new()
	_scoreboard_t_grid.columns = 7
	_scoreboard_t_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vbox.add_child(_scoreboard_t_grid)

func _make_label(preset: Control.LayoutPreset, offset: Vector2, font_sz: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.set_anchors_preset(preset)
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl.offset_left = -280 + offset.x
	lbl.offset_right = 280 + offset.x
	lbl.offset_top = offset.y
	lbl.offset_bottom = offset.y + 38
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.modulate = color
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)
	return lbl


class _TacticalRadar extends Control:
	var _p_pos: Vector3 = Vector3.ZERO
	var _p_yaw: float = 0.0
	var _blips: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_radar_data(p_pos: Vector3, p_yaw: float, blips: Array[Dictionary]) -> void:
		_p_pos = p_pos
		_p_yaw = p_yaw
		_blips = blips
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.48
		draw_circle(c, r, Color(0.05, 0.08, 0.12, 0.78))
		draw_arc(c, r, 0.0, TAU, 40, Color(0.28, 0.80, 0.96, 0.75), 1.5)
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0.28, 0.80, 0.96, 0.20), 1.0)
		draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0.28, 0.80, 0.96, 0.20), 1.0)

		var scale_px_per_m: float = r / 42.0
		var cos_y: float = cos(_p_yaw)
		var sin_y: float = sin(_p_yaw)

		for blip: Dictionary in _blips:
			var wp: Vector3 = blip["pos"]
			var dx: float = wp.x - _p_pos.x
			var dz: float = wp.z - _p_pos.z
			# Rotate into player-facing-up radar space
			var rx: float = (dx * cos_y - dz * sin_y) * scale_px_per_m
			var ry: float = (dx * sin_y + dz * cos_y) * scale_px_per_m
			var rel := Vector2(rx, ry)
			if rel.length() > r - 5.0:
				rel = rel.normalized() * (r - 5.0)
			draw_circle(c + rel, float(blip.get("size", 3.5)), blip["color"])

		# Player center chevron pointing up
		draw_colored_polygon(
			PackedVector2Array([c + Vector2(0, -6), c + Vector2(-4.5, 5), c + Vector2(4.5, 5)]),
			Color(0.35, 1.0, 0.50)
		)


class _SniperScopeOverlay extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		var c := Vector2(w * 0.5, h * 0.5)
		var r: float = minf(w, h) * 0.44
		var black := Color(0.0, 0.0, 0.0, 1.0)

		# Solid black rectangles outside the lens bounding box
		draw_rect(Rect2(0.0, 0.0, maxf(c.x - r, 0.0), h), black)
		draw_rect(Rect2(c.x + r, 0.0, maxf(w - (c.x + r), 0.0), h), black)
		draw_rect(Rect2(c.x - r, 0.0, r * 2.0, maxf(c.y - r, 0.0)), black)
		draw_rect(Rect2(c.x - r, c.y + r, r * 2.0, maxf(h - (c.y + r), 0.0)), black)

		# 4 black corner masks between the circular lens and its bounding square
		var segs: int = 24
		var corners: Array[Vector2] = [
			Vector2(c.x + r, c.y + r),
			Vector2(c.x - r, c.y + r),
			Vector2(c.x - r, c.y - r),
			Vector2(c.x + r, c.y - r),
		]
		for q: int in range(4):
			var pts := PackedVector2Array()
			pts.append(corners[q])
			var a0: float = float(q) * (PI * 0.5)
			for i: int in range(segs + 1):
				var ang: float = a0 + (float(i) / float(segs)) * (PI * 0.5)
				pts.append(c + Vector2(cos(ang), sin(ang)) * r)
			draw_colored_polygon(pts, black)

		# Subtle lens edge vignette ring
		draw_arc(c, r, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.92), 6.0, true)
		draw_arc(c, r - 4.0, 0.0, TAU, 72, Color(0.04, 0.08, 0.06, 0.35), 4.0, true)

		# Crisp CS 1.6 sniper crosshair + thicker outer posts + mil-dot ticks
		var line_col := Color(0.02, 0.02, 0.02, 0.95)
		draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), line_col, 1.5, true)
		draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), line_col, 1.5, true)
		var post_start: float = r * 0.42
		draw_line(Vector2(c.x - r, c.y), Vector2(c.x - post_start, c.y), black, 4.0)
		draw_line(Vector2(c.x + post_start, c.y), Vector2(c.x + r, c.y), black, 4.0)
		draw_line(Vector2(c.x, c.y + post_start), Vector2(c.x, c.y + r), black, 4.0)
		for step: int in range(1, 5):
			var off: float = r * 0.085 * float(step)
			draw_line(Vector2(c.x - off, c.y - 4.0), Vector2(c.x - off, c.y + 4.0), line_col, 1.4)
			draw_line(Vector2(c.x + off, c.y - 4.0), Vector2(c.x + off, c.y + 4.0), line_col, 1.4)
			draw_line(Vector2(c.x - 4.0, c.y + off), Vector2(c.x + 4.0, c.y + off), line_col, 1.4)
			draw_line(Vector2(c.x - 4.0, c.y - off), Vector2(c.x + 4.0, c.y - off), line_col, 1.4)
		draw_circle(c, 2.2, Color(0.95, 0.15, 0.12, 0.90))
