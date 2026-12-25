extends Control

const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")
const HERO_SHEET: CharacterSheet = preload("res://data/characters/hero.tres")
const ENEMY_SHEETS: Dictionary = {
	"goblin": preload("res://data/characters/goblin.tres"),
	"wolf": preload("res://data/characters/wolf.tres"),
	"slime": preload("res://data/characters/slime.tres"),
	"assassin": preload("res://data/characters/assassin.tres"),
	"bruiser": preload("res://data/characters/bruiser.tres"),
	"hero": preload("res://data/characters/hero.tres"),
}
const LOG_LINE_LIMIT := 8

var player: Dictionary
var enemy: Dictionary
var player_health_bar: ProgressBar
var enemy_health_bar: ProgressBar
var player_health_label: Label
var enemy_health_label: Label
var player_status_label: Label
var enemy_status_label: Label
var player_overwhelm_label: Label
var enemy_overwhelm_label: Label
var player_card: PanelContainer
var enemy_card: PanelContainer
var player_portrait: TextureRect
var enemy_portrait: TextureRect
var player_portrait_modulate := Color.WHITE
var enemy_portrait_modulate := Color(1.0, 0.72, 0.68)
var hit_feedback_layer: Control
var hit_flash_tweens: Dictionary = {}
var turn_label: Label
var log_label: RichTextLabel
var preview_label: Label
var command_row: HFlowContainer
var log_lines: Array[String] = []
var hit_feedback_events: Array[Dictionary] = []
var player_turn := false
var battle_over := false
var combat_log_enabled := true
var hit_feedback_enabled := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_combatants()
	_build_ui()
	if GameState.combat_test_mode:
		_add_log("Quick Test: " + player["name"] + " vs " + enemy["name"] + ".")
	else:
		_add_log(enemy["name"] + " appeared from the trees!")
	_update_combatant_cards()
	_advance_until_player_turn()


func _load_combatants() -> void:
	if GameState.has_combat_test_setup():
		player = _combatant_from_setup(GameState.combat_test_player_setup, HERO_SHEET)
		enemy = _combatant_from_setup(GameState.combat_test_enemy_setup, ENEMY_SHEETS["goblin"])
		player["side"] = "player"
		enemy["side"] = "enemy"
		return
	var enemy_key := str(GameState.current_enemy_name).to_lower()
	var enemy_sheet: CharacterSheet = ENEMY_SHEETS.get(enemy_key, ENEMY_SHEETS["goblin"])
	player = HERO_SHEET.create_runtime_combatant()
	enemy = enemy_sheet.create_runtime_combatant()
	player["side"] = "player"
	enemy["side"] = "enemy"


