extends Node2D
class_name Overworld

## Shared playable map host. Painted maps and the forest overworld both use this
## for player spawn, bounds, HUD, encounters, and on-map battles.

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const TILES := preload("res://scripts/winlu_tiles.gd")
const BATTLE_SCENE_PATH := "res://scenes/battle.tscn"
const Battlefield := preload("res://scripts/battlefield.gd")
const ENCOUNTER_MARKER_SCRIPT := preload("res://scripts/encounter_marker.gd")

@export var spawn_cell := Vector2i(6, 11)
@export var map_definition: MapDefinition

var battle_active := false
var active_battle: Node
var _quest_tracker: Label
var _status_label: Label
var _hud_canvas: CanvasLayer
var _save_button: Button
var _save_feedback: Label
var _save_feedback_token := 0


func _ready() -> void:
	y_sort_enabled = true
	GameState.register_overworld(self)
	_prepare_map()
	_create_boundaries()
	_setup_map_encounters()
	_restore_cleared_encounters()
	_bind_encounter_markers()
	_create_player()
	_create_hud()
	_connect_story_signals()
	if GameState.combat_test_mode or GameState.pending_world_battle:
		GameState.pending_world_battle = false
		call_deferred("start_overworld_battle")
	else:
		call_deferred("_begin_map_story")


func _exit_tree() -> void:
	GameState.unregister_overworld(self)


func world_pixel_size() -> Vector2:
	var ground := get_node_or_null("Ground") as TileMapLayer
	if ground == null:
		return Vector2(TILES.TEMPLATE_MAP_SIZE * TILES.TILE_SIZE)
	var used := ground.get_used_rect()
	if used.size == Vector2i.ZERO:
		return Vector2(TILES.TEMPLATE_MAP_SIZE * TILES.TILE_SIZE)
	var end_cell := used.position + used.size
	return Vector2(end_cell.x * TILES.TILE_SIZE, end_cell.y * TILES.TILE_SIZE)


func is_cell_walkable(cell: Vector2i) -> bool:
	return Battlefield.is_walkable(self, cell)


func get_battle() -> Node:
	return active_battle


func start_overworld_battle() -> void:
	if battle_active:
		return
	battle_active = true
	active_battle = load(BATTLE_SCENE_PATH).instantiate()
	active_battle.name = "Battle"
	add_child(active_battle)
	GameState.active_battle = active_battle


func end_overworld_battle(won: bool) -> void:
	if active_battle != null and is_instance_valid(active_battle):
		if active_battle.has_method("resume_overworld"):
			active_battle.resume_overworld()
		active_battle.queue_free()
	active_battle = null
	GameState.active_battle = null
	battle_active = false
	var encounter_id := GameState.active_encounter_id
	if won and not encounter_id.is_empty():
		_remove_encounter(encounter_id)
		_record_encounter_victory(encounter_id)
	GameState.complete_overworld_battle(won)
	_refresh_quest_tracker()
	_show_battle_result_if_needed()
	if won:
		_try_play_ending_dialogue()


func handle_encounter_body_entered(body: Node2D, marker: EncounterMarker) -> void:
	if marker == null:
		return
	_on_encounter_body_entered(body, marker.encounter_id, marker.chosen_enemy_names())


func add_encounter_marker(
		encounter_id: String,
		position: Vector2,
		tint: Color = Color(1.0, 0.78, 0.54),
		enemy_names: PackedStringArray = PackedStringArray()
	) -> EncounterMarker:
	if _encounter_is_cleared(encounter_id):
		return null
	var marker: EncounterMarker = ENCOUNTER_MARKER_SCRIPT.new()
	marker.encounter_id = encounter_id
	marker.marker_tint = tint
	marker.enemy_names = enemy_names
	marker.position = position
	add_child(marker)
	return marker


func _prepare_map() -> void:
	if map_definition != null:
		spawn_cell = map_definition.spawn_cell


func _setup_map_encounters() -> void:
	if map_definition == null:
		return
	for encounter in map_definition.encounters:
		if encounter == null or encounter.encounter_id.is_empty():
			continue
		add_encounter_marker(
			encounter.encounter_id,
			_tile_center(encounter.cell),
			encounter.marker_tint,
			encounter.enemy_names
		)


