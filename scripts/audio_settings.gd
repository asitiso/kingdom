extends Control

signal changed(bus: StringName, level: int)
signal closed()

const UI = preload("res://scripts/ui.gd")
const MUSIC := &"Music"
const EFFECTS := &"Effects"
const PANEL_SIZE := Vector2(608, 392)

func configure(center: Vector2, levels: Dictionary[StringName, int]) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, Rect2(center - PANEL_SIZE * 0.5, PANEL_SIZE))
	UI.panel(self, Rect2(Vector2.ZERO, PANEL_SIZE))
	UI.label(self, Rect2(32, 23, 544, 52), "소리 설정", 40, UI.PAPER, true)
	UI.fill(self, Rect2(32, 82, 544, 1), Color("#73644e"))
	var music := _volume_row(99, "배경음악", MUSIC, levels[MUSIC])
	var effects := _volume_row(211, "효과음", EFFECTS, levels[EFFECTS])
	var back := UI.button(self, Rect2(408, 320, 168, 52), "뒤로", closed.emit, true)
	var controls: Array[Control] = [music, effects, back]
	for index in controls.size():
		var control := controls[index]
		control.focus_next = control.get_path_to(controls[(index + 1) % controls.size()])
		control.focus_previous = control.get_path_to(controls[posmod(index - 1, controls.size())])
		control.focus_neighbor_top = control.get_path_to(controls[maxi(0, index - 1)])
		control.focus_neighbor_bottom = control.get_path_to(controls[mini(index + 1, controls.size() - 1)])
	back.focus_neighbor_left = NodePath(".")
	back.focus_neighbor_right = NodePath(".")
	music.grab_focus()

func _volume_row(y: float, copy: String, bus: StringName, level: int) -> HSlider:
	UI.label(self, Rect2(32, y, 408, 37), copy, 25, UI.PAPER, true)
	var readout := UI.label(self, Rect2(464, y, 112, 37), "%d%%" % level, 24, UI.PAPER)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.name = bus
	slider.accessibility_name = copy
	slider.max_value = 100.0
	slider.step = 5.0
	slider.set_value_no_signal(level)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.add_theme_stylebox_override("slider", _track(Color("#363f54"), Color("#847552")))
	slider.add_theme_stylebox_override("grabber_area", _track(Color("#bd935c"), UI.GOLD))
	slider.add_theme_stylebox_override("grabber_area_highlight", _track(Color("#dcb679"), Color("#ffe2a1")))
	slider.add_theme_icon_override("grabber", _knob(Color("#c89456"), Color("#ffe2a5")))
	slider.add_theme_icon_override("grabber_highlight", _knob(Color("#ffca75"), UI.PAPER))
	add_child(slider)
	UI.place(slider, Rect2(32, y + 40, 544, 49))
	slider.value_changed.connect(func(value: float) -> void:
		readout.text = "%d%%" % int(value)
		changed.emit(bus, int(value)))
	return slider

func _track(tint: Color, edge: Color) -> StyleBoxFlat:
	var track := UI.frame(tint, edge, 5)
	track.shadow_size = 0
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	return track

func _knob(low: Color, high: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([high, low])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 22
	texture.height = 30
	texture.fill_to = Vector2.DOWN
	return texture

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
