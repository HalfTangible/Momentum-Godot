extends Control

const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")

var player: Dictionary
var enemy: Dictionary
var player_health_bar: ProgressBar
var enemy_health_bar: ProgressBar
var player_health_label: Label
var enemy_health_label: Label
var player_status_label: Label
var enemy_status_label: Label
var turn_label: Label
var log_label: RichTextLabel
var command_row: HBoxContainer
var log_lines: Array[String] = []
var player_turn := false
var battle_over := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player = _make_combatant("Hero")
	enemy = _make_combatant(GameState.current_enemy_name)
	_build_ui()
	_add_log(enemy["name"] + " appeared from the trees!")
	_update_combatant_cards()
	_advance_until_player_turn()


func _make_combatant(character_name: String) -> Dictionary:
	return {
		"name": character_name,
		"health": 100,
		"max_health": 100,
		"momentum": 10,
		"motive": 10,
		"means": 10,
		"skill": 3,
		"shield": 0,
		"wards": 0,
		"grit": 0,
		"abilities": _make_abilities(),
	}


func _make_abilities() -> Array[Dictionary]:
	return [
		{
			"name": "Basic Attack",
			"category": "Offensive",
			"cost": 3,
			"damage": 9,
			"description": "A light 7 + 2 damage strike.",
		},
		{
			"name": "Combo",
			"category": "Offensive",
			"cost": 2,
			"damage": 3,
			"hits": 3,
			"description": "Three quick hits for 3 damage each.",
		},
		{
			"name": "Firebolt",
			"category": "Offensive",
			"cost": 3,
			"damage": 10,
			"description": "A simple magical attack.",
		},
		{
			"name": "Heavy Attack",
			"category": "Offensive",
			"cost": 7,
			"damage": 17,
			"momentum_bonus": 3,
			"description": "Build momentum, then strike hard.",
		},
		{
			"name": "Shield",
			"category": "Defensive",
			"cost": 3,
			"shield": 10,
			"description": "Gain 10 temporary shield.",
		},
		{
			"name": "Grit",
			"category": "Defensive",
			"cost": 3,
			"grit": 2,
			"description": "Reduce incoming damage by 2 this round.",
		},
		{
			"name": "Ward",
			"category": "Utility",
			"cost": 3,
			"wards": 1,
			"description": "Cancel the next incoming hit.",
		},
	]


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.09, 0.08)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "MOMENTUM  /  ENCOUNTER"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.92, 0.85, 0.64))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	turn_label = Label.new()
	turn_label.text = "Preparing..."
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	turn_label.add_theme_font_size_override("font_size", 13)
	turn_label.add_theme_color_override("font_color", Color(0.8, 0.91, 0.73))
	header.add_child(turn_label)

	var combatants := HBoxContainer.new()
	combatants.add_theme_constant_override("separation", 8)
	layout.add_child(combatants)
	combatants.add_child(_make_combatant_card(player, true))
	combatants.add_child(_make_combatant_card(enemy, false))

	var log_panel := PanelContainer.new()
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.14, 0.12)))
	layout.add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = false
	log_label.fit_content = true
	log_label.scroll_following = true
	log_label.custom_minimum_size = Vector2(0, 43)
	log_label.add_theme_font_size_override("normal_font_size", 12)
	log_label.add_theme_color_override("default_color", Color(0.86, 0.9, 0.84))
	log_panel.add_child(log_label)

	var command_panel := PanelContainer.new()
	command_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.14, 0.12)))
	layout.add_child(command_panel)
	command_row = HBoxContainer.new()
	command_row.add_theme_constant_override("separation", 6)
	command_panel.add_child(command_row)
	_show_categories()