func _combatant_from_setup(setup: Dictionary, fallback_sheet: CharacterSheet) -> Dictionary:
	var sheet: CharacterSheet = fallback_sheet
	var sheet_path := str(setup.get("sheet_path", ""))
	if not sheet_path.is_empty() and ResourceLoader.exists(sheet_path):
		var loaded: Resource = load(sheet_path)
		if loaded is CharacterSheet:
			sheet = loaded
	var combatant := sheet.create_runtime_combatant()
	return GameState.apply_combatant_setup(combatant, setup)


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.09, 0.08)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.name = "BattleMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "BattleLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 2)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "MOMENTUM  /  QUICK TEST" if GameState.combat_test_mode else "MOMENTUM  /  ENCOUNTER"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.92, 0.85, 0.64))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	turn_label = Label.new()
	turn_label.text = "Preparing..."
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	turn_label.add_theme_font_size_override("font_size", 10)
	turn_label.add_theme_color_override("font_color", Color(0.8, 0.91, 0.73))
	header.add_child(turn_label)

	var combatants := HBoxContainer.new()
	combatants.name = "Combatants"
	combatants.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	combatants.add_theme_constant_override("separation", 4)
	layout.add_child(combatants)
	combatants.add_child(_make_combatant_card(player, true))
	combatants.add_child(_make_combatant_card(enemy, false))

	var log_panel := PanelContainer.new()
	log_panel.name = "BattleLog"
	log_panel.custom_minimum_size = Vector2(0, 44)
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.14, 0.12)))
	layout.add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = false
	log_label.fit_content = false
	log_label.scroll_following = true
	log_label.scroll_active = true
	log_label.custom_minimum_size = Vector2(0, 36)
	log_label.add_theme_font_size_override("normal_font_size", 9)
	log_label.add_theme_color_override("default_color", Color(0.86, 0.9, 0.84))
	log_panel.add_child(log_label)

	var preview_panel := PanelContainer.new()
	preview_panel.name = "AbilityPreview"
	preview_panel.custom_minimum_size = Vector2(0, 16)
	preview_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.15, 0.13)))
	layout.add_child(preview_panel)
	preview_label = Label.new()
	preview_label.name = "PreviewText"
	preview_label.text = "Hover an ability to preview damage, Overwhelm, and turn order."
	preview_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	preview_label.clip_text = true
	preview_label.add_theme_font_size_override("font_size", 9)
	preview_label.add_theme_color_override("font_color", Color(0.84, 0.9, 0.78))
	preview_panel.add_child(preview_label)

	var command_panel := PanelContainer.new()
	command_panel.name = "AbilityMenu"
	command_panel.custom_minimum_size = Vector2(0, 92)
	command_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.14, 0.12)))
	layout.add_child(command_panel)
	command_row = HFlowContainer.new()
	command_row.name = "AbilityButtons"
	command_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	command_row.add_theme_constant_override("h_separation", 4)
	command_row.add_theme_constant_override("v_separation", 3)
	command_panel.add_child(command_row)
	_show_categories()

	hit_feedback_layer = Control.new()
	hit_feedback_layer.name = "HitFeedback"
	hit_feedback_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit_feedback_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_feedback_layer.z_index = 20
	add_child(hit_feedback_layer)


func _make_combatant_card(combatant: Dictionary, is_player: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "PlayerCard" if is_player else "EnemyCard"
	card.custom_minimum_size = Vector2(0, 78)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.11, 0.17, 0.15) if is_player else Color(0.19, 0.12, 0.12))
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	card.add_child(row)
	var portrait := TextureRect.new()
	var frame := AtlasTexture.new()
	frame.atlas = IDLE_SHEET
	frame.region = Rect2(0, 0, 64, 64)
	portrait.texture = frame
	portrait.custom_minimum_size = Vector2(28, 40)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_player:
		portrait.modulate = enemy_portrait_modulate
	row.add_child(portrait)

	var stats := VBoxContainer.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation", 0)
	row.add_child(stats)
	var name_row := HBoxContainer.new()
	stats.add_child(name_row)
	var name_label := Label.new()
	name_label.text = combatant["name"]
	name_label.add_theme_font_size_override("font_size", 12)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	var overwhelm_label := Label.new()
	overwhelm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	overwhelm_label.add_theme_font_size_override("font_size", 8)
	name_row.add_child(overwhelm_label)

	var health_label := Label.new()
	health_label.text = "HP: 100 / 100"
	health_label.add_theme_font_size_override("font_size", 9)
	stats.add_child(health_label)
	var health_bar := ProgressBar.new()
	health_bar.max_value = combatant["max_health"]
	health_bar.value = combatant["health"]
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(0, 6)
	stats.add_child(health_bar)
	var status_label := Label.new()
	status_label.add_theme_font_size_override("font_size", 8)
	status_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.73))
	stats.add_child(status_label)

	if is_player:
		player_card = card
		player_portrait = portrait
		player_health_bar = health_bar
		player_health_label = health_label
		player_status_label = status_label
		player_overwhelm_label = overwhelm_label
	else:
		enemy_card = card
		enemy_portrait = portrait
		enemy_health_bar = health_bar
		enemy_health_label = health_label
		enemy_status_label = status_label
		enemy_overwhelm_label = overwhelm_label
	return card


