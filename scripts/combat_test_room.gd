extends Control

const PRESETS: Array[Dictionary] = [
	{"id": "hero", "label": "Hero", "path": "res://data/characters/hero.tres"},
	{"id": "vanguard", "label": "Vanguard", "path": "res://data/characters/vanguard.tres"},
	{"id": "mage", "label": "Mage", "path": "res://data/characters/mage.tres"},
	{"id": "scout", "label": "Scout", "path": "res://data/characters/scout.tres"},
	{"id": "goblin", "label": "Goblin", "path": "res://data/characters/goblin.tres"},
	{"id": "wolf", "label": "Wolf", "path": "res://data/characters/wolf.tres"},
	{"id": "slime", "label": "Slime", "path": "res://data/characters/slime.tres"},
	{"id": "assassin", "label": "Assassin", "path": "res://data/characters/assassin.tres"},
	{"id": "bruiser", "label": "Bruiser", "path": "res://data/characters/bruiser.tres"},
]
const MATCH_PRESETS: Dictionary = {
	"1v1": {
		"players": ["hero"],
		"enemies": ["goblin"],
	},
	"2v2": {
		"players": ["vanguard", "scout"],
		"enemies": ["bruiser", "assassin"],
	},
	"4v4": {
		"players": ["hero", "vanguard", "mage", "scout"],
		"enemies": ["goblin", "wolf", "slime", "assassin"],
	},
}

var player_slots: Array[Dictionary] = []
var enemy_slots: Array[Dictionary] = []
var player_fields: Dictionary = {}
var enemy_fields: Dictionary = {}
var player_slot_list: VBoxContainer
var enemy_slot_list: VBoxContainer
var applying_preset := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if GameState.has_combat_test_setup():
		_restore_setups(GameState.combat_test_player_setups, GameState.combat_test_enemy_setups)
	else:
		apply_match_preset("1v1")


func collect_player_setup() -> Dictionary:
	return _collect_setup(player_fields)


func collect_enemy_setup() -> Dictionary:
	return _collect_setup(enemy_fields)


func collect_player_setups() -> Array[Dictionary]:
	return _collect_side_setups(player_slots)


func collect_enemy_setups() -> Array[Dictionary]:
	return _collect_side_setups(enemy_slots)


func start_fight() -> void:
	GameState.begin_combat_test(collect_player_setups(), collect_enemy_setups())


func apply_match_preset(preset_id: String) -> void:
	var preset: Dictionary = MATCH_PRESETS.get(preset_id, MATCH_PRESETS["1v1"])
	_rebuild_side_slots(true, preset["players"])
	_rebuild_side_slots(false, preset["enemies"])


func add_player_slot() -> void:
	if player_slots.size() >= 4:
		return
	_append_slot(true, "hero")


func add_enemy_slot() -> void:
	if enemy_slots.size() >= 4:
		return
	_append_slot(false, "goblin")


func remove_player_slot() -> void:
	if player_slots.size() <= 1:
		return
	_remove_last_slot(true)


func remove_enemy_slot() -> void:
	if enemy_slots.size() <= 1:
		return
	_remove_last_slot(false)


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.09, 0.08)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.name = "TestMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "TestLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 3)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	layout.add_child(header)
	var title := Label.new()
	title.text = "QUICK TEST  /  4v4 MOMENTUM"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0.92, 0.85, 0.64))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var start_button := Button.new()
	start_button.name = "StartFight"
	start_button.text = "Start Fight"
	start_button.custom_minimum_size = Vector2(78, 18)
	start_button.add_theme_font_size_override("font_size", 11)
	start_button.pressed.connect(start_fight)
	header.add_child(start_button)

	var preset_row := HBoxContainer.new()
	preset_row.name = "MatchPresets"
	preset_row.add_theme_constant_override("separation", 4)
	layout.add_child(preset_row)
	_add_match_preset_button(preset_row, "1v1 Classic", "1v1")
	_add_match_preset_button(preset_row, "2v2 Frontline + Assassin", "2v2")
	_add_match_preset_button(preset_row, "4v4 Full Party", "4v4")

	var hint := Label.new()
	hint.text = "Configure 1-4 slots per side. Motive stays at least 1. Ward is on or off. Rematch keeps these values."
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color(0.76, 0.84, 0.73))
	layout.add_child(hint)

	var columns := HBoxContainer.new()
	columns.name = "CombatantSetup"
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 6)
	layout.add_child(columns)
	player_slot_list = _make_side_column(columns, "Players", true)
	enemy_slot_list = _make_side_column(columns, "Enemies", false)


func _add_match_preset_button(parent: Control, caption: String, preset_id: String) -> void:
	var button := Button.new()
	button.name = "Preset_" + preset_id
	button.text = caption
	button.custom_minimum_size = Vector2(0, 16)
	button.add_theme_font_size_override("font_size", 9)
	button.pressed.connect(apply_match_preset.bind(preset_id))
	parent.add_child(button)


