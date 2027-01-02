extends SceneTree

const AUTOTILE := preload("res://scripts/winlu_autotile.gd")
const TILES := preload("res://scripts/winlu_tiles.gd")

const FLOOR_SOURCES := [
	TILES.SOURCE_GRASS,
	TILES.SOURCE_DIRT,
	TILES.SOURCE_STONE,
	TILES.SOURCE_WATER,
	TILES.SOURCE_COBBLE,
	TILES.SOURCE_WALL_TOP,
]


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var tile_set: TileSet = load(TILES.TILESET_PATH)
	if not _expect(tile_set != null, "The shared Winlu TileSet should load."):
		return
	if not _expect(tile_set.tile_size == Vector2i(48, 48), "Winlu tiles should stay 48x48."):
		return
	if not _expect(tile_set.get_terrain_sets_count() >= 2, "Floor and wall terrain sets should exist."):
		return
	if not _expect(
			tile_set.get_terrain_set_mode(TILES.TERRAIN_SET_FLOOR) == TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES,
			"Floor terrains should match corners and sides."
		):
		return
	if not _expect(
			tile_set.get_terrain_set_mode(TILES.TERRAIN_SET_WALL) == TileSet.TERRAIN_MODE_MATCH_SIDES,
			"Wall-face terrains should match sides."
		):
		return
	if not _expect(tile_set.get_terrains_count(TILES.TERRAIN_SET_FLOOR) == 13,
			"Floor terrains should include grass, paths, walls, and the animated liquids."):
		return
	if not _expect(tile_set.get_terrain_name(TILES.TERRAIN_SET_FLOOR, TILES.TERRAIN_WATER) == "Water",
			"Water should be a named floor terrain."):
		return
	if not _expect(tile_set.get_physics_layers_count() >= 1, "The TileSet should expose a physics layer."):
		return

	for source_id in FLOOR_SOURCES:
		if not _check_floor_source(tile_set, source_id):
			return
	for source_id in TILES.ANIMATED_LIQUID_SOURCES:
		if source_id == TILES.SOURCE_WATER:
			continue
		if not _check_floor_source(tile_set, source_id):
			return
	if not _check_liquid_animation(tile_set):
		return
	if not _check_waterfall_sources(tile_set):
		return
	if not _check_wall_source(tile_set):
		return
	if not _check_collisions(tile_set):
		return
	if not _check_prop_sources(tile_set):
		return
	if not _check_terrain_paint(tile_set):
		return
	if not _check_animated_props():
		return
	if not _expect(load("res://scenes/maps/map_template.tscn") != null, "The map template should load."):
		return
	if not _expect(load("res://scenes/world.tscn") != null, "The overworld scene should load."):
		return
	if not await _check_world_scene():
		return

	print("TileSet terrain checks passed.")
	quit()


func _check_floor_source(tile_set: TileSet, source_id: int) -> bool:
	if not _expect(tile_set.has_source(source_id), "Floor source %d should exist." % source_id):
		return false
	var atlas := tile_set.get_source(source_id) as TileSetAtlasSource
	if not _expect(atlas != null, "Floor source %d should be an atlas." % source_id):
		return false
	if not _expect(atlas.texture != null, "Floor source %d should have a texture." % source_id):
		return false
	var animated := TILES.ANIMATED_LIQUID_SOURCES.has(source_id)
	var expected_height := 864 if animated else 288
	if not _expect(atlas.texture.get_width() == 384 and atlas.texture.get_height() == expected_height,
			"Expanded floor atlases should keep the 8x6 shape grid, with liquid frames stacked below."):
		return false

	var seen_masks := {}
	var terrain_id := -1
	for source_terrain in TILES.FLOOR_TERRAIN_SOURCES.keys():
		if TILES.FLOOR_TERRAIN_SOURCES[source_terrain] == source_id:
			terrain_id = source_terrain
			break

	for shape in range(48):
		var coords: Vector2i = AUTOTILE.atlas_coords_for_shape(shape)
		if not _expect(atlas.has_tile(coords), "Floor source %d is missing shape %d." % [source_id, shape]):
			return false
		var tile_data := atlas.get_tile_data(coords, 0)
		var expected: Dictionary = AUTOTILE.floor_peering_from_shape(shape)
		if expected.is_empty():
			continue
		if not _expect(tile_data.terrain_set == TILES.TERRAIN_SET_FLOOR,
				"Floor shape %d should use the floor terrain set." % shape):
			return false
		if not _expect(tile_data.terrain == terrain_id,
				"Floor source %d shape %d has the wrong terrain." % [source_id, shape]):
			return false
		if not _expect(_floor_peering_matches(tile_data, terrain_id, expected),
				"Floor source %d shape %d has incorrect peering bits." % [source_id, shape]):
			return false
		seen_masks[_mask_key(expected)] = true

	if not _expect(seen_masks.size() == 47,
			"Floor source %d should cover all 47 corner/side terrain patterns." % source_id):
		return false
	return true


