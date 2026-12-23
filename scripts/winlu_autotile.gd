extends RefCounted

## RPG Maker MV/MZ floor autotile helper for expanded Winlu atlases.
## Expanded sheets store shapes 0-47 in an 8x6 grid of 48x48 tiles.

const ATLAS_COLUMNS := 8
const WALL_ATLAS_COLUMNS := 4


static func shape_from_neighbors(
		north: bool,
		east: bool,
		south: bool,
		west: bool,
		north_west: bool,
		north_east: bool,
		south_east: bool,
		south_west: bool
	) -> int:
	north_west = north_west and north and west
	north_east = north_east and north and east
	south_west = south_west and south and west
	south_east = south_east and south and east

	var tl := _quarter_state(north, west, north_west)
	var tr := _quarter_state(north, east, north_east)
	var bl := _quarter_state(south, west, south_west)
	var br := _quarter_state(south, east, south_east)
	if tl == "outer_corner" and tr == "outer_corner" and bl == "outer_corner" and br == "outer_corner":
		return 47

	var coords := [
		_quarter_coords("TL", tl),
		_quarter_coords("TR", tr),
		_quarter_coords("BL", bl),
		_quarter_coords("BR", br),
	]
	return _shape_from_quarters(coords)


static func atlas_coords_for_shape(shape: int) -> Vector2i:
	return Vector2i(shape % ATLAS_COLUMNS, int(shape / ATLAS_COLUMNS))


static func atlas_coords_for_wall_shape(shape: int) -> Vector2i:
	return Vector2i(shape % WALL_ATLAS_COLUMNS, int(shape / WALL_ATLAS_COLUMNS))


static func wall_shape_from_neighbors(north: bool, east: bool, south: bool, west: bool) -> int:
	var coords := [
		Vector2i(2 if west else 0, 2 if north else 0),
		Vector2i(1 if east else 3, 2 if north else 0),
		Vector2i(2 if west else 0, 1 if south else 3),
		Vector2i(1 if east else 3, 1 if south else 3),
	]
	var table := _wall_table()
	for shape in range(table.size()):
		if table[shape] == coords:
			return shape
	return 0


static func floor_peering_from_shape(shape: int) -> Dictionary:
	## Returns the unique MATCH_CORNERS_AND_SIDES neighbor mask for a floor shape.
	## Shape 46 is an unused RPG Maker extra and has no Godot peering mask.
	for bits in range(256):
		var north := bool(bits & 1)
		var east := bool(bits & 2)
		var south := bool(bits & 4)
		var west := bool(bits & 8)
		var north_east := bool(bits & 16)
		var south_east := bool(bits & 32)
		var south_west := bool(bits & 64)
		var north_west := bool(bits & 128)
		if north_east and not (north and east):
			continue
		if south_east and not (south and east):
			continue
		if south_west and not (south and west):
			continue
		if north_west and not (north and west):
			continue
		if shape_from_neighbors(
				north, east, south, west, north_west, north_east, south_east, south_west
			) == shape:
			return {
				"north": north,
				"east": east,
				"south": south,
				"west": west,
				"north_east": north_east,
				"south_east": south_east,
				"south_west": south_west,
				"north_west": north_west,
			}
	return {}


static func _quarter_state(vertical: bool, horizontal: bool, diagonal: bool) -> String:
	if vertical and horizontal and diagonal:
		return "solid"
	if vertical and horizontal and not diagonal:
		return "inner_corner"
	if vertical and not horizontal:
		return "vertical_edge"
	if horizontal and not vertical:
		return "horizontal_edge"
	return "outer_corner"


static func _quarter_coords(corner: String, state: String) -> Vector2i:
	match corner:
		"TL":
			match state:
				"solid":
					return Vector2i(2, 4)
				"inner_corner":
					return Vector2i(2, 0)
				"vertical_edge":
					return Vector2i(0, 4)
				"horizontal_edge":
					return Vector2i(2, 2)
				_:
					return Vector2i(0, 2)
		"TR":
			match state:
				"solid":
					return Vector2i(1, 4)
				"inner_corner":
					return Vector2i(3, 0)
				"vertical_edge":
					return Vector2i(3, 4)
				"horizontal_edge":
					return Vector2i(1, 2)
				_:
					return Vector2i(3, 2)
		"BL":
			match state:
				"solid":
					return Vector2i(2, 3)
				"inner_corner":
					return Vector2i(2, 1)
				"vertical_edge":
					return Vector2i(0, 3)
				"horizontal_edge":
					return Vector2i(2, 5)
				_:
					return Vector2i(0, 5)
		_:
			match state:
				"solid":
					return Vector2i(1, 3)
				"inner_corner":
					return Vector2i(3, 1)
				"vertical_edge":
					return Vector2i(3, 3)
				"horizontal_edge":
					return Vector2i(1, 5)
				_:
					return Vector2i(3, 5)
	return Vector2i.ZERO


