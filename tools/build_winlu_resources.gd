extends SceneTree

## Builds the shared Winlu TileSet, map template, and baked overworld scene.

const AUTOTILE := preload("res://scripts/winlu_autotile.gd")
const TILES := preload("res://scripts/winlu_tiles.gd")

const TILESET_PATH := TILES.TILESET_PATH
const TEMPLATE_PATH := "res://scenes/maps/map_template.tscn"
const WORLD_PATH := "res://scenes/world.tscn"

const FULL_TILE := [
	Vector2(-24, -24),
	Vector2(24, -24),
	Vector2(24, 24),
	Vector2(-24, 24),
]


func _initialize() -> void:
	call_deferred("_build")


func _build() -> void:
	var tile_set := _build_tileset()
	var tileset_error := ResourceSaver.save(tile_set, TILESET_PATH)
	if tileset_error != OK:
		push_error("Failed to save TileSet: %s" % tileset_error)
		quit(1)
		return

	# Rebuild only the shared TileSet. scenes/world.tscn is hand-painted and must
	# keep its existing tile_map_data, including water cells on source 3.
	print("Wrote ", TILESET_PATH)
	quit()


func _build_tileset() -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILES.TILE_SIZE, TILES.TILE_SIZE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 1)

	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(TILES.TERRAIN_SET_FLOOR, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Grass", Color(0.27, 0.57, 0.42))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Dirt Path", Color(0.55, 0.42, 0.28))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Stone", Color(0.45, 0.48, 0.52))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Cobble", Color(0.50, 0.46, 0.38))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Water", Color(0.22, 0.48, 0.72))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Wall Top", Color(0.38, 0.40, 0.44))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Deep Water", Color(0.12, 0.28, 0.52))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Shallow Water", Color(0.32, 0.62, 0.78))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Ice", Color(0.62, 0.78, 0.88))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Dark Water", Color(0.16, 0.36, 0.48))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Dirt Water", Color(0.28, 0.46, 0.58))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Swamp", Color(0.28, 0.40, 0.32))
	_add_terrain(tile_set, TILES.TERRAIN_SET_FLOOR, "Lava", Color(0.78, 0.32, 0.12))

	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(TILES.TERRAIN_SET_WALL, TileSet.TERRAIN_MODE_MATCH_SIDES)
	_add_terrain(tile_set, TILES.TERRAIN_SET_WALL, "Wall Face", Color(0.33, 0.36, 0.34))

	_add_floor_source(tile_set, TILES.SOURCE_GRASS, "res://assets/tiles/winlu/generated/grass_autotiles.png", TILES.TERRAIN_GRASS, false)
	_add_floor_source(tile_set, TILES.SOURCE_DIRT, "res://assets/tiles/winlu/generated/dirt_autotiles.png", TILES.TERRAIN_DIRT, false)
	_add_floor_source(tile_set, TILES.SOURCE_STONE, "res://assets/tiles/winlu/generated/stone_autotiles.png", TILES.TERRAIN_STONE, false)
	_add_floor_source(tile_set, TILES.SOURCE_WATER, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_WATER], TILES.TERRAIN_WATER, true, true)
	_add_floor_source(tile_set, TILES.SOURCE_COBBLE, "res://assets/tiles/winlu/generated/cobble_autotiles.png", TILES.TERRAIN_COBBLE, false)
	_add_floor_source(tile_set, TILES.SOURCE_WALL_TOP, "res://assets/tiles/winlu/generated/wall_stone_top_autotiles.png", TILES.TERRAIN_WALL_TOP, true)
	_add_wall_source(tile_set, TILES.SOURCE_WALL_SIDE, "res://assets/tiles/winlu/generated/wall_stone_side_autotiles.png")

	_add_prop_source(tile_set, TILES.SOURCE_A5, "res://assets/tiles/winlu/tilesets/Fantasy_Outside_A5.png", 8, 16, "a5")
	_add_prop_source(tile_set, TILES.SOURCE_B, "res://assets/tiles/winlu/tilesets/Fantasy_Outside_B.png", 16, 16, "props")
	_add_prop_source(tile_set, TILES.SOURCE_C, "res://assets/tiles/winlu/tilesets/Fantasy_Outside_C.png", 16, 16, "props")
	_add_prop_source(tile_set, TILES.SOURCE_D, "res://assets/tiles/winlu/tilesets/Fantasy_Outside_D.png", 16, 16, "props")
	_add_prop_source(tile_set, TILES.SOURCE_ROOFS, "res://assets/tiles/winlu/tilesets/Fantasy_Roofs.png", 16, 16, "overhead")
	_add_prop_source(tile_set, TILES.SOURCE_ROOFS_2, "res://assets/tiles/winlu/tilesets/Fantasy_Roofs_2.png", 16, 16, "overhead")
	_add_prop_source(tile_set, TILES.SOURCE_CLIFF_DECOR, "res://assets/tiles/winlu/characters/!$Cliff_decoration.png", 9, 12, "props")
	_add_stamp_source(tile_set, TILES.SOURCE_STAMP_OAK, "res://assets/tiles/winlu/generated/stamp_tree_oak.png", true)
	_add_stamp_source(tile_set, TILES.SOURCE_STAMP_PINE, "res://assets/tiles/winlu/generated/stamp_tree_pine.png", true)
	_add_stamp_source(tile_set, TILES.SOURCE_STAMP_ROUND, "res://assets/tiles/winlu/generated/stamp_tree_round.png", true)
	_add_stamp_source(tile_set, TILES.SOURCE_STAMP_SMALL, "res://assets/tiles/winlu/generated/stamp_tree_small.png", true)
	_add_floor_source(tile_set, TILES.SOURCE_DEEP_WATER, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_DEEP_WATER], TILES.TERRAIN_DEEP_WATER, true, true)
	_add_floor_source(tile_set, TILES.SOURCE_SHALLOW_WATER, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_SHALLOW_WATER], TILES.TERRAIN_SHALLOW_WATER, true, true)
	_add_floor_source(tile_set, TILES.SOURCE_ICE, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_ICE], TILES.TERRAIN_ICE, true, true)
	_add_floor_source(tile_set, TILES.SOURCE_DARK_WATER, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_DARK_WATER], TILES.TERRAIN_DARK_WATER, true, true)
	_add_floor_source(tile_set, TILES.SOURCE_DIRT_WATER, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_DIRT_WATER], TILES.TERRAIN_DIRT_WATER, true, true)
	_add_floor_source(tile_set, TILES.SOURCE_SWAMP, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_SWAMP], TILES.TERRAIN_SWAMP, true, true)
	_add_floor_source(tile_set, TILES.SOURCE_LAVA, TILES.ANIMATED_LIQUID_PATHS[TILES.SOURCE_LAVA], TILES.TERRAIN_LAVA, true, true)
	for source_id in TILES.WATERFALL_SOURCES:
		_add_waterfall_source(tile_set, source_id, TILES.WATERFALL_PATHS[source_id])
	return tile_set


