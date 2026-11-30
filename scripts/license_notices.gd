extends Control

signal closed()

const UI = preload("res://scripts/ui.gd")
const FONT_NOTICE := "res://assets/fonts/Maplestory-NOTICE.txt"
const ANDROID_NOTICE := "res://assets/notices/Android-NOTICE.txt"
const LLVM_LICENSE := "res://assets/notices/LLVM-libcxx-LICENSE.txt"

func configure(bounds: Rect2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, bounds)
	UI.panel(self, Rect2(Vector2.ZERO, size))
	UI.label(self, Rect2(28, 10, size.x - 56, 57), "라이선스", 38, UI.PAPER, true)

	var scroll_area := Rect2(28, 75, size.x - 56, size.y - 171)
	UI.panel(self, scroll_area, Color("#19192b"), Color("#806f60"))
	var scroll := ScrollContainer.new()
	scroll.name = "NoticeScroll"
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.accessibility_name = "라이선스 본문"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	UI.place(scroll, scroll_area.grow(-3.0))
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 15)
	scroll.add_child(margin)
	var body := UI.label(margin, Rect2(), "", 22, UI.PAPER)
	body.name = "NoticeBody"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = _notice_text()

	var back := UI.button(self, Rect2(size.x - 220, size.y - 83, 192, 67), "뒤로", closed.emit, true, 25)
	back.name = "Back"
	scroll.focus_next = scroll.get_path_to(back)
	scroll.focus_previous = scroll.focus_next
	back.focus_next = back.get_path_to(scroll)
	back.focus_previous = back.focus_next
	back.grab_focus()

func _notice_text() -> String:
	var sections := PackedStringArray([
		FileAccess.get_file_as_string(FONT_NOTICE).strip_edges(),
		"Godot Engine\n\n" + Engine.get_license_text().strip_edges(),
		FileAccess.get_file_as_string(ANDROID_NOTICE).strip_edges(),
		"Godot 구성요소별 저작권"
	])
	for component in Engine.get_copyright_info():
		var lines := PackedStringArray([component.name])
		for part in component.parts:
			lines.append("\n".join(part.copyright))
			lines.append("License · " + part.license)
		sections.append("\n".join(lines))
	var licenses := Engine.get_license_info()
	sections.append("구성요소 라이선스 전문")
	for identifier in licenses:
		sections.append(identifier + "\n\n" + str(licenses[identifier]).strip_edges())
	sections.append("LLVM libc++ 라이선스\n\n" + FileAccess.get_file_as_string(LLVM_LICENSE).strip_edges())
	return "\n\n".join(sections)

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
