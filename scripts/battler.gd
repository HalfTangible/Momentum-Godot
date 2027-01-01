extends Node2D

const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")
const FRAME_SIZE := 64
const IDLE_FRAME_COUNT := 12
const SPRITE_SCALE := 1.55
const HEAD_OFFSET := Vector2(0, -58)
const OVERHEAD_SIZE := Vector2(60, 34)
const Battlefield := preload("res://scripts/battlefield.gd")

signal clicked(side_name: String, slot: int)

var side_name := "player"
var slot := 0
var show_debug_stats := true
var sprite: AnimatedSprite2D
var hp_bar: ProgressBar
var hp_fill: ColorRect
var hp_back: ColorRect
var hp_label: Label
var name_label: Label
var stat_label: Label
var status_row: HBoxContainer
var shield_badge: PanelContainer
var grit_badge: PanelContainer
var ward_badge: PanelContainer
var cover_badge: PanelContainer
var cast_label: Label
var targeted_label: Label
var ground_marker: Polygon2D
var active_ring: Polygon2D
var target_arrow: Polygon2D
var click_area: Area2D
var ko_played := false
var base_modulate := Color.WHITE
var flash_tween: Tween
var bounce_time := 0.0
var overhead_root: Control


func setup(combatant: Variant, is_player: bool, slot_index: int) -> void:
	side_name = "player" if is_player else "enemy"
	slot = slot_index
	name = ("AllyBattler%d" if is_player else "EnemyBattler%d") % slot_index
	z_index = 7
	_build_nodes()
	_apply_side_look(is_player, slot_index)
	refresh(combatant, false, false, true, "")


func _process(delta: float) -> void:
	if target_arrow != null and target_arrow.visible:
		bounce_time += delta * 8.0
		target_arrow.position.y = -78.0 + sin(bounce_time) * 3.0


func head_world_position() -> Vector2:
	return global_position + HEAD_OFFSET


func overhead_group() -> Control:
	return overhead_root


func attach_overhead(host: Control) -> void:
	if overhead_root == null or host == null:
		return
	if overhead_root.get_parent() != host:
		overhead_root.reparent(host)


func sync_overhead_to_screen(canvas_xform: Transform2D) -> void:
	if overhead_root == null:
		return
	var head_screen: Vector2 = canvas_xform * head_world_position()
	overhead_root.position = head_screen - Vector2(OVERHEAD_SIZE.x * 0.5, OVERHEAD_SIZE.y + 2.0)


func refresh(
	combatant: Variant,
	is_active: bool,
	is_targeted: bool,
	debug_stats: bool,
	coverer_name: String
) -> void:
	show_debug_stats = debug_stats
	var living := int(combatant.get_value("health", 0)) > 0
	name_label.text = str(combatant.get_value("name", "Fighter"))
	hp_bar.max_value = maxi(1, int(combatant.get_value("max_health", 1)))
	hp_bar.value = maxi(0, int(combatant.get_value("health", 0)))
	_update_hp_fill_color()
	hp_label.text = "%d/%d" % [int(combatant.get_value("health", 0)), int(combatant.get_value("max_health", 0))]
	stat_label.visible = debug_stats and living
	stat_label.text = _stat_text(combatant)
	_update_status(combatant, living, coverer_name)
	active_ring.visible = living and is_active
	target_arrow.visible = living and is_targeted
	if living:
		if ko_played:
			ko_played = false
			rotation = 0.0
			modulate = Color.WHITE
		sprite.modulate = base_modulate
	else:
		_play_ko()


func flash(overwhelming: bool) -> void:
	if sprite == null:
		return
	if flash_tween != null and flash_tween.is_valid():
		flash_tween.kill()
	var flash_color := Color(1.0, 0.42, 0.38) if overwhelming else Color(1.0, 1.0, 1.0)
	flash_tween = create_tween()
	if overwhelming:
		for _i in range(3):
			flash_tween.tween_property(sprite, "modulate", flash_color, 0.04)
			flash_tween.tween_property(sprite, "modulate", base_modulate, 0.04)
		flash_tween.parallel().tween_method(_jolt, 0.0, 1.0, 0.22)
	else:
		flash_tween.tween_property(sprite, "modulate", flash_color, 0.05)
		flash_tween.tween_property(sprite, "modulate", base_modulate, 0.08)
	flash_tween.tween_callback(func() -> void:
		sprite.modulate = base_modulate
		sprite.position = Vector2(0, -20)
	)


