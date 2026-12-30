extends "res://scripts/combat_engine.gd"

const Battlefield := preload("res://scripts/battlefield.gd")
const BATTLER_SCRIPT := preload("res://scripts/battler.gd")
const WORLD_SCENE_PATH := "res://scenes/world.tscn"

@export var show_debug_stats := true

var host_world: Node2D
var owns_world := false
var encounter_cell := Vector2i(12, 12)
var ally_battlers: Array[Node2D] = []
var enemy_battlers: Array[Node2D] = []
var battler_cells: Dictionary = {}
var hud_layer: CanvasLayer
var turn_strip: HBoxContainer
var command_panel: PanelContainer
var command_row: HFlowContainer
var preview_label: Label
var log_panel: PanelContainer
var log_label: RichTextLabel
var log_toggle: Button
var log_expanded := false
var turn_label_text := ""
var battle_camera: Camera2D
var previous_camera: Camera2D
var overworld_player: CharacterBody2D
var player_was_visible := true
var player_process_mode := Node.PROCESS_MODE_INHERIT
const PLAY_AREA := Rect2(8, 24, 464, 186)


func _ready() -> void:
	name = "Battle"
	_setup_battlefield_host()
	super._ready()
	_refresh_presentation()
	_refresh_commands()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L:
		toggle_battle_log()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		show_debug_stats = not show_debug_stats
		_refresh_presentation()
		get_viewport().set_input_as_handled()
		return
	if battle_over or not player_turn:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		cycle_enemy_target(1)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		cycle_enemy_target(-1)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		cycle_enemy_target(1)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_command_group()
		get_viewport().set_input_as_handled()


func defense_badge(side_name: String, slot: int, kind: String) -> PanelContainer:
	var battler := _battler_for(side_name, slot)
	if battler == null:
		return null
	return battler.status_icon(kind)


func toggle_battle_log() -> void:
	log_expanded = not log_expanded
	_apply_log_visibility()


func command_button_names() -> PackedStringArray:
	var names: PackedStringArray = []
	if command_row == null:
		return names
	for child in command_row.get_children():
		if child is Button:
			names.append(str(child.text).split("\n")[0])
	return names


func open_command_group(group: String) -> void:
	command_group = group
	targeting_ally = group == "defend"
	_refresh_commands()
	_refresh_presentation()


func _process(_delta: float) -> void:
	_sync_overheads()


func _encounter_cell_from_world() -> Vector2i:
	if host_world == null:
		return Vector2i(9, 11)
	for child in host_world.get_children():
		if child is Area2D and str(child.get_meta("encounter_id", "")) == GameState.active_encounter_id:
			return Battlefield.world_to_cell(child.global_position)
	return Vector2i(9, 11)


func _sync_overheads() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var canvas_xform := viewport.get_canvas_transform()
	for battler in ally_battlers + enemy_battlers:
		if battler != null and battler.has_method("sync_overhead_to_screen"):
			battler.sync_overhead_to_screen(canvas_xform)


func _fit_camera_to_formation() -> void:
	if battle_camera == null or (ally_battlers.is_empty() and enemy_battlers.is_empty()):
		return
	var min_pos := Vector2(INF, INF)
	var max_pos := Vector2(-INF, -INF)
	for battler in ally_battlers + enemy_battlers:
		if battler == null:
			continue
		var feet: Vector2 = battler.global_position
		var head: Vector2 = battler.head_world_position() if battler.has_method("head_world_position") else feet + Vector2(0, -58)
		min_pos.x = minf(min_pos.x, feet.x - 8.0)
		max_pos.x = maxf(max_pos.x, feet.x + 8.0)
		min_pos.y = minf(min_pos.y, head.y)
		max_pos.y = maxf(max_pos.y, feet.y + 10.0)
	var span := max_pos - min_pos
	if span.x <= 1.0 or span.y <= 1.0:
		return
	var overhead_pad := 38.0
	var zoom := clampf(minf(
		(PLAY_AREA.size.x - 64.0) / span.x,
		(PLAY_AREA.size.y - overhead_pad) / span.y
	), 0.55, 1.05)
	battle_camera.zoom = Vector2(zoom, zoom)
	var viewport_center := Vector2(240, 135)
	var play_center := PLAY_AREA.position + PLAY_AREA.size * 0.5
	var formation_center := (min_pos + max_pos) * 0.5
	battle_camera.position = formation_center - (play_center - viewport_center) / zoom


