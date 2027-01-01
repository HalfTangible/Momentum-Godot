extends Node

signal dialogue_started(tree_id: StringName)
signal choice_selected(tree_id: StringName, branch_id: StringName, choice_id: StringName)
signal dialogue_finished(tree_id: StringName)

const CATALOG: DialogueCatalog = preload("res://data/dialogue/dialogue_catalog.tres")
const DIALOGUE_UI_SCRIPT = preload("res://scripts/dialogue_ui.gd")
const MAX_AUTOMATIC_BRANCH_HOPS := 128

var _trees: Dictionary = {}
var _active_tree: DialogueTree
var _branches: Dictionary = {}
var _current_branch: DialogueBranch
var _current_box_index := 0
var _current_choices: Array[DialogueChoice] = []
var _dialogue_ui: DialogueUI
var _waiting_for_choice := false


func _ready() -> void:
	for tree in CATALOG.trees:
		call("register_tree", tree)


func register_tree(tree: DialogueTree) -> bool:
	if tree == null:
		push_error("Cannot register an empty dialogue tree.")
		return false
	var tree_id := str(tree.tree_id).strip_edges()
	if tree_id.is_empty():
		push_error("A dialogue tree must have a tree_id.")
		return false
	if _trees.has(tree_id):
		push_error("Duplicate dialogue tree ID: %s" % tree_id)
		return false
	var branches: Dictionary = {}
	for branch in tree.branches:
		if branch == null:
			push_error("Dialogue tree %s contains an empty branch." % tree_id)
			return false
		var branch_id := str(branch.branch_id).strip_edges()
		if branch_id.is_empty() or branches.has(branch_id):
			push_error("Dialogue tree %s has a missing or duplicate branch_id." % tree_id)
			return false
		for box in branch.boxes:
			if box == null or str(box.text).strip_edges().is_empty():
				push_error("Dialogue branch %s has an empty dialogue box." % branch_id)
				return false
		var choice_ids: Dictionary = {}
		for choice in branch.choices:
			if choice == null or str(choice.choice_id).strip_edges().is_empty() \
					or str(choice.text).strip_edges().is_empty():
				push_error("Dialogue branch %s has a choice without an ID or text." % branch_id)
				return false
			var choice_id := str(choice.choice_id)
			if choice_ids.has(choice_id):
				push_error("Dialogue branch %s has duplicate choice ID %s." % [branch_id, choice_id])
				return false
			choice_ids[choice_id] = true
			for flag_id in choice.required_flags:
				if str(flag_id).strip_edges().is_empty() or not choice.required_flags[flag_id] is bool:
					push_error("Dialogue choice %s has an invalid required flag." % choice_id)
					return false
			for flag_id in choice.set_flags:
				if str(flag_id).strip_edges().is_empty() or not choice.set_flags[flag_id] is bool:
					push_error("Dialogue choice %s has an invalid flag effect." % choice_id)
					return false
		branches[branch_id] = branch
	var start_id := str(tree.starting_branch_id)
	if not branches.has(start_id):
		push_error("Dialogue tree %s starts at missing branch %s." % [tree_id, start_id])
		return false
	for branch in tree.branches:
		var next_id := str(branch.next_branch_id)
		if not next_id.is_empty() and not branches.has(next_id):
			push_error("Dialogue branch %s links to missing branch %s." % [branch.branch_id, next_id])
			return false
		for choice in branch.choices:
			var target_id := str(choice.target_branch_id)
			if not target_id.is_empty() and not branches.has(target_id):
				push_error("Dialogue choice %s links to missing branch %s." % [choice.choice_id, target_id])
				return false
	_trees[tree_id] = tree
	return true


func get_dialogue_tree(tree_id: StringName) -> DialogueTree:
	return _trees.get(str(tree_id), null)


func get_dialogue_trees() -> Array[DialogueTree]:
	var trees: Array[DialogueTree] = []
	for tree in _trees.values():
		trees.append(tree)
	return trees


func is_dialogue_active() -> bool:
	return _active_tree != null


func current_tree_id() -> StringName:
	if _active_tree == null:
		return &""
	return _active_tree.tree_id


func current_speaker_name() -> String:
	if _dialogue_ui == null or not is_instance_valid(_dialogue_ui):
		return ""
	return _dialogue_ui.current_speaker_name()


func current_dialogue_text() -> String:
	if _dialogue_ui == null or not is_instance_valid(_dialogue_ui):
		return ""
	return _dialogue_ui.current_dialogue_text()


func is_waiting_for_choice() -> bool:
	return is_dialogue_active() and _waiting_for_choice


func current_choice_texts() -> PackedStringArray:
	if _dialogue_ui == null or not is_instance_valid(_dialogue_ui):
		return PackedStringArray()
	return _dialogue_ui.current_choice_texts()


func focused_choice_index() -> int:
	if _dialogue_ui == null or not is_instance_valid(_dialogue_ui):
		return -1
	return _dialogue_ui.focused_choice_index()


func move_choice_focus(delta: int) -> void:
	if _dialogue_ui == null or not is_instance_valid(_dialogue_ui):
		return
	_dialogue_ui.move_choice_focus(delta)


func confirm_focused_choice() -> void:
	if _dialogue_ui == null or not is_instance_valid(_dialogue_ui):
		return
	_dialogue_ui.confirm_focused_choice()


