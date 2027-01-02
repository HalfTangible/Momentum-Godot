extends SceneTree

const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	if not _check_player_scene():
		return
	if not await _check_runtime_keeps_scene_settings():
		return
	print("Player scene checks passed.")
	quit()


func _check_player_scene() -> bool:
	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	if not _expect(player != null, "player.tscn should instance a CharacterBody2D."):
		return false
	var sprite := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var collision := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if not _expect(sprite != null and collision != null and camera != null,
			"The player scene should include sprite, collision, and camera nodes."):
		return false
	if not _expect(sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idle_down"),
			"The player sprite should use saved SpriteFrames."):
		return false
	if not _expect(sprite.position == Vector2(0, -24) and sprite.scale == Vector2(3, 3),
			"The player sprite should keep its scene position and scale."):
		return false
	if not _expect(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
			"The player sprite should keep nearest filtering."):
		return false
	var capsule := collision.shape as CapsuleShape2D
	if not _expect(capsule != null and is_equal_approx(capsule.radius, 9.0) and is_equal_approx(capsule.height, 18.0),
			"The player capsule should stay radius 9 and height 18."):
		return false
	if not _expect(collision.position == Vector2(0, 2),
			"The player collision should stay at the feet."):
		return false
	if not _expect(camera.position_smoothing_enabled and is_equal_approx(camera.position_smoothing_speed, 5.0),
			"The player camera should keep smoothing speed 5."):
		return false
	player.free()
	return true


func _check_runtime_keeps_scene_settings() -> bool:
	root.get_node("SaveManager").reset_save()
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var player := world.get_node_or_null("Player") as CharacterBody2D
	if not _expect(player != null, "The overworld should instance the player scene."):
		return false
	if not _expect(player.scene_file_path == "res://scenes/characters/player.tscn",
			"The spawned player should come from player.tscn."):
		return false
	var sprite := player.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var collision := player.get_node("CollisionShape2D") as CollisionShape2D
	var camera := player.get_node("Camera2D") as Camera2D
	var capsule := collision.shape as CapsuleShape2D
	var kept: bool = sprite.position == Vector2(0, -24) \
		and sprite.scale == Vector2(3, 3) \
		and collision.position == Vector2(0, 2) \
		and capsule != null \
		and is_equal_approx(capsule.radius, 9.0) \
		and is_equal_approx(capsule.height, 18.0) \
		and camera.position_smoothing_enabled \
		and is_equal_approx(camera.position_smoothing_speed, 5.0)
	world.queue_free()
	await process_frame
	return _expect(kept, "Runtime should keep the player scene node settings.")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
