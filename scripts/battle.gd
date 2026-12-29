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
	"vanguard": preload("res://data/characters/vanguard.tres"),
	"mage": preload("res://data/characters/mage.tres"),
	"scout": preload("res://data/characters/scout.tres"),
}
const LOG_LINE_LIMIT := 8
const MAX_SIDE_SIZE := 4
const WARD_ATTACKER_MOMENTUM_DRAIN := 2
const SHIELD_REGEN_AFTER_HIT := 1
const ALLY_TINTS: Array[Color] = [
	Color.WHITE,
	Color(0.82, 0.92, 1.0),
	Color(0.86, 1.0, 0.86),
	Color(1.0, 0.94, 0.78),
]
const ENEMY_TINTS: Array[Color] = [
	Color(1.0, 0.72, 0.68),
	Color(1.0, 0.8, 0.62),
	Color(0.92, 0.7, 0.78),
	Color(0.86, 0.74, 0.7),
]

var allies: Array = []
var enemies: Array = []
var _player_fallback: Dictionary = {}
var _enemy_fallback: Dictionary = {}
var player: Dictionary:
	get:
		if not allies.is_empty():
			return allies[0]
		return _player_fallback
	set(value):
		_player_fallback = value
		_assign_slot(allies, 0, value, "player")
var enemy: Dictionary:
	get:
		if not enemies.is_empty():
			return enemies[0]
		return _enemy_fallback
	set(value):
		_enemy_fallback = value
		_assign_slot(enemies, 0, value, "enemy")

var ally_cards: Array[PanelContainer] = []
var enemy_cards: Array[PanelContainer] = []
var ally_portraits: Array[TextureRect] = []
var enemy_portraits: Array[TextureRect] = []
var ally_health_bars: Array[ProgressBar] = []
var enemy_health_bars: Array[ProgressBar] = []
var ally_health_labels: Array[Label] = []
var enemy_health_labels: Array[Label] = []
var ally_status_labels: Array[Label] = []
var enemy_status_labels: Array[Label] = []
var ally_overwhelm_labels: Array[Label] = []
var enemy_overwhelm_labels: Array[Label] = []
var ally_name_labels: Array[Label] = []
var enemy_name_labels: Array[Label] = []
var ally_defense_rows: Array[HFlowContainer] = []
var enemy_defense_rows: Array[HFlowContainer] = []
var ally_shield_badges: Array[PanelContainer] = []
var enemy_shield_badges: Array[PanelContainer] = []
var ally_grit_badges: Array[PanelContainer] = []
var enemy_grit_badges: Array[PanelContainer] = []
var ally_ward_badges: Array[PanelContainer] = []
var enemy_ward_badges: Array[PanelContainer] = []
var ally_cover_badges: Array[PanelContainer] = []
var enemy_cover_badges: Array[PanelContainer] = []
var ally_target_badges: Array[PanelContainer] = []
var enemy_target_badges: Array[PanelContainer] = []
var ally_cast_labels: Array[Label] = []
var enemy_cast_labels: Array[Label] = []
var ally_target_labels: Array[Label] = []
var enemy_target_labels: Array[Label] = []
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
var target_label: Label
var command_row: HFlowContainer
var log_lines: Array[String] = []
var hit_feedback_events: Array[Dictionary] = []
var player_turn := false
var battle_over := false
var combat_log_enabled := true
var hit_feedback_enabled := true
var selected_enemy_slot := 0
var selected_ally_slot := 0
var active_side := "player"
var active_slot := 0
var advancing_turns := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_combatants()
	_build_ui()
	_ensure_valid_targets()
	if GameState.combat_test_mode:
		_add_log("Quick Test: " + _side_names(allies) + " vs " + _side_names(enemies) + ".")
	elif enemies.size() == 1:
		_add_log(enemies[0]["name"] + " appeared from the trees!")
	else:
		_add_log(_side_names(enemies) + " appeared from the trees!")
	_update_combatant_cards()
	_advance_until_player_turn()


func _unhandled_input(event: InputEvent) -> void:
	if battle_over or not player_turn:
		return
	if event.is_action_pressed("ui_focus_next") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB):
		cycle_enemy_target(1)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		cycle_enemy_target(-1)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		cycle_enemy_target(1)
		get_viewport().set_input_as_handled()


func _load_combatants() -> void:
	allies.clear()
	enemies.clear()
	if GameState.has_combat_test_setup():
		var player_setups: Array = GameState.combat_test_player_setups
		var enemy_setups: Array = GameState.combat_test_enemy_setups
		if player_setups.is_empty() and not GameState.combat_test_player_setup.is_empty():
			player_setups = [GameState.combat_test_player_setup]
		if enemy_setups.is_empty() and not GameState.combat_test_enemy_setup.is_empty():
			enemy_setups = [GameState.combat_test_enemy_setup]
		for index in range(mini(player_setups.size(), MAX_SIDE_SIZE)):
			allies.append(_stamp_combatant(
				_combatant_from_setup(player_setups[index], HERO_SHEET),
				"player",
				index
			))
		for index in range(mini(enemy_setups.size(), MAX_SIDE_SIZE)):
			enemies.append(_stamp_combatant(
				_combatant_from_setup(enemy_setups[index], ENEMY_SHEETS["goblin"]),
				"enemy",
				index
			))
	else:
		var party := GameState.get_party_runtime_combatants()
		for index in range(mini(party.size(), MAX_SIDE_SIZE)):
			allies.append(_stamp_combatant(party[index], "player", index))
		var enemy_names: Array = GameState.current_enemy_names
		if enemy_names.is_empty():
			enemy_names = [GameState.current_enemy_name]
		for index in range(mini(enemy_names.size(), MAX_SIDE_SIZE)):
			var enemy_key := str(enemy_names[index]).to_lower()
			var enemy_sheet: CharacterSheet = ENEMY_SHEETS.get(enemy_key, ENEMY_SHEETS["goblin"])
			enemies.append(_stamp_combatant(enemy_sheet.create_runtime_combatant(), "enemy", index))
	if allies.is_empty():
		allies.append(_stamp_combatant(HERO_SHEET.create_runtime_combatant(), "player", 0))
	if enemies.is_empty():
		enemies.append(_stamp_combatant(ENEMY_SHEETS["goblin"].create_runtime_combatant(), "enemy", 0))
	_disambiguate_names(allies)
	_disambiguate_names(enemies)
	_player_fallback = allies[0]
	_enemy_fallback = enemies[0]
	selected_enemy_slot = 0
	selected_ally_slot = 0
	active_side = "player"
	active_slot = 0


func _combatant_from_setup(setup: Dictionary, fallback_sheet: CharacterSheet) -> Dictionary:
	var sheet: CharacterSheet = fallback_sheet
	var sheet_path := str(setup.get("sheet_path", ""))
	if not sheet_path.is_empty() and ResourceLoader.exists(sheet_path):
		var loaded: Resource = load(sheet_path)
		if loaded is CharacterSheet:
			sheet = loaded
	var combatant := sheet.create_runtime_combatant()
	combatant = GameState.apply_combatant_setup(combatant, setup)
	_normalize_combatant_motive(combatant)
	return combatant


func _stamp_combatant(combatant: Dictionary, side_name: String, slot: int) -> Dictionary:
	combatant["side"] = side_name
	combatant["slot"] = slot
	_normalize_combatant_motive(combatant)
	_normalize_combatant_ward(combatant)
	_normalize_combatant_grit(combatant)
	_normalize_combatant_cover(combatant)
	if not combatant.has("pending_spells"):
		combatant["pending_spells"] = []
	if not combatant.has("abilities"):
		combatant["abilities"] = []
	return combatant


func _assign_slot(side_list: Array, slot: int, combatant: Dictionary, side_name: String) -> void:
	if combatant.is_empty():
		return
	_stamp_combatant(combatant, side_name, slot)
	while side_list.size() <= slot:
		side_list.append({})
	side_list[slot] = combatant


func _disambiguate_names(side_list: Array) -> void:
	var seen: Dictionary = {}
	for combatant in side_list:
		var base_name := str(combatant.get("name", "Fighter"))
		var count := int(seen.get(base_name, 0)) + 1
		seen[base_name] = count
		if count > 1:
			combatant["name"] = "%s %d" % [base_name, count]


func _side_names(side_list: Array) -> String:
	var names: PackedStringArray = []
	for combatant in side_list:
		names.append(str(combatant.get("name", "Fighter")))
	return ", ".join(names)


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.09, 0.08)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.name = "BattleMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "BattleLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 1)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "MOMENTUM  /  QUICK TEST" if GameState.combat_test_mode else "MOMENTUM  /  ENCOUNTER"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0.92, 0.85, 0.64))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	turn_label = Label.new()
	turn_label.text = "Preparing..."
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	turn_label.add_theme_font_size_override("font_size", 10)
	turn_label.add_theme_color_override("font_color", Color(0.8, 0.91, 0.73))
	header.add_child(turn_label)

	enemy_cards.clear()
	enemy_portraits.clear()
	enemy_health_bars.clear()
	enemy_health_labels.clear()
	enemy_status_labels.clear()
	enemy_overwhelm_labels.clear()
	enemy_name_labels.clear()
	enemy_defense_rows.clear()
	enemy_shield_badges.clear()
	enemy_grit_badges.clear()
	enemy_ward_badges.clear()
	enemy_cover_badges.clear()
	enemy_target_badges.clear()
	enemy_cast_labels.clear()
	enemy_target_labels.clear()
	ally_cards.clear()
	ally_portraits.clear()
	ally_health_bars.clear()
	ally_health_labels.clear()
	ally_status_labels.clear()
	ally_overwhelm_labels.clear()
	ally_name_labels.clear()
	ally_defense_rows.clear()
	ally_shield_badges.clear()
	ally_grit_badges.clear()
	ally_ward_badges.clear()
	ally_cover_badges.clear()
	ally_target_badges.clear()
	ally_cast_labels.clear()
	ally_target_labels.clear()

	if not _is_crowded_layout():
		var combatants := HBoxContainer.new()
		combatants.name = "Combatants"
		combatants.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		combatants.add_theme_constant_override("separation", 4)
		layout.add_child(combatants)
		combatants.add_child(_make_combatant_card(allies[0], true, 0))
		combatants.add_child(_make_combatant_card(enemies[0], false, 0))
	else:
		var enemy_slots := HBoxContainer.new()
		enemy_slots.name = "EnemySlots"
		enemy_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		enemy_slots.add_theme_constant_override("separation", 3)
		layout.add_child(enemy_slots)
		for index in range(enemies.size()):
			enemy_slots.add_child(_make_combatant_card(enemies[index], false, index))

		var ally_slots := HBoxContainer.new()
		ally_slots.name = "AllySlots"
		ally_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ally_slots.add_theme_constant_override("separation", 3)
		layout.add_child(ally_slots)
		for index in range(allies.size()):
			ally_slots.add_child(_make_combatant_card(allies[index], true, index))

	var target_bar := HBoxContainer.new()
	target_bar.name = "TargetBar"
	target_bar.add_theme_constant_override("separation", 4)
	layout.add_child(target_bar)
	var prev_target := _make_button("<", Vector2(22, 16))
	prev_target.name = "PrevTarget"
	prev_target.pressed.connect(cycle_enemy_target.bind(-1))
	target_bar.add_child(prev_target)
	target_label = Label.new()
	target_label.name = "TargetLabel"
	target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_label.add_theme_font_size_override("font_size", 9)
	target_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.78))
	target_bar.add_child(target_label)
	var next_target := _make_button(">", Vector2(22, 16))
	next_target.name = "NextTarget"
	next_target.pressed.connect(cycle_enemy_target.bind(1))
	target_bar.add_child(next_target)
	var cycle_ally := _make_button("Ally", Vector2(40, 16))
	cycle_ally.name = "CycleAlly"
	cycle_ally.pressed.connect(cycle_ally_target.bind(1))
	target_bar.add_child(cycle_ally)

	var log_panel := PanelContainer.new()
	log_panel.name = "BattleLog"
	log_panel.custom_minimum_size = Vector2(0, 20)
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.14, 0.12)))
	layout.add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = false
	log_label.fit_content = false
	log_label.scroll_following = true
	log_label.scroll_active = true
	log_label.custom_minimum_size = Vector2(0, 20)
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
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_label.clip_text = false
	preview_label.add_theme_font_size_override("font_size", 9)
	preview_label.add_theme_color_override("font_color", Color(0.84, 0.9, 0.78))
	preview_panel.add_child(preview_label)

	var command_panel := PanelContainer.new()
	command_panel.name = "AbilityMenu"
	command_panel.custom_minimum_size = Vector2(0, 56 if _is_crowded_layout() else 84)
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