func _begin_map_story() -> void:
	if _story_blocked() or map_definition == null:
		return
	_ensure_map_quest_started()
	_refresh_quest_tracker()
	if not str(map_definition.start_dialogue_id).is_empty() \
			and (str(map_definition.start_dialogue_seen_flag).is_empty() \
			or not QuestManager.get_flag(map_definition.start_dialogue_seen_flag)):
		DialogueManager.start_dialogue(map_definition.start_dialogue_id)
		return
	_try_play_ending_dialogue()


func _ensure_map_quest_started() -> void:
	if map_definition == null or str(map_definition.start_quest_on_enter).is_empty():
		return
	var quest_id := map_definition.start_quest_on_enter
	if QuestManager.is_quest_turned_in(quest_id) or QuestManager.is_quest_active(quest_id):
		return
	QuestManager.start_quest(quest_id)


func _record_encounter_victory(encounter_id: String) -> void:
	if GameState.combat_test_mode or encounter_id.is_empty():
		return
	GameState.mark_encounter_cleared(encounter_id)
	var event_id := _victory_event_for(encounter_id)
	if not str(event_id).is_empty():
		QuestManager.record_event(event_id)


func _victory_event_for(encounter_id: String) -> StringName:
	if map_definition == null:
		return &""
	for encounter in map_definition.encounters:
		if encounter != null and encounter.encounter_id == encounter_id:
			return encounter.victory_event_id
	return &""


func _try_play_ending_dialogue() -> void:
	if _story_blocked() or DialogueManager.is_dialogue_active():
		return
	if not _should_play_ending_dialogue():
		return
	DialogueManager.start_dialogue(map_definition.end_dialogue_id)


func _should_play_ending_dialogue() -> bool:
	if map_definition == null or str(map_definition.end_dialogue_id).is_empty():
		return false
	if not str(map_definition.end_dialogue_seen_flag).is_empty() \
			and QuestManager.get_flag(map_definition.end_dialogue_seen_flag):
		return false
	if str(map_definition.end_dialogue_quest_id).is_empty():
		return true
	return QuestManager.is_quest_complete(map_definition.end_dialogue_quest_id)


func _story_blocked() -> bool:
	return GameState.combat_test_mode or GameState.pending_world_battle \
		or battle_active or DialogueManager.is_dialogue_active()


func _refresh_quest_tracker() -> void:
	if _quest_tracker == null or not is_instance_valid(_quest_tracker):
		return
	if GameState.combat_test_mode or map_definition == null \
			or str(map_definition.tracker_quest_id).is_empty():
		_quest_tracker.text = ""
		_quest_tracker.visible = false
		return
	var quest_id := map_definition.tracker_quest_id
	var definition := QuestManager.get_quest_definition(quest_id)
	if definition == null:
		_quest_tracker.visible = false
		return
	_quest_tracker.visible = true
	if QuestManager.is_quest_turned_in(quest_id):
		_quest_tracker.text = "%s — complete" % definition.title
		return
	var objective_id := map_definition.tracker_objective_id
	var progress := 0
	var target := 1
	if not str(objective_id).is_empty():
		progress = QuestManager.get_objective_progress(quest_id, objective_id)
		for objective in definition.objectives:
			if objective.objective_id == objective_id:
				target = objective.target_count
				break
	_quest_tracker.text = "%s  %d/%d encounters" % [definition.title, progress, target]


func _restore_cleared_encounters() -> void:
	if GameState.combat_test_mode:
		return
	for marker in _encounter_markers():
		var encounter_id := str(marker.encounter_id)
		if encounter_id.is_empty():
			continue
		if GameState.is_encounter_cleared(encounter_id):
			GameState.mark_encounter_cleared(encounter_id)


func _bind_encounter_markers() -> void:
	for marker in _encounter_markers():
		if marker.encounter_id.is_empty():
			continue
		marker.set_meta("encounter_id", marker.encounter_id)
		if _encounter_is_cleared(marker.encounter_id):
			marker.queue_free()