func _add_terrain(tile_set: TileSet, terrain_set: int, terrain_name: String, color: Color) -> void:
	tile_set.add_terrain(terrain_set)
	var terrain_id := tile_set.get_terrains_count(terrain_set) - 1
	tile_set.set_terrain_name(terrain_set, terrain_id, terrain_name)
	tile_set.set_terrain_color(terrain_set, terrain_id, color)


func _add_floor_source(
		tile_set: TileSet,
		source_id: int,
		path: String,
		terrain_id: int,
		solid: bool,
		animated: bool = false
	) -> void:
	var atlas := _make_atlas(path)
	tile_set.add_source(atlas, source_id)
	for shape in range(48):
		var coords: Vector2i = AUTOTILE.atlas_coords_for_shape(shape)
		atlas.create_tile(coords)
		var tile_data := atlas.get_tile_data(coords, 0)
		var peering: Dictionary = AUTOTILE.floor_peering_from_shape(shape)
		if not peering.is_empty():
			tile_data.terrain_set = TILES.TERRAIN_SET_FLOOR
			tile_data.terrain = terrain_id
			_apply_floor_peering(tile_data, terrain_id, peering)
		if solid:
			_add_full_collision(tile_data)
		if animated:
			_set_liquid_animation(atlas, coords)


func _set_liquid_animation(atlas: TileSetAtlasSource, coords: Vector2i) -> void:
	# Frame 0 stays on the original 8x6 grid. Frames 1 and 2 sit 6 and 12 rows below.
	atlas.set_tile_animation_columns(coords, 1)
	atlas.set_tile_animation_separation(coords, TILES.ANIMATION_SEPARATION)
	atlas.set_tile_animation_speed(coords, TILES.ANIMATION_SPEED)
	atlas.set_tile_animation_frames_count(coords, TILES.ANIMATION_FRAMES)