func _make_combatant_card(combatant: Dictionary, is_player: bool, slot: int) -> PanelContainer:
	var card := PanelContainer.new()
	if is_player:
		card.name = "PlayerCard" if slot == 0 else "AllySlot%d" % slot
	else:
		card.name = "EnemyCard" if slot == 0 else "EnemySlot%d" % slot
	card.custom_minimum_size = Vector2(0, 46 if _is_crowded_layout() else 72)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_gui_input.bind(is_player, slot))
	card.add_theme_stylebox_override("panel", _card_style(is_player, false, false, false))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var portrait := TextureRect.new()
	var frame := AtlasTexture.new()
	frame.atlas = IDLE_SHEET
	frame.region = Rect2(0, 0, 64, 64)
	portrait.texture = frame
	portrait.custom_minimum_size = Vector2(16, 24) if _is_crowded_layout() else Vector2(28, 40)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.modulate = _slot_portrait_modulate(is_player, slot)
	row.add_child(portrait)

	var stats := VBoxContainer.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation", 0)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(stats)
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(name_row)
	var name_label := Label.new()
	name_label.text = combatant["name"]
	name_label.add_theme_font_size_override("font_size", 9 if _is_crowded_layout() else 11)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(name_label)
	var overwhelm_label := Label.new()
	overwhelm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	overwhelm_label.add_theme_font_size_override("font_size", 7 if _is_crowded_layout() else 8)
	overwhelm_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(overwhelm_label)

	var health_label := Label.new()
	health_label.text = "HP: 100 / 100"
	health_label.add_theme_font_size_override("font_size", 8)
	health_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(health_label)
	var health_bar := ProgressBar.new()
	health_bar.max_value = combatant["max_health"]
	health_bar.value = combatant["health"]
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(0, 5)
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(health_bar)
	var status_label := Label.new()
	status_label.add_theme_font_size_override("font_size", 7 if _is_crowded_layout() else 8)
	status_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.73))
	status_label.clip_text = true
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(status_label)
	var cast_label := Label.new()
	cast_label.name = "CastMarker"
	cast_label.add_theme_font_size_override("font_size", 7)
	cast_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	cast_label.clip_text = true
	cast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cast_label.visible = false
	stats.add_child(cast_label)
	var targeted_label := Label.new()
	targeted_label.name = "TargetMarker"
	targeted_label.add_theme_font_size_override("font_size", 7)
	targeted_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.48))
	targeted_label.clip_text = true
	targeted_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	targeted_label.visible = false
	stats.add_child(targeted_label)
	var defense_row := _make_defense_badge_row()
	stats.add_child(defense_row)

	if is_player:
		ally_cards.append(card)
		ally_portraits.append(portrait)
		ally_health_bars.append(health_bar)
		ally_health_labels.append(health_label)
		ally_status_labels.append(status_label)
		ally_overwhelm_labels.append(overwhelm_label)
		ally_name_labels.append(name_label)
		ally_defense_rows.append(defense_row)
		ally_shield_badges.append(defense_row.get_node("ShieldBadge"))
		ally_grit_badges.append(defense_row.get_node("GritBadge"))
		ally_ward_badges.append(defense_row.get_node("WardBadge"))
		ally_cover_badges.append(defense_row.get_node("CoverBadge"))
		ally_target_badges.append(defense_row.get_node("TargetBadge"))
		ally_cast_labels.append(cast_label)
		ally_target_labels.append(targeted_label)
		if slot == 0:
			player_card = card
			player_portrait = portrait
			player_health_bar = health_bar
			player_health_label = health_label
			player_status_label = status_label
			player_overwhelm_label = overwhelm_label
			player_portrait_modulate = portrait.modulate
	else:
		enemy_cards.append(card)
		enemy_portraits.append(portrait)
		enemy_health_bars.append(health_bar)
		enemy_health_labels.append(health_label)
		enemy_status_labels.append(status_label)
		enemy_overwhelm_labels.append(overwhelm_label)
		enemy_name_labels.append(name_label)
		enemy_defense_rows.append(defense_row)
		enemy_shield_badges.append(defense_row.get_node("ShieldBadge"))
		enemy_grit_badges.append(defense_row.get_node("GritBadge"))
		enemy_ward_badges.append(defense_row.get_node("WardBadge"))
		enemy_cover_badges.append(defense_row.get_node("CoverBadge"))
		enemy_target_badges.append(defense_row.get_node("TargetBadge"))
		enemy_cast_labels.append(cast_label)
		enemy_target_labels.append(targeted_label)
		if slot == 0:
			enemy_card = card
			enemy_portrait = portrait
			enemy_health_bar = health_bar
			enemy_health_label = health_label
			enemy_status_label = status_label
			enemy_overwhelm_label = overwhelm_label
			enemy_portrait_modulate = portrait.modulate
	return card


func _make_defense_badge_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.name = "DefenseBadges"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("h_separation", 2)
	row.add_theme_constant_override("v_separation", 1)
	row.custom_minimum_size = Vector2(0, 11)
	row.visible = true
	row.add_child(_make_defense_badge(
		"ShieldBadge",
		"shield",
		Color(0.1, 0.28, 0.38),
		Color(0.62, 0.88, 1.0)
	))
	row.add_child(_make_defense_badge(
		"GritBadge",
		"grit",
		Color(0.36, 0.26, 0.08),
		Color(1.0, 0.84, 0.42)
	))
	row.add_child(_make_defense_badge(
		"WardBadge",
		"ward",
		Color(0.28, 0.16, 0.38),
		Color(0.86, 0.72, 1.0)
	))
	row.add_child(_make_defense_badge(
		"CoverBadge",
		"cover",
		Color(0.12, 0.28, 0.18),
		Color(0.62, 0.92, 0.7)
	))
	row.add_child(_make_defense_badge(
		"TargetBadge",
		"targeted",
		Color(0.38, 0.14, 0.12),
		Color(1.0, 0.62, 0.52)
	))
	return row


func _make_defense_badge(badge_name: String, kind: String, bg: Color, fg: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = badge_name
	badge.visible = false
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	badge.mouse_default_cursor_shape = Control.CURSOR_HELP
	badge.set_meta("defense_kind", kind)
	badge.set_meta("defense_value", 0)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = fg
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	badge.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.name = "Value"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 7)
	label.add_theme_color_override("font_color", fg)
	badge.add_child(label)
	return badge


func _is_crowded_layout() -> bool:
	return allies.size() > 1 or enemies.size() > 1


func _slot_portrait_modulate(is_player: bool, slot: int) -> Color:
	var palette := ALLY_TINTS if is_player else ENEMY_TINTS
	return palette[slot % palette.size()]


func _on_card_gui_input(event: InputEvent, is_player: bool, slot: int) -> void:
	if battle_over or not player_turn:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_player:
			select_ally_target(slot)
		else:
			select_enemy_target(slot)


func select_enemy_target(slot: int) -> bool:
	if slot < 0 or slot >= enemies.size():
		return false
	if not _is_living(enemies[slot]):
		return false
	selected_enemy_slot = slot
	_update_combatant_cards()
	return true


func select_ally_target(slot: int) -> bool:
	if slot < 0 or slot >= allies.size():
		return false
	if not _is_living(allies[slot]):
		return false
	selected_ally_slot = slot
	_update_combatant_cards()
	return true


func cycle_enemy_target(direction: int = 1) -> void:
	selected_enemy_slot = _next_living_slot(enemies, selected_enemy_slot, direction)
	_update_combatant_cards()


func cycle_ally_target(direction: int = 1) -> void:
	selected_ally_slot = _next_living_slot(allies, selected_ally_slot, direction)
	_update_combatant_cards()


func _next_living_slot(side_list: Array, current_slot: int, direction: int) -> int:
	if side_list.is_empty():
		return 0
	var step := 1 if direction >= 0 else -1
	var slot := current_slot
	for _i in range(side_list.size()):
		slot = (slot + step + side_list.size()) % side_list.size()
		if _is_living(side_list[slot]):
			return slot
	return current_slot


func _ensure_valid_targets() -> void:
	if selected_enemy_slot < 0 or selected_enemy_slot >= enemies.size() \
			or not _is_living(enemies[selected_enemy_slot]):
		selected_enemy_slot = _first_living_slot(enemies)
	if selected_ally_slot < 0 or selected_ally_slot >= allies.size() \
			or not _is_living(allies[selected_ally_slot]):
		selected_ally_slot = active_slot if active_side == "player" and active_slot < allies.size() \
			and _is_living(allies[active_slot]) else _first_living_slot(allies)


