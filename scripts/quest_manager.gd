extends Node

signal quest_started(quest_id: StringName)
signal objective_updated(quest_id: StringName, objective_id: StringName, progress: int, target: int)
signal quest_completed(quest_id: StringName)
signal quest_turned_in(quest_id: StringName, reward: Dictionary)
signal flag_changed(flag_id: StringName, value: bool)

const CATALOG: QuestCatalog = preload("res://data/quests/quest_catalog.tres")
const SAVE_PATH := "user://quests.json"
const SAVE_VERSION := 1

var save_path := SAVE_PATH
var _definitions: Dictionary = {}
var _quest_states: Dictionary = {}
var _flags: Dictionary = {}


func _ready() -> void:
	for definition in CATALOG.quests:
		call("register_quest", definition)
	load_progress()


func register_quest(definition: QuestDefinition) -> bool:
	if definition == null:
		push_error("Cannot register an empty quest definition.")
		return false
	var quest_id := str(definition.quest_id).strip_edges()
	if quest_id.is_empty():
		push_error("A quest definition must have a quest_id.")
		return false
	if _definitions.has(quest_id):
		push_error("Duplicate quest_id: %s" % quest_id)
		return false
	if definition.objectives.is_empty():
		push_error("Quest %s must have at least one objective." % quest_id)
		return false
	var objective_ids: Dictionary = {}
	for objective in definition.objectives:
		if objective == null:
			push_error("Quest %s contains an empty objective." % quest_id)
			return false
		var objective_id := str(objective.objective_id).strip_edges()
		if objective_id.is_empty() or objective_ids.has(objective_id):
			push_error("Quest %s has a missing or duplicate objective_id." % quest_id)
			return false
		if objective.target_count < 1:
			push_error("Objective %s in quest %s needs a positive target_count." % [objective_id, quest_id])
			return false
		if objective.tracking_mode == QuestObjective.TrackingMode.EVENT \
				and str(objective.event_id).strip_edges().is_empty():
			push_error("Event objective %s in quest %s needs an event_id." % [objective_id, quest_id])
			return false
		if objective.tracking_mode == QuestObjective.TrackingMode.FLAG:
			if str(objective.flag_id).strip_edges().is_empty() or objective.target_count != 1:
				push_error("Flag objective %s in quest %s needs a flag_id and target_count of 1." % [
					objective_id, quest_id
				])
				return false
		objective_ids[objective_id] = true
	_definitions[quest_id] = definition
	return true


func get_quest_definition(quest_id: StringName) -> QuestDefinition:
	return _definitions.get(str(quest_id), null)


func get_quest_definitions() -> Array[QuestDefinition]:
	var definitions: Array[QuestDefinition] = []
	for definition in _definitions.values():
		definitions.append(definition)
	return definitions


func start_quest(quest_id: StringName) -> bool:
	var key := str(quest_id)
	if not _definitions.has(key):
		push_error("Cannot start unknown quest: %s" % key)
		return false
	var state: Dictionary = _state_for(key)
	var previous_state: Dictionary = state.duplicate(true)
	if bool(state["turned_in"]) or bool(state["active"]):
		return false
	state["active"] = true
	for objective in _definitions[key].objectives:
		if objective.tracking_mode == QuestObjective.TrackingMode.FLAG:
			var objective_key := str(objective.objective_id)
			state["progress"][objective_key] = 1 if get_flag(objective.flag_id) else 0
	_quest_states[key] = state
	if not _save_progress():
		_quest_states[key] = previous_state
		return false
	quest_started.emit(StringName(key))
	_emit_completion_if_ready(key, false)
	return true


