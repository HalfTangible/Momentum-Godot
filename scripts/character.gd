@tool
class_name OverworldCharacter
extends CharacterBody2D

## Reusable overworld character. Swap sheets and frame counts in the Inspector.
## Runtime never rebuilds SpriteFrames or node transforms.

@export var idle_sheet: Texture2D:
	set(value):
		idle_sheet = value
		_queue_frame_rebuild()
@export var walk_sheet: Texture2D:
	set(value):
		walk_sheet = value
		_queue_frame_rebuild()
@export var frame_size := 64:
	set(value):
		frame_size = value
		_queue_frame_rebuild()
@export var idle_frame_count := 12:
	set(value):
		idle_frame_count = value
		_queue_frame_rebuild()
@export var walk_frame_count := 8:
	set(value):
		walk_frame_count = value
		_queue_frame_rebuild()
@export var idle_fps := 6.0:
	set(value):
		idle_fps = value
		_queue_frame_rebuild()
@export var walk_fps := 10.0:
	set(value):
		walk_fps = value
		_queue_frame_rebuild()

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var facing := "down"
var _rebuild_queued := false


func _ready() -> void:
	if Engine.is_editor_hint():
		_rebuild_sprite_frames()
		return
	play_idle()


func play_idle() -> void:
	if animated_sprite != null:
		animated_sprite.play("idle_" + facing)


func play_walk() -> void:
	if animated_sprite != null:
		animated_sprite.flip_h = false
		animated_sprite.play("walk_" + facing)


func _queue_frame_rebuild() -> void:
	if not Engine.is_editor_hint() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_rebuild_sprite_frames")


func _rebuild_sprite_frames() -> void:
	_rebuild_queued = false
	if not Engine.is_editor_hint():
		return
	if animated_sprite == null:
		animated_sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if animated_sprite == null or idle_sheet == null or walk_sheet == null:
		return
	animated_sprite.sprite_frames = CharacterFrames.build(
		idle_sheet,
		walk_sheet,
		frame_size,
		idle_frame_count,
		walk_frame_count,
		idle_fps,
		walk_fps
	)
	animated_sprite.play("idle_down")