func _encounter_markers() -> Array[EncounterMarker]:
	var markers: Array[EncounterMarker] = []
	for child in get_children():
		if child is EncounterMarker:
			markers.append(child)
	return markers


func _encounter_is_cleared(encounter_id: String) -> bool:
	return GameState.is_encounter_cleared(encounter_id)


func _on_encounter_body_entered(body: Node2D, encounter_id: String, enemy_names: Array[String]) -> void:
	if battle_active or DialogueManager.is_dialogue_active() or not body.is_in_group("player"):
		return
	if GameState.combat_test_mode:
		return
	if encounter_id.is_empty() or _encounter_is_cleared(encounter_id):
		return
	GameState.encounter_position = _encounter_marker_position(encounter_id, body.global_position)
	GameState.begin_party_battle(enemy_names, encounter_id, body.global_position)


func _encounter_marker_position(encounter_id: String, fallback: Vector2) -> Vector2:
	for marker in _encounter_markers():
		if marker.encounter_id == encounter_id:
			return marker.global_position
	return fallback


func _remove_encounter(encounter_id: String) -> void:
	for marker in _encounter_markers():
		if marker.encounter_id == encounter_id:
			marker.queue_free()


func _create_player() -> void:
	if get_node_or_null("Player") != null:
		return
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = GameState.return_position if GameState.has_return_position else _tile_center(spawn_cell)
	player.z_index = 6
	add_child(player)
	GameState.has_return_position = false


func _create_boundaries() -> void:
	if get_node_or_null("MapBounds") != null:
		return
	var bounds := Node2D.new()
	bounds.name = "MapBounds"
	add_child(bounds)
	var size := world_pixel_size()
	_add_wall(bounds, Vector2(size.x * 0.5, -12), Vector2(size.x, 24))
	_add_wall(bounds, Vector2(size.x * 0.5, size.y + 12), Vector2(size.x, 24))
	_add_wall(bounds, Vector2(-12, size.y * 0.5), Vector2(24, size.y))
	_add_wall(bounds, Vector2(size.x + 12, size.y * 0.5), Vector2(24, size.y))


func _add_wall(parent: Node2D, center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)


func _create_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "OverworldHud"
	_hud_canvas = canvas
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(8, 8)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.13, 0.11, 0.94)))
	canvas.add_child(panel)

	var label := Label.new()
	label.text = "WASD / Arrows: move   |   Walk into a marked encounter"
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.86))
	panel.add_child(label)

	_quest_tracker = Label.new()
	_quest_tracker.name = "QuestTracker"
	_quest_tracker.position = Vector2(8, 36)
	_quest_tracker.add_theme_font_size_override("font_size", 12)
	_quest_tracker.add_theme_color_override("font_color", Color(0.86, 0.93, 0.78))
	canvas.add_child(_quest_tracker)
	_refresh_quest_tracker()
	_create_save_controls(canvas)
	_show_load_error_if_needed()
	_show_battle_result_if_needed()


func _create_save_controls(canvas: CanvasLayer) -> void:
	if GameState.combat_test_mode:
		return
	_save_button = Button.new()
	_save_button.name = "SaveButton"
	_save_button.text = "Save"
	_save_button.position = Vector2(428, 8)
	_save_button.size = Vector2(44, 22)
	_save_button.focus_mode = Control.FOCUS_NONE
	_save_button.add_theme_font_size_override("font_size", 12)
	_save_button.pressed.connect(_on_save_pressed)
	canvas.add_child(_save_button)

	_save_feedback = Label.new()
	_save_feedback.name = "SaveFeedback"
	_save_feedback.position = Vector2(392, 32)
	_save_feedback.add_theme_font_size_override("font_size", 12)
	_save_feedback.add_theme_color_override("font_color", Color(1.0, 0.9, 0.57))
	_save_feedback.visible = false
	canvas.add_child(_save_feedback)


func _on_save_pressed() -> void:
	if GameState.combat_test_mode or battle_active:
		return
	if SaveManager.save_game():
		_show_save_feedback("Game saved")
	else:
		_show_save_feedback("Save failed")
		if not SaveManager.last_save_error.is_empty():
			push_error(SaveManager.last_save_error)


