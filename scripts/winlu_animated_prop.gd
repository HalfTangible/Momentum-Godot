extends AnimatedSprite2D

## Placeable Winlu prop. The node origin is the bottom center, so it sits on the tile grid.


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	# Same z as Props and the player so tall animated props y-sort by their base.
	z_index = 4
	if sprite_frames == null:
		_add_tree_collision_if_needed()
		return
	var animation_name := animation
	if animation_name == StringName() or not sprite_frames.has_animation(animation_name):
		var names := sprite_frames.get_animation_names()
		if names.is_empty():
			_add_tree_collision_if_needed()
			return
		animation_name = names[0]
	var frame_texture := sprite_frames.get_frame_texture(animation_name, 0)
	if frame_texture != null:
		offset = Vector2(-frame_texture.get_width() * 0.5, -frame_texture.get_height())
	play(animation_name)
	_add_tree_collision_if_needed()


func _add_tree_collision_if_needed() -> void:
	if not str(name).begins_with("glowing_tree"):
		return
	if get_node_or_null("TrunkBody") != null:
		return
	var body := StaticBody2D.new()
	body.name = "TrunkBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28, 20)
	shape.shape = rect
	shape.position = Vector2(0, -10)
	body.add_child(shape)
	add_child(body)
