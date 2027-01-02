extends AnimatedSprite2D

## Placeable Winlu prop. The node origin is the bottom center, so it sits on the tile grid.


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	if sprite_frames == null:
		return
	var animation_name := animation
	if animation_name == StringName() or not sprite_frames.has_animation(animation_name):
		var names := sprite_frames.get_animation_names()
		if names.is_empty():
			return
		animation_name = names[0]
	var frame_texture := sprite_frames.get_frame_texture(animation_name, 0)
	if frame_texture != null:
		offset = Vector2(-frame_texture.get_width() * 0.5, -frame_texture.get_height())
	play(animation_name)