func _setup_battlefield_host() -> void:
	var parent_world := get_parent() as Node2D
	if parent_world != null and parent_world.get_node_or_null("Ground") != null:
		host_world = parent_world
		owns_world = false
	else:
		host_world = load(WORLD_SCENE_PATH).instantiate()
		host_world.name = "BattleWorld"
		owns_world = true
		add_child(host_world)
		move_child(host_world, 0)

	if GameState.combat_test_mode:
		encounter_cell = Battlefield.QUICK_TEST_CELL
	elif GameState.encounter_position != Vector2.ZERO:
		encounter_cell = Battlefield.world_to_cell(GameState.encounter_position)
	elif not GameState.active_encounter_id.is_empty() and host_world != null:
		encounter_cell = _encounter_cell_from_world()
	elif GameState.return_position != Vector2.ZERO:
		encounter_cell = Battlefield.world_to_cell(GameState.return_position)
	else:
		encounter_cell = Vector2i(9, 11)
	if get_viewport() != null:
		get_viewport().physics_object_picking = true

	_pause_overworld()
	_build_hud()


func _pause_overworld() -> void:
	overworld_player = host_world.get_node_or_null("Player") as CharacterBody2D
	if overworld_player != null:
		player_was_visible = overworld_player.visible
		player_process_mode = overworld_player.process_mode
		overworld_player.visible = false
		overworld_player.set_physics_process(false)
		overworld_player.set_process(false)
		if overworld_player.has_method("set_movement_enabled"):
			overworld_player.set_movement_enabled(false)
		previous_camera = overworld_player.get_node_or_null("Camera2D") as Camera2D
		if previous_camera == null:
			for child in overworld_player.get_children():
				if child is Camera2D:
					previous_camera = child
					break
	_hide_encounter_markers(true)
	_hide_overworld_hud(true)

	battle_camera = Camera2D.new()
	battle_camera.name = "BattleCamera"
	battle_camera.position = Battlefield.tile_center(encounter_cell)
	battle_camera.zoom = Vector2(0.72, 0.72)
	var world_size := Vector2(Battlefield.map_size_for(host_world) * Battlefield.TILE_SIZE)
	battle_camera.limit_left = 0
	battle_camera.limit_top = 0
	battle_camera.limit_right = int(world_size.x)
	battle_camera.limit_bottom = int(world_size.y)
	host_world.add_child(battle_camera)
	battle_camera.make_current()


func resume_overworld() -> void:
	_clear_battlers()
	if battle_camera != null:
		battle_camera.queue_free()
		battle_camera = null
	if overworld_player != null:
		overworld_player.visible = player_was_visible
		overworld_player.set_physics_process(true)
		overworld_player.set_process(true)
		if overworld_player.has_method("set_movement_enabled"):
			overworld_player.set_movement_enabled(true)
		if previous_camera != null:
			previous_camera.make_current()
	_hide_encounter_markers(false)
	_hide_overworld_hud(false)


func _hide_encounter_markers(hidden: bool) -> void:
	if host_world == null:
		return
	for child in host_world.get_children():
		if child is Area2D:
			child.visible = not hidden
			child.monitoring = not hidden