func _first_living_slot(side_list: Array) -> int:
	for index in range(side_list.size()):
		if _is_living(side_list[index]):
			return index
	return 0


func _is_living(combatant: Dictionary) -> bool:
	return not combatant.is_empty() and int(combatant.get("health", 0)) > 0


func _living_count(side_list: Array) -> int:
	var count := 0
	for combatant in side_list:
		if _is_living(combatant):
			count += 1
	return count


func _active_combatant() -> Dictionary:
	if active_side == "enemy":
		if active_slot >= 0 and active_slot < enemies.size():
			return enemies[active_slot]
		return enemy
	if active_slot >= 0 and active_slot < allies.size():
		return allies[active_slot]
	return player


func _selected_enemy() -> Dictionary:
	_ensure_valid_targets()
	if selected_enemy_slot >= 0 and selected_enemy_slot < enemies.size():
		return enemies[selected_enemy_slot]
	return enemy


func _selected_ally() -> Dictionary:
	_ensure_valid_targets()
	if selected_ally_slot >= 0 and selected_ally_slot < allies.size():
		return allies[selected_ally_slot]
	return player


func _show_categories() -> void:
	_clear_command_row()
	_set_preview_text("Hover an ability to preview damage, Overwhelm, and turn order.")
	if battle_over:
		if GameState.combat_test_mode:
			var rematch_button := _make_button("Rematch (Same Values)", Vector2(148, 32))
			rematch_button.pressed.connect(_rematch_same_values)
			command_row.add_child(rematch_button)
			var edit_button := _make_button("Edit Values", Vector2(100, 32))
			edit_button.pressed.connect(_edit_test_values)
			command_row.add_child(edit_button)
		else:
			var return_button := _make_button("Return to forest", Vector2(150, 32))
			return_button.pressed.connect(_return_to_forest)
			command_row.add_child(return_button)
		return
	if not player_turn:
		var waiting := Label.new()
		waiting.text = "Waiting for the enemy..."
		waiting.add_theme_color_override("font_color", Color(0.79, 0.84, 0.74))
		command_row.add_child(waiting)
		if GameState.combat_test_mode:
			var edit_during := _make_button("Edit Values", Vector2(92, 26))
			edit_during.pressed.connect(_edit_test_values)
			command_row.add_child(edit_during)
		return

	var categories: Array[Dictionary] = [
		{"name": "Offensive", "value": AbilityDefinition.Category.OFFENSIVE},
		{"name": "Defensive", "value": AbilityDefinition.Category.DEFENSIVE},
		{"name": "Utility", "value": AbilityDefinition.Category.UTILITY},
	]
	for category in categories:
		var button := _make_button(category["name"], Vector2(100, 26))
		button.pressed.connect(_show_category_abilities.bind(category["value"]))
		command_row.add_child(button)
	var pass_button := _make_button("Pass", Vector2(72, 26))
	pass_button.name = "PassButton"
	pass_button.pressed.connect(_select_pass)
	pass_button.mouse_entered.connect(_preview_pass)
	pass_button.focus_entered.connect(_preview_pass)
	command_row.add_child(pass_button)
	if GameState.combat_test_mode:
		var edit_live := _make_button("Edit Values", Vector2(92, 26))
		edit_live.pressed.connect(_edit_test_values)
		command_row.add_child(edit_live)


func _show_category_abilities(category: AbilityDefinition.Category) -> void:
	if not player_turn or battle_over:
		return
	_clear_command_row()
	_set_preview_text("Hover an ability to preview damage, Overwhelm, and turn order.")
	var back_button := _make_button("Back", Vector2(66, 34))
	back_button.pressed.connect(_show_categories)
	command_row.add_child(back_button)

	var actor := _active_combatant()
	for ability in actor["abilities"]:
		if ability.category != category:
			continue
		var button := _make_button(
			ability.ability_name + "\n" + str(ability.momentum_cost) + " Momentum",
			Vector2(118, 34 if _is_crowded_layout() else 40)
		)
		button.set_meta("ability", ability)
		button.pressed.connect(_select_ability.bind(ability))
		button.mouse_entered.connect(_preview_ability.bind(ability))
		button.focus_entered.connect(_preview_ability.bind(ability))
		command_row.add_child(button)
	_refresh_ability_button_states()


func _clear_command_row() -> void:
	for child in command_row.get_children():
		child.queue_free()


