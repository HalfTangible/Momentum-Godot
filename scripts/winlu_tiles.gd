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
const SOURCE_DEEP_WATER := 18
const SOURCE_SHALLOW_WATER := 19
const SOURCE_ICE := 20
const SOURCE_DARK_WATER := 21
const SOURCE_DIRT_WATER := 22
const SOURCE_SWAMP := 23
const SOURCE_LAVA := 24
const SOURCE_WATERFALL_WATER := 25
const SOURCE_WATERFALL_ICE := 26
const SOURCE_WATERFALL_DARK := 27
const SOURCE_WATERFALL_SWAMP := 28
const SOURCE_WATERFALL_DIRT := 29

const TERRAIN_SET_FLOOR := 0
const TERRAIN_SET_WALL := 1

const TERRAIN_GRASS := 0
const TERRAIN_DIRT := 1
const TERRAIN_STONE := 2
const TERRAIN_COBBLE := 3
const TERRAIN_WATER := 4
const TERRAIN_WALL_TOP := 5
const TERRAIN_DEEP_WATER := 6
const TERRAIN_SHALLOW_WATER := 7
const TERRAIN_ICE := 8
const TERRAIN_DARK_WATER := 9
const TERRAIN_DIRT_WATER := 10
const TERRAIN_SWAMP := 11
const TERRAIN_LAVA := 12
const TERRAIN_WALL_SIDE := 0

const ANIMATION_FRAMES := 3
const ANIMATION_SPEED := 2.0
const ANIMATION_SEPARATION := Vector2i(0, 5)

const FLOOR_TERRAIN_SOURCES := {
	TERRAIN_GRASS: SOURCE_GRASS,
	TERRAIN_DIRT: SOURCE_DIRT,
	TERRAIN_STONE: SOURCE_STONE,
	TERRAIN_COBBLE: SOURCE_COBBLE,
	TERRAIN_WATER: SOURCE_WATER,
	TERRAIN_WALL_TOP: SOURCE_WALL_TOP,
	TERRAIN_DEEP_WATER: SOURCE_DEEP_WATER,
	TERRAIN_SHALLOW_WATER: SOURCE_SHALLOW_WATER,
	TERRAIN_ICE: SOURCE_ICE,
	TERRAIN_DARK_WATER: SOURCE_DARK_WATER,
	TERRAIN_DIRT_WATER: SOURCE_DIRT_WATER,
	TERRAIN_SWAMP: SOURCE_SWAMP,
	TERRAIN_LAVA: SOURCE_LAVA,
}

const ANIMATED_LIQUID_SOURCES := [
	SOURCE_WATER,
	SOURCE_DEEP_WATER,
	SOURCE_SHALLOW_WATER,
	SOURCE_ICE,
	SOURCE_DARK_WATER,
	SOURCE_DIRT_WATER,
	SOURCE_SWAMP,
	SOURCE_LAVA,
]

const WATERFALL_SOURCES := [
	SOURCE_WATERFALL_WATER,
	SOURCE_WATERFALL_ICE,
	SOURCE_WATERFALL_DARK,
	SOURCE_WATERFALL_SWAMP,
	SOURCE_WATERFALL_DIRT,
]

const ANIMATED_LIQUID_PATHS := {
	SOURCE_WATER: "res://assets/tiles/winlu/generated/water_autotiles.png",
	SOURCE_DEEP_WATER: "res://assets/tiles/winlu/generated/deep_water_autotiles.png",
	SOURCE_SHALLOW_WATER: "res://assets/tiles/winlu/generated/shallow_water_autotiles.png",
	SOURCE_ICE: "res://assets/tiles/winlu/generated/ice_autotiles.png",
	SOURCE_DARK_WATER: "res://assets/tiles/winlu/generated/dark_water_autotiles.png",
	SOURCE_DIRT_WATER: "res://assets/tiles/winlu/generated/dirt_water_autotiles.png",
	SOURCE_SWAMP: "res://assets/tiles/winlu/generated/swamp_autotiles.png",
	SOURCE_LAVA: "res://assets/tiles/winlu/generated/lava_autotiles.png",
}

const WATERFALL_PATHS := {
	SOURCE_WATERFALL_WATER: "res://assets/tiles/winlu/generated/waterfall_water.png",
	SOURCE_WATERFALL_ICE: "res://assets/tiles/winlu/generated/waterfall_ice.png",
	SOURCE_WATERFALL_DARK: "res://assets/tiles/winlu/generated/waterfall_dark.png",
	SOURCE_WATERFALL_SWAMP: "res://assets/tiles/winlu/generated/waterfall_swamp.png",
	SOURCE_WATERFALL_DIRT: "res://assets/tiles/winlu/generated/waterfall_dirt.png",
}