func _check_liquid_animation(tile_set: TileSet) -> bool:
	for source_id in TILES.ANIMATED_LIQUID_SOURCES:
		if not _expect(tile_set.has_source(source_id), "Animated liquid source %d should exist." % source_id):
			return false
		var atlas := tile_set.get_source(source_id) as TileSetAtlasSource
		if not _expect(atlas != null and atlas.texture != null, "Animated liquid source %d should have a texture." % source_id):
			return false
		if not _expect(atlas.texture.get_height() == 864, "Animated liquid atlases should store 3 stacked frames."):
			return false
		for shape in range(48):
			var coords: Vector2i = AUTOTILE.atlas_coords_for_shape(shape)
			if not _expect(atlas.get_tile_animation_frames_count(coords) == TILES.ANIMATION_FRAMES,
					"Liquid source %d shape %d should have 3 animation frames." % [source_id, shape]):
				return false
			if not _expect(atlas.get_tile_animation_columns(coords) == 1,
					"Liquid source %d shape %d should animate down the stacked frames." % [source_id, shape]):
				return false
			if not _expect(atlas.get_tile_animation_separation(coords) == TILES.ANIMATION_SEPARATION,
					"Liquid source %d shape %d should skip the rest of the 8x6 frame grid." % [source_id, shape]):
				return false
			if not _expect(is_equal_approx(atlas.get_tile_animation_speed(coords), TILES.ANIMATION_SPEED),
					"Liquid source %d shape %d should play at 2 FPS." % [source_id, shape]):
				return false
	return true


func _check_waterfall_sources(tile_set: TileSet) -> bool:
	for source_id in TILES.WATERFALL_SOURCES:
		if not _expect(tile_set.has_source(source_id), "Waterfall source %d should exist." % source_id):
			return false
		var atlas := tile_set.get_source(source_id) as TileSetAtlasSource
		if not _expect(atlas != null and atlas.has_tile(Vector2i.ZERO),
				"Waterfall source %d should contain one stamp." % source_id):
			return false
		if not _expect(atlas.texture.get_width() == 96 and atlas.texture.get_height() == 144,
				"Waterfall stamps should be 2 tiles wide with 3 frames."):
			return false
		if not _expect(atlas.get_tile_animation_frames_count(Vector2i.ZERO) == TILES.ANIMATION_FRAMES,
				"Waterfall source %d should animate through 3 frames." % source_id):
			return false
		if not _expect(atlas.get_tile_data(Vector2i.ZERO, 0).get_collision_polygons_count(0) > 0,
				"Waterfall stamps should be solid."):
			return false
	return true


func _check_animated_props() -> bool:
	var paths := [
		"res://scenes/props/winlu/waterwheel_plain.tscn",
		"res://scenes/props/winlu/glowing_tree_gold.tscn",
		"res://scenes/props/winlu/big_drawbridge_lowering.tscn",
	]
	for path in paths:
		if not _expect(ResourceLoader.exists(path), "Animated prop scene %s should exist." % path):
			return false
		var packed: PackedScene = load(path)
		if not _expect(packed != null, "Animated prop scene %s should load." % path):
			return false
		var prop := packed.instantiate() as AnimatedSprite2D
		if not _expect(prop != null and prop.sprite_frames != null,
				"Animated prop %s should be an AnimatedSprite2D." % path):
			return false
		var frame_count := prop.sprite_frames.get_frame_count("default")
		prop.free()
		if not _expect(frame_count >= 2, "Animated prop %s should have more than one frame." % path):
			return false
	return true