func _show_categories() -> void:
	_clear_command_row()
	_set_preview_text("Hover an ability to preview damage, Overwhelm, and turn order.")
	if battle_over:
		if GameState.combat_test_mode:
			var rematch_button := _make_button("Rematch (Same Values)", Vector2(148, 36))
			rematch_button.pressed.connect(_rematch_same_values)
			command_row.add_child(rematch_button)
			var edit_button := _make_button("Edit Values", Vector2(100, 36))
			edit_button.pressed.connect(_edit_test_values)
			command_row.add_child(edit_button)
		else:
			var return_button := _make_button("Return to forest", Vector2(150, 36))
			return_button.pressed.connect(_return_to_forest)
			command_row.add_child(return_button)
		return
	if not player_turn:
		var waiting := Label.new()
		waiting.text = "Waiting for the enemy..."
		waiting.add_theme_color_override("font_color", Color(0.79, 0.84, 0.74))
		command_row.add_child(waiting)
		if GameState.combat_test_mode:
			var edit_during := _make_button("Edit Values", Vector2(92, 28))
			edit_during.pressed.connect(_edit_test_values)
			command_row.add_child(edit_during)
		return

	var categories: Array[Dictionary] = [
		{"name": "Offensive", "value": AbilityDefinition.Category.OFFENSIVE},
		{"name": "Defensive", "value": AbilityDefinition.Category.DEFENSIVE},
		{"name": "Utility", "value": AbilityDefinition.Category.UTILITY},
	]
	for category in categories:
		var button := _make_button(category["name"], Vector2(112, 34))
		button.pressed.connect(_show_category_abilities.bind(category["value"]))
		command_row.add_child(button)
	if GameState.combat_test_mode:
		var edit_live := _make_button("Edit Values", Vector2(92, 34))
		edit_live.pressed.connect(_edit_test_values)
		command_row.add_child(edit_live)


func _show_category_abilities(category: AbilityDefinition.Category) -> void:
	if not player_turn or battle_over:
		return
	_clear_command_row()
	_set_preview_text("Hover an ability to preview damage, Overwhelm, and turn order.")
	var back_button := _make_button("Back", Vector2(66, 36))
	back_button.pressed.connect(_show_categories)
	command_row.add_child(back_button)

	for ability in player["abilities"]:
		if ability.category != category:
			continue
		var button := _make_button(
			ability.ability_name + "\n" + str(ability.momentum_cost) + " Momentum",
			Vector2(118, 40)
		)
		button.pressed.connect(_select_ability.bind(ability))
		button.mouse_entered.connect(_preview_ability.bind(ability))
		button.focus_entered.connect(_preview_ability.bind(ability))
		command_row.add_child(button)


func _clear_command_row() -> void:
	for child in command_row.get_children():
		child.queue_free()