func _hide_overworld_hud(hidden: bool) -> void:
	if host_world == null:
		return
	for child in host_world.get_children():
		if child is CanvasLayer:
			child.visible = not hidden


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "BattleHud"
	hud_layer.layer = 20
	add_child(hud_layer)

	var root := Control.new()
	root.name = "BattleRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(root)

	var strip_panel := PanelContainer.new()
	strip_panel.name = "TurnOrderStrip"
	strip_panel.position = Vector2(4, 2)
	strip_panel.size = Vector2(472, 18)
	strip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.1, 0.09, 0.88)))
	root.add_child(strip_panel)
	turn_strip = HBoxContainer.new()
	turn_strip.name = "TurnEntries"
	turn_strip.add_theme_constant_override("separation", 4)
	strip_panel.add_child(turn_strip)

	log_toggle = Button.new()
	log_toggle.name = "LogToggle"
	log_toggle.text = "Log"
	log_toggle.position = Vector2(430, 214)
	log_toggle.size = Vector2(46, 14)
	log_toggle.add_theme_font_size_override("font_size", 8)
	log_toggle.pressed.connect(toggle_battle_log)
	root.add_child(log_toggle)

	log_panel = PanelContainer.new()
	log_panel.name = "BattleLog"
	log_panel.position = Vector2(250, 38)
	log_panel.size = Vector2(226, 70)
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.1, 0.09, 0.9)))
	root.add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = false
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 8)
	log_label.add_theme_color_override("default_color", Color(0.86, 0.9, 0.84))
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_label)
	_apply_log_visibility()

	var preview_panel := PanelContainer.new()
	preview_panel.name = "AbilityPreview"
	preview_panel.position = Vector2(4, 214)
	preview_panel.size = Vector2(472, 16)
	preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.12, 0.1, 0.9)))
	root.add_child(preview_panel)
	preview_label = Label.new()
	preview_label.name = "PreviewText"
	preview_label.text = "Hover an ability to preview damage, Overwhelm, and turn order."
	preview_label.add_theme_font_size_override("font_size", 8)
	preview_label.add_theme_color_override("font_color", Color(0.84, 0.9, 0.78))
	preview_label.clip_text = true
	preview_panel.add_child(preview_label)

	command_panel = PanelContainer.new()
	command_panel.name = "AbilityMenu"
	command_panel.position = Vector2(4, 232)
	command_panel.size = Vector2(472, 36)
	command_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.12, 0.1, 0.92)))
	root.add_child(command_panel)
	command_row = HFlowContainer.new()
	command_row.name = "AbilityButtons"
	command_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	command_row.add_theme_constant_override("h_separation", 3)
	command_row.add_theme_constant_override("v_separation", 2)
	command_panel.add_child(command_row)

	hit_feedback_layer = Control.new()
	hit_feedback_layer.name = "HitFeedback"
	hit_feedback_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit_feedback_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_feedback_layer.z_index = 30
	root.add_child(hit_feedback_layer)


func _refresh_presentation() -> void:
	if host_world == null:
		return
	_ensure_valid_targets()
	if ally_battlers.size() != allies.size() or enemy_battlers.size() != enemies.size():
		_spawn_battlers()
	for index in range(allies.size()):
		_refresh_battler(allies[index], ally_battlers[index], true)
	for index in range(enemies.size()):
		_refresh_battler(enemies[index], enemy_battlers[index], false)
	_fit_camera_to_formation()
	_sync_overheads()
	_refresh_turn_strip()
	_refresh_ability_button_states()
	_present_log()


var _commands_rebuild_queued := false


func _refresh_commands() -> void:
	if command_row == null:
		return
	if _commands_rebuild_queued:
		return
	_commands_rebuild_queued = true
	call_deferred("_rebuild_commands")


