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

	var gated = DIALOGUE_TREE_SCRIPT.new()
	gated.tree_id = &"test_flags"
	gated.starting_branch_id = &"ask"
	var ask = DIALOGUE_BRANCH_SCRIPT.new()
	ask.branch_id = &"ask"
	var prompt = DIALOGUE_BOX_SCRIPT.new()
	prompt.speaker_name = "Guide"
	prompt.text = "Have you finished the work?"
	ask.boxes.append(prompt)
	var locked = DIALOGUE_CHOICE_SCRIPT.new()
	locked.choice_id = &"report"
	locked.text = "It is done."
	locked.required_flags = {"quest.done": true}
	locked.target_branch_id = &"done"
	var wait = DIALOGUE_CHOICE_SCRIPT.new()
	wait.choice_id = &"wait"
	wait.text = "Not yet."
	wait.target_branch_id = &""
	ask.choices.append(locked)
	ask.choices.append(wait)
	var done = DIALOGUE_BRANCH_SCRIPT.new()
	done.branch_id = &"done"
	var thanks = DIALOGUE_BOX_SCRIPT.new()
	thanks.speaker_name = "Guide"
	thanks.text = "Then the path is clear."
	done.boxes.append(thanks)
	gated.branches.append(ask)
	gated.branches.append(done)
	if not dialogue_manager.call("register_tree", gated):
		_fail("A flag-gated dialogue tree should register.")
		return
	if dialogue_manager.call("get_dialogue_tree", &"forest_quest_start") == null \
			or dialogue_manager.call("get_dialogue_tree", &"forest_quest_end") == null:
		_fail("The forest quest dialogue trees should be registered from the catalog.")
		return
	if not dialogue_manager.call("start_dialogue", &"test_flags"):
		_fail("The flag-gated tree should start.")
		return
	dialogue_manager.call("advance_dialogue")
	if dialogue_manager.call("choose_dialogue_option", 1):
		_fail("A hidden flag-gated choice should not leave a second selectable option.")
		return
	if not dialogue_manager.call("choose_dialogue_option", 0):
		_fail("The remaining visible choice should still be selectable.")
		return
	if dialogue_manager.call("is_dialogue_active"):
		_fail("Choosing the ungated exit should end the conversation.")
		return
	root.get_node("QuestManager").set_flag(&"quest.done")
	if not dialogue_manager.call("start_dialogue", &"test_flags"):
		_fail("The flag-gated tree should start again after the required flag is set.")
		return
	dialogue_manager.call("advance_dialogue")
	if not dialogue_manager.call("choose_dialogue_option", 0):
		_fail("A choice should appear once its required flags match.")
		return
	if dialogue_manager.current_dialogue_text() != "Then the path is clear.":
		_fail("A flag-gated choice should route to its target branch.")
		return
	dialogue_manager.call("advance_dialogue")
	if dialogue_manager.call("is_dialogue_active"):
		_fail("The flag-gated follow-up branch should finish the conversation.")
		return

	if not dialogue_manager.call("start_dialogue", &"forest_quest_start"):
		_fail("The forest opening dialogue should start from the catalog.")
		return
	if dialogue_manager.current_dialogue_text() \
			!= "The forest paths are marked with trouble. Three encounters stand between me and a quiet wood.":
		_fail("The forest opening should keep its first line.")
		return
	dialogue_manager.call("advance_dialogue")
	if dialogue_manager.current_dialogue_text() != "Are you ready to go?":
		_fail("The forest opening should ask if the player is ready.")
		return
	dialogue_manager.call("advance_dialogue")
	await process_frame
	if not dialogue_manager.call("is_waiting_for_choice") \
			or dialogue_manager.current_choice_texts() != PackedStringArray(["Yes", "No"]):
		_fail("The ready question should present Yes and No.")
		return
	dialogue_manager.call("move_choice_focus", 1)
	dialogue_manager.call("confirm_focused_choice")
	await process_frame
	if dialogue_manager.current_dialogue_text() != "Well, okay, have fun dying":
		_fail("Choosing No with the keyboard should play the reluctant reply.")
		return
	dialogue_manager.call("advance_dialogue")
	if dialogue_manager.current_dialogue_text() != "Fight three battles to prove yourself.":
		_fail("The No branch should continue to the shared closing line.")
		return
	dialogue_manager.call("advance_dialogue")
	if dialogue_manager.call("is_dialogue_active"):
		_fail("The forest opening should finish after the shared closing line.")
		return
	print("Dialogue system checks passed.")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
