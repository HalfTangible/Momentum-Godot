extends SceneTree

const TILES := preload("res://scripts/winlu_tiles.gd")

const DEAD_TREE_TOP := Vector2i(4, 13)
const DEAD_TREE_MID := Vector2i(4, 14)
const DEAD_TREE_BASE := Vector2i(4, 15)
const PAINTED_DEAD_TREES := [
	[Vector2i(14, 7), Vector2i(14, 8), Vector2i(14, 9)],
	[Vector2i(25, 9), Vector2i(25, 10), Vector2i(25, 11)],
	[Vector2i(19, 11), Vector2i(19, 12), Vector2i(19, 13)],
]
const PAINTED_PINE := Vector2i(11, 7)


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var tile_set: TileSet = load(TILES.TILESET_PATH)
	if not _expect(tile_set != null, "The shared Winlu TileSet should load."):
		return
	if not _check_dead_tree_collision(tile_set):
		return
	if not _check_oak_and_stamp_collision(tile_set):
		return
	if not _check_well_stays_solid(tile_set):
		return
	if not await _check_world_layering():
		return
	if not await _check_glowing_tree_prop():
		return
	print("Tree layering checks passed.")
	quit()


func _check_dead_tree_collision(tile_set: TileSet) -> bool:
	var atlas := tile_set.get_source(TILES.SOURCE_D) as TileSetAtlasSource
	if not _expect(atlas != null, "The D atlas should exist."):
		return false
	for coords in [DEAD_TREE_TOP, DEAD_TREE_MID]:
		var data := atlas.get_tile_data(coords, 0)
		if not _expect(data != null and data.get_collision_polygons_count(0) == 0,
				"Dead-tree tile %s should not collide above the trunk base." % coords):
			return false
	var base := atlas.get_tile_data(DEAD_TREE_BASE, 0)
	if not _expect(base != null and base.get_collision_polygons_count(0) > 0,
			"The dead-tree base should collide at the trunk."):
		return false
	if not _expect(_collision_matches_drawn_roots(
				base.get_collision_polygon_points(0, 0),
				"res://assets/tiles/winlu/tilesets/Fantasy_Outside_D.png",
				DEAD_TREE_BASE,
				Vector2i(48, 48)
			),
			"The dead-tree collision should sit on the drawn root pixels."):
		return false
	if not _expect(_same_tree_baseline(atlas, DEAD_TREE_TOP, DEAD_TREE_BASE),
			"Dead-tree tiles should y-sort from the same trunk baseline."):
		return false
	return true


func _check_oak_and_stamp_collision(tile_set: TileSet) -> bool:
	var atlas := tile_set.get_source(TILES.SOURCE_D) as TileSetAtlasSource
	var canopy := atlas.get_tile_data(Vector2i(1, 0), 0)
	if not _expect(canopy != null and canopy.get_collision_polygons_count(0) == 0,
			"Oak canopy tiles should stay walkable."):
		return false
	var trunk := atlas.get_tile_data(Vector2i(1, 3), 0)
	if not _expect(trunk != null and trunk.get_collision_polygons_count(0) > 0,
			"Oak trunk tiles should collide at the trunk."):
		return false
	if not _expect(_collision_matches_drawn_roots(
				trunk.get_collision_polygon_points(0, 0),
				"res://assets/tiles/winlu/tilesets/Fantasy_Outside_D.png",
				Vector2i(1, 3),
				Vector2i(48, 48)
			),
			"Oak trunk collision should sit on the drawn root pixels."):
		return false
	var pine := tile_set.get_source(TILES.SOURCE_STAMP_PINE) as TileSetAtlasSource
	var pine_data := pine.get_tile_data(Vector2i.ZERO, 0)
	if not _expect(pine_data.get_collision_polygons_count(0) > 0, "Pine stamps should still collide at the trunk."):
		return false
	if not _expect(_collision_matches_drawn_roots(
				pine_data.get_collision_polygon_points(0, 0),
				"res://assets/tiles/winlu/generated/stamp_tree_pine.png",
				Vector2i.ZERO,
				pine.texture_region_size
			),
			"Pine stamp collision should sit on the drawn root pixels."):
		return false
	if not _expect(pine_data.y_sort_origin > 0, "Pine stamps should y-sort from the trunk."):
		return false
	return true


