extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var game_state := root.get_node("GameState")
	var quest_manager := root.get_node("QuestManager")
	var dialogue_manager := root.get_node("DialogueManager")
	root.get_node("SaveManager").reset_save()
	quest_manager.reset_progress()
	game_state.combat_test_mode = false
	game_state.pending_world_battle = false
	game_state.reset_runtime_progress()
	game_state.has_battle_result = false
	game_state.reset_party_to_hero()

	var world := await _load_world()
	if world == null:
		return
	if not _expect(dialogue_manager.is_dialogue_active()
			and dialogue_manager.current_tree_id() == &"forest_quest_start",
			"Loading the test map should start the forest quest opening dialogue."):
		return
	if not _expect(dialogue_manager.current_dialogue_text()
			== "The forest paths are marked with trouble. Three encounters stand between me and a quiet wood.",
			"Starting dialogue should open with the forest encounter line."):
		return
	var player: CharacterBody2D = world.get_node("Player")
	if not _expect(not player.movement_enabled,
			"Starting dialogue should pause overworld movement."):
		return
	if not _expect(quest_manager.is_quest_active(&"clear_the_forest")
			and quest_manager.get_objective_progress(&"clear_the_forest", &"defeat_forest_encounters") == 0,
			"The forest quest should start when the map loads."):
		return
	dialogue_manager.advance_dialogue()
	if not _expect(dialogue_manager.current_dialogue_text() == "Are you ready to go?",
			"The second opening line should ask if the player is ready."):
		return
	dialogue_manager.advance_dialogue()
	await process_frame
	if not _expect(dialogue_manager.is_waiting_for_choice()
			and dialogue_manager.current_choice_texts() == PackedStringArray(["Yes", "No"]),
			"The opening question should offer Yes and No choices."):
		return
	dialogue_manager.move_choice_focus(1)
	if not _expect(dialogue_manager.focused_choice_index() == 1,
			"Keyboard focus should move from Yes to No."):
		return
	dialogue_manager.move_choice_focus(-1)
	dialogue_manager.confirm_focused_choice()
	await process_frame
	if not _expect(dialogue_manager.current_dialogue_text() == "Good! Time to kick some hide.",
			"Choosing Yes should play the ready reply."):
		return
	dialogue_manager.advance_dialogue()
	if not _expect(dialogue_manager.current_dialogue_text() == "Fight three battles to prove yourself.",
			"Both opening branches should continue to the shared closing line."):
		return
	if not await _finish_dialogue(dialogue_manager):
		return
	if not _expect(player.movement_enabled and not dialogue_manager.is_dialogue_active(),
			"Control should return after the starting dialogue finishes."):
		return
	if not _expect(quest_manager.get_flag(&"dialogue.forest_quest.start_seen"),
			"Starting dialogue should be marked as seen after it finishes."):
		return
	if not _expect(not quest_manager.has_save_file(),
			"Finishing the opening dialogue should not write a save file automatically."):
		return
	var save_button: Button = world.find_child("SaveButton", true, false)
	if not _expect(save_button != null and save_button.visible,
			"The overworld should show a Save button."):
		return
	if not _expect(Rect2(Vector2.ZERO, Vector2(480, 270)).encloses(save_button.get_global_rect())
			and save_button.get_global_rect().position.y < 40.0,
			"The Save button should stay in the top-right, away from the dialogue box."):
		return
	save_button.pressed.emit()
	await process_frame
	var save_feedback: Label = world.find_child("SaveFeedback", true, false)
	if not _expect(root.get_node("SaveManager").has_save_file()
			and save_feedback != null and save_feedback.visible
			and save_feedback.text == "Game saved",
			"Clicking Save should write the save and show Game saved."):
		return
	if not _expect(root.get_node("SaveManager").save_path == "res://saves/game.json"
			and FileAccess.file_exists("res://saves/game.json"),
			"Editor and debug play should write the visible res://saves/game.json file."):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://saves/game.json"))
	if not _expect(saved is Dictionary and int(saved.get("version", 0)) == 2
			and str(saved.get("map_path", "")).ends_with("world.tscn")
			and saved.get("player_position", {}) is Dictionary
			and saved.get("party", []) is Array
			and saved.get("cleared_encounters", []) is Array,
			"The save should include version, map, position, party, and cleared encounters."):
		return

	if not await _fight(world, game_state, "forest_edge", false):
		return
	if not _expect(_encounter_present(world, "forest_edge"),
			"Losing a battle should leave the encounter on the map."):
		return
	if not _expect(not game_state.is_encounter_cleared("forest_edge")
			and quest_manager.get_objective_progress(&"clear_the_forest", &"defeat_forest_encounters") == 0,
			"A lost battle should not advance the forest quest."):
		return
	if not _expect(not dialogue_manager.is_dialogue_active() and player.movement_enabled,
			"Returning from a defeat should restore control without replaying dialogue."):
		return
	if not _expect(quest_manager.get_flag(&"dialogue.forest_quest.start_seen"),
			"The opening-seen flag should stay set for the current session after battle."):
		return

	if not await _fight(world, game_state, "forest_edge", true):
		return
	if not _expect(not _encounter_present(world, "forest_edge")
			and quest_manager.get_objective_progress(&"clear_the_forest", &"defeat_forest_encounters") == 1,
			"Winning an encounter should clear it and advance the quest."):
		return
	if not _expect(not dialogue_manager.is_dialogue_active(),
			"Ending dialogue should wait until every encounter is won."):
		return

	world.queue_free()
	await process_frame
	world = await _load_world()
	if world == null:
		return
	player = world.get_node("Player")
	if not _expect(not dialogue_manager.is_dialogue_active()
			and quest_manager.get_flag(&"dialogue.forest_quest.start_seen"),
			"Starting dialogue should not replay when the map is loaded again."):
		return
	if not _expect(not _encounter_present(world, "forest_edge") and player.movement_enabled,
			"A cleared encounter should stay gone after the map reloads."):
		return

	if not await _fight(world, game_state, "creek_path", true):
		return
	if not await _fight(world, game_state, "old_grove", true):
		return
	if not _expect(quest_manager.is_quest_complete(&"clear_the_forest"),
			"Winning every forest encounter should complete the quest."):
		return
	if not _expect(dialogue_manager.is_dialogue_active()
			and dialogue_manager.current_tree_id() == &"forest_quest_end",
			"Ending dialogue should play after the final victory."):
		return
	var leftover_status := world.find_child("BattleStatus", true, false) as Label
	if not _expect(leftover_status == null or not leftover_status.visible,
			"The previous victory message should clear when ending dialogue starts."):
		return
	if not _expect(dialogue_manager.current_dialogue_text().contains("last of them"),
			"Ending dialogue should acknowledge that the forest is clear."):
		return
	if not _expect(not player.movement_enabled,
			"Ending dialogue should pause movement until it finishes."):
		return
	if not await _finish_dialogue(dialogue_manager):
		return
	if not _expect(player.movement_enabled and not dialogue_manager.is_dialogue_active(),
			"Control should return after the ending dialogue finishes."):
		return
	if not _expect(quest_manager.is_quest_turned_in(&"clear_the_forest")
			and quest_manager.get_flag(&"dialogue.forest_quest.end_seen"),
			"The forest quest should turn in after the ending dialogue."):
		return

	world.queue_free()
	await process_frame
	world = await _load_world()
	if world == null:
		return
	if not _expect(not dialogue_manager.is_dialogue_active(),
			"Ending dialogue should not replay after the quest is finished."):
		return
	if not _expect(not _encounter_present(world, "forest_edge")
			and not _encounter_present(world, "creek_path")
			and not _encounter_present(world, "old_grove"),
			"Finished forest encounters should stay cleared when the map reloads."):
		return

	world.queue_free()
	await process_frame
	game_state.begin_combat_test(_quick_test_setup("Hero"), _quick_test_setup("Goblin"))
	await process_frame
	await process_frame
	await process_frame
	if not _expect(game_state.combat_test_mode and game_state.current_battle() != null,
			"Quick Test should still launch a fight on the overworld map."):
		return
	if not _expect(not dialogue_manager.is_dialogue_active(),
			"Quick Test should not play forest quest dialogue."):
		return
	var quick_test_world := current_scene
	var quick_save: Button = null
	if quick_test_world != null:
		quick_save = quick_test_world.find_child("SaveButton", true, false) as Button
	if not _expect(quick_save == null or not quick_save.visible,
			"Quick Test should not show the overworld Save button."):
		return

	root.get_node("SaveManager").reset_save()
	quest_manager.reset_progress()
	game_state.combat_test_mode = false
	game_state.pending_world_battle = false
	game_state.reset_runtime_progress()
	print("Quest flow checks passed.")
	quit()


