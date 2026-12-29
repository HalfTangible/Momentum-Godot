extends RefCounted

## Walkable-tile helpers and staggered tactics formations for overworld battles.

const TILE_SIZE := 48
const MAP_SIZE := Vector2i(40, 24)
const QUICK_TEST_CELL := Vector2i(12, 12)
const ALLY_OFFSETS: Array[Vector2i] = [
	Vector2i(-2, 0),
	Vector2i(-4, -1),
	Vector2i(-4, 1),
	Vector2i(-6, 0),
]
const ENEMY_OFFSETS: Array[Vector2i] = [
	Vector2i(2, 0),
	Vector2i(4, -1),
	Vector2i(4, 1),
	Vector2i(6, 0),
]
const MIN_BATTLER_SEPARATION := 2


static func tile_center(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE_SIZE + TILE_SIZE * 0.5, cell.y * TILE_SIZE + TILE_SIZE * 0.5)


static func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_pos.x / TILE_SIZE)), int(floor(world_pos.y / TILE_SIZE)))


static func map_size_for(world: Node) -> Vector2i:
	var ground := world.get_node_or_null("Ground") as TileMapLayer
	if ground == null:
		return MAP_SIZE
	var used := ground.get_used_rect()
	if used.size == Vector2i.ZERO:
		return MAP_SIZE
	return used.size


static func is_walkable(world: Node, cell: Vector2i) -> bool:
	var size := map_size_for(world)
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return false
	var water := world.get_node_or_null("Water") as TileMapLayer
	if water != null and water.get_cell_source_id(cell) != -1:
		return false
	if _cell_has_prop(world, cell):
		return false
	for child in world.get_children():
		var layer := child as TileMapLayer
		if layer == null:
			continue
		if _layer_blocks_cell(layer, cell):
			return false
	return not _physics_blocked(world, tile_center(cell))


static func nearest_walkable(world: Node, preferred: Vector2i, taken: Dictionary) -> Vector2i:
	if is_walkable(world, preferred) and not taken.has(preferred) and _far_enough(preferred, taken):
		return preferred
	var size := map_size_for(world)
	var queue: Array[Vector2i] = [preferred]
	var seen: Dictionary = {preferred: true}
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for offset in dirs:
			var next: Vector2i = cell + offset
			if seen.has(next):
				continue
			seen[next] = true
			if next.x < 0 or next.y < 0 or next.x >= size.x or next.y >= size.y:
				continue
			queue.append(next)
			if is_walkable(world, next) and not taken.has(next) and _far_enough(next, taken):
				return next
	# If spacing cannot be satisfied, still prefer any free walkable cell.
	for cell in seen.keys():
		var candidate: Vector2i = cell
		if is_walkable(world, candidate) and not taken.has(candidate):
			return candidate
	return preferred


static func formation_cells(world: Node, encounter_cell: Vector2i, ally_count: int, enemy_count: int) -> Dictionary:
	var taken: Dictionary = {}
	var allies: Array[Vector2i] = []
	var enemies: Array[Vector2i] = []
	for index in range(ally_count):
		var preferred: Vector2i = encounter_cell + ALLY_OFFSETS[index % ALLY_OFFSETS.size()]
		var cell := nearest_walkable(world, preferred, taken)
		taken[cell] = true
		allies.append(cell)
	for index in range(enemy_count):
		var preferred: Vector2i = encounter_cell + ENEMY_OFFSETS[index % ENEMY_OFFSETS.size()]
		var cell := nearest_walkable(world, preferred, taken)
		taken[cell] = true
		enemies.append(cell)
	return {
		"allies": allies,
		"enemies": enemies,
		"encounter": encounter_cell,
	}


static func _cell_has_prop(world: Node, cell: Vector2i) -> bool:
	var props := world.get_node_or_null("Props") as TileMapLayer
	if props != null and props.get_cell_source_id(cell) != -1:
		return true
	return false


static func _far_enough(cell: Vector2i, taken: Dictionary) -> bool:
	for occupied in taken.keys():
		var other: Vector2i = occupied
		if absi(cell.x - other.x) + absi(cell.y - other.y) < MIN_BATTLER_SEPARATION:
			return false
		if Vector2(cell).distance_to(Vector2(other)) < float(MIN_BATTLER_SEPARATION):
			return false
	return true


static func _layer_blocks_cell(layer: TileMapLayer, cell: Vector2i) -> bool:
	var data := layer.get_cell_tile_data(cell)
	if data != null and data.get_collision_polygons_count(0) > 0:
		return true
	# Tree stamps and cliff faces can collide from a neighboring cell.
	for offset in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var neighbor: Vector2i = cell + offset
		var neighbor_data := layer.get_cell_tile_data(neighbor)
		if neighbor_data == null or neighbor_data.get_collision_polygons_count(0) <= 0:
			continue
		if layer.name in ["Props", "Cliffs", "Water"]:
			var local := layer.map_to_local(cell)
			for poly_index in range(neighbor_data.get_collision_polygons_count(0)):
				var points := neighbor_data.get_collision_polygon_points(0, poly_index)
				if points.is_empty():
					continue
				var neighbor_origin := layer.map_to_local(neighbor)
				for point in points:
					if local.distance_to(neighbor_origin + point) <= 20.0:
						return true
	return false


static func _physics_blocked(world: Node, world_pos: Vector2) -> bool:
	if not world.is_inside_tree():
		return false
	var world_2d: World2D = world.get_world_2d()
	if world_2d == null:
		return false
	var space: PhysicsDirectSpaceState2D = world_2d.direct_space_state
	if space == null:
		return false
	var params := PhysicsPointQueryParameters2D.new()
	params.position = world_pos
	params.collide_with_areas = false
	params.collide_with_bodies = true
	params.collision_mask = 1
	var hits: Array = space.intersect_point(params, 8)
	return not hits.is_empty()