func _make_combatant_card(combatant: Dictionary, is_player: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 91)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.11, 0.17, 0.15) if is_player else Color(0.19, 0.12, 0.12))
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var portrait := TextureRect.new()
	var frame := AtlasTexture.new()
	frame.atlas = IDLE_SHEET
	frame.region = Rect2(0, 0, 64, 64)
	portrait.texture = frame
	portrait.custom_minimum_size = Vector2(54, 64)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_player:
		portrait.modulate = Color(1.0, 0.72, 0.68)
	row.add_child(portrait)

	var stats := VBoxContainer.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation", 2)
	row.add_child(stats)
	var name_label := Label.new()
	name_label.text = combatant["name"]
	name_label.add_theme_font_size_override("font_size", 15)
	stats.add_child(name_label)

	var health_label := Label.new()
	health_label.text = "HP: 100 / 100"
	health_label.add_theme_font_size_override("font_size", 11)
	stats.add_child(health_label)
	var health_bar := ProgressBar.new()
	health_bar.max_value = combatant["max_health"]
	health_bar.value = combatant["health"]
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(0, 12)
	stats.add_child(health_bar)
	var status_label := Label.new()
	status_label.add_theme_font_size_override("font_size", 10)
	status_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.73))
	stats.add_child(status_label)

	if is_player:
		player_health_bar = health_bar
		player_health_label = health_label
		player_status_label = status_label
	else:
		enemy_health_bar = health_bar
		enemy_health_label = health_label
		enemy_status_label = status_label
	return card


func _show_categories() -> void:
	_clear_command_row()
	if battle_over:
		var return_button := _make_button("Return to forest", Vector2(150, 40))
		return_button.pressed.connect(_return_to_forest)
		command_row.add_child(return_button)
		return
	if not player_turn:
		var waiting := Label.new()
		waiting.text = "Waiting for the enemy..."
		waiting.add_theme_color_override("font_color", Color(0.79, 0.84, 0.74))
		command_row.add_child(waiting)
		return

	for category in ["Offensive", "Defensive", "Utility"]:
		var button := _make_button(category, Vector2(112, 38))
		button.pressed.connect(_show_category_abilities.bind(category))
		command_row.add_child(button)


func _show_category_abilities(category: String) -> void:
	if not player_turn or battle_over:
		return
	_clear_command_row()
	var back_button := _make_button("Back", Vector2(66, 42))
	back_button.pressed.connect(_show_categories)
	command_row.add_child(back_button)

	for ability in player["abilities"]:
		if ability["category"] != category:
			continue
		var button := _make_button(
			ability["name"] + "\n" + str(ability["cost"]) + " Momentum",
			Vector2(118, 48)
		)
		button.pressed.connect(_select_ability.bind(ability))
		command_row.add_child(button)


func _clear_command_row() -> void:
	for child in command_row.get_children():
		child.queue_free()


func _make_button(text: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 12)
	return button


func _select_ability(ability: Dictionary) -> void:
	if not player_turn or battle_over:
		return
	player_turn = false
	_execute_ability(player, enemy if ability["category"] != "Defensive" and ability["category"] != "Utility" else player, ability)
	_finish_action()
	if not _check_battle_end():
		_advance_until_player_turn()


func _advance_until_player_turn() -> void:
	while not battle_over:
		if _check_battle_end():
			return
		player_turn = int(player["momentum"]) >= int(enemy["momentum"])
		if player_turn:
			turn_label.text = "Your turn"
			_show_categories()
			_update_combatant_cards()
			return

		turn_label.text = enemy["name"] + " is acting..."
		_show_categories()
		_update_combatant_cards()
		await get_tree().create_timer(0.65).timeout
		var ability := _choose_enemy_ability()
		var target := player if ability["category"] != "Defensive" and ability["category"] != "Utility" else enemy
		_execute_ability(enemy, target, ability)
		_finish_action()


func _choose_enemy_ability() -> Dictionary:
	var options: Array[Dictionary] = []
	for ability in enemy["abilities"]:
		if ability["category"] == "Offensive":
			options.append(ability)
	if int(enemy["health"]) < 45:
		for ability in enemy["abilities"]:
			if ability["category"] == "Defensive":
				options.append(ability)
	return options.pick_random()