func record_event(event_id: StringName, amount: int = 1) -> bool:
	var event_key := str(event_id).strip_edges()
	if event_key.is_empty() or amount < 1:
		push_error("record_event requires a non-empty event_id and positive amount.")
		return false
	var previous_states: Dictionary = _quest_states.duplicate(true)
	var objective_updates: Array[Dictionary] = []
	var completed_quests: Array[StringName] = []
	var changed := false
	for quest_id in _definitions:
		var state: Dictionary = _state_for(quest_id)
		if not bool(state["active"]) or bool(state["turned_in"]):
			continue
		var was_complete := _is_complete_from_state(quest_id, state)
		for objective in _definitions[quest_id].objectives:
			if objective.tracking_mode != QuestObjective.TrackingMode.EVENT \
					or str(objective.event_id) != event_key:
				continue
			var objective_key := str(objective.objective_id)
			var old_progress := int(state["progress"].get(objective_key, 0))
			var new_progress := mini(old_progress + amount, objective.target_count)
			if new_progress == old_progress:
				continue
			state["progress"][objective_key] = new_progress
			objective_updates.append({
				"quest_id": StringName(quest_id),
				"objective_id": objective.objective_id,
				"progress": new_progress,
				"target": objective.target_count,
			})
			changed = true
		_quest_states[quest_id] = state
		if not was_complete and _is_complete_from_state(quest_id, state):
			completed_quests.append(StringName(quest_id))
	if changed:
		if not _save_progress():
			_quest_states = previous_states
			return false
		for update in objective_updates:
			objective_updated.emit(
				update["quest_id"], update["objective_id"], update["progress"], update["target"]
			)
		for completed_id in completed_quests:
			quest_completed.emit(completed_id)
	return changed


func set_flag(flag_id: StringName, value: bool = true) -> bool:
	return set_flags({str(flag_id): value})


func set_flags(values: Dictionary) -> bool:
	if values.is_empty():
		return false
	var normalized: Dictionary = {}
	for flag_id in values:
		var key := str(flag_id).strip_edges()
		if key.is_empty() or not values[flag_id] is bool:
			push_error("set_flags requires non-empty flag IDs and boolean values.")
			return false
		normalized[key] = values[flag_id]
	var previous_flags: Dictionary = _flags.duplicate(true)
	var previous_states: Dictionary = _quest_states.duplicate(true)
	var objective_updates: Array[Dictionary] = []
	var completed_quests: Array[StringName] = []
	var changed_flags: Array[StringName] = []
	for key in normalized:
		var value: bool = normalized[key]
		if _flags.has(key) and bool(_flags[key]) == value:
			continue
		if not _flags.has(key) and not value:
			continue
		_flags[key] = value
		changed_flags.append(StringName(key))
	if changed_flags.is_empty():
		return false
	for quest_id in _definitions:
		var state: Dictionary = _state_for(quest_id)
		if not bool(state["active"]) or bool(state["turned_in"]):
			continue
		var was_complete := _is_complete_from_state(quest_id, state)
		for objective in _definitions[quest_id].objectives:
			if objective.tracking_mode != QuestObjective.TrackingMode.FLAG \
					or not normalized.has(str(objective.flag_id)):
				continue
			var objective_key := str(objective.objective_id)
			var progress := 1 if bool(normalized[str(objective.flag_id)]) else 0
			if int(state["progress"].get(objective_key, 0)) == progress:
				continue
			state["progress"][objective_key] = progress
			objective_updates.append({
				"quest_id": StringName(quest_id),
				"objective_id": objective.objective_id,
				"progress": progress,
				"target": objective.target_count,
			})
		_quest_states[quest_id] = state
		if not was_complete and _is_complete_from_state(quest_id, state):
			completed_quests.append(StringName(quest_id))
	if not _save_progress():
		_flags = previous_flags
		_quest_states = previous_states
		return false
	for changed_flag_id in changed_flags:
		flag_changed.emit(changed_flag_id, bool(_flags[str(changed_flag_id)]))
	for update in objective_updates:
		objective_updated.emit(
			update["quest_id"], update["objective_id"], update["progress"], update["target"]
		)
	for completed_id in completed_quests:
		quest_completed.emit(completed_id)
	return true


func get_flag(flag_id: StringName, default_value: bool = false) -> bool:
	return bool(_flags.get(str(flag_id), default_value))


func get_objective_progress(quest_id: StringName, objective_id: StringName) -> int:
	var state: Dictionary = _state_for(str(quest_id))
	return int(state["progress"].get(str(objective_id), 0))


func is_objective_complete(quest_id: StringName, objective_id: StringName) -> bool:
	var definition := get_quest_definition(quest_id)
	if definition == null:
		return false
	for objective in definition.objectives:
		if objective.objective_id == objective_id:
			return get_objective_progress(quest_id, objective_id) >= objective.target_count
	return false


func is_quest_active(quest_id: StringName) -> bool:
	return bool(_state_for(str(quest_id))["active"])


func is_quest_complete(quest_id: StringName) -> bool:
	var key := str(quest_id)
	return _is_complete_from_state(key, _state_for(key))