func _show_save_feedback(message: String) -> void:
	if _save_feedback == null or not is_instance_valid(_save_feedback):
		return
	_save_feedback_token += 1
	var token := _save_feedback_token
	_save_feedback.text = message
	_save_feedback.visible = true
	await get_tree().create_timer(1.6).timeout
	if token == _save_feedback_token and _save_feedback != null and is_instance_valid(_save_feedback):
		_save_feedback.visible = false


func _show_load_error_if_needed() -> void:
	if _hud_canvas == null or SaveManager.last_load_error.is_empty():
		return
	_add_status_message(_hud_canvas, "Could not load save: %s" % SaveManager.last_load_error)


func _show_battle_result_if_needed() -> void:
	if not GameState.has_battle_result or _hud_canvas == null:
		return
	var skip_status := GameState.last_battle_won and _should_play_ending_dialogue()
	if skip_status:
		_clear_status_message()
	else:
		var message := "Victory! The path is clear." if GameState.last_battle_won \
			else "Defeat. The encounter is still waiting; regroup and try again."
		_add_status_message(_hud_canvas, message)
	GameState.has_battle_result = false


func _clear_status_message() -> void:
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.queue_free()
	_status_label = null


func _add_status_message(canvas: CanvasLayer, message: String) -> void:
	_clear_status_message()
	_status_label = Label.new()
	_status_label.name = "BattleStatus"
	_status_label.text = message
	_status_label.position = Vector2(8, 54)
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.57))
	canvas.add_child(_status_label)


func _connect_story_signals() -> void:
	if not DialogueManager.dialogue_started.is_connected(_on_dialogue_started):
		DialogueManager.dialogue_started.connect(_on_dialogue_started)
	if not DialogueManager.dialogue_finished.is_connected(_on_dialogue_finished):
		DialogueManager.dialogue_finished.connect(_on_dialogue_finished)
	if not QuestManager.objective_updated.is_connected(_on_objective_updated):
		QuestManager.objective_updated.connect(_on_objective_updated)
	if not QuestManager.quest_started.is_connected(_on_quest_started):
		QuestManager.quest_started.connect(_on_quest_started)
	if not QuestManager.quest_completed.is_connected(_on_quest_completed):
		QuestManager.quest_completed.connect(_on_quest_completed)


func _on_dialogue_started(_tree_id: StringName) -> void:
	_set_player_movement_enabled(false)


func _on_dialogue_finished(tree_id: StringName) -> void:
	if map_definition != null:
		if tree_id == map_definition.start_dialogue_id \
				and not str(map_definition.start_dialogue_seen_flag).is_empty():
			QuestManager.set_flag(map_definition.start_dialogue_seen_flag)
		elif tree_id == map_definition.end_dialogue_id:
			if not str(map_definition.end_dialogue_seen_flag).is_empty():
				QuestManager.set_flag(map_definition.end_dialogue_seen_flag)
			if not str(map_definition.end_dialogue_quest_id).is_empty() \
					and QuestManager.can_turn_in(map_definition.end_dialogue_quest_id):
				QuestManager.turn_in_quest(map_definition.end_dialogue_quest_id)
	_refresh_quest_tracker()
	if not battle_active:
		_set_player_movement_enabled(true)


func _on_quest_started(_quest_id: StringName) -> void:
	_refresh_quest_tracker()


func _on_objective_updated(_quest_id: StringName, _objective_id: StringName, _progress: int, _target: int) -> void:
	_refresh_quest_tracker()


func _on_quest_completed(_quest_id: StringName) -> void:
	_refresh_quest_tracker()


func _set_player_movement_enabled(enabled: bool) -> void:
	var player := get_node_or_null("Player")
	if player != null and player.has_method("set_movement_enabled"):
		player.set_movement_enabled(enabled)


func _encounter_cleared_flag(encounter_id: String) -> StringName:
	return StringName("encounter.%s.cleared" % encounter_id)


func _tile_center(cell: Vector2i) -> Vector2:
	return Vector2(
		cell.x * TILES.TILE_SIZE + TILES.TILE_SIZE * 0.5,
		cell.y * TILES.TILE_SIZE + TILES.TILE_SIZE * 0.5
	)


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.37, 0.48, 0.38, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style