func _make_button(text: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", 11)
	return button


func _select_pass() -> void:
	if not player_turn or battle_over:
		return
	player_turn = false
	_apply_pass(_active_combatant())
	_finish_action()
	if not _check_battle_end():
		_advance_until_player_turn()


func _select_ability(ability: AbilityDefinition) -> void:
	if not player_turn or battle_over:
		return
	if _ward_already_active_for(ability):
		_set_preview_text("Already warded")
		return
	if _cover_needs_ally_for(ability):
		_set_preview_text("Pick another ally")
		return
	player_turn = false
	var actor := _active_combatant()
	var target := _target_for_ability(actor, ability)
	var target_is_enemy_side := str(target.get("side", "")) == "enemy"
	if ability.delivery == AbilityDefinition.Delivery.DELAYED:
		_cast_spell(actor, target_is_enemy_side, ability, int(target.get("slot", 0)))
	else:
		_execute_ability(actor, target, ability)
	_finish_action()
	if not _check_battle_end():
		_advance_until_player_turn()


func _target_for_ability(user: Dictionary, ability: AbilityDefinition) -> Dictionary:
	_ensure_valid_targets()
	if ability.category == AbilityDefinition.Category.OFFENSIVE:
		if str(user.get("side", "player")) == "player":
			return _selected_enemy()
		return _choose_enemy_ai_target()
	if str(user.get("side", "player")) == "player":
		return _selected_ally()
	return _choose_enemy_support_target(user, ability)


func _choose_enemy_ai_target() -> Dictionary:
	var best: Dictionary = {}
	for combatant in allies:
		if not _is_living(combatant):
			continue
		if best.is_empty() \
				or int(combatant["health"]) < int(best["health"]) \
				or (int(combatant["health"]) == int(best["health"]) and int(combatant["slot"]) < int(best["slot"])):
			best = combatant
	return best if not best.is_empty() else player


func _advance_until_player_turn() -> void:
	if advancing_turns:
		return
	advancing_turns = true
	while not battle_over:
		if _check_battle_end():
			advancing_turns = false
			return
		_ensure_valid_targets()
		var actor := select_next_actor(allies, enemies)
		if actor.is_empty():
			advancing_turns = false
			return
		active_side = str(actor.get("side", "player"))
		active_slot = int(actor.get("slot", 0))
		player_turn = active_side == "player"
		_expire_covers_for_actor(actor)
		_expire_stale_covers()
		if player_turn:
			if _resolve_pending_spell(actor):
				_finish_action()
				if _check_battle_end():
					advancing_turns = false
					return
				continue
			selected_ally_slot = active_slot
			turn_label.text = str(actor["name"]) + "'s turn" if allies.size() > 1 else "Your turn"
			_show_categories()
			_update_combatant_cards()
			advancing_turns = false
			return

		turn_label.text = str(actor["name"]) + " is acting..."
		_show_categories()
		_update_combatant_cards()
		if is_inside_tree():
			await get_tree().create_timer(0.45).timeout
		if _resolve_pending_spell(actor):
			_finish_action()
			if _check_battle_end():
				advancing_turns = false
				return
			continue
		var ability: AbilityDefinition = _choose_enemy_ability(actor)
		if ability == null:
			_apply_pass(actor)
			_finish_action()
			continue
		var target := _target_for_ability(actor, ability)
		var target_is_enemy_side := str(target.get("side", "")) == "enemy"
		if ability.delivery == AbilityDefinition.Delivery.DELAYED:
			_cast_spell(actor, target_is_enemy_side, ability, int(target.get("slot", 0)))
			_finish_action()
			continue
		_execute_ability(actor, target, ability)
		_finish_action()
	advancing_turns = false


func select_next_actor(sim_allies: Array, sim_enemies: Array) -> Dictionary:
	var best: Dictionary = {}
	for combatant in sim_allies:
		if _is_living(combatant) and _is_better_actor(combatant, best):
			best = combatant
	for combatant in sim_enemies:
		if _is_living(combatant) and _is_better_actor(combatant, best):
			best = combatant
	return best


func _is_better_actor(candidate: Dictionary, current: Dictionary) -> bool:
	if current.is_empty():
		return true
	var candidate_momentum := int(candidate.get("momentum", 0))
	var current_momentum := int(current.get("momentum", 0))
	if candidate_momentum != current_momentum:
		return candidate_momentum > current_momentum
	var candidate_side := str(candidate.get("side", ""))
	var current_side := str(current.get("side", ""))
	if candidate_side != current_side:
		return candidate_side == "player"
	return int(candidate.get("slot", 0)) < int(current.get("slot", 0))


func _choose_enemy_ability(actor: Dictionary) -> AbilityDefinition:
	var options := enemy_ability_options(actor)
	if options.is_empty():
		return null
	return options.pick_random()


func pass_momentum_after(actor: Dictionary, sim_allies: Array, sim_enemies: Array) -> int:
	var current := int(actor.get("momentum", 0))
	var next_highest := _highest_other_living_momentum(actor, sim_allies, sim_enemies)
	if next_highest == -9999:
		return current
	return mini(current, next_highest - 1)


func _highest_other_living_momentum(actor: Dictionary, sim_allies: Array, sim_enemies: Array) -> int:
	var best := -9999
	for combatant in sim_allies:
		if not _is_living(combatant) or _is_same_fighter(combatant, actor):
			continue
		best = maxi(best, int(combatant.get("momentum", 0)))
	for combatant in sim_enemies:
		if not _is_living(combatant) or _is_same_fighter(combatant, actor):
			continue
		best = maxi(best, int(combatant.get("momentum", 0)))
	return best


func _is_same_fighter(left: Dictionary, right: Dictionary) -> bool:
	return str(left.get("side", "")) == str(right.get("side", "")) \
		and int(left.get("slot", -1)) == int(right.get("slot", -2))


func _apply_pass(actor: Dictionary) -> void:
	var before := int(actor.get("momentum", 0))
	actor["momentum"] = pass_momentum_after(actor, allies, enemies)
	_add_log("%s passes (Mom %d -> %d)" % [
		str(actor.get("name", "Fighter")),
		before,
		int(actor["momentum"]),
	])


func _preview_pass() -> void:
	_set_preview_text(format_pass_preview(preview_player_pass()))


func preview_player_pass() -> Dictionary:
	var actor := _active_combatant() if player_turn or active_side == "player" else player
	if not _is_living(actor):
		actor = player
	var sim_allies := _clone_side(allies)
	var sim_enemies := _clone_side(enemies)
	var sim_actor := _find_clone(sim_allies, actor)
	var before := int(sim_actor.get("momentum", 0))
	sim_actor["momentum"] = pass_momentum_after(sim_actor, sim_allies, sim_enemies)
	var after := int(sim_actor["momentum"])
	var round_reset := _refresh_round_for_sides(sim_allies, sim_enemies)
	var preview := {
		"momentum_before": before,
		"momentum_after": after,
		"round_reset": round_reset,
		"next_action": _preview_next_action(sim_allies, sim_enemies, sim_actor, round_reset, false),
	}
	preview["summary"] = format_pass_preview(preview)
	return preview


func format_pass_preview(preview: Dictionary) -> String:
	return "Pass: Mom %d -> %d  ·  %s" % [
		int(preview.get("momentum_before", 0)),
		int(preview.get("momentum_after", 0)),
		str(preview.get("next_action", "")),
	]


func enemy_ability_options(actor: Dictionary) -> Array[AbilityDefinition]:
	var save_ability := _enemy_save_ability(actor)
	if save_ability != null:
		return [save_ability]
	var options: Array[AbilityDefinition] = []
	for ability in actor["abilities"]:
		if ability.category == AbilityDefinition.Category.OFFENSIVE:
			options.append(ability)
	if int(actor["health"]) < 45:
		for ability in actor["abilities"]:
			if ability.category == AbilityDefinition.Category.DEFENSIVE:
				if not _enemy_can_use_support_ability(actor, ability):
					continue
				options.append(ability)
	if options.is_empty():
		for ability in actor["abilities"]:
			if not _enemy_can_use_support_ability(actor, ability):
				continue
			options.append(ability)
	else:
		var filtered: Array[AbilityDefinition] = []
		for ability in options:
			if not _enemy_can_use_support_ability(actor, ability):
				continue
			filtered.append(ability)
		options = filtered
	return options


func _cast_spell(
	user: Dictionary,
	target_is_enemy: bool,
	ability: AbilityDefinition,
	target_slot: int = -1
) -> void:
	var cast_momentum: int = user["momentum"]
	user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	var resolved_slot := target_slot
	if resolved_slot < 0:
		resolved_slot = selected_enemy_slot if target_is_enemy else selected_ally_slot
	user["pending_spells"].append({
		"ability": ability,
		"target_is_enemy": target_is_enemy,
		"target_slot": resolved_slot,
		"momentum_at_cast": cast_momentum,
	})
	var cast_target := _resolve_spell_target({
		"target_is_enemy": target_is_enemy,
		"target_slot": resolved_slot,
	})
	_add_log(user["name"] + " begins casting " + ability.ability_name
		+ " at " + str(cast_target.get("name", "the target"))
		+ " (" + str(cast_momentum) + " Momentum).")
	_update_combatant_cards()


func _resolve_pending_spell(user: Dictionary) -> bool:
	if user["pending_spells"].is_empty():
		return false
	var pending: Dictionary = user["pending_spells"].pop_front()
	var target := _resolve_spell_target(pending)
	_add_log(user["name"] + " unleashes " + pending["ability"].ability_name + "!")
	_execute_ability(
		user,
		target,
		pending["ability"],
		pending["momentum_at_cast"],
		false
	)
	return true


func _resolve_spell_target(pending: Dictionary) -> Dictionary:
	var target_is_enemy := bool(pending.get("target_is_enemy", true))
	var side_list: Array = enemies if target_is_enemy else allies
	var slot := int(pending.get("target_slot", 0))
	if slot >= 0 and slot < side_list.size() and _is_living(side_list[slot]):
		return side_list[slot]
	var fallback_slot := _first_living_slot(side_list)
	if fallback_slot >= 0 and fallback_slot < side_list.size():
		return side_list[fallback_slot]
	return enemy if target_is_enemy else player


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
		var intended_target := target
		target = _redirect_cover(target)
		if not _is_same_fighter(intended_target, target):
			_add_log(str(target.get("name", "A defender")) + " covers "
				+ str(intended_target.get("name", "an ally")) + " and takes the hit.")
			_clear_cover_on(intended_target)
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
			var hit_outcome := _apply_damage(target, damage, user)
			_play_hit_feedback(
				target,
				hit,
				overwhelming,
				damage,
				health_before - int(target["health"]),
				wards_before > 0
			)
			if bool(hit_outcome.get("warded", false)):
				_play_ward_drain_feedback(user)
			_add_log(user["name"] + " hits " + str(target.get("name", "the target"))
				+ " with " + ability.ability_name + " for " + str(damage) + " damage.")
			if pay_momentum and ability.momentum_cost_per_hit:
				user["momentum"] = int(user["momentum"]) - ability.momentum_cost

	if ability.shield_amount > 0:
		target["shield"] = int(target["shield"]) + ability.shield_amount
		if target == user or str(target.get("name", "")) == str(user.get("name", "")):
			_add_log(user["name"] + " gains " + str(ability.shield_amount) + " Shield.")
		else:
			_add_log(user["name"] + " shields " + str(target["name"]) + " for "
				+ str(ability.shield_amount) + " Shield.")
	if ability.grit_amount > 0:
		var before_bonus := _round_grit_bonus(target)
		_apply_grit_bonus(target, ability.grit_amount)
		var raised := _round_grit_bonus(target) > before_bonus
		if target == user or str(target.get("name", "")) == str(user.get("name", "")):
			if raised:
				_add_log(user["name"] + " braces with Grit +" + str(_round_grit_bonus(target)) + ".")
			else:
				_add_log(user["name"] + " braces with Grit +" + str(ability.grit_amount)
					+ " (no change).")
		elif raised:
			_add_log(user["name"] + " braces " + str(target["name"]) + " with Grit +"
				+ str(_round_grit_bonus(target)) + ".")
		else:
			_add_log(user["name"] + " braces " + str(target["name"]) + " with Grit +"
				+ str(ability.grit_amount) + " (no change).")
	var ward_blocked := false
	if ability.ward_amount > 0:
		_normalize_combatant_ward(target)
		if _has_ward(target):
			ward_blocked = true
			_add_log(str(target.get("name", "The target")) + " is already warded.")
		else:
			target["wards"] = 1
			if target == user or str(target.get("name", "")) == str(user.get("name", "")):
				_add_log(user["name"] + " prepares a Ward.")
			else:
				_add_log(user["name"] + " wards " + str(target["name"]) + ".")
	var cover_blocked := false
	if ability.cover_amount > 0:
		if _is_same_fighter(user, target) or not _is_living(target):
			cover_blocked = true
			_add_log(user["name"] + " needs another ally to Cover.")
		else:
			_apply_cover(user, target)
			_add_log(user["name"] + " covers " + str(target["name"]) + ".")

	if pay_momentum and not ability.momentum_cost_per_hit and not ward_blocked and not cover_blocked:
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	_expire_stale_covers()
	_ensure_valid_targets()
	_update_combatant_cards()


func _is_overwhelming(user: Dictionary, target: Dictionary, momentum_value: int) -> bool:
	return momentum_value + int(user["skill"]) \
		>= int(target["momentum"]) + int(target["skill"]) + effective_grit(target)


func overwhelm_threshold(attacker: Dictionary, defender: Dictionary) -> int:
	return int(defender["momentum"]) + int(defender["skill"]) + effective_grit(defender) \
		- int(attacker["skill"])


func effective_grit(combatant: Dictionary) -> int:
	_normalize_combatant_grit(combatant)
	return _base_grit(combatant) + _round_grit_bonus(combatant)


func _apply_damage(target: Dictionary, incoming_damage: int, attacker: Dictionary = {}) -> Dictionary:
	var outcome := {
		"warded": false,
		"shield_absorbed": 0,
		"shield_regen": 0,
		"hp_lost": 0,
		"attacker_drain": 0,
	}
	_normalize_combatant_ward(target)
	if _has_ward(target):
		target["wards"] = 0
		outcome["warded"] = true
		_add_log(target["name"] + "'s Ward cancels a hit.")
		if not attacker.is_empty():
			var before := int(attacker.get("momentum", 0))
			attacker["momentum"] = before - WARD_ATTACKER_MOMENTUM_DRAIN
			outcome["attacker_drain"] = WARD_ATTACKER_MOMENTUM_DRAIN
			_add_log("%s loses %d Momentum to the Ward." % [
				str(attacker.get("name", "The attacker")),
				WARD_ATTACKER_MOMENTUM_DRAIN,
			])
		return outcome

	var damage := incoming_damage
	var health_before := int(target["health"])
	if int(target["shield"]) > 0:
		var shield_before := int(target["shield"])
		var absorbed := mini(shield_before, damage)
		target["shield"] = shield_before - absorbed
		damage -= absorbed
		outcome["shield_absorbed"] = absorbed
		# Recover after each damaging hit that leaves the Shield standing.
		# Multi-hit moves apply this after every surviving hit, never above
		# the Shield value from before that hit.
		if absorbed > 0 and int(target["shield"]) > 0:
			var regenerated := mini(shield_before, int(target["shield"]) + SHIELD_REGEN_AFTER_HIT)
			outcome["shield_regen"] = regenerated - int(target["shield"])
			target["shield"] = regenerated
			if int(outcome["shield_regen"]) > 0:
				_add_log("%s's Shield recovers %d (%d left)." % [
					str(target.get("name", "The defender")),
					int(outcome["shield_regen"]),
					int(target["shield"]),
				])
	target["health"] = maxi(0, int(target["health"]) - damage)
	outcome["hp_lost"] = health_before - int(target["health"])
	return outcome


func _finish_action() -> void:
	if _refresh_round_for_sides(allies, enemies):
		_add_log("New round: Momentum restored.")
	_expire_stale_covers()
	_ensure_valid_targets()
	_update_combatant_cards()


func _refresh_round_if_needed(sim_player: Dictionary, sim_enemy: Dictionary) -> bool:
	return _refresh_round_for_sides([sim_player], [sim_enemy])


func _refresh_round_for_sides(sim_allies: Array, sim_enemies: Array) -> bool:
	if _living_count(sim_allies) <= 0 or _living_count(sim_enemies) <= 0:
		return false
	if not _any_living_momentum_depleted(sim_allies, sim_enemies):
		return false

	var before: Array[int] = []
	for combatant in sim_allies:
		_normalize_combatant_motive(combatant)
		before.append(int(combatant.get("momentum", 0)))
	for combatant in sim_enemies:
		_normalize_combatant_motive(combatant)
		before.append(int(combatant.get("momentum", 0)))

	var safety := 0
	while _any_living_momentum_depleted(sim_allies, sim_enemies) and safety < 64:
		for combatant in sim_allies:
			if _is_living(combatant):
				combatant["momentum"] = int(combatant["momentum"]) + int(combatant["motive"])
		for combatant in sim_enemies:
			if _is_living(combatant):
				combatant["momentum"] = int(combatant["momentum"]) + int(combatant["motive"])
		safety += 1

	for combatant in sim_allies:
		if _is_living(combatant):
			combatant["round_grit_bonus"] = 0
	for combatant in sim_enemies:
		if _is_living(combatant):
			combatant["round_grit_bonus"] = 0

	var index := 0
	for combatant in sim_allies:
		if int(combatant.get("momentum", 0)) != before[index]:
			return true
		index += 1
	for combatant in sim_enemies:
		if int(combatant.get("momentum", 0)) != before[index]:
			return true
		index += 1
	return false


func _any_living_momentum_depleted(sim_allies: Array, sim_enemies: Array) -> bool:
	for combatant in sim_allies:
		if _is_living(combatant) and int(combatant.get("momentum", 0)) <= 0:
			return true
	for combatant in sim_enemies:
		if _is_living(combatant) and int(combatant.get("momentum", 0)) <= 0:
			return true
	return false


func _check_battle_end() -> bool:
	if battle_over:
		return true
	if _living_count(enemies) <= 0:
		battle_over = true
		player_turn = false
		turn_label.text = "Victory!"
		_add_log(_side_names(enemies) + " defeated.")
		_show_categories()
		_update_combatant_cards()
		return true
	if _living_count(allies) <= 0:
		battle_over = true
		player_turn = false
		turn_label.text = "Defeat"
		if GameState.combat_test_mode:
			_add_log("The party is down. Rematch or edit the starting values.")
		else:
			_add_log("The party is down. Return to the forest to regroup.")
		_show_categories()
		_update_combatant_cards()
		return true
	return false


func _return_to_forest() -> void:
	GameState.finish_battle(_living_count(enemies) <= 0)


func _rematch_same_values() -> void:
	GameState.rematch_combat_test()


func _edit_test_values() -> void:
	GameState.return_to_combat_test()


func _update_combatant_cards() -> void:
	if ally_cards.is_empty() and enemy_cards.is_empty():
		return
	_ensure_valid_targets()
	var selected_enemy := _selected_enemy()
	var selected_ally := _selected_ally()
	for index in range(allies.size()):
		_update_one_card(
			allies[index],
			ally_cards,
			ally_health_bars,
			ally_health_labels,
			ally_status_labels,
			ally_overwhelm_labels,
			ally_name_labels,
			ally_portraits,
			ally_defense_rows,
			ally_shield_badges,
			ally_grit_badges,
			ally_ward_badges,
			ally_cover_badges,
			ally_target_badges,
			ally_cast_labels,
			ally_target_labels,
			index,
			true,
			selected_enemy
		)
	for index in range(enemies.size()):
		_update_one_card(
			enemies[index],
			enemy_cards,
			enemy_health_bars,
			enemy_health_labels,
			enemy_status_labels,
			enemy_overwhelm_labels,
			enemy_name_labels,
			enemy_portraits,
			enemy_defense_rows,
			enemy_shield_badges,
			enemy_grit_badges,
			enemy_ward_badges,
			enemy_cover_badges,
			enemy_target_badges,
			enemy_cast_labels,
			enemy_target_labels,
			index,
			false,
			selected_ally
		)
	_update_target_label()
	_refresh_ability_button_states()
	if turn_label != null and _living_count(allies) > 0 and _living_count(enemies) > 0 and not battle_over:
		if player_turn:
			var actor := _active_combatant()
			turn_label.text = str(actor.get("name", "Hero")) + "'s turn" if allies.size() > 1 else "Your turn"
		else:
			var actor := _active_combatant()
			if enemies.size() == 1:
				turn_label.text = "Enemy momentum: " + str(enemies[0]["momentum"])
			else:
				turn_label.text = str(actor.get("name", "Enemy")) + " acting"


func _update_one_card(
	combatant: Dictionary,
	cards: Array[PanelContainer],
	health_bars: Array[ProgressBar],
	health_labels: Array[Label],
	status_labels: Array[Label],
	overwhelm_labels: Array[Label],
	name_labels: Array[Label],
	portraits: Array[TextureRect],
	defense_rows: Array[HFlowContainer],
	shield_badges: Array[PanelContainer],
	grit_badges: Array[PanelContainer],
	ward_badges: Array[PanelContainer],
	cover_badges: Array[PanelContainer],
	target_badges: Array[PanelContainer],
	cast_labels: Array[Label],
	targeted_labels: Array[Label],
	index: int,
	is_player: bool,
	overwhelm_target: Dictionary
) -> void:
	if index >= cards.size():
		return
	var living := _is_living(combatant)
	health_bars[index].max_value = int(combatant["max_health"])
	health_bars[index].value = int(combatant["health"])
	health_labels[index].text = "HP: %d / %d" % [combatant["health"], combatant["max_health"]]
	if not living:
		status_labels[index].text = "KO"
	elif not _casting_marker_text(combatant).is_empty():
		status_labels[index].text = _casting_marker_text(combatant)
	elif not _targeted_marker_text(combatant).is_empty():
		status_labels[index].text = _targeted_marker_text(combatant)
	else:
		status_labels[index].text = _status_text(combatant)
	name_labels[index].text = str(combatant["name"]) + ("  KO" if not living else "")
	var is_active := living and str(combatant.get("side", "")) == active_side \
		and int(combatant.get("slot", -1)) == active_slot
	var is_selected := living and (
		(is_player and index == selected_ally_slot) or (not is_player and index == selected_enemy_slot)
	)
	cards[index].add_theme_stylebox_override(
		"panel",
		_card_style(is_player, is_active, is_selected, not living)
	)
	cards[index].modulate = Color(0.55, 0.55, 0.55, 0.9) if not living else Color.WHITE
	if portraits[index] != null:
		portraits[index].modulate = Color(0.4, 0.4, 0.4) if not living \
			else _slot_portrait_modulate(is_player, index)
	_update_defense_badges(
		combatant,
		defense_rows,
		shield_badges,
		grit_badges,
		ward_badges,
		cover_badges,
		target_badges,
		index,
		living
	)
	_update_cast_markers(combatant, cast_labels, targeted_labels, index, living)
	if not living or overwhelm_target.is_empty() or not _is_living(overwhelm_target):
		overwhelm_labels[index].text = "KO" if not living else ""
		overwhelm_labels[index].add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	else:
		_update_overwhelm_label(
			overwhelm_labels[index],
			combatant,
			_effective_defender(overwhelm_target)
		)


func _update_target_label() -> void:
	if target_label == null:
		return
	var enemy_target := _selected_enemy()
	var ally_target := _selected_ally()
	target_label.text = "Target: %s    Ally: %s    Tab/Q/E cycle" % [
		str(enemy_target.get("name", "None")),
		str(ally_target.get("name", "None")),
	]


func _update_overwhelm_label(label: Label, attacker: Dictionary, defender: Dictionary) -> void:
	if label == null:
		return
	var needed := overwhelm_threshold(attacker, defender)
	if int(attacker["momentum"]) >= needed:
		label.text = "OVERWHELM READY" if not _is_crowded_layout() else "READY"
		label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42))
	else:
		label.text = "Need %d Mom" % needed if not _is_crowded_layout() else "Need %d" % needed
		label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.74))


