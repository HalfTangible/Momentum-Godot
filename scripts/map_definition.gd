extends Resource
class_name MapDefinition

@export var map_id: StringName = &""
@export var spawn_cell: Vector2i = Vector2i(6, 11)
@export var start_quest_on_enter: StringName = &""
@export var start_dialogue_id: StringName = &""
@export var start_dialogue_seen_flag: StringName = &""
@export var end_dialogue_id: StringName = &""
@export var end_dialogue_seen_flag: StringName = &""
@export var end_dialogue_quest_id: StringName = &""
@export var tracker_quest_id: StringName = &""
@export var tracker_objective_id: StringName = &""
@export var encounters: Array[MapEncounter] = []
