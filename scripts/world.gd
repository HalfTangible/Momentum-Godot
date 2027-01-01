extends Node2D

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const AUTOTILE := preload("res://scripts/winlu_autotile.gd")
const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")
const WINLU_TILESET_PATH := "res://assets/tiles/winlu/winlu_exterior.tres"

const GRASS_ATLAS: Texture2D = preload("res://assets/tiles/winlu/generated/grass_autotiles.png")
const DIRT_ATLAS: Texture2D = preload("res://assets/tiles/winlu/generated/dirt_autotiles.png")
const STONE_ATLAS: Texture2D = preload("res://assets/tiles/winlu/generated/stone_autotiles.png")
const WATER_ATLAS: Texture2D = preload("res://assets/tiles/winlu/generated/water_autotiles.png")
const A5_TEXTURE: Texture2D = preload("res://assets/tiles/winlu/tilesets/Fantasy_Outside_A5.png")
const B_TEXTURE: Texture2D = preload("res://assets/tiles/winlu/tilesets/Fantasy_Outside_B.png")
const C_TEXTURE: Texture2D = preload("res://assets/tiles/winlu/tilesets/Fantasy_Outside_C.png")
const D_TEXTURE: Texture2D = preload("res://assets/tiles/winlu/tilesets/Fantasy_Outside_D.png")

const TILE_SIZE := 48
const MAP_SIZE := Vector2i(40, 24)
const SOURCE_GRASS := 0
const SOURCE_DIRT := 1
const SOURCE_STONE := 2
const SOURCE_WATER := 3
const SOURCE_A5 := 7

var _ground: TileMapLayer
var _paths: TileMapLayer
var _water: TileMapLayer
var _detail: TileMapLayer
var _dirt_cells: Dictionary = {}
var _stone_cells: Dictionary = {}
var _water_cells: Dictionary = {}

const BATTLE_SCENE_PATH := "res://scenes/battle.tscn"
const Battlefield := preload("res://scripts/battlefield.gd")

const FOREST_QUEST_ID := &"clear_the_forest"
const FOREST_ENCOUNTER_EVENT := &"defeat.forest_encounter"
const START_DIALOGUE_ID := &"forest_quest_start"
const END_DIALOGUE_ID := &"forest_quest_end"
const START_DIALOGUE_SEEN_FLAG := &"dialogue.forest_quest.start_seen"
const END_DIALOGUE_SEEN_FLAG := &"dialogue.forest_quest.end_seen"
const FOREST_ENCOUNTER_IDS: Array[String] = ["forest_edge", "creek_path", "old_grove"]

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
	_bind_or_create_layers()
	if _map_needs_paint():
		_paint_terrain()
	_create_boundaries()
	_restore_cleared_encounters()
	_create_encounters()
	_create_player()
	_create_hud()
	_connect_story_signals()
	if GameState.combat_test_mode or GameState.pending_world_battle:
		GameState.pending_world_battle = false
		call_deferred("start_overworld_battle")
	elif not _is_battle_hosted():
		call_deferred("_begin_forest_story")


func world_pixel_size() -> Vector2:
	return Vector2(MAP_SIZE.x * TILE_SIZE, MAP_SIZE.y * TILE_SIZE)


func _bind_or_create_layers() -> void:
	_ground = get_node_or_null("Ground") as TileMapLayer
	_paths = get_node_or_null("Paths") as TileMapLayer
	_water = get_node_or_null("Water") as TileMapLayer
	_detail = get_node_or_null("Detail") as TileMapLayer
	if _ground != null and _paths != null and _water != null and _detail != null:
		return
	_create_tileset_layers()


func _map_needs_paint() -> bool:
	return _ground.get_used_cells().is_empty()


func _create_tileset_layers() -> void:
	var tile_set: TileSet = load(WINLU_TILESET_PATH)
	if tile_set == null:
		tile_set = _build_fallback_tileset()

	_ground = _make_layer("Ground", tile_set, 0)
	_paths = _make_layer("Paths", tile_set, 1)
	_water = _make_layer("Water", tile_set, 2)
	_detail = _make_layer("Detail", tile_set, 3)


