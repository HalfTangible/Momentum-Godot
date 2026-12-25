extends Control

const PRESETS: Array[Dictionary] = [
	{"id": "hero", "label": "Hero", "path": "res://data/characters/hero.tres"},
	{"id": "goblin", "label": "Goblin", "path": "res://data/characters/goblin.tres"},
	{"id": "wolf", "label": "Wolf", "path": "res://data/characters/wolf.tres"},
	{"id": "slime", "label": "Slime", "path": "res://data/characters/slime.tres"},
	{"id": "assassin", "label": "Assassin", "path": "res://data/characters/assassin.tres"},
	{"id": "bruiser", "label": "Bruiser", "path": "res://data/characters/bruiser.tres"},
]

var player_fields: Dictionary = {}
var enemy_fields: Dictionary = {}
var applying_preset := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if GameState.has_combat_test_setup():
		_apply_setup(player_fields, GameState.combat_test_player_setup)
		_apply_setup(enemy_fields, GameState.combat_test_enemy_setup)
	else:
		_apply_preset(player_fields, "hero")
		_apply_preset(enemy_fields, "goblin")


func collect_player_setup() -> Dictionary:
	return _collect_setup(player_fields)


func collect_enemy_setup() -> Dictionary:
	return _collect_setup(enemy_fields)


func start_fight() -> void:
	GameState.begin_combat_test(collect_player_setup(), collect_enemy_setup())


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.09, 0.08)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.name = "TestMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "TestLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 4)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	layout.add_child(header)
	var title := Label.new()
	title.text = "QUICK TEST  /  1v1 MOMENTUM"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.92, 0.85, 0.64))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var start_button := Button.new()
	start_button.name = "StartFight"
	start_button.text = "Start Fight"
	start_button.custom_minimum_size = Vector2(96, 20)
	start_button.add_theme_font_size_override("font_size", 11)
	start_button.pressed.connect(start_fight)
	header.add_child(start_button)

	var hint := Label.new()
	hint.text = "Pick a sheet, override starting values, then Start Fight. Rematch keeps these numbers."
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color(0.76, 0.84, 0.73))
	layout.add_child(hint)

	var columns := HBoxContainer.new()
	columns.name = "CombatantSetup"
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 6)
	layout.add_child(columns)
	player_fields = _make_side_panel(columns, "Player", true)
	enemy_fields = _make_side_panel(columns, "Enemy", false)


func _make_side_panel(parent: Control, title_text: String, is_player: bool) -> Dictionary:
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

	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 11)
	column.add_child(title)

	var fields := {
		"preset": _add_preset_row(column),
		"max_health": _add_spin_row(column, "Max HP", 1, 999, 100),
		"health": _add_spin_row(column, "HP", 0, 999, 100),
		"momentum": _add_spin_row(column, "Momentum", -99, 999, 10),
		"skill": _add_spin_row(column, "Skill", 0, 99, 3),
		"motive": _add_spin_row(column, "Motive", 1, 99, 10),
		"shield": _add_spin_row(column, "Shield", 0, 99, 0),
		"wards": _add_spin_row(column, "Wards", 0, 9, 0),
	}
	fields["preset"].item_selected.connect(_on_preset_selected.bind(fields))
	fields["max_health"].value_changed.connect(_on_max_health_changed.bind(fields))
	return fields


func _add_preset_row(parent: Control) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = "Sheet"
	label.custom_minimum_size = Vector2(58, 0)
	label.add_theme_font_size_override("font_size", 9)
	row.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size = Vector2(0, 16)
	option.add_theme_font_size_override("font_size", 9)
	for preset in PRESETS:
		option.add_item(preset["label"])
	row.add_child(option)
	return option


func _add_spin_row(parent: Control, caption: String, min_value: float, max_value: float, start: float) -> SpinBox:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(58, 0)
	label.add_theme_font_size_override("font_size", 9)
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 1
	spin.value = start
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.custom_minimum_size = Vector2(0, 16)
	spin.get_line_edit().add_theme_font_size_override("font_size", 9)
	row.add_child(spin)
	return spin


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
	fields["motive"].value = maxi(1, sheet.motive)
	fields["shield"].value = 0
	fields["wards"].value = 0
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
	fields["motive"].value = maxi(1, int(setup.get("motive", sheet.motive)))
	fields["shield"].value = int(setup.get("shield", 0))
	fields["wards"].value = int(setup.get("wards", 0))
	applying_preset = false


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
		"motive": maxi(1, int(fields["motive"].value)),
		"shield": int(fields["shield"].value),
		"wards": int(fields["wards"].value),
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
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style
