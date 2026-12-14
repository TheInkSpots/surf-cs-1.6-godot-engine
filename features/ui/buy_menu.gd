class_name BuyMenu
extends Control

## Tactical CS 1.6 Weapons & Equipment Buy Menu ([B] -> 1..6 categories, 0/ESC Close).
## Shows live cash, owned badges, team restrictions, and DMG/ROF/CLIP stat bars.
## Emits EventBus.buy_item_requested(item_id) — never mutates economy directly.

signal closed()

const CATEGORIES: Array[Dictionary] = [
	{"id": &"pistols", "label": "1. Pistols"},
	{"id": &"shotguns", "label": "2. Shotguns"},
	{"id": &"smgs", "label": "3. SMGs"},
	{"id": &"rifles", "label": "4. Rifles & Snipers"},
	{"id": &"mgs", "label": "5. Machine Guns"},
	{"id": &"equipment", "label": "6. Equipment"},
]

var _panel: PanelContainer
var _cash_label: Label
var _cat_buttons: Dictionary = {}
var _items_box: VBoxContainer
var _current_category: StringName = &"rifles"
var _current_entries: Array[Dictionary] = []
var _ctx: Dictionary = {
	"cash": 800,
	"team": SourceConstants.Team.TERRORIST,
	"is_surf": false,
	"owned_weapons": [],
	"armor": 0,
	"has_helmet": false,
	"has_defuse_kit": false,
}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	EventBus.player_vitals_changed.connect(_on_vitals_changed)

func open_menu(context: Dictionary = {}) -> void:
	if not context.is_empty():
		_ctx = context
	visible = true
	_refresh_header()
	_select_category(_current_category if _current_category != &"" else &"rifles")

func close_menu() -> void:
	visible = false
	closed.emit()

func _on_vitals_changed(_hp: int, armor: int, has_helm: bool, has_kit: bool, cash: int, _in_buy: bool, _buy_t: float) -> void:
	_ctx["cash"] = cash
	_ctx["armor"] = armor
	_ctx["has_helmet"] = has_helm
	_ctx["has_defuse_kit"] = has_kit
	if visible:
		_refresh_header()
		_rebuild_item_cards()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var num: int = -1
		match ke.physical_keycode:
			KEY_0: num = 0
			KEY_1: num = 1
			KEY_2: num = 2
			KEY_3: num = 3
			KEY_4: num = 4
			KEY_5: num = 5
			KEY_6: num = 6
			KEY_ESCAPE, KEY_B:
				close_menu()
				get_viewport().set_input_as_handled()
				return
		if num == 0:
			close_menu()
			get_viewport().set_input_as_handled()
		elif num >= 1 and num <= CATEGORIES.size() and ke.shift_pressed:
			_select_category(CATEGORIES[num - 1]["id"])
			get_viewport().set_input_as_handled()
		elif num >= 1 and num <= _current_entries.size():
			_activate_entry(_current_entries[num - 1])
			get_viewport().set_input_as_handled()

func _refresh_header() -> void:
	_cash_label.text = "$%d" % int(_ctx.get("cash", 0))

func _select_category(cat: StringName) -> void:
	_current_category = cat
	for cid: Variant in _cat_buttons.keys():
		var btn: Button = _cat_buttons[cid]
		btn.modulate = Color(0.42, 0.92, 1.0) if cid == cat else Color(0.84, 0.88, 0.92)
	_rebuild_item_cards()