func _make_button(text: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", 11)
	return button


func _select_ability(ability: AbilityDefinition) -> void:
	if not player_turn or battle_over:
		return
	player_turn = false
	var target_is_enemy := ability.category == AbilityDefinition.Category.OFFENSIVE
	var target: Dictionary = enemy if target_is_enemy else player
	if ability.delivery == AbilityDefinition.Delivery.DELAYED:
		_cast_spell(player, target_is_enemy, ability)
	else:
		_execute_ability(player, target, ability)
	_finish_action()
	if not _check_battle_end():
		_advance_until_player_turn()


func _advance_until_player_turn() -> void:
	while not battle_over:
		if _check_battle_end():
			return
		player_turn = int(player["momentum"]) >= int(enemy["momentum"])
		if player_turn:
			if _resolve_pending_spell(player):
				_finish_action()
				if _check_battle_end():
					return
				continue
			turn_label.text = "Your turn"
			_show_categories()
			_update_combatant_cards()
			return

		turn_label.text = enemy["name"] + " is acting..."
		_show_categories()
		_update_combatant_cards()
		await get_tree().create_timer(0.65).timeout
		if _resolve_pending_spell(enemy):
			_finish_action()
			if _check_battle_end():
				return
			continue
		var ability: AbilityDefinition = _choose_enemy_ability()
		var target: Dictionary = player if ability.category == AbilityDefinition.Category.OFFENSIVE else enemy
		if ability.delivery == AbilityDefinition.Delivery.DELAYED:
			_cast_spell(enemy, false, ability)
			_finish_action()
			continue
		_execute_ability(enemy, target, ability)
		_finish_action()


func _choose_enemy_ability() -> AbilityDefinition:
	var options: Array[AbilityDefinition] = []
	for ability in enemy["abilities"]:
		if ability.category == AbilityDefinition.Category.OFFENSIVE:
			options.append(ability)
	if int(enemy["health"]) < 45:
		for ability in enemy["abilities"]:
			if ability.category == AbilityDefinition.Category.DEFENSIVE:
				options.append(ability)
	return options.pick_random()


func _cast_spell(user: Dictionary, target_is_enemy: bool, ability: AbilityDefinition) -> void:
	var cast_momentum: int = user["momentum"]
	user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	user["pending_spells"].append({
		"ability": ability,
		"target_is_enemy": target_is_enemy,
		"momentum_at_cast": cast_momentum,
	})
	_add_log(user["name"] + " begins casting " + ability.ability_name
		+ " at " + str(cast_momentum) + " Momentum.")
	_update_combatant_cards()


func _resolve_pending_spell(user: Dictionary) -> bool:
	if user["pending_spells"].is_empty():
		return false
	var pending: Dictionary = user["pending_spells"].pop_front()
	var target: Dictionary
	if pending["target_is_enemy"]:
		target = enemy
	else:
		target = player
	_add_log(user["name"] + " unleashes " + pending["ability"].ability_name + "!")
	_execute_ability(
		user,
		target,
		pending["ability"],
		pending["momentum_at_cast"],
		false
	)
	return true


func _execute_ability(
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	momentum_snapshot: int = -1,
	pay_momentum: bool = true
) -> void:
	if ability.momentum_bonus > 0:
		user["momentum"] = int(user["momentum"]) + ability.momentum_bonus
		_add_log(user["name"] + " builds " + str(ability.momentum_bonus) + " Momentum.")

	if ability.damage > 0:
		for hit in range(ability.hits):
			if int(target["health"]) <= 0:
				break
			var attack_momentum := int(user["momentum"]) if momentum_snapshot < 0 else momentum_snapshot
			var overwhelming := _is_overwhelming(user, target, attack_momentum)
			if overwhelming:
				_add_log("Overwhelming! " + user["name"] + "'s hit breaks through.")
			var damage := ability.damage * (2 if overwhelming else 1)
			var wards_before := int(target["wards"])
			var health_before := int(target["health"])
			_apply_damage(target, damage)
			_play_hit_feedback(
				target,
				hit,
				overwhelming,
				damage,
				health_before - int(target["health"]),
				wards_before > 0
			)
			_add_log(user["name"] + " hits with " + ability.ability_name + " for "
				+ str(damage) + " damage.")
			if pay_momentum and ability.momentum_cost_per_hit:
				user["momentum"] = int(user["momentum"]) - ability.momentum_cost

	if ability.shield_amount > 0:
		user["shield"] = int(user["shield"]) + ability.shield_amount
		_add_log(user["name"] + " gains " + str(ability.shield_amount) + " shield.")
	if ability.grit_amount > 0:
		user["grit"] = ability.grit_amount
		_add_log(user["name"] + " braces against the next round of attacks.")
	if ability.ward_amount > 0:
		user["wards"] = int(user["wards"]) + ability.ward_amount
		_add_log(user["name"] + " prepares " + str(ability.ward_amount) + " ward.")

	if pay_momentum and not ability.momentum_cost_per_hit:
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	_update_combatant_cards()


func _is_overwhelming(user: Dictionary, target: Dictionary, momentum_value: int) -> bool:
	return momentum_value + int(user["skill"]) \
		>= int(target["momentum"]) + int(target["skill"]) * 2


func overwhelm_threshold(attacker: Dictionary, defender: Dictionary) -> int:
	return int(defender["momentum"]) + int(defender["skill"]) * 2 - int(attacker["skill"])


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
		var safety := 0
		while (int(player["momentum"]) <= 0 or int(enemy["momentum"]) <= 0) \
				and int(player["health"]) > 0 and int(enemy["health"]) > 0 \
				and safety < 64:
			var player_before := int(player["momentum"])
			var enemy_before := int(enemy["momentum"])
			if int(player["health"]) > 0:
				player["momentum"] = int(player["momentum"]) + int(player["motive"])
			if int(enemy["health"]) > 0:
				enemy["momentum"] = int(enemy["momentum"]) + int(enemy["motive"])
			if int(player["momentum"]) == player_before and int(enemy["momentum"]) == enemy_before:
				break
			safety += 1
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
		if GameState.combat_test_mode:
			_add_log(player["name"] + " is down. Rematch or edit the starting values.")
		else:
			_add_log("Hero is down. Return to the forest to regroup.")
		_show_categories()
		return true
	return false


func _return_to_forest() -> void:
	GameState.finish_battle(int(enemy["health"]) <= 0)


func _rematch_same_values() -> void:
	GameState.rematch_combat_test()


func _edit_test_values() -> void:
	GameState.return_to_combat_test()


func _update_combatant_cards() -> void:
	if player_health_bar == null:
		return
	player_health_bar.max_value = int(player["max_health"])
	enemy_health_bar.max_value = int(enemy["max_health"])
	player_health_bar.value = int(player["health"])
	enemy_health_bar.value = int(enemy["health"])
	player_health_label.text = "HP: %d / %d" % [player["health"], player["max_health"]]
	enemy_health_label.text = "HP: %d / %d" % [enemy["health"], enemy["max_health"]]
	player_status_label.text = _status_text(player)
	enemy_status_label.text = _status_text(enemy)
	_update_overwhelm_label(player_overwhelm_label, player, enemy)
	_update_overwhelm_label(enemy_overwhelm_label, enemy, player)
	if player["health"] > 0 and enemy["health"] > 0:
		turn_label.text = "Your turn" if player_turn else "Enemy momentum: " + str(enemy["momentum"])


func _update_overwhelm_label(label: Label, attacker: Dictionary, defender: Dictionary) -> void:
	if label == null:
		return
	var needed := overwhelm_threshold(attacker, defender)
	if int(attacker["momentum"]) >= needed:
		label.text = "OVERWHELM READY"
		label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42))
	else:
		label.text = "Need %d Mom" % needed
		label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.74))