func _execute_ability(user: Dictionary, target: Dictionary, ability: Dictionary) -> void:
	var momentum_bonus := int(ability.get("momentum_bonus", 0))
	if momentum_bonus > 0:
		user["momentum"] = int(user["momentum"]) + momentum_bonus
		_add_log(user["name"] + " builds " + str(momentum_bonus) + " Momentum.")

	var damage := int(ability.get("damage", 0))
	if damage > 0:
		var overwhelming := _is_overwhelming(user, target)
		var hit_count := int(ability.get("hits", 1))
		if overwhelming:
			_add_log("Overwhelming! " + user["name"] + "'s attack breaks through.")
		for _hit in range(hit_count):
			var hit_damage := damage * (2 if overwhelming else 1)
			_apply_damage(target, hit_damage)
		_add_log(
			user["name"] + " uses " + ability["name"] + " for "
			+ str(damage * hit_count * (2 if overwhelming else 1)) + " damage."
		)

	var shield := int(ability.get("shield", 0))
	if shield > 0:
		user["shield"] = int(user["shield"]) + shield
		_add_log(user["name"] + " gains " + str(shield) + " shield.")
	if int(ability.get("grit", 0)) > 0:
		user["grit"] = int(ability["grit"])
		_add_log(user["name"] + " braces against the next round of attacks.")
	if int(ability.get("wards", 0)) > 0:
		user["wards"] = int(user["wards"]) + int(ability["wards"])
		_add_log(user["name"] + " prepares a ward.")

	user["momentum"] = int(user["momentum"]) - int(ability["cost"])
	_update_combatant_cards()


func _is_overwhelming(user: Dictionary, target: Dictionary) -> bool:
	return int(user["momentum"]) + int(user["skill"]) \
		>= int(target["momentum"]) + int(target["skill"]) * 2


func _apply_damage(target: Dictionary, incoming_damage: int) -> void:
	if int(target["wards"]) > 0:
		target["wards"] = int(target["wards"]) - 1
		_add_log(target["name"] + "'s ward cancels a hit.")
		return

	var damage := incoming_damage
	if int(target["shield"]) > 0:
		var absorbed := mini(int(target["shield"]), damage)
		target["shield"] = int(target["shield"]) - absorbed
		damage -= absorbed
	if damage > 0 and int(target["grit"]) > 0:
		damage = maxi(1, damage - int(target["grit"]))
	target["health"] = maxi(0, int(target["health"]) - damage)


func _finish_action() -> void:
	if int(player["momentum"]) <= 0 or int(enemy["momentum"]) <= 0:
		while (int(player["momentum"]) <= 0 or int(enemy["momentum"]) <= 0) \
				and int(player["health"]) > 0 and int(enemy["health"]) > 0:
			if int(player["health"]) > 0:
				player["momentum"] = int(player["momentum"]) + int(player["motive"])
			if int(enemy["health"]) > 0:
				enemy["momentum"] = int(enemy["momentum"]) + int(enemy["motive"])
		player["grit"] = 0
		enemy["grit"] = 0
		_add_log("New round: Momentum restored.")
	_update_combatant_cards()


func _check_battle_end() -> bool:
	if battle_over:
		return true
	if int(enemy["health"]) <= 0:
		battle_over = true
		player_turn = false
		turn_label.text = "Victory!"
		_add_log(enemy["name"] + " is defeated.")
		_show_categories()
		return true
	if int(player["health"]) <= 0:
		battle_over = true
		player_turn = false
		turn_label.text = "Defeat"
		_add_log("Hero is down. Return to the forest to regroup.")
		_show_categories()
		return true
	return false


func _return_to_forest() -> void:
	GameState.finish_battle(int(enemy["health"]) <= 0)


func _update_combatant_cards() -> void:
	if player_health_bar == null:
		return
	player_health_bar.value = int(player["health"])
	enemy_health_bar.value = int(enemy["health"])
	player_health_label.text = "HP: %d / %d" % [player["health"], player["max_health"]]
	enemy_health_label.text = "HP: %d / %d" % [enemy["health"], enemy["max_health"]]
	player_status_label.text = _status_text(player)
	enemy_status_label.text = _status_text(enemy)
	if player["health"] > 0 and enemy["health"] > 0:
		turn_label.text = "Your turn" if player_turn else "Enemy momentum: " + str(enemy["momentum"])


func _status_text(combatant: Dictionary) -> String:
	var text := "Momentum: " + str(combatant["momentum"])
	if int(combatant["shield"]) > 0:
		text += "  Shield: " + str(combatant["shield"])
	if int(combatant["wards"]) > 0:
		text += "  Ward: " + str(combatant["wards"])
	return text


func _add_log(message: String) -> void:
	log_lines.append(message)
	while log_lines.size() > 3:
		log_lines.pop_front()
	if log_label != null:
		log_label.text = "\n".join(log_lines)


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.35, 0.44, 0.36, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style