func _make_side_column(parent: Control, title_text: String, is_player: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = "PlayerSetup" if is_player else "EnemySetup"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.11, 0.17, 0.15) if is_player else Color(0.19, 0.12, 0.12))
	)
	parent.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	column.add_child(header)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 11)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var add_button := Button.new()
	add_button.name = "AddPlayerSlot" if is_player else "AddEnemySlot"
	add_button.text = "+"
	add_button.custom_minimum_size = Vector2(18, 16)
	add_button.add_theme_font_size_override("font_size", 10)
	add_button.pressed.connect(add_player_slot if is_player else add_enemy_slot)
	header.add_child(add_button)
	var remove_button := Button.new()
	remove_button.name = "RemovePlayerSlot" if is_player else "RemoveEnemySlot"
	remove_button.text = "-"
	remove_button.custom_minimum_size = Vector2(18, 16)
	remove_button.add_theme_font_size_override("font_size", 10)
	remove_button.pressed.connect(remove_player_slot if is_player else remove_enemy_slot)
	header.add_child(remove_button)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "PlayerSlots" if is_player else "EnemySlots"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	return list


func _rebuild_side_slots(is_player: bool, preset_ids: Array) -> void:
	var slots: Array[Dictionary] = player_slots if is_player else enemy_slots
	var list := player_slot_list if is_player else enemy_slot_list
	for child in list.get_children():
		child.free()
	slots.clear()
	for preset_id in preset_ids:
		_append_slot(is_player, str(preset_id))
	_refresh_legacy_fields()


func _append_slot(is_player: bool, preset_id: String) -> void:
	var slots: Array[Dictionary] = player_slots if is_player else enemy_slots
	var list := player_slot_list if is_player else enemy_slot_list
	if slots.size() >= 4 or list == null:
		return
	var fields := _make_slot_panel(list, is_player, slots.size())
	slots.append(fields)
	_apply_preset(fields, preset_id)
	_refresh_legacy_fields()


func _remove_last_slot(is_player: bool) -> void:
	var slots: Array[Dictionary] = player_slots if is_player else enemy_slots
	var list := player_slot_list if is_player else enemy_slot_list
	if slots.size() <= 1:
		return
	var last: Dictionary = slots.pop_back()
	var panel: Control = last.get("panel")
	if panel != null:
		panel.queue_free()
	_refresh_legacy_fields()
	if list != null:
		pass


func _refresh_legacy_fields() -> void:
	player_fields = player_slots[0] if not player_slots.is_empty() else {}
	enemy_fields = enemy_slots[0] if not enemy_slots.is_empty() else {}


func _make_slot_panel(parent: Control, is_player: bool, slot: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = ("PlayerSlot%d" if is_player else "EnemySlot%d") % slot
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.12, 0.11)))
	parent.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	panel.add_child(column)
	var title := Label.new()
	title.text = ("Player %d" if is_player else "Enemy %d") % (slot + 1)
	title.add_theme_font_size_override("font_size", 9)
	column.add_child(title)

	var fields := {
		"panel": panel,
		"preset": _add_preset_row(column),
		"max_health": null,
		"health": null,
		"momentum": null,
		"skill": null,
		"grit": null,
		"motive": null,
		"shield": null,
		"wards": null,
	}
	var row_a := HBoxContainer.new()
	row_a.add_theme_constant_override("separation", 3)
	column.add_child(row_a)
	fields["max_health"] = _add_compact_spin(row_a, "Max", 1, 999, 100)
	fields["health"] = _add_compact_spin(row_a, "HP", 0, 999, 100)
	var row_b := HBoxContainer.new()
	row_b.add_theme_constant_override("separation", 3)
	column.add_child(row_b)
	fields["momentum"] = _add_compact_spin(row_b, "Mom", -99, 999, 10)
	fields["skill"] = _add_compact_spin(row_b, "Sk", 0, 99, 3)
	fields["grit"] = _add_compact_spin(row_b, "Gr", 0, 99, 3)
	var row_c := HBoxContainer.new()
	row_c.add_theme_constant_override("separation", 3)
	column.add_child(row_c)
	fields["motive"] = _add_compact_spin(row_c, "Mot", 1, 99, 10)
	fields["shield"] = _add_compact_spin(row_c, "Sh", 0, 99, 0)
	var row_d := HBoxContainer.new()
	row_d.add_theme_constant_override("separation", 3)
	column.add_child(row_d)
	fields["wards"] = _add_ward_toggle(row_d)
	fields["preset"].item_selected.connect(_on_preset_selected.bind(fields))
	fields["max_health"].value_changed.connect(_on_max_health_changed.bind(fields))
	return fields


func _add_preset_row(parent: Control) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = "Sheet"
	label.custom_minimum_size = Vector2(52, 0)
	label.add_theme_font_size_override("font_size", 8)
	row.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size = Vector2(0, 15)
	option.add_theme_font_size_override("font_size", 8)
	for preset in PRESETS:
		option.add_item(preset["label"])
	row.add_child(option)
	return option