func _rebuild_item_cards() -> void:
	for child: Node in _items_box.get_children():
		child.queue_free()
	_current_entries.clear()

	var cash: int = int(_ctx.get("cash", 0))
	var team: int = int(_ctx.get("team", SourceConstants.Team.TERRORIST))
	var is_surf: bool = bool(_ctx.get("is_surf", false))
	var is_medieval: bool = bool(_ctx.get("medieval_mode", false))
	var owned: Array = _ctx.get("owned_weapons", [])

	# TF2 Medieval Mode: ban firearms/explosives and show only Medieval Armory + Armor
	if is_medieval:
		var med_list: Array[Dictionary] = [
			{"item": &"longbow", "name": "Huntsman Longbow (Refill Arrows)", "price": 0, "owned": owned.has(&"longbow"), "locked": false, "is_equipment": false, "desc": "Hold LMB to draw, release to fire arced arrow"},
			{"item": &"shield", "name": "Chargin' Shield", "price": 0, "owned": owned.has(&"shield"), "locked": false, "is_equipment": false, "desc": "35% dmg reduction + RMB Demoknight Charge"},
			{"item": &"sword", "name": "Claymore Broadsword", "price": 0, "owned": owned.has(&"sword"), "locked": false, "is_equipment": false, "desc": "3.0m reach cleave + RMB heavy strike / Charge crit"},
			{"item": &"banner", "name": "Buff War Banner", "price": 0, "owned": owned.has(&"banner"), "locked": false, "is_equipment": false, "desc": "LMB War Horn: +35% damage & +20% speed (8s)"},
			{"item": &"kevlar", "name": "Chainmail / Kevlar ($650)", "price": EconomySystem.PRICE_KEVLAR, "owned": int(_ctx.get("armor", 0)) >= 100, "locked": false, "is_equipment": true, "desc": "100 AP body protection"},
		]
		for i: int in range(med_list.size()):
			_current_entries.append(med_list[i])
			_items_box.add_child(_make_item_card(i + 1, med_list[i], cash, null))
		return

	if _current_category == &"equipment":
		var armor: int = int(_ctx.get("armor", 0))
		var has_helm: bool = bool(_ctx.get("has_helmet", false))
		var has_kit: bool = bool(_ctx.get("has_defuse_kit", false))
		var helm_cost: int = EconomySystem.PRICE_HELMET_UPGRADE if armor >= 100 else EconomySystem.PRICE_KEVLAR_HELMET
		var eq_list: Array[Dictionary] = [
			{"item": &"kevlar", "name": "Kevlar Vest", "price": EconomySystem.PRICE_KEVLAR, "owned": armor >= 100, "locked": false, "desc": "100 AP body armor"},
			{"item": &"kevlar_helmet", "name": "Kevlar + Helmet", "price": helm_cost, "owned": armor >= 100 and has_helm, "locked": false, "desc": "Full armor + headshot protection"},
			{"item": &"defuse_kit", "name": "Defuse Kit (CT)", "price": EconomySystem.PRICE_DEFUSE_KIT, "owned": has_kit, "locked": team != SourceConstants.Team.COUNTER_TERRORIST and not is_surf, "desc": "Cuts C4 defuse time from 10s to 5s"},
			{"item": &"hegrenade", "name": "HE Grenade", "price": 300, "owned": false, "locked": false, "desc": "High-explosive frag grenade"},
		]
		for i: int in range(eq_list.size()):
			var e: Dictionary = eq_list[i]
			e["is_equipment"] = true
			_current_entries.append(e)
			_items_box.add_child(_make_item_card(i + 1, e, cash, null))
	else:
		var items: Array[WeaponData] = WeaponCatalog.get_buyable_by_category(_current_category)
		for i: int in range(items.size()):
			var w: WeaponData = items[i]
			var locked: bool = w.team_restriction != 0 and w.team_restriction != team and not is_surf
			var entry := {
				"item": w.weapon_id,
				"name": w.display_name,
				"price": w.price,
				"owned": owned.has(w.weapon_id),
				"locked": locked,
				"is_equipment": false,
				"lock_tag": "T ONLY" if w.team_restriction == SourceConstants.Team.TERRORIST else "CT ONLY",
			}
			_current_entries.append(entry)
			_items_box.add_child(_make_item_card(i + 1, entry, cash, w))

