extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var game_state := root.get_node("GameState")
	var quest_manager := root.get_node("QuestManager")
	root.get_node("SaveManager").reset_save()
	quest_manager.reset_progress()
	game_state.combat_test_mode = false
	game_state.pending_world_battle = false
	game_state.reset_runtime_progress()
	game_state.reset_party_to_hero()

	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	await process_frame
	if not await _finish_dialogue():
		return

	var player: CharacterBody2D = world.get_node("Player")
	var marker := _encounter_marker(world, "forest_edge")
	if not _expect(marker != null, "The forest edge encounter should be on the map."):
		return
	player.global_position = marker.global_position
	player.velocity = Vector2.ZERO
	for _i in range(8):
		await physics_frame
		await process_frame
	if not _expect(game_state.current_battle() != null,
			"Walking into a marked encounter should start a battle."):
		return
	if not _expect(game_state.active_encounter_id == "forest_edge",
			"The started battle should keep the forest edge encounter id."):
		return
	if not _expect(not player.visible,
			"Overworld movement should pause after walking into the encounter."):
		return

	world.queue_free()
	await process_frame
	root.get_node("SaveManager").reset_save()
	print("Encounter walk checks passed.")
	quit()


func _finish_dialogue() -> bool:
	var dialogue_manager := root.get_node("DialogueManager")
	var guard := 0
	while dialogue_manager.is_dialogue_active() and guard < 32:
		if dialogue_manager.is_waiting_for_choice():
			dialogue_manager.choose_dialogue_option(0)
		else:
			dialogue_manager.advance_dialogue()
		guard += 1
		await process_frame
	return _expect(not dialogue_manager.is_dialogue_active(),
			"Starting dialogue should finish before the walk-in check.")


func _encounter_marker(world: Node, encounter_id: String) -> Area2D:
	for child in world.get_children():
		if child is Area2D and str(child.get_meta("encounter_id", "")) == encounter_id:
			return child
	return null


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
