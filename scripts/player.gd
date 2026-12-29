extends CharacterBody2D

const WALK_SHEET: Texture2D = preload("res://assets/characters/walk_sheet.png")
const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")
const FRAME_SIZE := 64
const SPRITE_SCALE := 3.0
const MOVE_SPEED := 210.0
const IDLE_FRAME_COUNT := 12
const WORLD_PIXEL_SIZE := Vector2(1920, 1152)

var facing := "down"
var animated_sprite: AnimatedSprite2D
var movement_enabled := true


func _ready() -> void:
	add_to_group("player")
	animated_sprite = AnimatedSprite2D.new()
	animated_sprite.sprite_frames = _build_sprite_frames()
	animated_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	animated_sprite.position = Vector2(0, -24)
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(animated_sprite)
	animated_sprite.play("idle_down")

	var collision := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 12.0
	capsule.height = 36.0
	collision.shape = capsule
	collision.position = Vector2(0, -12)
	add_child(collision)

	var camera := Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	var world_size := WORLD_PIXEL_SIZE
	if get_parent() != null and get_parent().has_method("world_pixel_size"):
		world_size = get_parent().world_pixel_size()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(world_size.x)
	camera.limit_bottom = int(world_size.y)
	add_child(camera)
	camera.make_current()


func set_movement_enabled(enabled: bool) -> void:
	movement_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO


func _physics_process(_delta: float) -> void:
	if not movement_enabled:
		velocity = Vector2.ZERO
		if animated_sprite != null:
			animated_sprite.play("idle_" + facing)
		return
	var direction := Vector2.ZERO
	direction.x = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) \
		- float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	direction.y = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) \
		- float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	direction = direction.normalized()

	velocity = direction * MOVE_SPEED
	move_and_slide()

	if direction == Vector2.ZERO:
		animated_sprite.play("idle_" + facing)
	else:
		facing = _direction_name(direction)
		animated_sprite.flip_h = false
		animated_sprite.play("walk_" + facing)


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


func _build_sprite_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	var row_for_direction := {
		"up_left": 0,
		"left": 1,
		"down_left": 2,
		"down": 3,
		"down_right": 4,
		"right": 5,
		"up_right": 6,
		"up": 7,
	}

	for direction in row_for_direction:
		var row: int = row_for_direction[direction]
		var idle_name: String = "idle_" + str(direction)
		var walk_name: String = "walk_" + str(direction)
		frames.add_animation(idle_name)
		frames.set_animation_speed(idle_name, 6.0)
		frames.set_animation_loop(idle_name, true)
		for column in range(IDLE_FRAME_COUNT):
			frames.add_frame(idle_name, _atlas_frame(IDLE_SHEET, column, row))

		frames.add_animation(walk_name)
		frames.set_animation_speed(walk_name, 10.0)
		frames.set_animation_loop(walk_name, true)
		for column in range(8):
			frames.add_frame(walk_name, _atlas_frame(WALK_SHEET, column, row))

	return frames


func _atlas_frame(sheet: Texture2D, column: int, row: int) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	frame.region = Rect2(column * FRAME_SIZE, row * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
	return frame