func _build_fallback_tileset() -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 1)
	_add_atlas_source(tile_set, SOURCE_GRASS, GRASS_ATLAS, 8, 6, false)
	_add_atlas_source(tile_set, SOURCE_DIRT, DIRT_ATLAS, 8, 6, false)
	_add_atlas_source(tile_set, SOURCE_STONE, STONE_ATLAS, 8, 6, false)
	_add_atlas_source(tile_set, SOURCE_WATER, WATER_ATLAS, 8, 6, true)
	_add_atlas_source(tile_set, 4, A5_TEXTURE, 8, 16, false)
	_add_atlas_source(tile_set, 5, B_TEXTURE, 16, 16, false)
	_add_atlas_source(tile_set, 6, C_TEXTURE, 16, 16, false)
	_add_atlas_source(tile_set, 7, D_TEXTURE, 16, 16, false)
	return tile_set


func _add_atlas_source(
		tile_set: TileSet,
		source_id: int,
		texture: Texture2D,
		columns: int,
		rows: int,
		solid: bool
	) -> void:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	for y in range(rows):
		for x in range(columns):
			atlas.create_tile(Vector2i(x, y))
	tile_set.add_source(atlas, source_id)
	if solid:
		for y in range(rows):
			for x in range(columns):
				var tile_data := atlas.get_tile_data(Vector2i(x, y), 0)
				tile_data.add_collision_polygon(0)
				tile_data.set_collision_polygon_points(0, 0, PackedVector2Array([
					Vector2(-24, -24),
					Vector2(24, -24),
					Vector2(24, 24),
					Vector2(-24, 24),
				]))


func _make_layer(layer_name: String, tile_set: TileSet, z: int) -> TileMapLayer:
	var existing := get_node_or_null(layer_name) as TileMapLayer
	if existing != null:
		return existing
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.collision_enabled = true
	layer.z_index = z
	add_child(layer)
	return layer


func _paint_terrain() -> void:
	_dirt_cells = _build_dirt_cells()
	_stone_cells = _build_stone_cells()
	_water_cells = _build_water_cells()

	var grass_fill := AUTOTILE.atlas_coords_for_shape(0)
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			_ground.set_cell(Vector2i(x, y), SOURCE_GRASS, grass_fill)

	_paint_autotile_layer(_paths, SOURCE_DIRT, _dirt_cells)
	_paint_autotile_layer(_paths, SOURCE_STONE, _stone_cells)
	_paint_autotile_layer(_water, SOURCE_WATER, _water_cells)

	var accents := [
		Vector2i(4, 4), Vector2i(11, 3), Vector2i(18, 5), Vector2i(7, 15),
		Vector2i(22, 18), Vector2i(33, 19), Vector2i(15, 20), Vector2i(27, 11),
	]
	for cell in accents:
		if _is_open_ground(cell):
			_detail.set_cell(cell, SOURCE_A5, Vector2i(4, 9))


func _paint_autotile_layer(layer: TileMapLayer, source_id: int, cells: Dictionary) -> void:
	for cell in cells.keys():
		var coords: Vector2i = cell
		var shape: int = AUTOTILE.shape_from_neighbors(
			cells.has(coords + Vector2i(0, -1)),
			cells.has(coords + Vector2i(1, 0)),
			cells.has(coords + Vector2i(0, 1)),
			cells.has(coords + Vector2i(-1, 0)),
			cells.has(coords + Vector2i(-1, -1)),
			cells.has(coords + Vector2i(1, -1)),
			cells.has(coords + Vector2i(1, 1)),
			cells.has(coords + Vector2i(-1, 1))
		)
		layer.set_cell(coords, source_id, AUTOTILE.atlas_coords_for_shape(shape))


func _build_dirt_cells() -> Dictionary:
	var cells := {}
	_fill_rect(cells, 5, 10, 3, 2)
	_fill_rect(cells, 8, 10, 10, 2)
	_fill_rect(cells, 16, 6, 2, 6)
	_fill_rect(cells, 16, 4, 8, 2)
	_fill_rect(cells, 22, 6, 2, 8)
	_fill_rect(cells, 10, 12, 2, 6)
	_fill_rect(cells, 10, 16, 10, 2)
	_fill_rect(cells, 18, 16, 2, 4)
	_fill_rect(cells, 24, 12, 8, 2)
	_fill_rect(cells, 30, 8, 2, 6)
	return cells