func _make_item_card(num: int, entry: Dictionary, cash: int, w: WeaponData) -> PanelContainer:
	var locked: bool = bool(entry.get("locked", false))
	var is_owned: bool = bool(entry.get("owned", false))
	var price: int = int(entry.get("price", 0))
	var can_afford: bool = cash >= price

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.14, 0.20, 0.92) if not locked else Color(0.08, 0.09, 0.12, 0.65)
	sb.border_color = Color(0.32, 0.85, 0.50, 0.85) if is_owned else (Color(0.28, 0.45, 0.62, 0.75) if can_afford and not locked else Color(0.35, 0.22, 0.22, 0.65))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)

	var title := Label.new()
	var badge: String = ""
	if is_owned:
		badge = "  [OWNED]"
	elif locked:
		badge = "  [%s]" % String(entry.get("lock_tag", "LOCKED"))
	title.text = "%d. %s%s" % [num, String(entry["name"]), badge]
	title.add_theme_font_size_override("font_size", 15)
	title.modulate = Color(0.55, 0.58, 0.62) if locked else (Color(0.45, 1.0, 0.60) if is_owned else Color(0.95, 0.97, 1.0))
	left.add_child(title)

	if w != null:
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", 8)
		left.add_child(stats)
		stats.add_child(_make_stat_chip("DMG %d" % int(w.damage), clampf(w.damage / 115.0, 0.0, 1.0), Color(1.0, 0.55, 0.32)))
		var rof_rpm: float = 60.0 / maxf(w.fire_interval, 0.05)
		stats.add_child(_make_stat_chip("ROF %d" % int(rof_rpm), clampf(rof_rpm / 750.0, 0.0, 1.0), Color(0.38, 0.86, 1.0)))
		stats.add_child(_make_stat_chip("CLIP %d/%d" % [w.clip_size, w.max_reserve], clampf(float(w.clip_size) / 35.0, 0.0, 1.0), Color(0.50, 0.95, 0.55)))
	else:
		var desc := Label.new()
		desc.text = String(entry.get("desc", ""))
		desc.add_theme_font_size_override("font_size", 12)
		desc.modulate = Color(0.72, 0.78, 0.86)
		left.add_child(desc)

	var buy_btn := Button.new()
	buy_btn.text = "$%d" % price
	buy_btn.custom_minimum_size = Vector2(84, 36)
	buy_btn.disabled = locked or not can_afford
	buy_btn.modulate = Color(0.42, 0.98, 0.54) if (can_afford and not locked) else Color(0.75, 0.45, 0.45)
	buy_btn.pressed.connect(_activate_entry.bind(entry))
	row.add_child(buy_btn)
	return card

func _make_stat_chip(text: String, ratio: float, col: Color) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(96, 0)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.modulate = Color(0.76, 0.82, 0.90)
	vb.add_child(l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 5)
	bar.value = ratio * 100.0
	bar.modulate = col
	vb.add_child(bar)
	return vb

func _activate_entry(entry: Dictionary) -> void:
	if bool(entry.get("locked", false)):
		return
	EventBus.buy_item_requested.emit(entry["item"])
	if not bool(entry.get("is_equipment", false)):
		close_menu()

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -370
	_panel.offset_right = 370
	_panel.offset_top = -235
	_panel.offset_bottom = 235
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.10, 0.15, 0.96)
	sb.border_color = Color(1.0, 0.80, 0.28, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_panel.add_child(root)

	var hdr := HBoxContainer.new()
	root.add_child(hdr)
	var title := Label.new()
	title.text = "WEAPONS & EQUIPMENT BUY MENU"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = Color(1.0, 0.86, 0.35)
	hdr.add_child(title)
	_cash_label = Label.new()
	_cash_label.add_theme_font_size_override("font_size", 20)
	_cash_label.modulate = Color(0.42, 0.98, 0.54)
	hdr.add_child(_cash_label)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size = Vector2(175, 0)
	sidebar.add_theme_constant_override("separation", 6)
	body.add_child(sidebar)
	for c: Dictionary in CATEGORIES:
		var btn := Button.new()
		btn.text = c["label"]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(_select_category.bind(c["id"]))
		sidebar.add_child(btn)
		_cat_buttons[c["id"]] = btn

	var close_btn := Button.new()
	close_btn.text = "0. Close [B / ESC]"
	close_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	close_btn.custom_minimum_size = Vector2(0, 34)
	close_btn.modulate = Color(1.0, 0.55, 0.45)
	close_btn.pressed.connect(close_menu)
	sidebar.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_items_box)