func _status_text(combatant: Dictionary) -> String:
	var text := "Mom %d   Skill %d   Motive %d" % [
		combatant["momentum"], combatant["skill"], combatant["motive"]
	]
	if int(combatant["shield"]) > 0:
		text += "   Sh %d" % combatant["shield"]
	if int(combatant["wards"]) > 0:
		text += "   Wd %d" % combatant["wards"]
	if int(combatant["grit"]) > 0:
		text += "   Grit %d" % combatant["grit"]
	return text


func _preview_ability(ability: AbilityDefinition) -> void:
	_set_preview_text(format_ability_preview(preview_player_ability(ability)))


func preview_player_ability(ability: AbilityDefinition) -> Dictionary:
	var sim_player := _clone_combatant(player)
	var sim_enemy := _clone_combatant(enemy)
	var preview := {
		"ability_name": ability.ability_name,
		"damage_total": 0,
		"hp_lost": 0,
		"overwhelming_hits": 0,
		"normal_hits": 0,
		"warded_hits": 0,
		"hit_damages": [],
		"cast_only": false,
		"cast_momentum": int(sim_player["momentum"]),
		"player_momentum_before": int(sim_player["momentum"]),
		"enemy_momentum_before": int(sim_enemy["momentum"]),
		"effect_text": "",
	}

	var previous_log := combat_log_enabled
	var previous_feedback := hit_feedback_enabled
	combat_log_enabled = false
	hit_feedback_enabled = false
	if ability.delivery == AbilityDefinition.Delivery.DELAYED:
		preview["cast_only"] = true
		preview["cast_momentum"] = int(sim_player["momentum"])
		sim_player["momentum"] = int(sim_player["momentum"]) - ability.momentum_cost
		sim_player["pending_spells"].append({
			"ability": ability,
			"target_is_enemy": ability.category == AbilityDefinition.Category.OFFENSIVE,
			"momentum_at_cast": preview["cast_momentum"],
		})
		var resolve_target := _clone_combatant(
			sim_enemy if ability.category == AbilityDefinition.Category.OFFENSIVE else sim_player
		)
		_accumulate_hit_preview(preview, sim_player, resolve_target, ability, int(preview["cast_momentum"]))
	else:
		var live_target: Dictionary = sim_enemy \
			if ability.category == AbilityDefinition.Category.OFFENSIVE else sim_player
		_simulate_execute_ability(sim_player, live_target, ability, preview)
	combat_log_enabled = previous_log
	hit_feedback_enabled = previous_feedback

	var round_reset := _simulate_finish_action(sim_player, sim_enemy)
	preview["player_momentum_after"] = int(sim_player["momentum"])
	preview["enemy_momentum_after"] = int(sim_enemy["momentum"])
	preview["round_reset"] = round_reset
	if int(sim_enemy["health"]) <= 0:
		preview["next_action"] = "Victory"
	elif int(sim_player["health"]) <= 0:
		preview["next_action"] = "Defeat"
	elif round_reset:
		preview["next_action"] = "New Round (+Motive)"
	elif int(sim_player["momentum"]) >= int(sim_enemy["momentum"]):
		preview["next_action"] = "Act again"
	else:
		preview["next_action"] = "Enemy acts"
	preview["summary"] = format_ability_preview(preview)
	return preview