func _rebuild_commands() -> void:
	_commands_rebuild_queued = false
	if command_row == null:
		return
	_clear_command_row()
	_set_preview_text("Hover an ability to preview damage, Overwhelm, and turn order.")
	if battle_over:
		if GameState.combat_test_mode:
			var rematch_button := _make_button("Rematch (Same Values)", Vector2(148, 22))
			rematch_button.pressed.connect(_rematch_same_values)
			command_row.add_child(rematch_button)
			var edit_button := _make_button("Edit Values", Vector2(90, 22))
			edit_button.pressed.connect(_edit_test_values)
			command_row.add_child(edit_button)
		else:
			var continue_button := _make_button("Continue", Vector2(90, 22))
			continue_button.pressed.connect(_return_to_forest)
			command_row.add_child(continue_button)
		return
	if not player_turn:
		var waiting := Label.new()
		waiting.text = turn_label_text if not turn_label_text.is_empty() else "Waiting for the enemy..."
		waiting.add_theme_font_size_override("font_size", 9)
		waiting.add_theme_color_override("font_color", Color(0.79, 0.84, 0.74))
		command_row.add_child(waiting)
		if GameState.combat_test_mode:
			var edit_during := _make_button("Edit Values", Vector2(80, 18))
			edit_during.pressed.connect(_edit_test_values)
			command_row.add_child(edit_during)
		return

	if command_group.is_empty():
		_add_command_button("Attack", "AttackButton", func() -> void: open_command_group("attack"))
		_add_command_button("Skills", "SkillsButton", func() -> void: open_command_group("skills"))
		_add_command_button("Defend", "DefendButton", func() -> void: open_command_group("defend"))
		var pass_button := _make_button("Pass", Vector2(56, 20))
		pass_button.name = "PassButton"
		pass_button.pressed.connect(_select_pass)
		pass_button.mouse_entered.connect(_preview_pass)
		pass_button.focus_entered.connect(_preview_pass)
		command_row.add_child(pass_button)
		if GameState.combat_test_mode:
			var edit_live := _make_button("Edit Values", Vector2(80, 20))
			edit_live.pressed.connect(_edit_test_values)
			command_row.add_child(edit_live)
		_focus_first_command()
		return

	var back_button := _make_button("Back", Vector2(48, 20))
	back_button.name = "BackButton"
	back_button.pressed.connect(_close_command_group)
	command_row.add_child(back_button)
	var actor := _active_combatant()
	for ability in abilities_in_command_group(actor, command_group):
		var button := _make_button(
			ability.ability_name + "\n" + str(ability.momentum_cost) + " Mom",
			Vector2(78, 28)
		)
		button.set_meta("ability", ability)
		button.pressed.connect(_select_ability.bind(ability))
		button.mouse_entered.connect(_preview_ability.bind(ability))
		button.focus_entered.connect(_preview_ability.bind(ability))
		command_row.add_child(button)
	_refresh_ability_button_states()
	_focus_first_command()


func _add_command_button(caption: String, node_name: String, callback: Callable) -> void:
	var button := _make_button(caption, Vector2(64, 20))
	button.name = node_name
	button.pressed.connect(callback)
	command_row.add_child(button)


func _spawn_battlers() -> void:
	_clear_battlers()
	var formation: Dictionary = Battlefield.formation_cells(
		host_world,
		encounter_cell,
		allies.size(),
		enemies.size()
	)
	var ally_cells: Array = formation["allies"]
	var enemy_cells: Array = formation["enemies"]
	for index in range(allies.size()):
		var cell: Vector2i = ally_cells[index]
		battler_cells["player_%d" % index] = cell
		ally_battlers.append(_make_battler(allies[index], true, index, cell))
	for index in range(enemies.size()):
		var cell: Vector2i = enemy_cells[index]
		battler_cells["enemy_%d" % index] = cell
		enemy_battlers.append(_make_battler(enemies[index], false, index, cell))


func _make_battler(combatant: Dictionary, is_player: bool, slot: int, cell: Vector2i) -> Node2D:
	var battler: Node2D = BATTLER_SCRIPT.new()
	host_world.add_child(battler)
	battler.position = Battlefield.tile_center(cell)
	battler.setup(combatant, is_player, slot)
	var hud_root := hud_layer.get_node_or_null("BattleRoot") as Control
	if hud_root != null and battler.has_method("attach_overhead"):
		battler.attach_overhead(hud_root)
	battler.clicked.connect(_on_battler_clicked)
	return battler


