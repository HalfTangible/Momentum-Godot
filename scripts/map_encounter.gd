extends Resource
class_name MapEncounter

@export var encounter_id: String = ""
@export var cell: Vector2i = Vector2i.ZERO
@export var marker_tint: Color = Color(1.0, 0.78, 0.54)
@export var enemy_names: PackedStringArray = PackedStringArray()
@export var victory_event_id: StringName = &""
