extends Resource
class_name QuestDefinition

@export var quest_id: StringName = &""
@export var title: String = "New Quest"
@export_multiline var description: String = ""
@export var objectives: Array[QuestObjective] = []
@export var reward: Dictionary = {}