func feedback_anchor() -> Vector2:
	return head_world_position()


func status_icon(kind: String) -> PanelContainer:
	match kind:
		"shield":
			return shield_badge
		"grit":
			return grit_badge
		"ward":
			return ward_badge
		"cover":
			return cover_badge
		_:
			return null


func _build_nodes() -> void:
	ground_marker = Polygon2D.new()
	ground_marker.name = "GroundMarker"
	ground_marker.polygon = _ellipse(16, 7)
	ground_marker.color = Color(0.2, 0.55, 0.95, 0.55)
	add_child(ground_marker)

	active_ring = Polygon2D.new()
	active_ring.name = "ActiveRing"
	active_ring.polygon = _ellipse(20, 9)
	active_ring.color = Color(1.0, 0.86, 0.32, 0.0)
	active_ring.visible = false
	add_child(active_ring)
	var ring_outline := Line2D.new()
	ring_outline.name = "ActiveRingOutline"
	ring_outline.width = 2.0
	ring_outline.default_color = Color(1.0, 0.9, 0.4, 0.95)
	ring_outline.closed = true
	ring_outline.points = _ellipse(20, 9)
	active_ring.add_child(ring_outline)

	sprite = AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = _build_sprite_frames()
	sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	sprite.position = Vector2(0, -20)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	click_area = Area2D.new()
	click_area.name = "ClickArea"
	click_area.input_pickable = true
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(36, 52)
	collision.shape = shape
	collision.position = Vector2(0, -22)
	click_area.add_child(collision)
	click_area.input_event.connect(_on_click_area_input)
	add_child(click_area)

	overhead_root = Control.new()
	overhead_root.name = "OverheadGroup"
	overhead_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overhead_root.size = OVERHEAD_SIZE
	add_child(overhead_root)

	var hud := Control.new()
	hud.name = "HeadHud"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.position = Vector2(0, 10)
	hud.size = Vector2(60, 26)
	overhead_root.add_child(hud)

	name_label = _make_label("Name", 8, Color(0.96, 0.96, 0.9))
	name_label.position = Vector2(0, 0)
	name_label.size = Vector2(60, 9)
	name_label.add_theme_font_size_override("font_size", 7)
	hud.add_child(name_label)

	stat_label = _make_label("StatLine", 7, Color(0.82, 0.9, 0.74))
	stat_label.position = Vector2(0, 9)
	stat_label.size = Vector2(60, 8)
	stat_label.add_theme_font_size_override("font_size", 6)
	stat_label.clip_text = false
	hud.add_child(stat_label)

	hp_back = ColorRect.new()
	hp_back.name = "HpBack"
	hp_back.position = Vector2(4, 17)
	hp_back.size = Vector2(52, 7)
	hp_back.color = Color(0.08, 0.1, 0.09, 0.95)
	hp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hp_back)
	hp_fill = ColorRect.new()
	hp_fill.name = "HpFill"
	hp_fill.position = Vector2(5, 18)
	hp_fill.size = Vector2(50, 5)
	hp_fill.color = Color(0.28, 0.82, 0.38)
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hp_fill)
	hp_bar = ProgressBar.new()
	hp_bar.name = "HpBar"
	hp_bar.show_percentage = false
	hp_bar.position = Vector2(4, 17)
	hp_bar.size = Vector2(52, 7)
	hp_bar.modulate = Color(1, 1, 1, 0)
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hp_bar)

	hp_label = _make_label("HpText", 6, Color(0.9, 0.92, 0.86))
	hp_label.position = Vector2(0, 25)
	hp_label.size = Vector2(74, 8)
	hp_label.visible = false
	hud.add_child(hp_label)

	status_row = HBoxContainer.new()
	status_row.name = "StatusIcons"
	status_row.position = Vector2(2, 0)
	status_row.add_theme_constant_override("separation", 1)
	overhead_root.add_child(status_row)
	shield_badge = _make_badge("ShieldBadge", "shield", Color(0.1, 0.28, 0.38), Color(0.62, 0.88, 1.0))
	grit_badge = _make_badge("GritBadge", "grit", Color(0.36, 0.26, 0.08), Color(1.0, 0.84, 0.42))
	ward_badge = _make_badge("WardBadge", "ward", Color(0.28, 0.16, 0.38), Color(0.86, 0.72, 1.0))
	cover_badge = _make_badge("CoverBadge", "cover", Color(0.12, 0.28, 0.18), Color(0.62, 0.92, 0.7))
	status_row.add_child(shield_badge)
	status_row.add_child(grit_badge)
	status_row.add_child(ward_badge)
	status_row.add_child(cover_badge)

	cast_label = _make_label("CastMarker", 7, Color(1.0, 0.78, 0.42))
	cast_label.position = Vector2(-8, -12)
	cast_label.size = Vector2(90, 10)
	cast_label.visible = false
	overhead_root.add_child(cast_label)

	targeted_label = _make_label("TargetMarker", 7, Color(1.0, 0.55, 0.48))
	targeted_label.position = Vector2(-8, -22)
	targeted_label.size = Vector2(90, 10)
	targeted_label.visible = false
	overhead_root.add_child(targeted_label)

	target_arrow = Polygon2D.new()
	target_arrow.name = "TargetArrow"
	target_arrow.polygon = PackedVector2Array([
		Vector2(-7, -10),
		Vector2(7, -10),
		Vector2(0, 3),
	])
	target_arrow.color = Color(1.0, 0.92, 0.18, 1.0)
	target_arrow.position = Vector2(0, -78)
	target_arrow.z_index = 4
	target_arrow.visible = false
	add_child(target_arrow)