func _add_waterfall_source(tile_set: TileSet, source_id: int, path: String) -> void:
	var texture: Texture2D = load(path)
	if texture == null:
		push_error("Missing waterfall texture: " + path)
		return
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(TILES.TILE_SIZE * 2, TILES.TILE_SIZE)
	tile_set.add_source(atlas, source_id)
	atlas.create_tile(Vector2i.ZERO)
	atlas.set_tile_animation_columns(Vector2i.ZERO, 1)
	atlas.set_tile_animation_separation(Vector2i.ZERO, Vector2i.ZERO)
	atlas.set_tile_animation_speed(Vector2i.ZERO, TILES.ANIMATION_SPEED)
	atlas.set_tile_animation_frames_count(Vector2i.ZERO, TILES.ANIMATION_FRAMES)
	var tile_data := atlas.get_tile_data(Vector2i.ZERO, 0)
	if tile_data.get_collision_polygons_count(0) == 0:
		tile_data.add_collision_polygon(0)
	tile_data.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-48, -24),
		Vector2(48, -24),
		Vector2(48, 24),
		Vector2(-48, 24),
	]))


func _add_wall_source(tile_set: TileSet, source_id: int, path: String) -> void:
	var atlas := _make_atlas(path)
	tile_set.add_source(atlas, source_id)
	for north in [false, true]:
		for east in [false, true]:
			for south in [false, true]:
				for west in [false, true]:
					var shape: int = AUTOTILE.wall_shape_from_neighbors(north, east, south, west)
					var coords: Vector2i = AUTOTILE.atlas_coords_for_wall_shape(shape)
					if not atlas.has_tile(coords):
						atlas.create_tile(coords)
					var tile_data := atlas.get_tile_data(coords, 0)
					tile_data.terrain_set = TILES.TERRAIN_SET_WALL
					tile_data.terrain = TILES.TERRAIN_WALL_SIDE
					tile_data.set_terrain_peering_bit(
						TileSet.CELL_NEIGHBOR_TOP_SIDE,
						TILES.TERRAIN_WALL_SIDE if north else -1
					)
					tile_data.set_terrain_peering_bit(
						TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
						TILES.TERRAIN_WALL_SIDE if east else -1
					)
					tile_data.set_terrain_peering_bit(
						TileSet.CELL_NEIGHBOR_BOTTOM_SIDE,
						TILES.TERRAIN_WALL_SIDE if south else -1
					)
					tile_data.set_terrain_peering_bit(
						TileSet.CELL_NEIGHBOR_LEFT_SIDE,
						TILES.TERRAIN_WALL_SIDE if west else -1
					)
					_add_full_collision(tile_data)


func _add_stamp_source(tile_set: TileSet, source_id: int, path: String, solid: bool) -> void:
	var texture: Texture2D = load(path)
	if texture == null:
		push_error("Missing stamp texture: " + path)
		return
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(texture.get_width(), texture.get_height())
	tile_set.add_source(atlas, source_id)
	# Region size is the whole stamp, so the atlas contains a single tile.
	atlas.create_tile(Vector2i.ZERO)
	var tile_data := atlas.get_tile_data(Vector2i.ZERO, 0)
	tile_data.y_sort_origin = int(texture.get_height() / 2) - 8
	if solid:
		_add_trunk_collision_from_image(tile_data, _texture_image(texture), Vector2i.ZERO, atlas.texture_region_size)


