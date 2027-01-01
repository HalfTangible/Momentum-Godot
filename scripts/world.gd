extends "res://scripts/overworld.gd"

const AUTOTILE := preload("res://scripts/winlu_autotile.gd")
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

const FOREST_QUEST_ID := &"clear_the_forest"
const FOREST_ENCOUNTER_EVENT := &"defeat.forest_encounter"
const START_DIALOGUE_ID := &"forest_quest_start"
const END_DIALOGUE_ID := &"forest_quest_end"
const START_DIALOGUE_SEEN_FLAG := &"dialogue.forest_quest.start_seen"
const END_DIALOGUE_SEEN_FLAG := &"dialogue.forest_quest.end_seen"
const FOREST_ENCOUNTER_IDS: Array[String] = ["forest_edge", "creek_path", "old_grove"]


func world_pixel_size() -> Vector2:
	return Vector2(MAP_SIZE.x * TILE_SIZE, MAP_SIZE.y * TILE_SIZE)


func _prepare_map() -> void:
	_bind_or_create_layers()
	if _map_needs_paint():
		_paint_terrain()


func _setup_map_encounters() -> void:
	add_encounter_marker("forest_edge", _tile_center(Vector2i(9, 11)), Color(1.0, 0.78, 0.54))
	add_encounter_marker("creek_path", _tile_center(Vector2i(30, 11)), Color(0.76, 0.9, 0.55))
	add_encounter_marker("old_grove", _tile_center(Vector2i(28, 18)), Color(0.9, 0.72, 0.72))


func _restore_cleared_encounters() -> void:
	if GameState.combat_test_mode:
		return
	for encounter_id in FOREST_ENCOUNTER_IDS:
		if QuestManager.get_flag(_encounter_cleared_flag(encounter_id)) \
				and not GameState.defeated_encounters.has(encounter_id):
			GameState.defeated_encounters.append(encounter_id)


func _begin_map_story() -> void:
	_begin_forest_story()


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


func _refresh_quest_tracker() -> void:
	if _quest_tracker == null or not is_instance_valid(_quest_tracker):
		return
	if GameState.combat_test_mode:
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


func _on_dialogue_finished(tree_id: StringName) -> void:
	if tree_id == START_DIALOGUE_ID:
		QuestManager.set_flag(START_DIALOGUE_SEEN_FLAG)
	elif tree_id == END_DIALOGUE_ID:
		QuestManager.set_flag(END_DIALOGUE_SEEN_FLAG)
		if QuestManager.can_turn_in(FOREST_QUEST_ID):
			QuestManager.turn_in_quest(FOREST_QUEST_ID)
	super._on_dialogue_finished(tree_id)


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


func _story_blocked() -> bool:
	return GameState.combat_test_mode or GameState.pending_world_battle \
		or battle_active or DialogueManager.is_dialogue_active()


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