func _refresh_battler(combatant: Dictionary, battler: Node2D, is_player: bool) -> void:
	if battler == null:
		return
	_normalize_combatant_ward(combatant)
	_normalize_combatant_grit(combatant)
	combatant["_cast_marker"] = _casting_marker_text(combatant) if _is_living(combatant) else ""
	combatant["_targeted_marker"] = _targeted_marker_text(combatant) if _is_living(combatant) else ""
	var coverer_name := ""
	if _is_covered(combatant):
		coverer_name = str(_coverer_of(combatant).get("name", "ally"))
	var is_active := _is_living(combatant) and str(combatant.get("side", "")) == active_side \
		and int(combatant.get("slot", -1)) == active_slot
	var is_targeted := false
	if _is_living(combatant):
		if targeting_ally:
			is_targeted = is_player and int(combatant.get("slot", -1)) == selected_ally_slot
		else:
			is_targeted = (not is_player) and int(combatant.get("slot", -1)) == selected_enemy_slot
	battler.refresh(combatant, is_active, is_targeted, show_debug_stats, coverer_name)


func _refresh_turn_strip() -> void:
	if turn_strip == null:
		return
	for child in turn_strip.get_children():
		turn_strip.remove_child(child)
		child.free()
	for combatant in turn_order_snapshot():
		var entry := Label.new()
		entry.text = "%s %d" % [str(combatant.get("name", "?")), int(combatant.get("momentum", 0))]
		entry.add_theme_font_size_override("font_size", 8)
		var is_enemy := str(combatant.get("side", "")) == "enemy"
		entry.add_theme_color_override(
			"font_color",
			Color(1.0, 0.72, 0.66) if is_enemy else Color(0.78, 0.9, 1.0)
		)
		turn_strip.add_child(entry)


func _on_battler_clicked(side_name: String, slot: int) -> void:
	if battle_over or not player_turn:
		return
	if side_name == "player":
		targeting_ally = true
		select_ally_target(slot)
	else:
		targeting_ally = false
		select_enemy_target(slot)


func _present_hit_feedback(event: Dictionary) -> void:
	if not hit_feedback_enabled or hit_feedback_layer == null or not is_inside_tree():
		return
	var target := {
		"side": str(event.get("target_side", "")),
		"slot": int(event.get("target_slot", 0)),
	}
	_spawn_floating_damage(
		target,
		str(event.get("text", "")),
		bool(event.get("overwhelming", false)),
		int(event.get("hit_index", 0)),
		bool(event.get("warded", false)),
		bool(event.get("shield_regen", false))
	)
	if not bool(event.get("ward_drain", false)) and not bool(event.get("shield_regen", false)):
		var battler := _battler_for(str(target["side"]), int(target["slot"]))
		if battler != null:
			battler.flash(bool(event.get("overwhelming", false)))


func _present_log() -> void:
	if log_label != null:
		log_label.text = "\n".join(log_lines)


func _set_turn_text(text: String) -> void:
	turn_label_text = text


func _set_preview_text(text: String) -> void:
	if preview_label != null:
		preview_label.text = text


