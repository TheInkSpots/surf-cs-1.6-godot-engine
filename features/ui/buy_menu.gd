class_name BuyMenu
extends Control

## Classic CS 1.6 Numeric VGUI Buy Menu ([B] -> 1..6 categories, 0 Back/Close).
## Emits EventBus.buy_item_requested(item_id) — never mutates economy directly.

signal closed()

var _panel: PanelContainer
var _title_label: Label
var _list_box: VBoxContainer
var _current_category: StringName = &""
var _current_entries: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

func open_menu() -> void:
	visible = true
	_show_categories()

func close_menu() -> void:
	visible = false
	closed.emit()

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
			if _current_category == &"":
				close_menu()
			else:
				_show_categories()
			get_viewport().set_input_as_handled()
		elif num >= 1 and num <= _current_entries.size():
			_activate_entry(_current_entries[num - 1])
			get_viewport().set_input_as_handled()

func _show_categories() -> void:
	_current_category = &""
	_title_label.text = "CS 1.6 BUY MENU  (Keys 1-6 or Click, 0 Close)"
	_current_entries = [
		{"label": "1. Pistols", "cat": &"pistols"},
		{"label": "2. Shotguns", "cat": &"shotguns"},
		{"label": "3. Sub-Machine Guns", "cat": &"smgs"},
		{"label": "4. Rifles & Snipers", "cat": &"rifles"},
		{"label": "5. Machine Guns", "cat": &"mgs"},
		{"label": "6. Equipment (Kevlar / Helmet / Defuse Kit / HE)", "cat": &"equipment"},
	]
	_rebuild_buttons()

func _show_category(cat: StringName) -> void:
	_current_category = cat
	_title_label.text = "BUY — %s  (0 Back)" % String(cat).to_upper()
	_current_entries.clear()

	if cat == &"equipment":
		_current_entries = [
			{"label": "1. Kevlar Vest ($650)", "item": &"kevlar"},
			{"label": "2. Kevlar + Helmet ($1000 / $350 upgrade)", "item": &"kevlar_helmet"},
			{"label": "3. Defuse Kit — CT Only ($400)", "item": &"defuse_kit"},
			{"label": "4. HE Grenade ($300)", "item": &"hegrenade"},
		]
	else:
		var items: Array[WeaponData] = WeaponCatalog.get_buyable_by_category(cat)
		for idx: int in range(items.size()):
			var w: WeaponData = items[idx]
			_current_entries.append({
				"label": "%d. %s  ($%d)" % [idx + 1, w.display_name, w.price],
				"item": w.weapon_id,
			})
	_rebuild_buttons()

func _activate_entry(entry: Dictionary) -> void:
	if entry.has("cat"):
		_show_category(entry["cat"])
	elif entry.has("item"):
		EventBus.buy_item_requested.emit(entry["item"])
		close_menu()

func _rebuild_buttons() -> void:
	for child: Node in _list_box.get_children():
		child.queue_free()
	for entry: Dictionary in _current_entries:
		var btn := Button.new()
		btn.text = entry["label"]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_activate_entry.bind(entry))
		_list_box.add_child(btn)
	var back_btn := Button.new()
	back_btn.text = "0. %s" % ("Close" if _current_category == &"" else "Back")
	back_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back_btn.pressed.connect(func() -> void:
		if _current_category == &"":
			close_menu()
		else:
			_show_categories()
	)
	_list_box.add_child(back_btn)

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -240
	_panel.offset_right = 240
	_panel.offset_top = -180
	_panel.offset_bottom = 180
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.modulate = Color(1.0, 0.85, 0.35)
	vbox.add_child(_title_label)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_list_box)
