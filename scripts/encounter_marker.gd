extends Area2D
class_name EncounterMarker

## Place on a map to start a fight when the player walks in.
## Leave enemy_names empty to pick Goblin, Wolf, or Slime at random.

@export var encounter_id: String = ""
@export var enemy_names: PackedStringArray = PackedStringArray()
@export var marker_tint: Color = Color(1.0, 0.78, 0.54)

const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	z_index = 5
	monitoring = true
	if get_node_or_null("CollisionShape2D") == null:
		_build_marker()
	set_meta("encounter_id", encounter_id)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func chosen_enemy_names() -> Array[String]:
	var names: Array[String] = []
	for enemy_name in enemy_names:
		var cleaned := str(enemy_name).strip_edges()
		if not cleaned.is_empty():
			names.append(cleaned)
	if names.is_empty():
		var options: Array[String] = ["Goblin", "Wolf", "Slime"]
		names.append(options.pick_random())
	return names


func _build_marker() -> void:
	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var shape := CircleShape2D.new()
	shape.radius = 28.0
	collision.shape = shape
	add_child(collision)

	var sprite := Sprite2D.new()
	sprite.texture = IDLE_SHEET
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, 0, 64, 64)
	sprite.scale = Vector2(2.25, 2.25)
	sprite.modulate = marker_tint
	sprite.position = Vector2(0, -18)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	var marker := Label.new()
	marker.text = "!"
	marker.position = Vector2(16, -62)
	marker.add_theme_color_override("font_color", Color(1.0, 0.9, 0.57))
	marker.add_theme_font_size_override("font_size", 22)
	add_child(marker)


func _on_body_entered(body: Node2D) -> void:
	var host := get_parent()
	if host != null and host.has_method("handle_encounter_body_entered"):
		host.handle_encounter_body_entered(body, self)
