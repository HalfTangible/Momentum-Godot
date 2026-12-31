extends SceneTree

const DIALOGUE_TREE_SCRIPT = preload("res://scripts/dialogue_tree.gd")
const DIALOGUE_BRANCH_SCRIPT = preload("res://scripts/dialogue_branch.gd")
const DIALOGUE_BOX_SCRIPT = preload("res://scripts/dialogue_box.gd")
const DIALOGUE_CHOICE_SCRIPT = preload("res://scripts/dialogue_choice.gd")


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var dialogue_manager: Node = root.get_node("DialogueManager")
	var tree = DIALOGUE_TREE_SCRIPT.new()
	tree.tree_id = &"test_intro"
	tree.starting_branch_id = &"opening"

	var opening = DIALOGUE_BRANCH_SCRIPT.new()
	opening.branch_id = &"opening"
	var line = DIALOGUE_BOX_SCRIPT.new()
	line.speaker_name = "Guide"
	line.text = "The path is waiting."
	opening.boxes.append(line)
	opening.choice_prompt = "What do you say?"
	var choice = DIALOGUE_CHOICE_SCRIPT.new()
	choice.choice_id = &"ready"
	choice.text = "I'm ready."
	choice.target_branch_id = &"farewell"
	opening.choices.append(choice)

	var farewell = DIALOGUE_BRANCH_SCRIPT.new()
	farewell.branch_id = &"farewell"
	var reply = DIALOGUE_BOX_SCRIPT.new()
	reply.speaker_name = "Guide"
	reply.text = "Then go."
	farewell.boxes.append(reply)
	tree.branches.append(opening)
	tree.branches.append(farewell)

	if not dialogue_manager.call("register_tree", tree):
		_fail("A valid dialogue tree should register.")
		return
	if not dialogue_manager.call("start_dialogue", &"test_intro"):
		_fail("A registered dialogue tree should start by ID.")
		return
	await process_frame
	if not dialogue_manager.call("is_dialogue_active"):
		_fail("The dialogue panel should stay active while a line is being read.")
		return
	dialogue_manager.call("advance_dialogue")
	if not dialogue_manager.call("choose_dialogue_option", 0):
		_fail("A visible dialogue choice should route to its target branch.")
		return
	dialogue_manager.call("advance_dialogue")
	if dialogue_manager.call("is_dialogue_active"):
		_fail("A dialogue should finish when its final branch has no continuation.")
		return
	print("Dialogue system checks passed.")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