func _check_wall_source(tile_set: TileSet) -> bool:
	if not _expect(tile_set.has_source(TILES.SOURCE_WALL_SIDE), "Wall-face atlas should exist."):
		return false
	var atlas := tile_set.get_source(TILES.SOURCE_WALL_SIDE) as TileSetAtlasSource
	if not _expect(atlas.texture.get_width() == 192 and atlas.texture.get_height() == 192,
			"Wall-face atlas should be 4x4 tiles."):
		return false
	var seen := {}
	for north in [false, true]:
		for east in [false, true]:
			for south in [false, true]:
				for west in [false, true]:
					var shape: int = AUTOTILE.wall_shape_from_neighbors(north, east, south, west)
					var coords: Vector2i = AUTOTILE.atlas_coords_for_wall_shape(shape)
					if not _expect(atlas.has_tile(coords), "Wall shape %d is missing." % shape):
						return false
					var tile_data := atlas.get_tile_data(coords, 0)
					if not _expect(tile_data.terrain_set == TILES.TERRAIN_SET_WALL,
							"Wall tiles should use the side-matching terrain set."):
						return false
					if not _expect(tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_SIDE) == (
							TILES.TERRAIN_WALL_SIDE if north else -1),
							"Wall shape %d has the wrong north peering bit." % shape):
						return false
					if not _expect(tile_data.get_collision_polygons_count(0) > 0,
							"Wall tiles should be solid."):
						return false
					seen[shape] = true
	return _expect(seen.size() == 16, "All 16 wall-face shapes should be present.")


func _check_collisions(tile_set: TileSet) -> bool:
	var water := tile_set.get_source(TILES.SOURCE_WATER) as TileSetAtlasSource
	var grass := tile_set.get_source(TILES.SOURCE_GRASS) as TileSetAtlasSource
	var wall_top := tile_set.get_source(TILES.SOURCE_WALL_TOP) as TileSetAtlasSource
	var props := tile_set.get_source(TILES.SOURCE_D) as TileSetAtlasSource
	if not _expect(water.get_tile_data(Vector2i.ZERO, 0).get_collision_polygons_count(0) > 0,
			"Water tiles should be collidable."):
		return false
	if not _expect(grass.get_tile_data(Vector2i.ZERO, 0).get_collision_polygons_count(0) == 0,
			"Grass tiles should stay walkable."):
		return false
	if not _expect(wall_top.get_tile_data(Vector2i.ZERO, 0).get_collision_polygons_count(0) > 0,
			"Wall-top tiles should be collidable."):
		return false
	# Oak trunk tile on the D sheet.
	if not _expect(props.has_tile(Vector2i(1, 3)), "The D atlas should include tree tiles."):
		return false
	if not _expect(props.get_tile_data(Vector2i(1, 3), 0).get_collision_polygons_count(0) > 0,
			"Tree trunk tiles should be collidable."):
		return false
	if not _expect(props.get_tile_data(Vector2i(4, 13), 0).get_collision_polygons_count(0) == 0,
			"Dead-tree canopy tiles should stay walkable."):
		return false
	if not _expect(props.get_tile_data(Vector2i(4, 15), 0).get_collision_polygons_count(0) > 0,
			"Dead-tree bases should collide at the trunk."):
		return false
	return true


func _check_prop_sources(tile_set: TileSet) -> bool:
	for source_id in [
		TILES.SOURCE_A5, TILES.SOURCE_B, TILES.SOURCE_C, TILES.SOURCE_D,
		TILES.SOURCE_ROOFS, TILES.SOURCE_ROOFS_2,
	]:
		if not _expect(tile_set.has_source(source_id), "Prop source %d should exist." % source_id):
			return false
		var atlas := tile_set.get_source(source_id) as TileSetAtlasSource
		if not _expect(atlas.get_tiles_count() > 0, "Prop source %d should contain stampable tiles." % source_id):
			return false
	return true


