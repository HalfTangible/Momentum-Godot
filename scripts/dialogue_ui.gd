extends CanvasLayer
class_name DialogueUI

signal continue_requested
signal choice_selected(index: int)

var _panel: PanelContainer
var _portrait: TextureRect
var _speaker: Label
var _text: Label
var _choice_prompt: Label
var _choices: VBoxContainer
var _continue_button: Button
var _choice_buttons: Array[Button] = []
var _focused_choice_index := 0


func _ready() -> void:
	layer = 30
	_bind_panel()


func show_box(box: DialogueBox) -> void:
	_clear_choices()
	_choice_prompt.hide()
	_choices.hide()
	_continue_button.show()
	_choice_buttons.clear()
	_focused_choice_index = 0
	_panel.offset_top = -116
	_portrait.texture = box.portrait
	_portrait.visible = box.portrait != null
	_speaker.text = box.speaker_name
	_speaker.visible = not box.speaker_name.is_empty()
	_text.text = box.text


func current_speaker_name() -> String:
	return _speaker.text if _speaker != null else ""


func current_dialogue_text() -> String:
	return _text.text if _text != null else ""


func is_showing_choices() -> bool:
	return _choices != null and _choices.visible and not _choice_buttons.is_empty()


func current_choice_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for button in _choice_buttons:
		if button != null and is_instance_valid(button):
			texts.append(button.text)
	return texts


func focused_choice_index() -> int:
	return _focused_choice_index


func focus_choice(index: int) -> void:
	if _choice_buttons.is_empty():
		return
	_focused_choice_index = clampi(index, 0, _choice_buttons.size() - 1)
	var button := _choice_buttons[_focused_choice_index]
	if button != null and is_instance_valid(button):
		button.grab_focus()


func move_choice_focus(delta: int) -> void:
	if _choice_buttons.is_empty():
		return
	var next_index := posmod(_focused_choice_index + delta, _choice_buttons.size())
	focus_choice(next_index)


func confirm_focused_choice() -> void:
	if not is_showing_choices():
		return
	_on_choice_pressed(_focused_choice_index)


func show_choices(prompt: String, choices: Array[DialogueChoice]) -> void:
	_clear_choices()
	_choice_prompt.text = prompt
	_choice_prompt.visible = not prompt.is_empty()
	_focused_choice_index = 0
	for index in range(choices.size()):
		var button := Button.new()
		button.text = choices[index].text
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_ALL
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_choice_pressed.bind(index))
		button.focus_entered.connect(_on_choice_focused.bind(index))
		_choices.add_child(button)
		_choice_buttons.append(button)
	_choices.show()
	_continue_button.hide()
	_panel.offset_top = -maxi(148, 112 + choices.size() * 26)
	call_deferred("focus_choice", 0)


func _bind_panel() -> void:
	_panel = $Panel
	_portrait = $Panel/Content/DialogueRow/Portrait
	_speaker = $Panel/Content/DialogueRow/TextColumn/Speaker
	_text = $Panel/Content/DialogueRow/TextColumn/Text
	_choice_prompt = $Panel/Content/ChoicePrompt
	_choices = $Panel/Content/Choices
	_continue_button = $Panel/Content/Controls/ContinueButton
	_panel.add_theme_stylebox_override("panel", _panel_style())
	_continue_button.pressed.connect(func() -> void: continue_requested.emit())


func _unhandled_input(event: InputEvent) -> void:
	if is_showing_choices():
		if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next"):
			move_choice_focus(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_focus_prev"):
			move_choice_focus(-1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_accept"):
			confirm_focused_choice()
			get_viewport().set_input_as_handled()
		else:
			for index in range(_choice_buttons.size()):
				var action := "dialogue_choice_%d" % (index + 1)
				if InputMap.has_action(action) and event.is_action_pressed(action):
					focus_choice(index)
					confirm_focused_choice()
					get_viewport().set_input_as_handled()
					return
		return
	if event.is_action_pressed("ui_accept"):
		continue_requested.emit()
		get_viewport().set_input_as_handled()


func _clear_choices() -> void:
	_choice_buttons.clear()
	_focused_choice_index = 0
	for child in _choices.get_children():
		child.queue_free()


func _on_choice_focused(index: int) -> void:
	_focused_choice_index = index


func _on_choice_pressed(index: int) -> void:
	choice_selected.emit(index)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.075, 0.105, 0.98)
	style.border_color = Color(0.55, 0.62, 0.73, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
