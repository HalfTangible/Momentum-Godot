extends Node2D

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const GRASS_TEXTURE: Texture2D = preload("res://assets/tiles/grass_tiles.png")
const FOREST_ATLAS: Texture2D = preload("res://assets/tiles/summer_forest_atlas.png")
const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")

const WORLD_SIZE := Vector2i(960, 544)
const TILE_SIZE := 16
const TREE_REGIONS := [
	Rect2(176, 48, 64, 80),
	Rect2(176, 128, 64, 80),
	Rect2(176, 208, 64, 80),
]


func _ready() -> void:
	_create_ground()
	_create_boundaries()
	_create_trees()
	_create_encounters()
	_create_player()
	_create_hud()


func _create_ground() -> void:
	var layer := TileMapLayer.new()
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)

	var atlas := TileSetAtlasSource.new()
	atlas.texture = GRASS_TEXTURE
	atlas.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	for y in range(4):
		for x in range(4):
			atlas.create_tile(Vector2i(x, y))
	tile_set.add_source(atlas, 0)
	layer.tile_set = tile_set
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(layer)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for y in range(WORLD_SIZE.y / TILE_SIZE):
		for x in range(WORLD_SIZE.x / TILE_SIZE):
			var atlas_coords := Vector2i(rng.randi_range(0, 3), rng.randi_range(0, 3))
			layer.set_cell(Vector2i(x, y), 0, atlas_coords)


func _create_boundaries() -> void:
	_add_wall(Vector2(WORLD_SIZE.x * 0.5, -8), Vector2(WORLD_SIZE.x, 16))
	_add_wall(Vector2(WORLD_SIZE.x * 0.5, WORLD_SIZE.y + 8), Vector2(WORLD_SIZE.x, 16))
	_add_wall(Vector2(-8, WORLD_SIZE.y * 0.5), Vector2(16, WORLD_SIZE.y))
	_add_wall(Vector2(WORLD_SIZE.x + 8, WORLD_SIZE.y * 0.5), Vector2(16, WORLD_SIZE.y))


func _add_wall(center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


func _create_trees() -> void:
	var tree_positions := [
		Vector2(270, 80), Vector2(395, 180), Vector2(530, 90),
		Vector2(700, 160), Vector2(860, 80), Vector2(900, 390),
		Vector2(160, 360), Vector2(400, 440), Vector2(610, 450),
		Vector2(780, 360), Vector2(320, 290), Vector2(80, 470),
	]
	for index in range(tree_positions.size()):
		_add_tree(tree_positions[index], index % TREE_REGIONS.size())


func _add_tree(base_position: Vector2, variant: int) -> void:
	var body := StaticBody2D.new()
	body.position = base_position
	body.z_index = 1

	var sprite := Sprite2D.new()
	sprite.texture = FOREST_ATLAS
	sprite.region_enabled = true
	sprite.region_rect = TREE_REGIONS[variant]
	sprite.position = Vector2(0, -40)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(sprite)

	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 9.0
	collision.shape = shape
	collision.position = Vector2(0, -7)
	body.add_child(collision)
	add_child(body)


func _create_encounters() -> void:
	_add_encounter("forest_edge", Vector2(320, 170), Color(1.0, 0.78, 0.54))
	_add_encounter("creek_path", Vector2(690, 300), Color(0.76, 0.9, 0.55))
	_add_encounter("old_grove", Vector2(820, 160), Color(0.9, 0.72, 0.72))


func _add_encounter(encounter_id: String, position: Vector2, tint: Color) -> void:
	if GameState.defeated_encounters.has(encounter_id):
		return

	var area := Area2D.new()
	area.position = position
	area.collision_layer = 0
	area.collision_mask = 1

	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 13.0
	collision.shape = shape
	area.add_child(collision)

	var sprite := Sprite2D.new()
	sprite.texture = IDLE_SHEET
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, 0, 64, 64)
	sprite.scale = Vector2(0.75, 0.75)
	sprite.modulate = tint
	sprite.position = Vector2(0, -7)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	area.add_child(sprite)

	var marker := Label.new()
	marker.text = "!"
	marker.position = Vector2(7, -25)
	marker.add_theme_color_override("font_color", Color(1.0, 0.9, 0.57))
	marker.add_theme_font_size_override("font_size", 16)
	area.add_child(marker)

	area.body_entered.connect(_on_encounter_body_entered.bind(encounter_id))
	add_child(area)


func _on_encounter_body_entered(body: Node2D, encounter_id: String) -> void:
	if not body.is_in_group("player"):
		return

	var enemy_options: Array[String] = ["Goblin", "Wolf", "Slime"]
	GameState.begin_battle(enemy_options.pick_random(), encounter_id, body.global_position)


func _create_player() -> void:
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = GameState.return_position if GameState.has_return_position else Vector2(140, 160)
	player.z_index = 2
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