func _add_trunk_collision_from_image(
		tile_data: TileData,
		image: Image,
		origin: Vector2i,
		size: Vector2i
	) -> void:
	var bounds := _opaque_bounds(image, origin, size)
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return
	# Collision polygons are relative to the tile center. Fit the box to the
	# drawn root pixels instead of the bottom of the tile or stamp.
	var local_bottom := float(bounds.position.y + bounds.size.y) - float(size.y) * 0.5
	var local_top := local_bottom - 16.0
	var root_top := float(bounds.position.y) - float(size.y) * 0.5
	if local_top < root_top:
		local_top = root_top
	var center_x := float(bounds.position.x) + float(bounds.size.x) * 0.5 - float(size.x) * 0.5
	var half_w := clampf(float(bounds.size.x) * 0.35, 8.0, 16.0)
	if tile_data.get_collision_polygons_count(0) == 0:
		tile_data.add_collision_polygon(0)
	tile_data.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(center_x - half_w, local_top),
		Vector2(center_x + half_w, local_top),
		Vector2(center_x + half_w, local_bottom),
		Vector2(center_x - half_w, local_bottom),
	]))


func _opaque_bounds(image: Image, origin: Vector2i, size: Vector2i) -> Rect2i:
	var min_x := size.x
	var min_y := size.y
	var max_x := -1
	var max_y := -1
	for y in range(size.y):
		for x in range(size.x):
			if image.get_pixel(origin.x + x, origin.y + y).a <= 0.08:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i()
	# Use the lowest band of opaque pixels so the box sits on the roots,
	# not the whole canopy width.
	var band_top := maxi(min_y, max_y - 15)
	var band_min_x := size.x
	var band_max_x := -1
	for y in range(band_top, max_y + 1):
		for x in range(size.x):
			if image.get_pixel(origin.x + x, origin.y + y).a <= 0.08:
				continue
			band_min_x = mini(band_min_x, x)
			band_max_x = maxi(band_max_x, x)
	if band_max_x < 0:
		return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	return Rect2i(band_min_x, band_top, band_max_x - band_min_x + 1, max_y - band_top + 1)


func _add_prop_source(
		tile_set: TileSet,
		source_id: int,
		path: String,
		columns: int,
		rows: int,
		kind: String
	) -> void:
	var atlas := _make_atlas(path)
	tile_set.add_source(atlas, source_id)
	var image := _texture_image(atlas.texture)
	for y in range(rows):
		for x in range(columns):
			var coords := Vector2i(x, y)
			var stats := _tile_stats(image, coords)
			if stats["opaque"] < 24:
				continue
			atlas.create_tile(coords)
			var tile_data := atlas.get_tile_data(coords, 0)
			if kind != "overhead":
				# Sort near the tile bottom so props share a baseline with the player.
				tile_data.y_sort_origin = 16
			if _prop_should_collide(kind, coords, stats):
				_add_full_collision(tile_data)
	if source_id == TILES.SOURCE_D:
		_apply_tree_rects(atlas, image, _d_tree_rects())
	elif source_id == TILES.SOURCE_C:
		_apply_tree_rects(atlas, image, _c_tree_rects())


func _make_atlas(path: String) -> TileSetAtlasSource:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(path)
	atlas.texture_region_size = Vector2i(TILES.TILE_SIZE, TILES.TILE_SIZE)
	if atlas.texture == null:
		push_error("Missing texture: " + path)
	return atlas


func _texture_image(texture: Texture2D) -> Image:
	if texture == null:
		return Image.create(TILES.TILE_SIZE, TILES.TILE_SIZE, false, Image.FORMAT_RGBA8)
	var image := texture.get_image()
	if image == null:
		return Image.create(texture.get_width(), texture.get_height(), false, Image.FORMAT_RGBA8)
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _tile_stats(image: Image, coords: Vector2i) -> Dictionary:
	var opaque := 0
	var bottom := 0
	var origin := coords * TILES.TILE_SIZE
	for y in range(TILES.TILE_SIZE):
		for x in range(TILES.TILE_SIZE):
			var pixel := image.get_pixel(origin.x + x, origin.y + y)
			if pixel.a > 0.08:
				opaque += 1
				if y >= 32:
					bottom += 1
	return {"opaque": opaque, "bottom": bottom}