func _build_stone_cells() -> Dictionary:
	var cells := {}
	_fill_rect(cells, 26, 17, 5, 4)
	return cells


func _build_water_cells() -> Dictionary:
	var cells := {}
	_fill_rect(cells, 32, 4, 5, 3)
	_fill_rect(cells, 31, 6, 7, 5)
	_fill_rect(cells, 33, 11, 4, 3)
	_fill_rect(cells, 34, 18, 4, 3)
	return cells


func _fill_rect(cells: Dictionary, x: int, y: int, width: int, height: int) -> void:
	for yy in range(y, y + height):
		for xx in range(x, x + width):
			cells[Vector2i(xx, yy)] = true


func _is_open_ground(cell: Vector2i) -> bool:
	return not _dirt_cells.has(cell) and not _stone_cells.has(cell) and not _water_cells.has(cell)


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


func _restore_cleared_encounters() -> void:
	if GameState.combat_test_mode:
		return
	for encounter_id in FOREST_ENCOUNTER_IDS:
		if QuestManager.get_flag(_encounter_cleared_flag(encounter_id)) \
				and not GameState.defeated_encounters.has(encounter_id):
			GameState.defeated_encounters.append(encounter_id)


func _create_encounters() -> void:
	_add_encounter("forest_edge", _tile_center(Vector2i(9, 11)), Color(1.0, 0.78, 0.54))
	_add_encounter("creek_path", _tile_center(Vector2i(30, 11)), Color(0.76, 0.9, 0.55))
	_add_encounter("old_grove", _tile_center(Vector2i(28, 18)), Color(0.9, 0.72, 0.72))


func _tile_center(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE_SIZE + TILE_SIZE * 0.5, cell.y * TILE_SIZE + TILE_SIZE * 0.5)


func _add_encounter(encounter_id: String, position: Vector2, tint: Color) -> void:
	if GameState.defeated_encounters.has(encounter_id):
		return

	var area := Area2D.new()
	area.position = position
	area.collision_layer = 0
	area.collision_mask = 1
	area.z_index = 5

	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 28.0
	collision.shape = shape
	area.add_child(collision)

	var sprite := Sprite2D.new()
	sprite.texture = IDLE_SHEET
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, 0, 64, 64)
	sprite.scale = Vector2(2.25, 2.25)
	sprite.modulate = tint
	sprite.position = Vector2(0, -18)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	area.add_child(sprite)

	var marker := Label.new()
	marker.text = "!"
	marker.position = Vector2(16, -62)
	marker.add_theme_color_override("font_color", Color(1.0, 0.9, 0.57))
	marker.add_theme_font_size_override("font_size", 22)
	area.add_child(marker)

	area.set_meta("encounter_id", encounter_id)
	area.body_entered.connect(_on_encounter_body_entered.bind(encounter_id))
	add_child(area)


func _on_encounter_body_entered(body: Node2D, encounter_id: String) -> void:
	if battle_active or DialogueManager.is_dialogue_active() or not body.is_in_group("player"):
		return
	if GameState.combat_test_mode:
		return
	if GameState.defeated_encounters.has(encounter_id):
		return

	var enemy_options: Array[String] = ["Goblin", "Wolf", "Slime"]
	GameState.encounter_position = _encounter_marker_position(encounter_id, body.global_position)
	GameState.begin_battle(enemy_options.pick_random(), encounter_id, body.global_position)


func _encounter_marker_position(encounter_id: String, fallback: Vector2) -> Vector2:
	for child in get_children():
		if child is Area2D and str(child.get_meta("encounter_id", "")) == encounter_id:
			return child.global_position
	return fallback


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


func get_battle() -> Node:
	return active_battle


func is_cell_walkable(cell: Vector2i) -> bool:
	return Battlefield.is_walkable(self, cell)


func _remove_encounter(encounter_id: String) -> void:
	for child in get_children():
		if child is Area2D and str(child.get_meta("encounter_id", "")) == encounter_id:
			child.queue_free()


func _create_player() -> void:
	if get_node_or_null("Player") != null:
		return
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = GameState.return_position if GameState.has_return_position else _tile_center(Vector2i(6, 11))
	player.z_index = 6
	add_child(player)
	GameState.has_return_position = false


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

	_show_battle_result_if_needed()