func _spawn_floating_damage(
	target: Dictionary,
	popup_text: String,
	overwhelming: bool,
	hit_index: int,
	warded: bool,
	shield_regen: bool = false
) -> void:
	var label := Label.new()
	label.name = "DamageNumber"
	label.text = popup_text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_meta("damage_number", true)
	label.set_meta("overwhelming", overwhelming)
	label.set_meta("hit_index", hit_index)
	label.set_meta("warded", warded)
	label.set_meta("target_side", str(target.get("side", "")))
	label.set_meta("target_slot", int(target.get("slot", 0)))
	var font_size := 18 if overwhelming else 11
	if warded:
		font_size = 10 if not overwhelming else 13
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 5 if overwhelming else 3)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.95))
	if shield_regen:
		label.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0))
	elif warded:
		label.add_theme_color_override("font_color", Color(0.72, 0.86, 1.0))
	elif overwhelming:
		label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.24))
	else:
		label.add_theme_color_override("font_color", Color(0.96, 0.97, 0.94))
	hit_feedback_layer.add_child(label)

	var anchor := _hit_feedback_anchor(target)
	var stagger := Vector2(float(hit_index) * 16.0 - 8.0, float(hit_index) * -7.0)
	label.reset_size()
	label.position = anchor + stagger - label.size * 0.5
	label.pivot_offset = label.size * 0.5
	if overwhelming:
		label.scale = Vector2(0.35, 0.35)

	var tween := create_tween()
	tween.set_parallel(true)
	if overwhelming:
		tween.tween_property(label, "scale", Vector2(1.28, 1.28), 0.08) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.chain().tween_property(label, "scale", Vector2.ONE, 0.1)
	tween.tween_property(label, "position:y", label.position.y - (14.0 if overwhelming else 10.0), 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_delay(0.2)
	tween.chain().tween_callback(label.queue_free)


func _hit_feedback_anchor(target: Dictionary) -> Vector2:
	var battler := _battler_for(str(target.get("side", "")), int(target.get("slot", 0)))
	if battler == null or hit_feedback_layer == null:
		return Vector2(240, 80)
	var canvas_pos: Vector2 = battler.feedback_anchor()
	var viewport := get_viewport()
	if viewport != null:
		canvas_pos = viewport.get_canvas_transform() * battler.feedback_anchor()
	return canvas_pos


func _battler_for(side_name: String, slot: int) -> Node2D:
	var battlers := ally_battlers if side_name == "player" else enemy_battlers
	if slot < 0 or slot >= battlers.size():
		return null
	return battlers[slot]


func _clear_battlers() -> void:
	for battler in ally_battlers + enemy_battlers:
		if battler != null and is_instance_valid(battler):
			if battler.has_method("overhead_group"):
				var overhead: Control = battler.overhead_group()
				if overhead != null and is_instance_valid(overhead):
					overhead.queue_free()
			battler.queue_free()
	ally_battlers.clear()
	enemy_battlers.clear()
	battler_cells.clear()


func _close_command_group() -> void:
	command_group = ""
	targeting_ally = false
	_refresh_commands()
	_refresh_presentation()


func _clear_command_row() -> void:
	for child in command_row.get_children():
		command_row.remove_child(child)
		child.free()


func _make_button(text: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", 9)
	button.focus_mode = Control.FOCUS_ALL
	return button


func _focus_first_command() -> void:
	if command_row == null:
		return
	for child in command_row.get_children():
		if child is Button:
			child.grab_focus()
			return


func _refresh_ability_button_states() -> void:
	if command_row == null:
		return
	for child in command_row.get_children():
		if not (child is Button) or not child.has_meta("ability"):
			continue
		var ability: AbilityDefinition = child.get_meta("ability")
		var blocked := _ward_already_active_for(ability) or _cover_needs_ally_for(ability)
		child.disabled = false
		child.modulate = Color(0.55, 0.55, 0.55) if blocked else Color.WHITE
		if _ward_already_active_for(ability):
			child.tooltip_text = "Already warded"
		elif _cover_needs_ally_for(ability):
			child.tooltip_text = "Pick another ally"
		else:
			child.tooltip_text = ""


func _apply_log_visibility() -> void:
	if log_panel != null:
		log_panel.visible = log_expanded
	if log_toggle != null:
		log_toggle.text = "Hide" if log_expanded else "Log"


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.35, 0.44, 0.36, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style


func _return_to_forest() -> void:
	resume_overworld()
	GameState.finish_battle(_living_count(enemies) <= 0)