func _apply_side_look(is_player: bool, slot_index: int) -> void:
	if is_player:
		base_modulate = Color.WHITE
		ground_marker.color = Color(0.25, 0.62, 1.0, 0.55)
		sprite.play("idle_right")
		sprite.flip_h = false
	else:
		base_modulate = Color(1.0, 0.78, 0.74)
		ground_marker.color = Color(0.92, 0.28, 0.24, 0.6)
		sprite.play("idle_left")
		sprite.flip_h = false
	sprite.modulate = base_modulate
	if slot_index > 0 and is_player:
		base_modulate = Color(0.9, 0.96, 1.0)
		sprite.modulate = base_modulate


func _update_status(combatant: Variant, living: bool, coverer_name: String) -> void:
	var shield := int(combatant.get_value("shield", 0))
	var grit := int(combatant.get_value("round_grit_bonus", 0))
	var wards := 1 if int(combatant.get_value("wards", 0)) > 0 else 0
	_set_badge(shield_badge, "shield", shield, living and shield > 0, "Sh %d" % shield)
	_set_badge(grit_badge, "grit", grit, living and grit > 0, "Gr+%d" % grit)
	_set_badge(ward_badge, "ward", wards, living and wards > 0, "Ward")
	var covered := living and not coverer_name.is_empty()
	_set_badge(cover_badge, "cover", 1 if covered else 0, covered, "Cover")
	if covered:
		cover_badge.tooltip_text = "Covered by %s. The next single-target attack aimed here is redirected to them." % coverer_name
		var cover_value := cover_badge.get_node_or_null("Value") as Label
		if cover_value != null:
			cover_value.text = "Covered by %s" % coverer_name
	var cast_text := str(combatant.get_value("_cast_marker", ""))
	var targeted_text := str(combatant.get_value("_targeted_marker", ""))
	cast_label.text = cast_text
	cast_label.visible = living and not cast_text.is_empty()
	targeted_label.text = targeted_text
	targeted_label.visible = living and not targeted_text.is_empty()