func _create_save_controls(canvas: CanvasLayer) -> void:
	if GameState.combat_test_mode or _is_battle_hosted():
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
	if QuestManager.save_progress():
		_show_save_feedback("Game saved")
	else:
		_show_save_feedback("Save failed")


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


func _begin_forest_story() -> void:
	if _story_blocked():
		return
	_ensure_forest_quest_started()
	_refresh_quest_tracker()
	if not QuestManager.get_flag(START_DIALOGUE_SEEN_FLAG):
		DialogueManager.start_dialogue(START_DIALOGUE_ID)
		return
	_try_play_ending_dialogue()


func _ensure_forest_quest_started() -> void:
	if QuestManager.is_quest_turned_in(FOREST_QUEST_ID) or QuestManager.is_quest_active(FOREST_QUEST_ID):
		return
	QuestManager.start_quest(FOREST_QUEST_ID)


func _record_encounter_victory(encounter_id: String) -> void:
	if GameState.combat_test_mode or encounter_id.is_empty():
		return
	var cleared_flag := _encounter_cleared_flag(encounter_id)
	if QuestManager.get_flag(cleared_flag):
		return
	QuestManager.set_flag(cleared_flag)
	QuestManager.record_event(FOREST_ENCOUNTER_EVENT)


func _try_play_ending_dialogue() -> void:
	if _story_blocked() or DialogueManager.is_dialogue_active():
		return
	if not _should_play_ending_dialogue():
		return
	DialogueManager.start_dialogue(END_DIALOGUE_ID)


func _should_play_ending_dialogue() -> bool:
	return QuestManager.is_quest_complete(FOREST_QUEST_ID) \
		and not QuestManager.get_flag(END_DIALOGUE_SEEN_FLAG)


func _story_blocked() -> bool:
	return GameState.combat_test_mode or GameState.pending_world_battle \
		or battle_active or _is_battle_hosted() or DialogueManager.is_dialogue_active()


func _is_battle_hosted() -> bool:
	var parent := get_parent()
	return parent != null and parent.has_method("preview_player_ability")


func _on_dialogue_started(_tree_id: StringName) -> void:
	_set_player_movement_enabled(false)


func _on_dialogue_finished(tree_id: StringName) -> void:
	if tree_id == START_DIALOGUE_ID:
		QuestManager.set_flag(START_DIALOGUE_SEEN_FLAG)
	elif tree_id == END_DIALOGUE_ID:
		QuestManager.set_flag(END_DIALOGUE_SEEN_FLAG)
		if QuestManager.can_turn_in(FOREST_QUEST_ID):
			QuestManager.turn_in_quest(FOREST_QUEST_ID)
	_refresh_quest_tracker()
	if not battle_active:
		_set_player_movement_enabled(true)


func _on_quest_started(_quest_id: StringName) -> void:
	_refresh_quest_tracker()


func _on_objective_updated(_quest_id: StringName, _objective_id: StringName, _progress: int, _target: int) -> void:
	_refresh_quest_tracker()


func _on_quest_completed(_quest_id: StringName) -> void:
	_refresh_quest_tracker()


func _refresh_quest_tracker() -> void:
	if _quest_tracker == null or not is_instance_valid(_quest_tracker):
		return
	if GameState.combat_test_mode or _is_battle_hosted():
		_quest_tracker.text = ""
		_quest_tracker.visible = false
		return
	var definition := QuestManager.get_quest_definition(FOREST_QUEST_ID)
	if definition == null:
		_quest_tracker.visible = false
		return
	_quest_tracker.visible = true
	if QuestManager.is_quest_turned_in(FOREST_QUEST_ID):
		_quest_tracker.text = "%s — complete" % definition.title
		return
	var progress := QuestManager.get_objective_progress(FOREST_QUEST_ID, &"defeat_forest_encounters")
	var target := 3
	if not definition.objectives.is_empty():
		target = definition.objectives[0].target_count
	_quest_tracker.text = "%s  %d/%d encounters" % [definition.title, progress, target]


func _set_player_movement_enabled(enabled: bool) -> void:
	var player := get_node_or_null("Player")
	if player != null and player.has_method("set_movement_enabled"):
		player.set_movement_enabled(enabled)


func _encounter_cleared_flag(encounter_id: String) -> StringName:
	return StringName("encounter.%s.cleared" % encounter_id)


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
