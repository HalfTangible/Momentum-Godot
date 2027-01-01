extends Resource
class_name QuestObjective

enum TrackingMode { EVENT, FLAG }

@export var objective_id: StringName = &""
@export var description: String = ""
@export var tracking_mode: TrackingMode = TrackingMode.EVENT
@export var event_id: StringName = &""
@export var flag_id: StringName = &""
@export_range(1, 999) var target_count: int = 1