func _set_badge(badge: PanelContainer, kind: String, value: int, shown: bool, caption: String) -> void:
	badge.visible = shown
	badge.set_meta("defense_kind", kind)
	badge.set_meta("defense_value", value if shown else 0)
	var label := badge.get_node_or_null("Value") as Label
	if label != null:
		label.text = caption
	badge.tooltip_text = _tooltip_for(kind, value)


func _tooltip_for(kind: String, value: int) -> String:
	match kind:
		"shield":
			return "Shield absorbs incoming damage before Health and recovers 1 after a surviving hit. Remaining: %d." % value
		"grit":
			return "Round Grit bonus +%d. Effective Grit is base Grit plus this bonus until New Round." % value
		"ward":
			return "Ward blocks the next hit, drains 2 Momentum from the attacker, then breaks."
		"cover":
			return "The next single-target attack aimed here is redirected to the covering ally."
		_:
			return ""


func _play_ko() -> void:
	if ko_played:
		sprite.modulate = Color(0.45, 0.45, 0.45)
		modulate = Color(0.7, 0.7, 0.7, 0.85)
		return
	ko_played = true
	var tween := create_tween()
	tween.tween_property(self, "rotation", 0.7 if side_name == "enemy" else -0.7, 0.28)
	tween.parallel().tween_property(self, "modulate", Color(0.55, 0.55, 0.55, 0.8), 0.28)
	tween.tween_callback(func() -> void:
		sprite.modulate = Color(0.45, 0.45, 0.45)
	)


func _jolt(progress: float) -> void:
	if sprite == null:
		return
	var strength := 3.0 * (1.0 - progress)
	sprite.position = Vector2(sin(progress * TAU * 3.0) * strength, -20.0)


func _on_click_area_input(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(side_name, slot)


func _update_hp_fill_color() -> void:
	var ratio := 0.0
	if hp_bar.max_value > 0.0:
		ratio = clampf(hp_bar.value / hp_bar.max_value, 0.0, 1.0)
	var fill := Color(0.28, 0.82, 0.38)
	if ratio <= 0.3:
		fill = Color(0.9, 0.28, 0.24)
	elif ratio <= 0.6:
		fill = Color(0.95, 0.78, 0.22)
	if hp_fill != null:
		hp_fill.color = fill
		hp_fill.size.x = 50.0 * ratio
		hp_fill.visible = ratio > 0.0


func _stat_text(combatant: Variant) -> String:
	var grit := int(combatant.get_value("grit", 0))
	var bonus := int(combatant.get_value("round_grit_bonus", 0))
	var grit_text := "Gr%d" % grit
	if bonus > 0:
		grit_text += "+%d" % bonus
	return "Mom%d Sk%d %s Mot%d" % [
		int(combatant.get_value("momentum", 0)),
		int(combatant.get_value("skill", 0)),
		grit_text,
		int(combatant.get_value("motive", 1)),
	]


func _make_label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.9))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	return label


func _make_badge(badge_name: String, kind: String, bg: Color, fg: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = badge_name
	badge.visible = false
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	badge.mouse_default_cursor_shape = Control.CURSOR_HELP
	badge.set_meta("defense_kind", kind)
	badge.set_meta("defense_value", 0)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = fg
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 2
	style.content_margin_right = 2
	badge.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.name = "Value"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 7)
	label.add_theme_color_override("font_color", fg)
	badge.add_child(label)
	return badge


func _ellipse(rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		points.append(Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


func _build_sprite_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	var row_for_direction := {
		"left": 1,
		"right": 5,
		"down": 3,
	}
	for direction in row_for_direction:
		var row: int = row_for_direction[direction]
		var idle_name: String = "idle_" + str(direction)
		frames.add_animation(idle_name)
		frames.set_animation_speed(idle_name, 6.0)
		frames.set_animation_loop(idle_name, true)
		for column in range(IDLE_FRAME_COUNT):
			var frame := AtlasTexture.new()
			frame.atlas = IDLE_SHEET
			frame.region = Rect2(column * FRAME_SIZE, row * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
			frames.add_frame(idle_name, frame)
	return frames