func format_ability_preview(preview: Dictionary) -> String:
	var parts: Array[String] = [str(preview["ability_name"])]
	if bool(preview.get("cast_only", false)):
		parts.append("Cast now")
		if int(preview.get("damage_total", 0)) > 0 or int(preview.get("overwhelming_hits", 0)) > 0:
			parts.append(_damage_preview_text(preview) + " on resolve")
		parts.append("uses %d Mom" % int(preview["cast_momentum"]))
	elif int(preview.get("damage_total", 0)) > 0 or not preview.get("hit_damages", []).is_empty():
		parts.append(_damage_preview_text(preview))
	elif not str(preview.get("effect_text", "")).is_empty():
		parts.append(str(preview["effect_text"]))
	parts.append("Mom %d→%d" % [
		int(preview["player_momentum_before"]),
		int(preview["player_momentum_after"]),
	])
	parts.append(str(preview["next_action"]))
	return "  ·  ".join(parts)


func _damage_preview_text(preview: Dictionary) -> String:
	var hit_damages: Array = preview.get("hit_damages", [])
	var damage_text := ""
	if hit_damages.size() > 1:
		var bits: PackedStringArray = []
		for value in hit_damages:
			bits.append(str(value))
		damage_text = "+".join(bits) + " dmg"
	else:
		damage_text = str(preview["damage_total"]) + " dmg"
	if int(preview.get("hp_lost", 0)) != int(preview.get("damage_total", 0)):
		damage_text += " (%d HP)" % int(preview["hp_lost"])
	var overwhelming_hits := int(preview.get("overwhelming_hits", 0))
	var total_hits := hit_damages.size()
	if overwhelming_hits > 0 and overwhelming_hits == total_hits:
		damage_text += "  OVERWHELM (2×)"
	elif overwhelming_hits > 0:
		damage_text += "  OVERWHELM on %d/%d hits" % [overwhelming_hits, total_hits]
	if int(preview.get("warded_hits", 0)) > 0:
		damage_text += "  Ward blocks %d" % int(preview["warded_hits"])
	return damage_text


func _simulate_execute_ability(
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	preview: Dictionary
) -> void:
	if ability.momentum_bonus > 0:
		user["momentum"] = int(user["momentum"]) + ability.momentum_bonus

	if ability.damage > 0:
		_accumulate_hit_preview(preview, user, target, ability, -1, true)
	else:
		var effects: Array[String] = []
		if ability.shield_amount > 0:
			user["shield"] = int(user["shield"]) + ability.shield_amount
			effects.append("+%d Shield" % ability.shield_amount)
		if ability.grit_amount > 0:
			user["grit"] = ability.grit_amount
			effects.append("Grit %d" % ability.grit_amount)
		if ability.ward_amount > 0:
			user["wards"] = int(user["wards"]) + ability.ward_amount
			effects.append("+%d Ward" % ability.ward_amount)
		preview["effect_text"] = ", ".join(effects)
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost


