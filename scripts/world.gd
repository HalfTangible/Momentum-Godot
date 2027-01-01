extends "res://scripts/overworld.gd"

## Forest overworld. Story, quest, and encounter IDs live on the map definition.

const FOREST_MAP := preload("res://data/maps/forest.tres")


func _prepare_map() -> void:
	if map_definition == null:
		map_definition = FOREST_MAP
	super._prepare_map()