func start_dialogue(tree_id_or_resource: Variant) -> bool:
	if is_dialogue_active():
		push_error("Cannot start a dialogue while another dialogue is active.")
		return false
	var tree: DialogueTree
	if tree_id_or_resource is DialogueTree:
		var requested_tree: DialogueTree = tree_id_or_resource
		tree = get_dialogue_tree(requested_tree.tree_id)
		if tree != requested_tree:
			push_error("Dialogue tree %s must be registered before it can be started." % requested_tree.tree_id)
			return false
	else:
		tree = get_dialogue_tree(StringName(str(tree_id_or_resource)))
	if tree == null:
		push_error("Cannot start an unknown dialogue tree: %s" % str(tree_id_or_resource))
		return false
	_active_tree = tree
	_branches.clear()
	for branch in tree.branches:
		_branches[str(branch.branch_id)] = branch
	_dialogue_ui = DIALOGUE_UI_SCRIPT.new()
	_dialogue_ui.continue_requested.connect(advance_dialogue)
	_dialogue_ui.choice_selected.connect(choose_dialogue_option)
	get_tree().root.add_child(_dialogue_ui)
	dialogue_started.emit(tree.tree_id)
	_enter_branch(tree.starting_branch_id)
	return true


func advance_dialogue() -> void:
	if _active_tree == null or _waiting_for_choice or _current_branch == null:
		return
	_current_box_index += 1
	if _current_box_index < _current_branch.boxes.size():
		_dialogue_ui.show_box(_current_branch.boxes[_current_box_index])
	else:
		_finish_branch()


func choose_dialogue_option(index: int) -> bool:
	if _active_tree == null or not _waiting_for_choice \
			or index < 0 or index >= _current_choices.size():
		return false
	var choice := _current_choices[index]
	for flag_id in choice.set_flags:
		var key := StringName(str(flag_id))
		var value: Variant = choice.set_flags[flag_id]
		if not value is bool:
			push_error("Dialogue choice %s has a non-boolean flag value for %s." % [choice.choice_id, key])
			return false
	if not choice.set_flags.is_empty():
		QuestManager.set_flags(choice.set_flags)
		for flag_id in choice.set_flags:
			var key := StringName(str(flag_id))
			if QuestManager.get_flag(key) != bool(choice.set_flags[flag_id]):
				push_error("Could not apply flags for dialogue choice %s." % choice.choice_id)
				return false
	choice_selected.emit(_active_tree.tree_id, _current_branch.branch_id, choice.choice_id)
	_waiting_for_choice = false
	_current_choices.clear()
	if choice.target_branch_id.is_empty():
		_end_dialogue()
	else:
		_enter_branch(choice.target_branch_id)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not is_dialogue_active():
		return
	if _waiting_for_choice:
		if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next"):
			move_choice_focus(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_focus_prev"):
			move_choice_focus(-1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_accept"):
			confirm_focused_choice()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		advance_dialogue()
		get_viewport().set_input_as_handled()


func _enter_branch(branch_id: StringName) -> void:
	var next_id := str(branch_id)
	for _hop in range(MAX_AUTOMATIC_BRANCH_HOPS):
		if next_id.is_empty():
			_end_dialogue()
			return
		_current_branch = _branches.get(next_id, null)
		if _current_branch == null:
			push_error("Dialogue tree %s entered missing branch %s." % [_active_tree.tree_id, next_id])
			_end_dialogue()
			return
		_current_box_index = 0
		if not _current_branch.boxes.is_empty():
			_waiting_for_choice = false
			_dialogue_ui.show_box(_current_branch.boxes[0])
			return
		_current_choices = _available_choices(_current_branch)
		if not _current_choices.is_empty():
			_waiting_for_choice = true
			_dialogue_ui.show_choices(_current_branch.choice_prompt, _current_choices)
			return
		next_id = str(_current_branch.next_branch_id)
	var tree_id := _active_tree.tree_id
	push_error("Dialogue tree %s exceeded the automatic branch limit; check for a branch loop." % tree_id)
	_end_dialogue()


func _finish_branch() -> void:
	_current_choices = _available_choices(_current_branch)
	if not _current_choices.is_empty():
		_waiting_for_choice = true
		_dialogue_ui.show_choices(_current_branch.choice_prompt, _current_choices)
	elif not _current_branch.next_branch_id.is_empty():
		_enter_branch(_current_branch.next_branch_id)
	else:
		_end_dialogue()


func _available_choices(branch: DialogueBranch) -> Array[DialogueChoice]:
	var available: Array[DialogueChoice] = []
	for choice in branch.choices:
		var matches := true
		for flag_id in choice.required_flags:
			var key := StringName(str(flag_id))
			if QuestManager.get_flag(key) != bool(choice.required_flags[flag_id]):
				matches = false
				break
		if matches:
			available.append(choice)
	return available


func _end_dialogue() -> void:
	if _active_tree == null:
		return
	var finished_tree_id := _active_tree.tree_id
	if _dialogue_ui != null and is_instance_valid(_dialogue_ui):
		_dialogue_ui.queue_free()
	_active_tree = null
	_current_branch = null
	_current_choices.clear()
	_waiting_for_choice = false
	dialogue_finished.emit(finished_tree_id)