func _accumulate_hit_preview(
	preview: Dictionary,
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	momentum_snapshot: int,
	pay_momentum: bool = false
) -> void:
	for hit in range(ability.hits):
		if int(target["health"]) <= 0:
			break
		var attack_momentum := int(user["momentum"]) if momentum_snapshot < 0 else momentum_snapshot
		var overwhelming := _is_overwhelming(user, target, attack_momentum)
		var damage := ability.damage * (2 if overwhelming else 1)
		preview["hit_damages"].append(damage)
		preview["damage_total"] = int(preview["damage_total"]) + damage
		if overwhelming:
			preview["overwhelming_hits"] = int(preview["overwhelming_hits"]) + 1
		else:
			preview["normal_hits"] = int(preview["normal_hits"]) + 1
		var wards_before := int(target["wards"])
		var health_before := int(target["health"])
		_apply_damage(target, damage)
		preview["hp_lost"] = int(preview["hp_lost"]) + (health_before - int(target["health"]))
		if wards_before > 0:
			preview["warded_hits"] = int(preview["warded_hits"]) + 1
		if pay_momentum and ability.momentum_cost_per_hit:
			user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	if pay_momentum and not ability.momentum_cost_per_hit:
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost


func _simulate_finish_action(sim_player: Dictionary, sim_enemy: Dictionary) -> bool:
	if int(sim_player["momentum"]) > 0 and int(sim_enemy["momentum"]) > 0:
		return false
	var safety := 0
	while (int(sim_player["momentum"]) <= 0 or int(sim_enemy["momentum"]) <= 0) \
			and int(sim_player["health"]) > 0 and int(sim_enemy["health"]) > 0 \
			and safety < 64:
		var player_before := int(sim_player["momentum"])
		var enemy_before := int(sim_enemy["momentum"])
		sim_player["momentum"] = int(sim_player["momentum"]) + int(sim_player["motive"])
		sim_enemy["momentum"] = int(sim_enemy["momentum"]) + int(sim_enemy["motive"])
		if int(sim_player["momentum"]) == player_before and int(sim_enemy["momentum"]) == enemy_before:
			break
		safety += 1
	sim_player["grit"] = 0
	sim_enemy["grit"] = 0
	return true


func _clone_combatant(combatant: Dictionary) -> Dictionary:
	var clone := combatant.duplicate(true)
	clone["abilities"] = combatant["abilities"]
	clone["pending_spells"] = combatant["pending_spells"].duplicate(true)
	return clone


func _play_hit_feedback(
	target: Dictionary,
	hit_index: int,
	overwhelming: bool,
	incoming_damage: int,
	hp_lost: int,
	warded: bool
) -> void:
	if not hit_feedback_enabled or hit_feedback_layer == null or not is_inside_tree():
		return

	var popup_text := str(hp_lost)
	if warded:
		popup_text = "WARD"
	elif hp_lost <= 0:
		popup_text = "0"

	var event := {
		"target_side": str(target.get("side", "")),
		"text": popup_text,
		"overwhelming": overwhelming,
		"hit_index": hit_index,
		"incoming_damage": incoming_damage,
		"hp_lost": hp_lost,
		"warded": warded,
		"flash": "overwhelm" if overwhelming else "regular",
	}
	hit_feedback_events.append(event)
	_spawn_floating_damage(target, popup_text, overwhelming, hit_index, warded)
	_flash_target(target, overwhelming)