func _check_well_stays_solid(tile_set: TileSet) -> bool:
	var atlas := tile_set.get_source(TILES.SOURCE_C) as TileSetAtlasSource
	var well := atlas.get_tile_data(Vector2i(8, 8), 0)
	if not _expect(well != null and well.get_collision_polygons_count(0) > 0,
			"Well tiles should stay solid."):
		return false
	var points := well.get_collision_polygon_points(0, 0)
	var full_tile: bool = points.size() == 4 and abs(points[0].x) >= 23.0 and abs(points[0].y) >= 23.0
	return _expect(full_tile, "Well tiles should keep full-tile collision.")


func _check_world_layering() -> bool:
	root.get_node("SaveManager").reset_save()
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var props := world.get_node_or_null("Props") as TileMapLayer
	var player := world.get_node_or_null("Player") as CharacterBody2D
	if not _expect(props != null and player != null, "The overworld should keep Props and the player."):
		return false
	if not _expect(props.get_used_cells().size() == 19, "The overworld should keep the owner's painted props."):
		return false
	if not _expect(world.y_sort_enabled and props.y_sort_enabled,
			"The overworld and Props layer should y-sort."):
		return false
	if not _expect(player.z_index == props.z_index,
			"The player should share the Props z-index so trees can cover them."):
		return false
	if not _expect(props.get_cell_source_id(PAINTED_PINE) == TILES.SOURCE_STAMP_PINE,
			"The painted pine stamp should stay on Props."):
		return false
	for tree in PAINTED_DEAD_TREES:
		for i in range(tree.size()):
			var cell: Vector2i = tree[i]
			if not _expect(props.get_cell_source_id(cell) == TILES.SOURCE_D,
					"Painted dead tree cell %s should stay on the D sheet." % cell):
				return false
			if not _expect(props.get_cell_atlas_coords(cell) == Vector2i(4, 13 + i),
					"Painted dead tree cell %s should keep atlas tile %s." % [cell, Vector2i(4, 13 + i)]):
				return false
		if not await _check_dead_tree_walk(world, player, props, tree[1], tree[2]):
			return false
	if not await _check_trunk_contact(player, props, PAINTED_PINE, true):
		return false
	if not await _check_trunk_contact(player, props, Vector2i(14, 9), false):
		return false
	world.queue_free()
	await process_frame
	return true


func _check_dead_tree_walk(
		world: Node,
		player: CharacterBody2D,
		props: TileMapLayer,
		behind_cell: Vector2i,
		base_cell: Vector2i
	) -> bool:
	player.set_physics_process(false)
	var behind := props.to_global(props.map_to_local(behind_cell))
	player.global_position = behind
	player.velocity = Vector2.ZERO
	await physics_frame
	if not _expect(player.global_position.distance_to(behind) < 2.0,
			"The player should be able to stand behind dead tree cell %s." % behind_cell):
		return false
	var base := props.to_global(props.map_to_local(base_cell))
	player.global_position = base + Vector2(0, 36)
	await physics_frame
	for _i in range(16):
		player.velocity = Vector2(0, -180)
		player.move_and_slide()
		await physics_frame
	var root_bottom := _drawn_root_bottom_world(props, base_cell, false)
	return _expect(
		player.global_position.y > root_bottom - 4.0 and player.global_position.y < root_bottom + 20.0,
		"The dead-tree trunk at %s should stop the player on the drawn roots." % base_cell
	)


