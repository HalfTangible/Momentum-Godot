extends Node2D

## Playable wrapper for editor-painted Winlu maps.
## Duplicate scenes/maps/map_template.tscn, paint tiles, then run the copy.

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const TILES := preload("res://scripts/winlu_tiles.gd")

const DEFAULT_SPAWN := Vector2i(6, 11)


func _ready() -> void:
	y_sort_enabled = true
	_ensure_player()
	_ensure_boundaries()


func world_pixel_size() -> Vector2:
	var ground := get_node_or_null("Ground") as TileMapLayer
	if ground == null:
		return Vector2(TILES.TEMPLATE_MAP_SIZE * TILES.TILE_SIZE)
	var used := ground.get_used_rect()
	if used.size == Vector2i.ZERO:
		return Vector2(TILES.TEMPLATE_MAP_SIZE * TILES.TILE_SIZE)
	return Vector2(used.size * TILES.TILE_SIZE)


func _ensure_player() -> void:
	if get_node_or_null("Player") != null:
		return
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = _tile_center(DEFAULT_SPAWN)
	player.z_index = 6
	add_child(player)


func _ensure_boundaries() -> void:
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


func _tile_center(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILES.TILE_SIZE + TILES.TILE_SIZE * 0.5, cell.y * TILES.TILE_SIZE + TILES.TILE_SIZE * 0.5)