func _spawn_floating_damage(
	target: Dictionary,
	popup_text: String,
	overwhelming: bool,
	hit_index: int,
	warded: bool
) -> void:
	var label := Label.new()
	label.name = "DamageNumber"
	label.text = popup_text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_meta("damage_number", true)
	label.set_meta("overwhelming", overwhelming)
	label.set_meta("hit_index", hit_index)
	label.set_meta("warded", warded)
	var font_size := 20 if overwhelming else 12
	if warded:
		font_size = 11 if not overwhelming else 14
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 6 if overwhelming else 3)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.95))
	if warded:
		label.add_theme_color_override("font_color", Color(0.72, 0.86, 1.0))
	elif overwhelming:
		label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.24))
	else:
		label.add_theme_color_override("font_color", Color(0.96, 0.97, 0.94))
	hit_feedback_layer.add_child(label)

	var anchor := _hit_feedback_anchor(target)
	var stagger := Vector2(float(hit_index) * 28.0 - 16.0, float(hit_index) * -8.0)
	label.reset_size()
	label.position = anchor + stagger - label.size * 0.5
	label.pivot_offset = label.size * 0.5
	if overwhelming:
		label.scale = Vector2(0.35, 0.35)

	var tween := create_tween()
	tween.set_parallel(true)
	if overwhelming:
		tween.tween_property(label, "scale", Vector2(1.28, 1.28), 0.08) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.chain().tween_property(label, "scale", Vector2.ONE, 0.1)
	tween.tween_property(label, "position:y", label.position.y - (16.0 if overwhelming else 12.0), 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_delay(0.2)
	tween.chain().tween_callback(label.queue_free)


func _flash_target(target: Dictionary, overwhelming: bool) -> void:
	var portrait := _portrait_for_target(target)
	var card := _card_for_target(target)
	if portrait == null or card == null:
		return

	var key := str(target.get("side", "unknown"))
	if hit_flash_tweens.has(key) and hit_flash_tweens[key] is Tween:
		var previous: Tween = hit_flash_tweens[key]
		if previous.is_valid():
			previous.kill()
	_restore_target_visuals(target)

	var flash_color := Color(1.0, 0.42, 0.38) if overwhelming else Color(1.0, 1.0, 1.0)
	var tween := create_tween()
	hit_flash_tweens[key] = tween
	if overwhelming:
		for flash_i in range(3):
			tween.tween_property(portrait, "modulate", flash_color, 0.04)
			tween.parallel().tween_property(card, "modulate", Color(1.0, 0.78, 0.74), 0.04)
			tween.tween_property(portrait, "modulate", _base_portrait_modulate(target), 0.04)
			tween.parallel().tween_property(card, "modulate", Color.WHITE, 0.04)
		tween.parallel().tween_method(
			_shake_portrait.bind(portrait),
			0.0,
			1.0,
			0.22
		)
	else:
		tween.tween_property(portrait, "modulate", flash_color, 0.05)
		tween.parallel().tween_property(card, "modulate", Color(1.0, 0.95, 0.92), 0.05)
		tween.tween_property(portrait, "modulate", _base_portrait_modulate(target), 0.08)
		tween.parallel().tween_property(card, "modulate", Color.WHITE, 0.08)
	tween.tween_callback(_restore_target_visuals.bind(target))


func _shake_portrait(progress: float, portrait: TextureRect) -> void:
	if portrait == null:
		return
	var strength := 3.0 * (1.0 - progress)
	portrait.position = Vector2(sin(progress * TAU * 3.0) * strength, 0.0)


func _restore_target_visuals(target: Dictionary) -> void:
	var portrait := _portrait_for_target(target)
	var card := _card_for_target(target)
	if portrait != null:
		portrait.modulate = _base_portrait_modulate(target)
		portrait.position = Vector2.ZERO
	if card != null:
		card.modulate = Color.WHITE


func _hit_feedback_anchor(target: Dictionary) -> Vector2:
	var card := _card_for_target(target)
	if card == null:
		return Vector2(240, 60)
	var rect := card.get_global_rect()
	var local_origin := hit_feedback_layer.get_global_transform().affine_inverse() * rect.position
	return local_origin + Vector2(rect.size.x * 0.5, rect.size.y * 0.38)


func _card_for_target(target: Dictionary) -> PanelContainer:
	return player_card if str(target.get("side", "")) == "player" else enemy_card


func _portrait_for_target(target: Dictionary) -> TextureRect:
	return player_portrait if str(target.get("side", "")) == "player" else enemy_portrait


func _base_portrait_modulate(target: Dictionary) -> Color:
	return player_portrait_modulate if str(target.get("side", "")) == "player" else enemy_portrait_modulate


func _set_preview_text(text: String) -> void:
	if preview_label != null:
		preview_label.text = text


func _add_log(message: String) -> void:
	if not combat_log_enabled:
		return
	log_lines.append(message)
	while log_lines.size() > LOG_LINE_LIMIT:
		log_lines.pop_front()
	if log_label != null:
		log_label.text = "\n".join(log_lines)


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.35, 0.44, 0.36, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style
