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

const TREE_OAK_A: Texture2D = preload("res://assets/tiles/winlu/generated/tree_oak_a.png")
const TREE_OAK_B: Texture2D = preload("res://assets/tiles/winlu/generated/tree_oak_b.png")
const TREE_PINE: Texture2D = preload("res://assets/tiles/winlu/generated/tree_pine.png")
const BUSH_TEXTURE: Texture2D = preload("res://assets/tiles/winlu/generated/bush.png")
const ROCK_TEXTURE: Texture2D = preload("res://assets/tiles/winlu/generated/rock.png")
const CLIFF_TEXTURE: Texture2D = preload("res://assets/tiles/winlu/generated/cliff.png")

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


func _ready() -> void:
	y_sort_enabled = true
	_bind_or_create_layers()
	if _map_needs_paint():
		_paint_terrain()
	_create_props()
	_create_boundaries()
	_create_encounters()
	_create_player()
	_create_hud()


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


func _create_props() -> void:
	if get_node_or_null("OakA0") != null:
		return
	var oak_a_positions := [
		Vector2(3, 3), Vector2(12, 2), Vector2(28, 2), Vector2(38, 2),
		Vector2(3, 21), Vector2(14, 21), Vector2(23, 21), Vector2(37, 15),
		Vector2(2, 15), Vector2(25, 8),
	]
	var oak_b_positions := [
		Vector2(8, 3), Vector2(19, 21), Vector2(32, 21), Vector2(38, 8),
		Vector2(4, 17),
	]
	var pine_positions := [
		Vector2(2, 8), Vector2(2, 12), Vector2(13, 7), Vector2(20, 8),
		Vector2(27, 3), Vector2(38, 21), Vector2(15, 21), Vector2(29, 15),
	]
	for index in range(oak_a_positions.size()):
		_add_prop(TREE_OAK_A, oak_a_positions[index], Vector2(0, -96), 16.0, true, "OakA%d" % index)
	for index in range(oak_b_positions.size()):
		_add_prop(TREE_OAK_B, oak_b_positions[index], Vector2(0, -96), 16.0, true, "OakB%d" % index)
	for index in range(pine_positions.size()):
		_add_prop(TREE_PINE, pine_positions[index], Vector2(0, -120), 14.0, true, "Pine%d" % index)

	_add_prop(CLIFF_TEXTURE, Vector2(26, 2), Vector2(0, -48), 70.0, true, "CliffProp")
	_add_prop(ROCK_TEXTURE, Vector2(25, 14), Vector2(0, -36), 28.0, true, "RockA")
	_add_prop(ROCK_TEXTURE, Vector2(7, 14), Vector2(0, -36), 28.0, true, "RockB")
	_add_prop(BUSH_TEXTURE, Vector2(12, 14), Vector2(0, -18), 0.0, false, "BushA")
	_add_prop(BUSH_TEXTURE, Vector2(21, 14), Vector2(0, -18), 0.0, false, "BushB")
	_add_prop(BUSH_TEXTURE, Vector2(29, 15), Vector2(0, -18), 0.0, false, "BushC")
	_add_prop(BUSH_TEXTURE, Vector2(14, 8), Vector2(0, -18), 0.0, false, "BushD")


func _add_prop(
		texture: Texture2D,
		tile_position: Vector2,
		sprite_offset: Vector2,
		collision_radius: float,
		solid: bool,
		prop_name: String
	) -> void:
	var body := StaticBody2D.new()
	body.name = prop_name
	body.position = Vector2(
		tile_position.x * TILE_SIZE + TILE_SIZE * 0.5,
		tile_position.y * TILE_SIZE + TILE_SIZE * 0.5
	)
	body.z_index = 4
	body.y_sort_enabled = true

	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = true
	sprite.position = sprite_offset
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(sprite)

	if solid:
		var collision := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = collision_radius
		collision.shape = shape
		collision.position = Vector2(0, -8)
		body.add_child(collision)
	add_child(body)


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


func _create_encounters() -> void:
	_add_encounter("forest_edge", _tile_center(Vector2i(9, 11)), Color(1.0, 0.78, 0.54))
	_add_encounter("creek_path", _tile_center(Vector2i(30, 9)), Color(0.76, 0.9, 0.55))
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

	area.body_entered.connect(_on_encounter_body_entered.bind(encounter_id))
	add_child(area)


func _on_encounter_body_entered(body: Node2D, encounter_id: String) -> void:
	if not body.is_in_group("player"):
		return

	var enemy_options: Array[String] = ["Goblin", "Wolf", "Slime"]
	GameState.begin_battle(enemy_options.pick_random(), encounter_id, body.global_position)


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

	if GameState.has_battle_result:
		var message := "Victory! The forest is quiet again." if GameState.last_battle_won \
			else "Defeat. The encounter has passed; take a moment to regroup."
		_add_status_message(canvas, message)
		GameState.has_battle_result = false


func _add_status_message(canvas: CanvasLayer, message: String) -> void:
	var label := Label.new()
	label.text = message
	label.position = Vector2(8, 36)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.57))
	canvas.add_child(label)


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