func _load_world() -> Node:
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	await process_frame
	return world


func _finish_dialogue(dialogue_manager: Node) -> bool:
	var guard := 0
	while dialogue_manager.is_dialogue_active() and guard < 32:
		if dialogue_manager.is_waiting_for_choice():
			dialogue_manager.choose_dialogue_option(0)
		else:
			dialogue_manager.advance_dialogue()
		guard += 1
		await process_frame
	return _expect(not dialogue_manager.is_dialogue_active(),
			"Dialogue should finish after its last line.")


func _fight(world: Node, game_state: Node, encounter_id: String, won: bool) -> bool:
	var player: CharacterBody2D = world.get_node("Player")
	game_state.begin_battle("goblin", encounter_id, player.global_position)
	await process_frame
	await process_frame
	await process_frame
	if not _expect(game_state.current_battle() != null,
			"An overworld encounter should start a battle."):
		return false
	game_state.finish_battle(won)
	await process_frame
	await process_frame
	return true


func _encounter_present(world: Node, encounter_id: String) -> bool:
	for child in world.get_children():
		if child is Area2D and str(child.get_meta("encounter_id", "")) == encounter_id:
			return true
	return false


func _quick_test_setup(fighter_name: String) -> Dictionary:
	var character_id := fighter_name.to_lower()
	return {
		"character_id": character_id,
		"preset": character_id,
		"sheet_path": "res://data/characters/%s.tres" % character_id,
		"name": fighter_name,
		"max_health": 100,
		"health": 100,
		"momentum": 10,
		"skill": 3,
		"motive": 10,
		"shield": 0,
		"wards": 0,
	}


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
