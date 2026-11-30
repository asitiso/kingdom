extends Control

signal aligned(count: int)

const UI = preload("res://scripts/ui.gd")
const ChapterFive = preload("res://scripts/chapter_five.gd")
const DESIGN_SIZE := Vector2(1200, 550)
const RECORD_CENTER := Vector2(176, 228)
const RECORD_RADII := Vector2(115, 90)
const COMPASS_CENTER := Vector2(787, 222)
const COMPASS_RADII := Vector2(283, 137)
const DIRECTIONS := ["북", "북동", "동", "남동", "남", "남서", "서", "북서"]
const LINE := Color("#576f8b")

var matched := 0
var buttons: Array[Button] = []
var continue_button: Button
var count_label: Label
var record_hint: Label
var guide: Label
var panel_style := UI.frame(Color(0.06, 0.10, 0.17, 0.91), UI.GOLD)

func configure(area: Rect2, saved_count: int, travel: Callable) -> void:
	var factor := minf(area.size.x / DESIGN_SIZE.x, area.size.y / DESIGN_SIZE.y)
	position = area.get_center() - DESIGN_SIZE * factor * 0.5
	size = DESIGN_SIZE
	scale = Vector2.ONE * factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	matched = clampi(saved_count, 0, ChapterFive.ALIGNMENT.size())
	UI.label(self, Rect2(24, 20, 305, 44), "관측 기록", 31, UI.PAPER, true)
	record_hint = UI.label(self, Rect2(24, 68, 306, 40), "", 22, UI.PAPER, true)
	record_hint.name = "ObservationHint"
	count_label = UI.label(self, Rect2(24, 367, 305, 43), "", 22, UI.GOLD)
	UI.label(self, Rect2(397, 20, 420, 44), "기억의 나침반", 31, UI.PAPER, true)
	for index in DIRECTIONS.size():
		var at := _point(index, COMPASS_CENTER, COMPASS_RADII)
		var button := UI.button(self, Rect2(at - Vector2(55, 33), Vector2(110, 66)),
			DIRECTIONS[index], _choose.bind(index), false, 24)
		buttons.append(button)
	guide = UI.label(self, Rect2(22, 475, 880, 56), "", 23)
	continue_button = UI.button(self, Rect2(952, 468, 226, 68), "봉화로   ›", travel, true, 24)
	_refresh()

func set_paused(paused: bool) -> void:
	var mode := Control.FOCUS_NONE if paused else Control.FOCUS_ALL
	for button in buttons:
		button.focus_mode = mode
	continue_button.focus_mode = mode

func _choose(index: int) -> void:
	if matched == ChapterFive.ALIGNMENT.size():
		return
	if index != ChapterFive.ALIGNMENT[matched]:
		guide.text = "방향이 다릅니다. ‘%s’ 선택 · 기록의 %d번 별을 확인하세요." % [DIRECTIONS[index], matched + 1]
		return
	matched += 1
	_refresh()
	aligned.emit(matched)

func _refresh() -> void:
	var total := ChapterFive.ALIGNMENT.size()
	count_label.text = "맞춘 별    %d / %d" % [matched, total]
	record_hint.text = "세 별을 모두 확인했습니다." if matched == total else "다음은 %d번 별입니다." % (matched + 1)
	for index in buttons.size():
		var order := ChapterFive.ALIGNMENT.find(index)
		var confirmed := order >= 0 and order < matched
		buttons[index].text = "%s  ★" % DIRECTIONS[index] if confirmed else DIRECTIONS[index]
		buttons[index].disabled = confirmed or matched == total
		if confirmed:
			buttons[index].add_theme_color_override("font_disabled_color", Color("#f9db9e"))
			buttons[index].add_theme_stylebox_override("disabled", UI.frame(Color("#34334b"), Color("#e9c87d"), 9, 2))
	continue_button.disabled = matched < total
	guide.text = "봉화의 좌표를 찾았습니다." if matched == total else "나침반에서 관측 기록의 %d번 별을 고르세요." % (matched + 1)
	queue_redraw()

func _point(index: int, center: Vector2, radii: Vector2) -> Vector2:
	return center + Vector2.from_angle(float(index) * TAU / DIRECTIONS.size() - PI * 0.5) * radii

func _draw() -> void:
	draw_style_box(panel_style, Rect2(0, 0, 352, 438))
	draw_style_box(panel_style, Rect2(374, 0, 826, 438))
	draw_style_box(panel_style, Rect2(0, 458, 1200, 92))
	_draw_ring(RECORD_CENTER, RECORD_RADII)
	_draw_ring(COMPASS_CENTER, COMPASS_RADII)
	_draw_alignment(RECORD_CENTER, RECORD_RADII, ChapterFive.ALIGNMENT.size(), true)
	_draw_alignment(COMPASS_CENTER, COMPASS_RADII, matched, false)
	draw_circle(COMPASS_CENTER, 9.0, UI.GOLD, true, -1, true)
	draw_arc(COMPASS_CENTER, 16.0, 0.0, TAU, 32, LINE, 1.5, true)
	if matched > 0:
		var target := _point(ChapterFive.ALIGNMENT[matched - 1], COMPASS_CENTER, COMPASS_RADII)
		var direction := COMPASS_CENTER.direction_to(target)
		var tip := target - direction * 54.0
		var side := direction.orthogonal() * 6.0
		draw_line(COMPASS_CENTER, tip, UI.GOLD, 2.0, true)
		draw_colored_polygon(PackedVector2Array([tip, tip - direction * 14.0 + side, tip - direction * 14.0 - side]), UI.GOLD)

func _draw_ring(center: Vector2, radii: Vector2) -> void:
	var points := PackedVector2Array()
	for index in 73:
		points.append(center + Vector2.from_angle(float(index) * TAU / 72.0) * radii)
	draw_polyline(points, LINE, 1.5, true)
	for index in DIRECTIONS.size():
		var at := _point(index, center, radii)
		draw_line(center, at, Color(LINE, 0.30), 1.0, true)
		draw_circle(at, 3.0, LINE, true, -1, true)

func _draw_alignment(center: Vector2, radii: Vector2, count: int, numbered: bool) -> void:
	var points := PackedVector2Array()
	for index in count:
		points.append(_point(ChapterFive.ALIGNMENT[index], center, radii))
	if count >= 2:
		draw_polyline(points, LINE if numbered else UI.GOLD, 2.6, true)
		if numbered and matched >= 2:
			draw_polyline(points.slice(0, matched), UI.GOLD, 2.6, true)
	if numbered:
		for index in count:
			var at := points[index]
			var current := index == matched
			var color := UI.GOLD if index <= matched else UI.MUTED
			draw_circle(at, 19.0, UI.GOLD if current else Color("#19273a"), true, -1, true)
			draw_circle(at, 24.0 if current else 19.0, color, false, 2.0, true)
			draw_string(UI.HEADING, at + Vector2(-6, 8), str(index + 1),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.INK if current else color)