static func _shape_from_quarters(coords: Array) -> int:
	var table := _floor_table()
	for shape in range(table.size()):
		if table[shape] == coords:
			return shape
	return 0


static func _floor_table() -> Array:
	return [
		[Vector2i(2, 4), Vector2i(1, 4), Vector2i(2, 3), Vector2i(1, 3)],
		[Vector2i(2, 0), Vector2i(1, 4), Vector2i(2, 3), Vector2i(1, 3)],
		[Vector2i(2, 4), Vector2i(3, 0), Vector2i(2, 3), Vector2i(1, 3)],
		[Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 3), Vector2i(1, 3)],
		[Vector2i(2, 4), Vector2i(1, 4), Vector2i(2, 3), Vector2i(3, 1)],
		[Vector2i(2, 0), Vector2i(1, 4), Vector2i(2, 3), Vector2i(3, 1)],
		[Vector2i(2, 4), Vector2i(3, 0), Vector2i(2, 3), Vector2i(3, 1)],
		[Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 3), Vector2i(3, 1)],
		[Vector2i(2, 4), Vector2i(1, 4), Vector2i(2, 1), Vector2i(1, 3)],
		[Vector2i(2, 0), Vector2i(1, 4), Vector2i(2, 1), Vector2i(1, 3)],
		[Vector2i(2, 4), Vector2i(3, 0), Vector2i(2, 1), Vector2i(1, 3)],
		[Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(1, 3)],
		[Vector2i(2, 4), Vector2i(1, 4), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(2, 0), Vector2i(1, 4), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(2, 4), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 3), Vector2i(1, 3)],
		[Vector2i(0, 4), Vector2i(3, 0), Vector2i(0, 3), Vector2i(1, 3)],
		[Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 3), Vector2i(3, 1)],
		[Vector2i(0, 4), Vector2i(3, 0), Vector2i(0, 3), Vector2i(3, 1)],
		[Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 3), Vector2i(1, 3)],
		[Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 1)],
		[Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 1), Vector2i(1, 3)],
		[Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 3), Vector2i(3, 3)],
		[Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 1), Vector2i(3, 3)],
		[Vector2i(2, 0), Vector2i(3, 4), Vector2i(2, 3), Vector2i(3, 3)],
		[Vector2i(2, 0), Vector2i(3, 4), Vector2i(2, 1), Vector2i(3, 3)],
		[Vector2i(2, 4), Vector2i(1, 4), Vector2i(2, 5), Vector2i(1, 5)],
		[Vector2i(2, 0), Vector2i(1, 4), Vector2i(2, 5), Vector2i(1, 5)],
		[Vector2i(2, 4), Vector2i(3, 0), Vector2i(2, 5), Vector2i(1, 5)],
		[Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 5), Vector2i(1, 5)],
		[Vector2i(0, 4), Vector2i(3, 4), Vector2i(0, 3), Vector2i(3, 3)],
		[Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 5), Vector2i(1, 5)],
		[Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3)],
		[Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(3, 1)],
		[Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)],
		[Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(3, 3)],
		[Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 5), Vector2i(3, 5)],
		[Vector2i(2, 0), Vector2i(3, 4), Vector2i(2, 5), Vector2i(3, 5)],
		[Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 5), Vector2i(1, 5)],
		[Vector2i(0, 4), Vector2i(3, 0), Vector2i(0, 5), Vector2i(1, 5)],
		[Vector2i(0, 2), Vector2i(3, 2), Vector2i(0, 3), Vector2i(3, 3)],
		[Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 5), Vector2i(1, 5)],
		[Vector2i(0, 4), Vector2i(3, 4), Vector2i(0, 5), Vector2i(3, 5)],
		[Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 5), Vector2i(3, 5)],
		[Vector2i(0, 2), Vector2i(3, 2), Vector2i(0, 5), Vector2i(3, 5)],
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	]


static func _wall_table() -> Array:
	return [
		[Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 1), Vector2i(1, 1)],
		[Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 1), Vector2i(1, 1)],
		[Vector2i(2, 0), Vector2i(1, 0), Vector2i(2, 1), Vector2i(1, 1)],
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
		[Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(0, 2), Vector2i(3, 2), Vector2i(0, 1), Vector2i(3, 1)],
		[Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(0, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(3, 1)],
		[Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 3), Vector2i(1, 3)],
		[Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3)],
		[Vector2i(2, 0), Vector2i(1, 0), Vector2i(2, 3), Vector2i(1, 3)],
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 3), Vector2i(1, 3)],
		[Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)],
		[Vector2i(0, 2), Vector2i(3, 2), Vector2i(0, 3), Vector2i(3, 3)],
		[Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 3), Vector2i(3, 3)],
		[Vector2i(0, 0), Vector2i(3, 0), Vector2i(0, 3), Vector2i(3, 3)],
	]