func _check_trunk_contact(player: CharacterBody2D, props: TileMapLayer, cell: Vector2i, stamp: bool) -> bool:
	player.set_physics_process(false)
	var root_bottom := _drawn_root_bottom_world(props, cell, stamp)
	var start := Vector2(props.to_global(props.map_to_local(cell)).x, root_bottom + 48.0)
	player.global_position = start
	player.velocity = Vector2.ZERO
	await physics_frame
	for _i in range(24):
		player.velocity = Vector2(0, -180)
		player.move_and_slide()
		await physics_frame
	var feet := player.global_position.y + 9.0
	return _expect(
		feet >= root_bottom - 2.0 and feet <= root_bottom + 22.0,
		"Walking up to %s should stop the player on the drawn trunk roots." % cell
	)


func _check_glowing_tree_prop() -> bool:
	var packed: PackedScene = load("res://scenes/props/winlu/glowing_tree_gold.tscn")
	if not _expect(packed != null, "The glowing tree prop should load."):
		return false
	var prop := packed.instantiate() as AnimatedSprite2D
	root.add_child(prop)
	await process_frame
	var body := prop.get_node_or_null("TrunkBody") as StaticBody2D
	var ok := _expect(prop.z_index == 4, "Animated props should share the Props z-index.") \
		and _expect(body != null, "Glowing trees should collide at the trunk.")
	prop.queue_free()
	await process_frame
	return ok


func _same_tree_baseline(atlas: TileSetAtlasSource, top: Vector2i, base: Vector2i) -> bool:
	var top_data := atlas.get_tile_data(top, 0)
	var base_data := atlas.get_tile_data(base, 0)
	var top_sort := top.y * TILES.TILE_SIZE + 24 + top_data.y_sort_origin
	var base_sort := base.y * TILES.TILE_SIZE + 24 + base_data.y_sort_origin
	return top_sort == base_sort


func _collision_matches_drawn_roots(
		points: PackedVector2Array,
		texture_path: String,
		atlas_coords: Vector2i,
		region_size: Vector2i
	) -> bool:
	if points.is_empty():
		return false
	var image := _load_image(texture_path)
	if image == null:
		return false
	var origin := atlas_coords * TILES.TILE_SIZE
	if region_size != Vector2i(TILES.TILE_SIZE, TILES.TILE_SIZE):
		origin = Vector2i.ZERO
	var root_bottom := _lowest_opaque_y(image, origin, region_size)
	if root_bottom < 0:
		return false
	var local_root_bottom := float(root_bottom) - float(region_size.y) * 0.5
	var poly_bottom := -INF
	var poly_top := INF
	var max_x := 0.0
	for point in points:
		poly_bottom = max(poly_bottom, point.y)
		poly_top = min(poly_top, point.y)
		max_x = max(max_x, abs(point.x))
	return max_x <= 20.0 and abs(poly_bottom - local_root_bottom) <= 3.0 and poly_top < poly_bottom


func _drawn_root_bottom_world(props: TileMapLayer, cell: Vector2i, stamp: bool) -> float:
	var source_id := props.get_cell_source_id(cell)
	var atlas := props.tile_set.get_source(source_id) as TileSetAtlasSource
	var region := atlas.texture_region_size
	var image := atlas.texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var origin := Vector2i.ZERO if stamp else props.get_cell_atlas_coords(cell) * TILES.TILE_SIZE
	var root_bottom := _lowest_opaque_y(image, origin, region)
	var center := props.to_global(props.map_to_local(cell))
	return center.y - float(region.y) * 0.5 + float(root_bottom)


func _lowest_opaque_y(image: Image, origin: Vector2i, size: Vector2i) -> int:
	for y in range(size.y - 1, -1, -1):
		for x in range(size.x):
			if image.get_pixel(origin.x + x, origin.y + y).a > 0.08:
				return y
	return -1


func _load_image(path: String) -> Image:
	var texture: Texture2D = load(path)
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null:
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