func _status_text(combatant: Dictionary) -> String:
	_normalize_combatant_grit(combatant)
	var grit_text := "Gr %d" % _base_grit(combatant)
	if _round_grit_bonus(combatant) > 0:
		grit_text += "+%d" % _round_grit_bonus(combatant)
	if _is_crowded_layout():
		return "Mom%d Sk%d %s Mot%d" % [
			combatant["momentum"], combatant["skill"], grit_text.replace(" ", ""), combatant["motive"]
		]
	return "Mom %d  Sk %d  %s  Mot %d" % [
		combatant["momentum"], combatant["skill"], grit_text, combatant["motive"]
	]


func _update_defense_badges(
	combatant: Dictionary,
	defense_rows: Array[HFlowContainer],
	shield_badges: Array[PanelContainer],
	grit_badges: Array[PanelContainer],
	ward_badges: Array[PanelContainer],
	cover_badges: Array[PanelContainer],
	target_badges: Array[PanelContainer],
	index: int,
	living: bool
) -> void:
	if index >= defense_rows.size():
		return
	var shield := int(combatant.get("shield", 0))
	_normalize_combatant_grit(combatant)
	var grit := _round_grit_bonus(combatant)
	_normalize_combatant_ward(combatant)
	_normalize_combatant_cover(combatant)
	var wards := 1 if _has_ward(combatant) else 0
	var covered := living and _is_covered(combatant)
	_set_defense_badge(shield_badges[index], "shield", shield, living and shield > 0)
	_set_defense_badge(grit_badges[index], "grit", grit, living and grit > 0)
	_set_defense_badge(ward_badges[index], "ward", wards, living and wards > 0)
	if index < cover_badges.size():
		_set_defense_badge(cover_badges[index], "cover", 1 if covered else 0, covered)
		if covered:
			var coverer := _coverer_of(combatant)
			var cover_label := cover_badges[index].get_node_or_null("Value") as Label
			if cover_label != null:
				cover_label.text = _cover_badge_label(coverer)
			cover_badges[index].tooltip_text = _cover_badge_tooltip(coverer)
	if index < target_badges.size():
		var targeted_text := _targeted_marker_text(combatant) if living else ""
		var show_target_badge := living and not targeted_text.is_empty() \
			and not _casting_marker_text(combatant).is_empty()
		_set_defense_badge(target_badges[index], "targeted", 1 if show_target_badge else 0, show_target_badge)
		if show_target_badge:
			var target_label := target_badges[index].get_node_or_null("Value") as Label
			if target_label != null:
				target_label.text = "Targeted"
			target_badges[index].tooltip_text = targeted_text
	defense_rows[index].visible = true
	defense_rows[index].modulate = Color.WHITE if living else Color(0.7, 0.7, 0.7)


func _set_defense_badge(badge: PanelContainer, kind: String, value: int, shown: bool) -> void:
	if badge == null:
		return
	badge.visible = shown
	badge.set_meta("defense_kind", kind)
	badge.set_meta("defense_value", value if shown else 0)
	var label := badge.get_node_or_null("Value") as Label
	if label != null:
		label.text = _defense_badge_label(kind, value)
	badge.tooltip_text = _defense_badge_tooltip(kind, value)


