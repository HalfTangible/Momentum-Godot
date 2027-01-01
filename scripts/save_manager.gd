extends Node

const SAVE_VERSION := 2

var save_path := ""
var last_load_error := ""
var last_save_error := ""
var has_loaded_position := false
var loaded_map_path := ""
var loaded_player_position := Vector2.ZERO


func _ready() -> void:
	if save_path.is_empty():
		save_path = SavePaths.default_save_path()
	_ensure_save_directory()
	if not load_game():
		push_error(last_load_error)


func default_save_path() -> String:
	return SavePaths.default_save_path()


func has_save_file() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	last_save_error = ""
	if not _ensure_save_directory():
		last_save_error = "Could not create the save directory."
		return false
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		last_save_error = "Could not open save for writing: %s" % FileAccess.get_open_error()
		push_error(last_save_error)
		return false
	file.store_string(JSON.stringify(_collect_save_data(), "\t"))
	file.flush()
	if file.get_error() != OK:
		last_save_error = "Could not write save: %s" % error_string(file.get_error())
		push_error(last_save_error)
		return false
	return true


func load_game() -> bool:
	last_load_error = ""
	has_loaded_position = false
	if not FileAccess.file_exists(save_path):
		return true
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		last_load_error = "Could not open save for reading: %s" % FileAccess.get_open_error()
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		last_load_error = "Save is not a valid JSON object: %s" % save_path
		return false
	var version := int(parsed.get("version", -1))
	if version != SAVE_VERSION and version != 1:
		last_load_error = "Unsupported save version %d in %s." % [version, save_path]
		return false
	if not QuestManager.import_save_data(parsed):
		last_load_error = "Save has invalid quest or flag data: %s" % save_path
		QuestManager.reset_progress()
		GameState.reset_runtime_progress()
		return false
	if version == 1:
		_apply_legacy_encounter_flags()
		return true
	if not GameState.import_save_data(parsed):
		last_load_error = "Save has invalid map, party, or encounter data: %s" % save_path
		QuestManager.reset_progress()
		GameState.reset_runtime_progress()
		return false
	loaded_map_path = str(parsed.get("map_path", GameState.WORLD_SCENE))
	var position_data: Variant = parsed.get("player_position", {})
	if position_data is Dictionary:
		loaded_player_position = Vector2(
			float(position_data.get("x", 0.0)),
			float(position_data.get("y", 0.0))
		)
		has_loaded_position = true
		GameState.return_position = loaded_player_position
		GameState.has_return_position = true
	if not loaded_map_path.is_empty():
		GameState.current_map_path = loaded_map_path
	return true


func reset_save() -> void:
	last_load_error = ""
	has_loaded_position = false
	QuestManager.reset_progress()
	GameState.reset_runtime_progress()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _collect_save_data() -> Dictionary:
	var player_position := GameState.return_position
	var host := GameState.current_overworld()
	if host != null:
		var player := host.get_node_or_null("Player") as Node2D
		if player != null:
			player_position = player.global_position
	var map_path := GameState.current_map_path
	if host != null and not str(host.scene_file_path).is_empty():
		map_path = host.scene_file_path
	var payload := QuestManager.export_save_data()
	payload["version"] = SAVE_VERSION
	payload["map_path"] = map_path
	payload["player_position"] = {"x": player_position.x, "y": player_position.y}
	payload["party"] = GameState.export_party_save_data()
	payload["cleared_encounters"] = GameState.cleared_encounters.duplicate()
	return payload


func _apply_legacy_encounter_flags() -> void:
	for flag_id in QuestManager.export_save_data().get("flags", {}):
		var key := str(flag_id)
		if key.begins_with("encounter.") and key.ends_with(".cleared") \
				and QuestManager.get_flag(StringName(key)):
			var encounter_id := key.trim_prefix("encounter.").trim_suffix(".cleared")
			GameState.mark_encounter_cleared(encounter_id)


func _ensure_save_directory() -> bool:
	var directory := save_path.get_base_dir()
	if directory.is_empty():
		return true
	var absolute_directory := ProjectSettings.globalize_path(directory)
	if DirAccess.dir_exists_absolute(absolute_directory):
		return true
	var error := DirAccess.make_dir_recursive_absolute(absolute_directory)
	if error != OK:
		push_error("Could not create save directory: %s" % error_string(error))
		return false
	return true