func _d_tree_rects() -> Array[Rect2i]:
	# Whole Winlu D-sheet trees and tall stumps, in atlas tiles.
	return [
		Rect2i(0, 0, 3, 4),
		Rect2i(3, 0, 1, 2),
		Rect2i(4, 0, 3, 2),
		Rect2i(3, 2, 4, 4),
		Rect2i(0, 5, 1, 3),
		Rect2i(1, 5, 1, 3),
		Rect2i(2, 5, 1, 3),
		Rect2i(3, 5, 1, 3),
		Rect2i(7, 5, 1, 2),
		Rect2i(5, 8, 2, 3),
		Rect2i(0, 9, 4, 4),
		Rect2i(0, 13, 3, 3),
		Rect2i(4, 13, 1, 3),
		Rect2i(5, 11, 3, 5),
	]


func _c_tree_rects() -> Array[Rect2i]:
	return [
		Rect2i(5, 0, 1, 4),
		Rect2i(7, 0, 1, 2),
	]


func _apply_tree_rects(atlas: TileSetAtlasSource, image: Image, rects: Array[Rect2i]) -> void:
	for rect in rects:
		var max_y := rect.position.y + rect.size.y - 1
		for y in range(rect.size.y):
			for x in range(rect.size.x):
				var coords := rect.position + Vector2i(x, y)
				if not atlas.has_tile(coords):
					continue
				var tile_data := atlas.get_tile_data(coords, 0)
				# Every tile of a tall tree sorts at the trunk baseline.
				tile_data.y_sort_origin = 16 + (max_y - coords.y) * TILES.TILE_SIZE
				_clear_collision(tile_data)
				if coords.y == max_y and int(_tile_stats(image, coords)["opaque"]) >= 80:
					_add_trunk_collision_from_image(
						tile_data,
						image,
						coords * TILES.TILE_SIZE,
						Vector2i(TILES.TILE_SIZE, TILES.TILE_SIZE)
					)


func _clear_collision(tile_data: TileData) -> void:
	for polygon_index in range(tile_data.get_collision_polygons_count(0) - 1, -1, -1):
		tile_data.remove_collision_polygon(0, polygon_index)


func _prop_should_collide(kind: String, coords: Vector2i, stats: Dictionary) -> bool:
	match kind:
		"overhead":
			return false
		"a5":
			return coords.y >= 13
		"props":
			return int(stats["bottom"]) >= 180 and int(stats["opaque"]) >= 300
		_:
			return false


func _apply_floor_peering(tile_data: TileData, terrain_id: int, peering: Dictionary) -> void:
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_TOP_SIDE, terrain_id, peering["north"])
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_RIGHT_SIDE, terrain_id, peering["east"])
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, terrain_id, peering["south"])
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_LEFT_SIDE, terrain_id, peering["west"])
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER, terrain_id, peering["north_east"])
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER, terrain_id, peering["south_east"])
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, terrain_id, peering["south_west"])
	_set_peering(tile_data, TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, terrain_id, peering["north_west"])


func _set_peering(tile_data: TileData, neighbor: int, terrain_id: int, enabled: bool) -> void:
	tile_data.set_terrain_peering_bit(neighbor, terrain_id if enabled else -1)


func _add_full_collision(tile_data: TileData) -> void:
	if tile_data.get_collision_polygons_count(0) == 0:
		tile_data.add_collision_polygon(0)
	tile_data.set_collision_polygon_points(0, 0, PackedVector2Array(FULL_TILE))


func _save_template(tile_set: TileSet) -> void:
	var root := _make_map_root("Map", load("res://scripts/map_runtime.gd"), tile_set, true)
	_fill_grass(root.get_node("Ground"))
	_pack_scene(root, TEMPLATE_PATH)


func _save_world(tile_set: TileSet) -> void:
	var root := _make_map_root("World", load("res://scripts/world.gd"), tile_set, true)
	_fill_grass(root.get_node("Ground"))
	_paint_world_paths(root.get_node("Paths"))
	_paint_world_water(root.get_node("Water"))
	_paint_world_accents(root.get_node("Detail"))
	_pack_scene(root, WORLD_PATH)


