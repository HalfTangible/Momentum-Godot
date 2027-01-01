extends Resource
class_name DialogueBranch

@export var branch_id: StringName = &""
@export var boxes: Array[DialogueBox] = []
@export_multiline var choice_prompt: String = ""
@export var choices: Array[DialogueChoice] = []
@export var next_branch_id: StringName = &""