func _defense_badge_label(kind: String, value: int) -> String:
	match kind:
		"shield":
			return ("Sh %d" if _is_crowded_layout() else "Shield %d") % value
		"grit":
			return "Grit %d" % value
		"ward":
			return "Ward"
		"cover":
			return "Covered"
		"targeted":
			return "Targeted"
		_:
			return str(value)


func _defense_badge_tooltip(kind: String, value: int) -> String:
	match kind:
		"shield":
			return "Shield absorbs incoming damage before Health and recovers 1 after a surviving hit. Remaining: %d." % value
		"grit":
			return "Round Grit bonus +%d. Effective Grit is base Grit plus this bonus until New Round." % value
		"ward":
			return "Ward blocks the next hit, drains %d Momentum from the attacker, then breaks." % WARD_ATTACKER_MOMENTUM_DRAIN
		"cover":
			return "The next single-target attack aimed here is redirected to the covering ally."
		"targeted":
			return "A delayed spell is aimed at this fighter."
		_:
			return ""


func defense_badge(side_name: String, slot: int, kind: String) -> PanelContainer:
	var badges: Array[PanelContainer] = []
	match kind:
		"shield":
			badges = ally_shield_badges if side_name == "player" else enemy_shield_badges
		"grit":
			badges = ally_grit_badges if side_name == "player" else enemy_grit_badges
		"ward":
			badges = ally_ward_badges if side_name == "player" else enemy_ward_badges
		"cover":
			badges = ally_cover_badges if side_name == "player" else enemy_cover_badges
	if slot < 0 or slot >= badges.size():
		return null
	return badges[slot]


func _preview_ability(ability: AbilityDefinition) -> void:
	_set_preview_text(format_ability_preview(preview_player_ability(ability)))


func preview_player_ability(ability: AbilityDefinition) -> Dictionary:
	var actor := _active_combatant() if player_turn or active_side == "player" else player
	if not _is_living(actor):
		actor = player
	var sim_allies := _clone_side(allies)
	var sim_enemies := _clone_side(enemies)
	var sim_actor := _find_clone(sim_allies, actor)
	var preview_target := _preview_target_for(ability, sim_actor, sim_allies, sim_enemies)
	_normalize_combatant_ward(preview_target)
	var intended_target := preview_target
	# Immediate attacks redirect Cover now. Delayed spells keep the original
	# target until resolve, because Cover can expire on the coverer's next turn.
	if ability.damage > 0 and ability.delivery != AbilityDefinition.Delivery.DELAYED:
		preview_target = _redirect_cover_in_sides(preview_target, sim_allies, sim_enemies)
	var preview := {
		"ability_name": ability.ability_name,
		"damage_total": 0,
		"hp_lost": 0,
		"overwhelming_hits": 0,
		"normal_hits": 0,
		"warded_hits": 0,
		"hit_damages": [],
		"hit_results": [],
		"shield_absorbed": 0,
		"shield_regen": 0,
		"grit_reduced": 0,
		"damage_after_defenses": 0,
		"attacker_drain": 0,
		"cast_only": false,
		"cast_momentum": int(sim_actor["momentum"]),
		"player_momentum_before": int(sim_actor["momentum"]),
		"enemy_momentum_before": int(preview_target.get("momentum", 0)),
		"effect_text": "",
		"target_name": str(intended_target.get("name", "")),
		"redirected_to": "",
		"intended_target_name": str(intended_target.get("name", "")),
	}
	if not _is_same_fighter(intended_target, preview_target):
		preview["redirected_to"] = str(preview_target.get("name", ""))
		preview["target_name"] = str(preview_target.get("name", ""))

	var previous_log := combat_log_enabled
	var previous_feedback := hit_feedback_enabled
	combat_log_enabled = false
	hit_feedback_enabled = false
	var round_reset := false
	if ability.ward_amount > 0 and _has_ward(preview_target):
		preview["effect_text"] = "Already warded"
		preview["already_warded"] = true
	elif ability.cover_amount > 0 and (_is_same_fighter(sim_actor, preview_target) or not _has_other_living_ally(sim_actor, sim_allies)):
		preview["effect_text"] = "Pick another ally"
		preview["cover_blocked"] = true
	elif ability.delivery == AbilityDefinition.Delivery.DELAYED:
		preview["cast_only"] = true
		preview["cast_momentum"] = int(sim_actor["momentum"])
		sim_actor["momentum"] = int(sim_actor["momentum"]) - ability.momentum_cost
		sim_actor["pending_spells"].append({
			"ability": ability,
			"target_is_enemy": ability.category == AbilityDefinition.Category.OFFENSIVE,
			"target_slot": int(intended_target.get("slot", 0)),
			"momentum_at_cast": preview["cast_momentum"],
		})
		round_reset = _refresh_round_for_sides(sim_allies, sim_enemies)
		# Resolve damage is preview-only. The live board stays at post-cast state
		# because the spell does not hit until the caster's next turn.
		var resolve_live_target := intended_target
		if ability.damage > 0:
			var covered_resolve := _redirect_cover_in_sides(intended_target, sim_allies, sim_enemies)
			if not _is_same_fighter(intended_target, covered_resolve) \
					and _cover_still_active_at_spell_resolve(sim_actor, covered_resolve):
				resolve_live_target = covered_resolve
				preview["redirected_to"] = str(covered_resolve.get("name", ""))
				preview["target_name"] = str(covered_resolve.get("name", ""))
				preview_target = covered_resolve
		var resolve_target := _clone_combatant(resolve_live_target)
		var momentum_after_cast := int(sim_actor["momentum"])
		_accumulate_hit_preview(preview, sim_actor, resolve_target, ability, int(preview["cast_momentum"]))
		# Cast previews keep post-cast Momentum. Ward drain happens when the spell resolves.
		sim_actor["momentum"] = momentum_after_cast
		preview["attacker_drain"] = int(preview.get("attacker_drain", 0))
	else:
		_simulate_execute_ability(sim_actor, preview_target, ability, preview, sim_allies, sim_enemies)
		round_reset = _refresh_round_for_sides(sim_allies, sim_enemies)
	combat_log_enabled = previous_log
	hit_feedback_enabled = previous_feedback

	preview["player_momentum_after"] = int(sim_actor["momentum"])
	preview["enemy_momentum_after"] = int(preview_target.get("momentum", 0))
	preview["round_reset"] = round_reset
	preview["next_action"] = _preview_next_action(sim_allies, sim_enemies, sim_actor, round_reset, bool(preview["cast_only"]))
	preview["summary"] = format_ability_preview(preview)
	return preview


func _preview_target_for(
	ability: AbilityDefinition,
	sim_actor: Dictionary,
	sim_allies: Array,
	sim_enemies: Array
) -> Dictionary:
	if ability.category == AbilityDefinition.Category.OFFENSIVE:
		var slot := selected_enemy_slot
		if slot < 0 or slot >= sim_enemies.size() or not _is_living(sim_enemies[slot]):
			slot = _first_living_slot(sim_enemies)
		return sim_enemies[slot]
	var ally_slot := selected_ally_slot
	if ally_slot < 0 or ally_slot >= sim_allies.size() or not _is_living(sim_allies[ally_slot]):
		ally_slot = int(sim_actor.get("slot", 0))
	return sim_allies[ally_slot]


func _preview_next_action(
	sim_allies: Array,
	sim_enemies: Array,
	sim_actor: Dictionary,
	round_reset: bool,
	cast_only: bool
) -> String:
	if _living_count(sim_enemies) <= 0:
		return "Victory"
	if _living_count(sim_allies) <= 0:
		return "Defeat"
	var next_actor := select_next_actor(sim_allies, sim_enemies)
	var actor_still_next := str(next_actor.get("side", "")) == str(sim_actor.get("side", "")) \
		and int(next_actor.get("slot", -1)) == int(sim_actor.get("slot", -2))
	if cast_only and actor_still_next:
		return "Spell resolves"
	if round_reset:
		return "New Round (+Motive)"
	if actor_still_next:
		return "Act again"
	if str(next_actor.get("side", "")) == "enemy":
		if allies.size() == 1 and enemies.size() == 1:
			return "Enemy acts"
		return str(next_actor.get("name", "Enemy")) + " acts"
	return str(next_actor.get("name", "Ally")) + " acts"


func format_ability_preview(preview: Dictionary) -> String:
	var parts: Array[String] = [str(preview["ability_name"])]
	if not str(preview.get("redirected_to", "")).is_empty():
		parts.append("Cover redirects to " + str(preview["redirected_to"]))
	elif not str(preview.get("target_name", "")).is_empty() and (allies.size() > 1 or enemies.size() > 1):
		parts.append("vs " + str(preview["target_name"]))
	if bool(preview.get("cast_only", false)):
		parts.append("Cast now")
		if int(preview.get("damage_total", 0)) > 0 or int(preview.get("overwhelming_hits", 0)) > 0:
			parts.append(_damage_preview_text(preview) + " on resolve")
		parts.append("resolves at %d Mom" % int(preview["cast_momentum"]))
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
	var hit_results: Array = preview.get("hit_results", [])
	var damage_text := ""
	var incoming_text := _join_preview_values(hit_damages) if hit_damages.size() > 1 \
		else str(preview["damage_total"])
	var after_total := int(preview.get("damage_after_defenses", preview.get("hp_lost", 0)))
	var all_warded := hit_damages.size() > 0 \
		and int(preview.get("warded_hits", 0)) == hit_damages.size()
	if all_warded:
		damage_text = "Blocked by WARD"
		if int(preview.get("attacker_drain", 0)) > 0:
			damage_text += " · attacker -%d Mom" % int(preview["attacker_drain"])
	elif _preview_used_defenses(preview):
		var after_text := incoming_text
		if hit_results.size() > 1:
			var after_bits: PackedStringArray = []
			for result in hit_results:
				after_bits.append(str(int(result.get("remaining", 0))))
			after_text = "+".join(after_bits)
		else:
			after_text = str(after_total)
		damage_text = incoming_text + " dmg -> " + after_text + " after " + _preview_defense_reason(preview)
	else:
		damage_text = incoming_text + " dmg"
	if not all_warded and int(preview.get("hp_lost", 0)) != after_total:
		damage_text += " (%d HP)" % int(preview["hp_lost"])
	var overwhelming_hits := int(preview.get("overwhelming_hits", 0))
	var total_hits := hit_damages.size()
	if overwhelming_hits > 0 and overwhelming_hits == total_hits:
		damage_text += "  OVERWHELM (2×)"
	elif overwhelming_hits > 0:
		damage_text += "  OVERWHELM on %d/%d hits" % [overwhelming_hits, total_hits]
	if int(preview.get("warded_hits", 0)) > 0 and not all_warded:
		damage_text += "  WARD blocks %d" % int(preview["warded_hits"])
		if int(preview.get("attacker_drain", 0)) > 0:
			damage_text += " · attacker -%d Mom" % int(preview["attacker_drain"])
	if int(preview.get("shield_regen", 0)) > 0:
		damage_text += "  Shield +%d" % int(preview["shield_regen"])
	return damage_text


