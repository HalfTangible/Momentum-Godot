@tool
extends "res://scripts/character.gd"

## Controllable overworld player. Node layout, collision, and camera live on the scene.

const MOVE_SPEED := 210.0
const WORLD_PIXEL_SIZE := Vector2(1920, 1152)

var movement_enabled := true


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	add_to_group("player")
	_configure_camera()


func set_movement_enabled(enabled: bool) -> void:
	movement_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not movement_enabled:
		velocity = Vector2.ZERO
		play_idle()
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	velocity = direction * MOVE_SPEED
	move_and_slide()

	if direction == Vector2.ZERO:
		play_idle()
	else:
		facing = _direction_name(direction)
		play_walk()


func _configure_camera() -> void:
	var camera := get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	var world_size := WORLD_PIXEL_SIZE
	if get_parent() != null and get_parent().has_method("world_pixel_size"):
		world_size = get_parent().world_pixel_size()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(world_size.x)
	camera.limit_bottom = int(world_size.y)
	camera.make_current()


func _direction_name(direction: Vector2) -> String:
	if direction.x < 0.0:
		if direction.y < 0.0:
			return "up_left"
		if direction.y > 0.0:
			return "down_left"
		return "left"
	if direction.x > 0.0:
		if direction.y < 0.0:
			return "up_right"
		if direction.y > 0.0:
			return "down_right"
		return "right"
	return "up" if direction.y < 0.0 else "down"