func _add_compact_spin(parent: Control, caption: String, min_value: float, max_value: float, start: float) -> SpinBox:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	parent.add_child(box)
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 8)
	box.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 1
	spin.value = start
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.custom_minimum_size = Vector2(42, 14)
	spin.get_line_edit().add_theme_font_size_override("font_size", 8)
	spin.get_line_edit().custom_minimum_size = Vector2(18, 0)
	box.add_child(spin)
	return spin


func _add_ward_toggle(parent: Control) -> CheckBox:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	parent.add_child(box)
	var label := Label.new()
	label.text = "Ward"
	label.add_theme_font_size_override("font_size", 8)
	box.add_child(label)
	var toggle := CheckBox.new()
	toggle.text = "On"
	toggle.button_pressed = false
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.custom_minimum_size = Vector2(42, 14)
	toggle.add_theme_font_size_override("font_size", 8)
	box.add_child(toggle)
	return toggle


func _on_preset_selected(index: int, fields: Dictionary) -> void:
	if applying_preset:
		return
	_apply_preset(fields, PRESETS[index]["id"])


func _on_max_health_changed(value: float, fields: Dictionary) -> void:
	if applying_preset:
		return
	var health_spin: SpinBox = fields["health"]
	if health_spin.value > value:
		health_spin.value = value


func _apply_preset(fields: Dictionary, preset_id: String) -> void:
	var preset := _preset_by_id(preset_id)
	var sheet: CharacterSheet = load(preset["path"])
	applying_preset = true
	fields["preset"].select(_preset_index(preset_id))
	fields["max_health"].value = sheet.max_health
	fields["health"].value = sheet.max_health
	fields["momentum"].value = sheet.starting_momentum
	fields["skill"].value = sheet.skill
	fields["grit"].value = maxi(0, sheet.grit)
	fields["motive"].value = maxi(1, sheet.motive)
	fields["shield"].value = 0
	fields["wards"].button_pressed = false
	applying_preset = false


func _apply_setup(fields: Dictionary, setup: Dictionary) -> void:
	applying_preset = true
	var preset_id := str(setup.get("preset", "hero"))
	fields["preset"].select(_preset_index(preset_id))
	fields["max_health"].value = int(setup.get("max_health", 100))
	fields["health"].value = int(setup.get("health", setup.get("max_health", 100)))
	fields["momentum"].value = int(setup.get("momentum", 10))
	fields["skill"].value = int(setup.get("skill", 3))
	var sheet: CharacterSheet = load(_preset_by_id(preset_id)["path"])
	fields["grit"].value = maxi(0, int(setup.get("grit", sheet.grit)))
	fields["motive"].value = maxi(1, int(setup.get("motive", sheet.motive)))
	fields["shield"].value = int(setup.get("shield", 0))
	fields["wards"].button_pressed = GameState.clamp_ward(setup.get("wards", 0)) > 0
	applying_preset = false


func _restore_setups(player_setups: Array, enemy_setups: Array) -> void:
	var player_ids: Array[String] = []
	var enemy_ids: Array[String] = []
	for setup in player_setups:
		player_ids.append(str(setup.get("preset", "hero")))
	for setup in enemy_setups:
		enemy_ids.append(str(setup.get("preset", "goblin")))
	if player_ids.is_empty():
		player_ids.append("hero")
	if enemy_ids.is_empty():
		enemy_ids.append("goblin")
	_rebuild_side_slots(true, player_ids)
	_rebuild_side_slots(false, enemy_ids)
	for index in range(mini(player_slots.size(), player_setups.size())):
		_apply_setup(player_slots[index], player_setups[index])
	for index in range(mini(enemy_slots.size(), enemy_setups.size())):
		_apply_setup(enemy_slots[index], enemy_setups[index])
	_refresh_legacy_fields()


func _collect_side_setups(slots: Array[Dictionary]) -> Array[Dictionary]:
	var setups: Array[Dictionary] = []
	for fields in slots:
		setups.append(_collect_setup(fields))
	return setups


func _collect_setup(fields: Dictionary) -> Dictionary:
	var preset: Dictionary = PRESETS[fields["preset"].selected]
	var sheet: CharacterSheet = load(preset["path"])
	var max_health := int(fields["max_health"].value)
	return {
		"preset": preset["id"],
		"sheet_path": preset["path"],
		"name": sheet.character_name,
		"max_health": max_health,
		"health": clampi(int(fields["health"].value), 0, max_health),
		"momentum": int(fields["momentum"].value),
		"skill": int(fields["skill"].value),
		"grit": maxi(0, int(fields["grit"].value)),
		"motive": maxi(1, int(fields["motive"].value)),
		"shield": int(fields["shield"].value),
		"wards": 1 if fields["wards"].button_pressed else 0,
	}


func _preset_by_id(preset_id: String) -> Dictionary:
	for preset in PRESETS:
		if preset["id"] == preset_id:
			return preset
	return PRESETS[0]


func _preset_index(preset_id: String) -> int:
	for index in range(PRESETS.size()):
		if PRESETS[index]["id"] == preset_id:
			return index
	return 0


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.35, 0.44, 0.36, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style