func _join_preview_values(values: Array) -> String:
	var bits: PackedStringArray = []
	for value in values:
		bits.append(str(value))
	return "+".join(bits)


func _preview_used_defenses(preview: Dictionary) -> bool:
	return int(preview.get("warded_hits", 0)) > 0 \
		or int(preview.get("shield_absorbed", 0)) > 0 \
		or int(preview.get("grit_reduced", 0)) > 0


func _preview_defense_reason(preview: Dictionary) -> String:
	var reasons: PackedStringArray = []
	if int(preview.get("warded_hits", 0)) > 0:
		reasons.append("WARD")
	if int(preview.get("shield_absorbed", 0)) > 0:
		reasons.append("Shield")
	if int(preview.get("grit_reduced", 0)) > 0:
		reasons.append("Grit")
	return "+".join(reasons)


func _simulate_execute_ability(
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	preview: Dictionary,
	sim_allies: Array = [],
	sim_enemies: Array = []
) -> void:
	if ability.momentum_bonus > 0:
		user["momentum"] = int(user["momentum"]) + ability.momentum_bonus

	if ability.damage > 0:
		_accumulate_hit_preview(preview, user, target, ability, -1, true)
	else:
		var effects: Array[String] = []
		if ability.shield_amount > 0:
			target["shield"] = int(target["shield"]) + ability.shield_amount
			effects.append("+%d Shield" % ability.shield_amount)
		if ability.grit_amount > 0:
			var before_bonus := _round_grit_bonus(target)
			_apply_grit_bonus(target, ability.grit_amount)
			if int(ability.grit_amount) > before_bonus:
				effects.append("Grit +%d" % ability.grit_amount)
			else:
				effects.append("Grit +%d (no change)" % ability.grit_amount)
		if ability.ward_amount > 0:
			_normalize_combatant_ward(target)
			if _has_ward(target):
				preview["effect_text"] = "Already warded"
				preview["already_warded"] = true
				return
			target["wards"] = 1
			effects.append("Ward")
		if ability.cover_amount > 0:
			if _is_same_fighter(user, target):
				preview["effect_text"] = "Pick another ally"
				preview["cover_blocked"] = true
				return
			_apply_cover_in_sides(user, target, sim_allies, sim_enemies)
			effects.append("Cover " + str(target.get("name", "ally")))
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
		var shield_before := int(target["shield"])
		var health_before := int(target["health"])
		var hit_outcome := _apply_damage(target, damage, user)
		var hp_lost := health_before - int(target["health"])
		preview["hp_lost"] = int(preview["hp_lost"]) + hp_lost
		var hit_result := {
			"incoming": damage,
			"warded": bool(hit_outcome.get("warded", false)),
			"shield_absorbed": int(hit_outcome.get("shield_absorbed", 0)),
			"shield_regen": int(hit_outcome.get("shield_regen", 0)),
			"grit_reduced": 0,
			"remaining": 0 if bool(hit_outcome.get("warded", false)) else maxi(0, damage - int(hit_outcome.get("shield_absorbed", 0))),
			"hp_lost": hp_lost,
		}
		preview["hit_results"].append(hit_result)
		preview["shield_absorbed"] = int(preview["shield_absorbed"]) + int(hit_result["shield_absorbed"])
		preview["shield_regen"] = int(preview.get("shield_regen", 0)) + int(hit_result["shield_regen"])
		preview["damage_after_defenses"] = int(preview["damage_after_defenses"]) + int(hit_result["remaining"])
		if wards_before > 0 or bool(hit_outcome.get("warded", false)):
			preview["warded_hits"] = int(preview["warded_hits"]) + 1
			preview["attacker_drain"] = int(preview.get("attacker_drain", 0)) + int(hit_outcome.get("attacker_drain", 0))
		if pay_momentum and ability.momentum_cost_per_hit:
			user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	if pay_momentum and not ability.momentum_cost_per_hit:
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost


func _hit_defense_result(
	incoming_damage: int,
	wards_before: int,
	shield_before: int,
	grit_before: int,
	shield_after: int,
	hp_lost: int
) -> Dictionary:
	var result := {
		"incoming": incoming_damage,
		"warded": wards_before > 0,
		"shield_absorbed": 0,
		"grit_reduced": 0,
		"remaining": 0,
		"hp_lost": hp_lost,
	}
	if wards_before > 0:
		return result
	var absorbed := maxi(0, shield_before - shield_after)
	var after_shield := incoming_damage - absorbed
	var remaining := after_shield
	var grit_cut := 0
	if after_shield > 0 and grit_before > 0:
		remaining = maxi(1, after_shield - grit_before)
		grit_cut = after_shield - remaining
	result["shield_absorbed"] = absorbed
	result["grit_reduced"] = grit_cut
	result["remaining"] = remaining
	return result


func _update_cast_markers(
	combatant: Dictionary,
	cast_labels: Array[Label],
	targeted_labels: Array[Label],
	index: int,
	living: bool
) -> void:
	if index < cast_labels.size() and cast_labels[index] != null:
		var cast_text := _casting_marker_text(combatant) if living else ""
		cast_labels[index].text = cast_text
		cast_labels[index].visible = false
	if index < targeted_labels.size() and targeted_labels[index] != null:
		var targeted_text := _targeted_marker_text(combatant) if living else ""
		targeted_labels[index].text = targeted_text
		# If the fighter is also casting, keep the targeted warning on the status line's neighbor via clip-safe badge text.
		targeted_labels[index].visible = false


func _casting_marker_text(combatant: Dictionary) -> String:
	var pending_spells: Array = combatant.get("pending_spells", [])
	if pending_spells.is_empty():
		return ""
	var pending: Dictionary = pending_spells[0]
	var ability: AbilityDefinition = pending.get("ability")
	var spell_name := ability.ability_name if ability != null else "Spell"
	var target := _resolve_spell_target(pending)
	return "Casting %s -> %s" % [spell_name, str(target.get("name", "target"))]


func _targeted_marker_text(combatant: Dictionary) -> String:
	for caster in allies + enemies:
		if not _is_living(caster):
			continue
		for pending in caster.get("pending_spells", []):
			var target := _resolve_spell_target(pending)
			if _is_same_fighter(target, combatant):
				var ability: AbilityDefinition = pending.get("ability")
				var spell_name := ability.ability_name if ability != null else "Spell"
				return "Targeted by %s" % spell_name
	return ""


func _cover_badge_label(coverer: Dictionary) -> String:
	var coverer_name := str(coverer.get("name", "ally"))
	if _is_crowded_layout():
		return "Covered"
	return "Covered by %s" % coverer_name


func _cover_badge_tooltip(coverer: Dictionary) -> String:
	return "Covered by %s. The next single-target attack aimed here is redirected to them." % str(coverer.get("name", "an ally"))


func _normalize_combatant_cover(combatant: Dictionary) -> void:
	if not combatant.has("covered_by_side"):
		combatant["covered_by_side"] = ""
	if not combatant.has("covered_by_slot"):
		combatant["covered_by_slot"] = -1
	if str(combatant.get("covered_by_side", "")).is_empty():
		combatant["covered_by_slot"] = -1


func _is_covered(combatant: Dictionary) -> bool:
	_normalize_combatant_cover(combatant)
	return not str(combatant.get("covered_by_side", "")).is_empty() \
		and int(combatant.get("covered_by_slot", -1)) >= 0


func _side_fighters(side_name: String) -> Array:
	return allies if side_name == "player" else enemies


func _fighter_on_side(side_name: String, slot: int) -> Dictionary:
	var side_list := _side_fighters(side_name)
	if slot < 0 or slot >= side_list.size():
		return {}
	return side_list[slot]


func _coverer_of(combatant: Dictionary) -> Dictionary:
	if not _is_covered(combatant):
		return {}
	return _fighter_on_side(str(combatant.get("covered_by_side", "")), int(combatant.get("covered_by_slot", -1)))


func _effective_defender(target: Dictionary) -> Dictionary:
	return _redirect_cover(target)


func _redirect_cover(target: Dictionary) -> Dictionary:
	return _redirect_cover_in_sides(target, allies, enemies)


func _cover_still_active_at_spell_resolve(caster: Dictionary, coverer: Dictionary) -> bool:
	if not _is_living(caster) or not _is_living(coverer):
		return false
	# Cover ends at the start of the coverer's next turn. If that turn comes
	# before the caster resolves, the spell hits the original target.
	return not _is_better_actor(coverer, caster)


func _redirect_cover_in_sides(target: Dictionary, sim_allies: Array, sim_enemies: Array) -> Dictionary:
	if target.is_empty() or not _is_covered(target):
		return target
	var cover_side := str(target.get("covered_by_side", ""))
	var cover_slot := int(target.get("covered_by_slot", -1))
	var side_list: Array = sim_allies if cover_side == "player" else sim_enemies
	if cover_slot < 0 or cover_slot >= side_list.size():
		return target
	var coverer: Dictionary = side_list[cover_slot]
	if not _is_living(coverer) or _is_same_fighter(coverer, target):
		return target
	return coverer


func _clear_cover_on(combatant: Dictionary) -> void:
	combatant["covered_by_side"] = ""
	combatant["covered_by_slot"] = -1


func _clear_covers_provided_by(coverer: Dictionary) -> void:
	var cover_side := str(coverer.get("side", ""))
	var cover_slot := int(coverer.get("slot", -1))
	for combatant in allies + enemies:
		if str(combatant.get("covered_by_side", "")) == cover_side \
				and int(combatant.get("covered_by_slot", -1)) == cover_slot:
			_clear_cover_on(combatant)


func _apply_cover(coverer: Dictionary, ally: Dictionary) -> void:
	_apply_cover_in_sides(coverer, ally, allies, enemies)


func _apply_cover_in_sides(coverer: Dictionary, ally: Dictionary, sim_allies: Array, sim_enemies: Array) -> void:
	_clear_covers_provided_by_in_sides(coverer, sim_allies, sim_enemies)
	_clear_cover_on(ally)
	ally["covered_by_side"] = str(coverer.get("side", ""))
	ally["covered_by_slot"] = int(coverer.get("slot", -1))


