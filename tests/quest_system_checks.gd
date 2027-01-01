extends SceneTree

const QUEST_DEFINITION_SCRIPT = preload("res://scripts/quest_definition.gd")
const QUEST_OBJECTIVE_SCRIPT = preload("res://scripts/quest_objective.gd")


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	if not _expect(SavePaths.default_save_path() == "res://saves/game.json",
			"Editor and debug runs should save under res://saves/game.json."):
		return
	var save_manager := root.get_node("SaveManager")
	var original_path: String = save_manager.save_path
	var save_path := "user://quest_system_checks.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	save_manager.save_path = save_path
	save_manager.reset_save()

	var manager := root.get_node("QuestManager")
	manager.reset_progress()
	if not _expect(manager.set_flags({"story.first_choice": true, "story.second_choice": false})
			and manager.get_flag(&"story.first_choice")
			and not manager.get_flag(&"story.second_choice"),
			"Multiple dialogue/story flags should update together in memory."):
		return
	if not _expect(not save_manager.has_save_file(),
			"Flag changes should stay in memory until the player saves."):
		return

	var quest = QUEST_DEFINITION_SCRIPT.new()
	quest.quest_id = &"test_rescue"
	quest.title = "A Test of Flags"
	quest.reward = {"coins": 25}
	var talk = QUEST_OBJECTIVE_SCRIPT.new()
	talk.objective_id = &"talk_to_elder"
	talk.event_id = &"talk.elder"
	talk.target_count = 1
	var puppies = QUEST_OBJECTIVE_SCRIPT.new()
	puppies.objective_id = &"rescue_puppies"
	puppies.event_id = &"rescue.puppy"
	puppies.target_count = 3
	var leave_map = QUEST_OBJECTIVE_SCRIPT.new()
	leave_map.objective_id = &"leave_forest"
	leave_map.tracking_mode = QUEST_OBJECTIVE_SCRIPT.TrackingMode.FLAG
	leave_map.flag_id = &"map.forest.exited"
	quest.objectives.append(talk)
	quest.objectives.append(puppies)
	quest.objectives.append(leave_map)
	if not _expect(manager.register_quest(quest), "A valid quest should register."):
		return
	if not _expect(manager.start_quest(&"test_rescue"), "A registered quest should start."):
		return
	if not _expect(not manager.can_turn_in(&"test_rescue"), "An incomplete quest cannot be turned in."):
		return
	manager.record_event(&"talk.elder")
	manager.record_event(&"rescue.puppy", 2)
	if not _expect(manager.get_objective_progress(&"test_rescue", &"rescue_puppies") == 2,
			"Event amounts should accumulate objective progress."):
		return
	manager.record_event(&"rescue.puppy", 4)
	if not _expect(manager.get_objective_progress(&"test_rescue", &"rescue_puppies") == 3,
			"Objective progress should stop at its target."):
		return
	manager.set_flag(&"map.forest.exited")
	if not _expect(manager.is_quest_complete(&"test_rescue")
			and manager.can_turn_in(&"test_rescue"),
			"Every event and flag objective should enable turn-in."):
		return
	if not _expect(manager.turn_in_quest(&"test_rescue")
			and manager.is_quest_turned_in(&"test_rescue")
			and not manager.turn_in_quest(&"test_rescue"),
			"A quest should only be turned in once."):
		return
	if not _expect(not save_manager.has_save_file(),
			"Quest progress should not write a save file until save_progress is called."):
		return
	if not _expect(save_manager.save_game() and save_manager.has_save_file(),
			"Saving should write the current game state to disk."):
		return

	var editor_path := SavePaths.default_save_path()
	if not _expect(editor_path == "res://saves/game.json",
			"The default save path should stay in SavePaths."):
		return
	save_manager.save_path = editor_path
	if not _expect(save_manager.save_game()
			and FileAccess.file_exists("res://saves/game.json")
			and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://saves")),
			"Saving in an editor/debug run should create res://saves/game.json."):
		return
	save_manager.save_path = save_path
	if not _expect(save_manager.save_game(), "The custom save path should write again."):
		return

	manager.reset_progress()
	root.get_node("GameState").reset_runtime_progress()
	if not _expect(save_manager.load_game()
			and manager.get_flag(&"map.forest.exited")
			and manager.get_objective_progress(&"test_rescue", &"rescue_puppies") == 3
			and manager.is_quest_turned_in(&"test_rescue"),
			"Flags, progress, and turn-in state should persist after an explicit save."):
		return
	if not _expect(manager.get_quest_definition(&"test_rescue").reward["coins"] == 25,
			"Rewards should come from the quest definition, not the save data."):
		return

	var broken := FileAccess.open(save_path, FileAccess.WRITE)
	broken.store_string("{not-json")
	broken.close()
	if not _expect(not save_manager.load_game() and not save_manager.last_load_error.is_empty(),
			"A corrupt save should surface a load error instead of failing silently."):
		return

	var forest_quest: QuestDefinition = manager.get_quest_definition(&"clear_the_forest")
	if not _expect(forest_quest != null and forest_quest.objectives.size() == 1
			and forest_quest.objectives[0].event_id == &"defeat.forest_encounter"
			and forest_quest.objectives[0].target_count == 3,
			"The catalog should include the forest encounter quest."):
		return

	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	save_manager.save_path = original_path
	save_manager.reset_save()
	print("Quest system checks passed.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