func _make_map_root(root_name: String, script: Script, tile_set: TileSet, y_sort: bool) -> Node2D:
	var root := Node2D.new()
	root.name = root_name
	root.set_script(script)
	root.y_sort_enabled = y_sort
	_add_layer(root, "Ground", tile_set, 0, false)
	_add_layer(root, "Paths", tile_set, 1, false)
	_add_layer(root, "Water", tile_set, 2, false)
	_add_layer(root, "Cliffs", tile_set, 3, false)
	_add_layer(root, "Detail", tile_set, 3, false)
	_add_layer(root, "Props", tile_set, 4, true)
	_add_layer(root, "Overhead", tile_set, 8, false)
	return root


func _add_layer(root: Node2D, layer_name: String, tile_set: TileSet, z: int, y_sort: bool) -> void:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.collision_enabled = true
	layer.z_index = z
	layer.y_sort_enabled = y_sort
	root.add_child(layer)
	layer.owner = root


func _fill_grass(layer: TileMapLayer) -> void:
	var fill: Vector2i = AUTOTILE.atlas_coords_for_shape(0)
	for y in range(TILES.TEMPLATE_MAP_SIZE.y):
		for x in range(TILES.TEMPLATE_MAP_SIZE.x):
			layer.set_cell(Vector2i(x, y), TILES.SOURCE_GRASS, fill)


func _paint_world_paths(layer: TileMapLayer) -> void:
	var dirt := _dirt_cells()
	var stone := _stone_cells()
	layer.set_cells_terrain_connect(dirt, TILES.TERRAIN_SET_FLOOR, TILES.TERRAIN_DIRT)
	layer.set_cells_terrain_connect(stone, TILES.TERRAIN_SET_FLOOR, TILES.TERRAIN_STONE)


func _paint_world_water(layer: TileMapLayer) -> void:
	layer.set_cells_terrain_connect(_water_cells(), TILES.TERRAIN_SET_FLOOR, TILES.TERRAIN_WATER)


func _paint_world_accents(layer: TileMapLayer) -> void:
	var accents := [
		Vector2i(4, 4), Vector2i(11, 3), Vector2i(18, 5), Vector2i(7, 15),
		Vector2i(22, 18), Vector2i(33, 19), Vector2i(15, 20), Vector2i(27, 11),
	]
	var dirt := _cell_set(_dirt_cells())
	var stone := _cell_set(_stone_cells())
	var water := _cell_set(_water_cells())
	for cell in accents:
		if dirt.has(cell) or stone.has(cell) or water.has(cell):
			continue
		layer.set_cell(cell, TILES.SOURCE_A5, Vector2i(4, 9))


func _dirt_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	_append_rect(cells, 5, 10, 3, 2)
	_append_rect(cells, 8, 10, 10, 2)
	_append_rect(cells, 16, 6, 2, 6)
	_append_rect(cells, 16, 4, 8, 2)
	_append_rect(cells, 22, 6, 2, 8)
	_append_rect(cells, 10, 12, 2, 6)
	_append_rect(cells, 10, 16, 10, 2)
	_append_rect(cells, 18, 16, 2, 4)
	_append_rect(cells, 24, 12, 8, 2)
	_append_rect(cells, 30, 8, 2, 6)
	return cells


func _stone_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	_append_rect(cells, 26, 17, 5, 4)
	return cells


func _water_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	_append_rect(cells, 32, 4, 5, 3)
	_append_rect(cells, 31, 6, 7, 5)
	_append_rect(cells, 33, 11, 4, 3)
	_append_rect(cells, 34, 18, 4, 3)
	return cells


func _append_rect(cells: Array[Vector2i], x: int, y: int, width: int, height: int) -> void:
	for yy in range(y, y + height):
		for xx in range(x, x + width):
			var cell := Vector2i(xx, yy)
			if not cells.has(cell):
				cells.append(cell)


func _cell_set(cells: Array[Vector2i]) -> Dictionary:
	var lookup := {}
	for cell in cells:
		lookup[cell] = true
	return lookup


func _pack_scene(root: Node, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var packed := PackedScene.new()
	var pack_error := packed.pack(root)
	if pack_error != OK:
		push_error("Failed to pack %s: %s" % [path, pack_error])
		quit(1)
		return
	var save_error := ResourceSaver.save(packed, path)
	if save_error != OK:
		push_error("Failed to save %s: %s" % [path, save_error])
		quit(1)
		return
	root.free()