func _check_terrain_paint(tile_set: TileSet) -> bool:
	var layer := TileMapLayer.new()
	layer.tile_set = tile_set
	root.add_child(layer)
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]
	layer.set_cells_terrain_connect(cells, TILES.TERRAIN_SET_FLOOR, TILES.TERRAIN_DIRT)
	var painted := true
	for cell in cells:
		if layer.get_cell_source_id(cell) != TILES.SOURCE_DIRT:
			painted = false
			break
	layer.set_cells_terrain_connect(cells, TILES.TERRAIN_SET_FLOOR, TILES.TERRAIN_WATER)
	for cell in cells:
		if layer.get_cell_source_id(cell) != TILES.SOURCE_WATER:
			painted = false
			break
	layer.queue_free()
	return _expect(painted, "Painting dirt and water terrains should place the matching atlas tiles.")


func _check_world_scene() -> bool:
	root.get_node("SaveManager").reset_save()
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var ground := world.get_node_or_null("Ground") as TileMapLayer
	var paths := world.get_node_or_null("Paths") as TileMapLayer
	var water := world.get_node_or_null("Water") as TileMapLayer
	if not _expect(ground != null and paths != null and water != null,
			"The overworld should keep its painted TileMap layers."):
		return false
	if not _expect(ground.get_used_cells().size() == 40 * 24,
			"The overworld ground should stay a 40x24 painted map."):
		return false
	if not _expect(paths.get_used_cells().size() > 0, "The overworld should keep painted paths."):
		return false
	if not _expect(water.get_used_cells().size() > 0, "The overworld should keep painted water."):
		return false
	var water_cell: Vector2i = water.get_used_cells()[0]
	var water_data := water.get_cell_tile_data(water_cell)
	if not _expect(water_data != null and water_data.get_collision_polygons_count(0) > 0,
			"Painted water should keep TileSet collision."):
		return false
	if not _expect(water.get_cell_source_id(water_cell) == TILES.SOURCE_WATER,
			"Painted creek water should stay on the original water source."):
		return false
	var water_atlas := water.tile_set.get_source(TILES.SOURCE_WATER) as TileSetAtlasSource
	var water_coords := water.get_cell_atlas_coords(water_cell)
	if not _expect(
			water_atlas != null and water_atlas.get_tile_animation_frames_count(water_coords) == TILES.ANIMATION_FRAMES,
			"Painted creek water should use the animated water tiles."
		):
		return false
	if not _expect(world.get_node_or_null("Player") != null, "The overworld should still spawn the player."):
		return false
	for encounter_cell in [Vector2i(9, 11), Vector2i(30, 11), Vector2i(28, 18)]:
		if not _expect(water.get_cell_source_id(encounter_cell) == -1,
				"Encounter cell %s should stay on dry ground." % encounter_cell):
			return false
	if not _expect(world.get_node_or_null("OakA0") == null and world.get_node_or_null("Pine0") == null,
			"Opening the overworld should not auto-place trees."):
		return false
	if not _expect(world.get_node_or_null("CliffProp") == null and world.get_node_or_null("RockA") == null,
			"Opening the overworld should not auto-place props."):
		return false
	var props_layer := world.get_node_or_null("Props") as TileMapLayer
	if not _expect(props_layer != null,
			"The overworld should keep a Props layer for hand-painted trees."):
		return false
	if not await _check_water_blocks_player(world, water):
		return false
	world.queue_free()
	await process_frame

	var template: Node = load("res://scenes/maps/map_template.tscn").instantiate()
	root.add_child(template)
	await process_frame
	if not _expect(template.get_node_or_null("Ground") != null, "The map template should include a Ground layer."):
		return false
	if not _expect(template.get_node_or_null("Props") != null, "The map template should include a Props layer."):
		return false
	if not _expect(template.has_method("start_overworld_battle") and template.has_method("end_overworld_battle"),
			"Painted maps should host overworld battles."):
		return false
	var marker = template.add_encounter_marker("template_probe", Vector2(120, 120))
	if not _expect(marker != null and str(marker.encounter_id) == "template_probe",
			"Painted maps should accept encounter markers."):
		return false
	if not _expect(template.get_node_or_null("Overhead") != null, "The map template should include an Overhead layer."):
		return false
	if not _expect(template.get_node_or_null("Player") != null, "The map template should spawn a player at runtime."):
		return false
	if not _expect(template.get_node_or_null("OakA0") == null, "The map template should not auto-place trees."):
		return false
	var template_props := template.get_node_or_null("Props") as TileMapLayer
	if not _expect(template_props != null and template_props.get_used_cells().is_empty(),
			"The map template Props layer should start empty."):
		return false
	if not _check_tree_stamps(load(TILES.TILESET_PATH)):
		return false
	template.queue_free()
	await process_frame
	return true