func can_turn_in(quest_id: StringName) -> bool:
	var key := str(quest_id)
	var state: Dictionary = _state_for(key)
	return _definitions.has(key) \
			and bool(state["active"]) \
			and not bool(state["turned_in"]) \
			and _is_complete_from_state(key, state)


func is_quest_turned_in(quest_id: StringName) -> bool:
	return bool(_state_for(str(quest_id))["turned_in"])


func turn_in_quest(quest_id: StringName) -> bool:
	if not can_turn_in(quest_id):
		return false
	var key := str(quest_id)
	var state: Dictionary = _state_for(key)
	var previous_state: Dictionary = state.duplicate(true)
	state["active"] = false
	state["turned_in"] = true
	_quest_states[key] = state
	if not _save_progress():
		_quest_states[key] = previous_state
		return false
	var reward: Dictionary = _definitions[key].reward.duplicate(true)
	quest_turned_in.emit(StringName(key), reward)
	return true


func reset_progress() -> void:
	_flags.clear()
	_quest_states.clear()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func load_progress() -> bool:
	if not FileAccess.file_exists(save_path):
		return true
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		push_error("Could not open quest save for reading: %s" % FileAccess.get_open_error())
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Quest save is not a valid JSON object: %s" % save_path)
		return false
	if int(parsed.get("version", -1)) != SAVE_VERSION:
		push_error("Unsupported quest save version in %s." % save_path)
		return false
	var saved_flags: Variant = parsed.get("flags", {})
	var saved_quests: Variant = parsed.get("quests", {})
	if not saved_flags is Dictionary or not saved_quests is Dictionary:
		push_error("Quest save has invalid flags or quests data: %s" % save_path)
		return false
	_flags.clear()
	for flag_key in saved_flags:
		_flags[str(flag_key)] = bool(saved_flags[flag_key])
	_quest_states.clear()
	for quest_key in saved_quests:
		var key := str(quest_key)
		if not _definitions.has(key) or not saved_quests[quest_key] is Dictionary:
			continue
		var saved_state: Dictionary = saved_quests[quest_key]
		var saved_progress: Variant = saved_state.get("progress", {})
		if not saved_progress is Dictionary:
			push_error("Invalid objective progress for quest %s." % key)
			return false
		var state := _new_state()
		state["active"] = bool(saved_state.get("active", false))
		state["turned_in"] = bool(saved_state.get("turned_in", false))
		for objective in _definitions[key].objectives:
			var objective_key := str(objective.objective_id)
			state["progress"][objective_key] = clampi(
				int(saved_progress.get(objective_key, 0)), 0, objective.target_count
			)
		_quest_states[key] = state
	return true


func _save_progress() -> bool:
	var directory := save_path.get_base_dir()
	if not directory.is_empty() and not DirAccess.dir_exists_absolute(
			ProjectSettings.globalize_path(directory)):
		var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
		if error != OK:
			push_error("Could not create quest save directory: %s" % error_string(error))
			return false
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not open quest save for writing: %s" % FileAccess.get_open_error())
		return false
	var serialized_states: Dictionary = {}
	for quest_key in _quest_states:
		var state: Dictionary = _quest_states[quest_key]
		serialized_states[quest_key] = {
			"active": bool(state["active"]),
			"turned_in": bool(state["turned_in"]),
			"progress": state["progress"].duplicate(true),
		}
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"flags": _flags.duplicate(true),
		"quests": serialized_states,
	}, "\t"))
	file.flush()
	var write_error := file.get_error()
	if write_error != OK:
		push_error("Could not write quest save: %s" % error_string(write_error))
		return false
	return true


func _state_for(quest_id: String) -> Dictionary:
	if not _quest_states.has(quest_id):
		_quest_states[quest_id] = _new_state()
	return _quest_states[quest_id]


func _new_state() -> Dictionary:
	return {"active": false, "turned_in": false, "progress": {}}


func _is_complete_from_state(quest_id: String, state: Dictionary) -> bool:
	if not _definitions.has(quest_id):
		return false
	var objectives: Array[QuestObjective] = _definitions[quest_id].objectives
	if objectives.is_empty():
		return false
	for objective in objectives:
		if int(state["progress"].get(str(objective.objective_id), 0)) < objective.target_count:
			return false
	return true


func _emit_completion_if_ready(quest_id: String, was_complete: bool) -> void:
	if not was_complete and _is_complete_from_state(quest_id, _state_for(quest_id)):
		quest_completed.emit(StringName(quest_id))
