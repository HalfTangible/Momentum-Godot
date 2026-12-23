class_name WinluTiles
extends RefCounted

## Shared Winlu exterior TileSet identifiers used by maps, tools, and tests.

const TILE_SIZE := 48
const TILESET_PATH := "res://assets/tiles/winlu/winlu_exterior.tres"
const TEMPLATE_MAP_SIZE := Vector2i(40, 24)

const SOURCE_GRASS := 0
const SOURCE_DIRT := 1
const SOURCE_STONE := 2
const SOURCE_WATER := 3
const SOURCE_COBBLE := 4
const SOURCE_WALL_TOP := 5
const SOURCE_WALL_SIDE := 6
const SOURCE_A5 := 7
const SOURCE_B := 8
const SOURCE_C := 9
const SOURCE_D := 10
const SOURCE_ROOFS := 11
const SOURCE_ROOFS_2 := 12
const SOURCE_CLIFF_DECOR := 13
const SOURCE_STAMP_OAK := 14
const SOURCE_STAMP_PINE := 15
const SOURCE_STAMP_ROUND := 16
const SOURCE_STAMP_SMALL := 17

const TERRAIN_SET_FLOOR := 0
const TERRAIN_SET_WALL := 1

const TERRAIN_GRASS := 0
const TERRAIN_DIRT := 1
const TERRAIN_STONE := 2
const TERRAIN_COBBLE := 3
const TERRAIN_WATER := 4
const TERRAIN_WALL_TOP := 5
const TERRAIN_WALL_SIDE := 0

const FLOOR_TERRAIN_SOURCES := {
	TERRAIN_GRASS: SOURCE_GRASS,
	TERRAIN_DIRT: SOURCE_DIRT,
	TERRAIN_STONE: SOURCE_STONE,
	TERRAIN_COBBLE: SOURCE_COBBLE,
	TERRAIN_WATER: SOURCE_WATER,
	TERRAIN_WALL_TOP: SOURCE_WALL_TOP,
}