func _check_tree_stamps(tile_set: TileSet) -> bool:
	for source_id in [
		TILES.SOURCE_STAMP_OAK, TILES.SOURCE_STAMP_PINE,
		TILES.SOURCE_STAMP_ROUND, TILES.SOURCE_STAMP_SMALL,
	]:
		if not _expect(tile_set.has_source(source_id), "Tree stamp source %d should exist." % source_id):
			return false
		var atlas := tile_set.get_source(source_id) as TileSetAtlasSource
		if not _expect(atlas.has_tile(Vector2i.ZERO), "Tree stamp source %d should contain one whole-tree tile." % source_id):
			return false
		var tile_data := atlas.get_tile_data(Vector2i.ZERO, 0)
		if not _expect(tile_data.get_collision_polygons_count(0) > 0, "Tree stamps should collide at the trunk."):
			return false
		if not _expect(atlas.texture_region_size.x % 48 == 0 and atlas.texture_region_size.y % 48 == 0,
				"Tree stamps should be padded to the 48px grid."):
			return false
	var layer := TileMapLayer.new()
	layer.tile_set = tile_set
	root.add_child(layer)
	layer.set_cell(Vector2i(2, 3), TILES.SOURCE_STAMP_OAK, Vector2i.ZERO)
	var placed := layer.get_cell_source_id(Vector2i(2, 3)) == TILES.SOURCE_STAMP_OAK
	layer.queue_free()
	return _expect(placed, "A whole oak stamp should be placeable on a TileMapLayer.")


func _check_water_blocks_player(world: Node, water: TileMapLayer) -> bool:
	var player: CharacterBody2D = world.get_node("Player")
	player.set_physics_process(false)
	var water_cell := Vector2i(-1, -1)
	for cell in water.get_used_cells():
		var left: Vector2i = cell + Vector2i(-1, 0)
		if water.get_cell_source_id(left) == -1:
			water_cell = cell
			break
	if not _expect(water_cell != Vector2i(-1, -1), "The creek should have a western shoreline tile."):
		return false
	var water_pos := water.to_global(water.map_to_local(water_cell))
	player.global_position = water_pos + Vector2(-48, 0)
	await physics_frame
	for _i in range(20):
		player.velocity = Vector2(210, 0)
		player.move_and_slide()
		await physics_frame
	return _expect(
		player.global_position.x < water_pos.x - 8.0,
		"Painted creek water should stop the player."
	)


func _floor_peering_matches(tile_data: TileData, terrain_id: int, peering: Dictionary) -> bool:
	return tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_SIDE) == (terrain_id if peering["north"] else -1) \
		and tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE) == (terrain_id if peering["east"] else -1) \
		and tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE) == (terrain_id if peering["south"] else -1) \
		and tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE) == (terrain_id if peering["west"] else -1) \
		and tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER) == (terrain_id if peering["north_east"] else -1) \
		and tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER) == (terrain_id if peering["south_east"] else -1) \
		and tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER) == (terrain_id if peering["south_west"] else -1) \
		and tile_data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER) == (terrain_id if peering["north_west"] else -1)


func _mask_key(peering: Dictionary) -> String:
	return "%s%s%s%s%s%s%s%s" % [
		peering["north"], peering["east"], peering["south"], peering["west"],
		peering["north_east"], peering["south_east"], peering["south_west"], peering["north_west"],
	]


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