func _clear_covers_provided_by_in_sides(coverer: Dictionary, sim_allies: Array, sim_enemies: Array) -> void:
	var cover_side := str(coverer.get("side", ""))
	var cover_slot := int(coverer.get("slot", -1))
	for combatant in sim_allies + sim_enemies:
		if str(combatant.get("covered_by_side", "")) == cover_side \
				and int(combatant.get("covered_by_slot", -1)) == cover_slot:
			_clear_cover_on(combatant)


func _expire_covers_for_actor(actor: Dictionary) -> void:
	_clear_covers_provided_by(actor)


func _expire_stale_covers() -> void:
	for combatant in allies + enemies:
		if not _is_covered(combatant):
			continue
		var coverer := _coverer_of(combatant)
		if coverer.is_empty() or not _is_living(coverer) or not _is_living(combatant):
			_clear_cover_on(combatant)


func _has_other_living_ally(actor: Dictionary, side_list: Array) -> bool:
	for combatant in side_list:
		if _is_living(combatant) and not _is_same_fighter(combatant, actor):
			return true
	return false


func _cover_needs_ally_for(ability: AbilityDefinition) -> bool:
	if ability == null or ability.cover_amount <= 0:
		return false
	var actor := _active_combatant()
	var target := _target_for_ability(actor, ability)
	return _is_same_fighter(actor, target) or not _has_other_living_ally(actor, allies if str(actor.get("side", "")) == "player" else enemies)


func _allies_of(actor: Dictionary) -> Array:
	return allies if str(actor.get("side", "player")) == "player" else enemies


func _threatened_allies(actor: Dictionary) -> Array:
	var threatened: Array = []
	var seen: Dictionary = {}
	for caster in allies + enemies:
		if not _is_living(caster):
			continue
		if str(caster.get("side", "")) == str(actor.get("side", "")):
			continue
		for pending in caster.get("pending_spells", []):
			var target := _resolve_spell_target(pending)
			if str(target.get("side", "")) != str(actor.get("side", "")):
				continue
			if not _is_living(target):
				continue
			var key := "%s_%d" % [str(target.get("side", "")), int(target.get("slot", 0))]
			if seen.has(key):
				continue
			seen[key] = true
			threatened.append(target)
	return threatened


func _choose_enemy_support_target(user: Dictionary, ability: AbilityDefinition) -> Dictionary:
	var threatened := _threatened_allies(user)
	if ability.ward_amount > 0:
		for ally in threatened:
			if not _has_ward(ally):
				return ally
		return user
	if ability.cover_amount > 0:
		for ally in threatened:
			if not _is_same_fighter(ally, user):
				return ally
		var best: Dictionary = {}
		for ally in _allies_of(user):
			if not _is_living(ally) or _is_same_fighter(ally, user):
				continue
			if best.is_empty() or int(ally["health"]) < int(best["health"]):
				best = ally
		return best if not best.is_empty() else user
	if ability.shield_amount > 0:
		for ally in threatened:
			return ally
		return user
	return user


func _enemy_can_use_support_ability(actor: Dictionary, ability: AbilityDefinition) -> bool:
	if int(actor.get("momentum", 0)) < int(ability.momentum_cost) and ability.category != AbilityDefinition.Category.OFFENSIVE:
		return false
	if ability.ward_amount > 0:
		var target := _choose_enemy_support_target(actor, ability)
		return not _has_ward(target)
	if ability.cover_amount > 0:
		var cover_target := _choose_enemy_support_target(actor, ability)
		return not cover_target.is_empty() and not _is_same_fighter(actor, cover_target)
	if ability.grit_amount > 0:
		var grit_target := _choose_enemy_support_target(actor, ability)
		return int(ability.grit_amount) > _round_grit_bonus(grit_target)
	return true


func _enemy_save_ability(actor: Dictionary) -> AbilityDefinition:
	var threatened := _threatened_allies(actor)
	if threatened.is_empty():
		return null
	for ability in actor["abilities"]:
		if ability.ward_amount > 0 and int(actor.get("momentum", 0)) >= ability.momentum_cost:
			var ward_target := _choose_enemy_support_target(actor, ability)
			if not _has_ward(ward_target):
				return ability
	for ability in actor["abilities"]:
		if ability.cover_amount > 0 and int(actor.get("momentum", 0)) >= ability.momentum_cost:
			var cover_target := _choose_enemy_support_target(actor, ability)
			if not cover_target.is_empty() and not _is_same_fighter(actor, cover_target):
				return ability
	return null


func _play_ward_drain_feedback(attacker: Dictionary) -> void:
	if attacker.is_empty():
		return
	var event := {
		"target_side": str(attacker.get("side", "")),
		"target_slot": int(attacker.get("slot", 0)),
		"text": "-%d" % WARD_ATTACKER_MOMENTUM_DRAIN,
		"overwhelming": false,
		"hit_index": 0,
		"incoming_damage": 0,
		"hp_lost": 0,
		"warded": true,
		"flash": "regular",
		"ward_drain": true,
	}
	hit_feedback_events.append(event)
	if not hit_feedback_enabled or hit_feedback_layer == null or not is_inside_tree():
		return
	_spawn_floating_damage(attacker, "-%d" % WARD_ATTACKER_MOMENTUM_DRAIN, false, 0, true)


func _normalize_combatant_grit(combatant: Dictionary) -> void:
	if not combatant.has("grit"):
		combatant["grit"] = maxi(0, int(combatant.get("skill", 0)))
	combatant["grit"] = maxi(0, int(combatant.get("grit", 0)))
	combatant["round_grit_bonus"] = maxi(0, int(combatant.get("round_grit_bonus", 0)))


func _base_grit(combatant: Dictionary) -> int:
	return maxi(0, int(combatant.get("grit", 0)))


func _round_grit_bonus(combatant: Dictionary) -> int:
	return maxi(0, int(combatant.get("round_grit_bonus", 0)))


func _apply_grit_bonus(target: Dictionary, amount: int) -> void:
	_normalize_combatant_grit(target)
	target["round_grit_bonus"] = maxi(_round_grit_bonus(target), maxi(0, amount))


func _normalize_combatant_motive(combatant: Dictionary) -> void:
	combatant["motive"] = maxi(1, int(combatant.get("motive", 1)))


func _normalize_combatant_ward(combatant: Dictionary) -> void:
	combatant["wards"] = 1 if int(combatant.get("wards", 0)) > 0 else 0


func _has_ward(combatant: Dictionary) -> bool:
	return int(combatant.get("wards", 0)) > 0


func _ward_already_active_for(ability: AbilityDefinition) -> bool:
	if ability == null or ability.ward_amount <= 0:
		return false
	var actor := _active_combatant()
	var target := _target_for_ability(actor, ability)
	return _has_ward(target)


func _refresh_ability_button_states() -> void:
	if command_row == null:
		return
	for child in command_row.get_children():
		if not (child is Button) or not child.has_meta("ability"):
			continue
		var ability: AbilityDefinition = child.get_meta("ability")
		var blocked := _ward_already_active_for(ability) or _cover_needs_ally_for(ability)
		child.disabled = false
		child.modulate = Color(0.55, 0.55, 0.55) if blocked else Color.WHITE
		if _ward_already_active_for(ability):
			child.tooltip_text = "Already warded"
		elif _cover_needs_ally_for(ability):
			child.tooltip_text = "Pick another ally"
		else:
			child.tooltip_text = ""


func _clone_combatant(combatant: Dictionary) -> Dictionary:
	var clone := combatant.duplicate(true)
	clone["abilities"] = combatant["abilities"]
	clone["pending_spells"] = combatant["pending_spells"].duplicate(true)
	return clone


func _clone_side(side_list: Array) -> Array:
	var clones: Array = []
	for combatant in side_list:
		clones.append(_clone_combatant(combatant))
	return clones


func _find_clone(side_list: Array, original: Dictionary) -> Dictionary:
	var slot := int(original.get("slot", 0))
	if slot >= 0 and slot < side_list.size():
		return side_list[slot]
	return side_list[0] if not side_list.is_empty() else original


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
		"target_slot": int(target.get("slot", 0)),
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
	label.set_meta("target_side", str(target.get("side", "")))
	label.set_meta("target_slot", int(target.get("slot", 0)))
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
	var stagger := Vector2(float(hit_index) * 18.0 - 10.0, float(hit_index) * -8.0)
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

	var key := _feedback_key(target)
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
		var living := _is_living(target)
		card.modulate = Color.WHITE if living else Color(0.55, 0.55, 0.55, 0.9)


func _hit_feedback_anchor(target: Dictionary) -> Vector2:
	var card := _card_for_target(target)
	if card == null:
		return Vector2(240, 60)
	var rect := card.get_global_rect()
	var local_origin := hit_feedback_layer.get_global_transform().affine_inverse() * rect.position
	return local_origin + Vector2(rect.size.x * 0.5, rect.size.y * 0.38)


func _card_for_target(target: Dictionary) -> PanelContainer:
	var slot := int(target.get("slot", 0))
	if str(target.get("side", "")) == "player":
		if slot >= 0 and slot < ally_cards.size():
			return ally_cards[slot]
		return player_card
	if slot >= 0 and slot < enemy_cards.size():
		return enemy_cards[slot]
	return enemy_card


func _portrait_for_target(target: Dictionary) -> TextureRect:
	var slot := int(target.get("slot", 0))
	if str(target.get("side", "")) == "player":
		if slot >= 0 and slot < ally_portraits.size():
			return ally_portraits[slot]
		return player_portrait
	if slot >= 0 and slot < enemy_portraits.size():
		return enemy_portraits[slot]
	return enemy_portrait


func _base_portrait_modulate(target: Dictionary) -> Color:
	if not _is_living(target):
		return Color(0.4, 0.4, 0.4)
	return _slot_portrait_modulate(str(target.get("side", "")) == "player", int(target.get("slot", 0)))


func _feedback_key(target: Dictionary) -> String:
	return "%s_%d" % [str(target.get("side", "unknown")), int(target.get("slot", 0))]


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
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _card_style(is_player: bool, is_active: bool, is_selected: bool, is_ko: bool) -> StyleBoxFlat:
	var color := Color(0.11, 0.17, 0.15) if is_player else Color(0.19, 0.12, 0.12)
	if is_ko:
		color = Color(0.1, 0.1, 0.1)
	var style := _panel_style(color)
	if is_active:
		style.border_color = Color(0.98, 0.86, 0.42, 1.0)
		style.set_border_width_all(2)
	elif is_selected:
		style.border_color = Color(0.55, 0.82, 1.0, 1.0) if is_player else Color(1.0, 0.55, 0.42, 1.0)
		style.set_border_width_all(2)
	return style
