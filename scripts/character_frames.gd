class_name CharacterFrames
extends RefCounted

## Builds the shared 8-direction idle/walk SpriteFrames used by overworld characters.

const DIRECTION_ROWS := {
	"up_left": 0,
	"left": 1,
	"down_left": 2,
	"down": 3,
	"down_right": 4,
	"right": 5,
	"up_right": 6,
	"up": 7,
}


static func build(
		idle_sheet: Texture2D,
		walk_sheet: Texture2D,
		frame_size: int,
		idle_frame_count: int,
		walk_frame_count: int,
		idle_fps: float = 6.0,
		walk_fps: float = 10.0
	) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for direction in DIRECTION_ROWS:
		var row: int = DIRECTION_ROWS[direction]
		_add_animation(frames, "idle_" + str(direction), idle_sheet, row, frame_size, idle_frame_count, idle_fps)
		_add_animation(frames, "walk_" + str(direction), walk_sheet, row, frame_size, walk_frame_count, walk_fps)
	return frames


static func _add_animation(
		frames: SpriteFrames,
		animation_name: String,
		sheet: Texture2D,
		row: int,
		frame_size: int,
		frame_count: int,
		fps: float
	) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, fps)
	frames.set_animation_loop(animation_name, true)
	if sheet == null:
		return
	for column in range(frame_count):
		frames.add_frame(animation_name, _atlas_frame(sheet, column, row, frame_size))


static func _atlas_frame(sheet: Texture2D, column: int, row: int, frame_size: int) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	frame.region = Rect2(column * frame_size, row * frame_size, frame_size, frame_size)
	return frame
