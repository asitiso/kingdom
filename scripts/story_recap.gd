extends Control

signal closed()

const UI = preload("res://scripts/ui.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const RECAPS := [
	["beacon", "배달부 레온은 사라진 마을에서 온 편지를 받았다. 리안, 에다, 도란과 암석 거인을 넘어 첫 봉화에 불을 밝히자 편지 글씨가 어머니의 필체로 바뀌었다."],
	["chapter_two_end", "세라와 운하의 장부를 되찾자 로웬은 딸 니아의 이름을 기억했다. 기억 종탑의 종이 멎은 뒤, 바르가 남긴 명령서에서 왕실 근위대의 인장이 발견됐다."],
	["chapter_three_end", "옛 근위대 성채에서 카인과 도란이 다시 만났다. 두 사람은 힘을 합쳐 피난대를 구했고, 피난민에게서 아래 성가당으로 가는 길을 들었다."],
	["chapter_four_end", "유나는 예배실에서 침묵을 이겨 내고 아버지와 함께 부르던 노래를 되찾았다. 피난민들은 그 노래를 다시 부르며 성가당 너머에서 별을 읽는 티오의 이야기를 전했다."],
	["chapter_five_end", "티오의 관측 기록으로 나침반을 맞추자 봉화의 빛이 다섯 왕국을 가리켰다. 같은 봉인 날짜와 어머니의 표식을 발견한 레온 일행은 공동 기록소로 향했다."],
	["chapter_six_end", "다섯 왕국이 전쟁에서 지운 기억이 모여 공허의 문이 열렸다. 무명의 왕은 공허를 막으려 길을 끊었다. 봉인을 두고 일행이 갈라지자 레온은 어머니의 기록을 찾아 떠났다."],
	["chapter_seven_end", "어머니의 편지에는 길 양쪽에서 서로의 이름을 기억하면 봉화가 잠시 켜진다고 적혀 있었다. 전령을 물리친 여덟 동료는 다시 모였고, 나침반은 잊혀진 수도를 가리켰다."],
	["forgotten_capital", "여덟 동료는 핵의 장막을 깨고 왕과 함께 공허의 문을 봉인했다. 왕은 아렌이라는 이름을 되찾았다. 레온은 이어진 길로 답장을 전하러 가기로 했다."]
]

var chapter_buttons: Array[Button] = []
var chapter_title: Label
var summary: Label
var art: TextureRect
var back: Button

static func available_for(stage: String) -> int:
	if stage == "epilogue":
		# The epilogue checkpoint is written before its first dialogue.
		return RECAPS.size()
	return Checkpoint.describe(stage).get("chapter_index", 0)

func configure(area: Rect2, available: int) -> void:
	UI.place(self, area)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.panel(self, Rect2(Vector2.ZERO, size))
	UI.label(self, Rect2(24, 13, size.x - 48, 54), "지난 이야기", 39, UI.PAPER, true)
	var detail := Rect2(346, 82, size.x - 370, size.y - 158)
	UI.panel(self, detail, UI.PANEL_RAISED, Color("#ad8864"))
	var art_height := minf(210.0, detail.size.y * 0.51)
	art = UI.backdrop(self, Rect2(detail.position + Vector2(7, 7), Vector2(detail.size.x - 14, art_height)), null)
	art.name = "RecapArt"
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	chapter_title = UI.label(self, Rect2(detail.position + Vector2(20, art_height + 14), Vector2(detail.size.x - 40, 42)),
		"", 29, UI.PAPER, true)
	chapter_title.name = "RecapChapter"
	summary = UI.label(self, Rect2(detail.position + Vector2(20, art_height + 65),
		Vector2(detail.size.x - 40, detail.size.y - art_height - 74)), "", 23)
	summary.name = "RecapText"
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	summary.accessibility_live = AccessibilityServer.LIVE_POLITE

	var row_height := minf(52.0, (size.y - 110.0 - (available - 1) * 6.0) / available)
	var group := ButtonGroup.new()
	for index in available:
		var button := UI.button(self, Rect2(24, 82.0 + index * (row_height + 6.0), 299, row_height),
			Checkpoint.LOCATIONS[index][0], _show_chapter.bind(index), false, 20)
		button.name = "Chapter%d" % (index + 1)
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_stylebox_override("pressed", UI.frame(Color("#685132"), UI.GOLD, 9, 2))
		chapter_buttons.append(button)
	back = UI.button(self, Rect2(size.x - 176, size.y - 62, 152, 46), "뒤로", closed.emit, true, 20)
	back.name = "Back"
	_wire_focus()
	_show_chapter(available - 1)
	chapter_buttons[available - 1].grab_focus()

func _show_chapter(index: int) -> void:
	var selected := chapter_buttons[index]
	selected.set_pressed_no_signal(true)
	chapter_title.text = selected.text
	summary.text = RECAPS[index][1]
	art.texture = load("res://assets/backdrops/%s.webp" % RECAPS[index][0])
	back.focus_neighbor_left = back.get_path_to(selected)
	back.focus_neighbor_top = back.focus_neighbor_left

func _wire_focus() -> void:
	var stops := chapter_buttons.duplicate()
	stops.append(back)
	for index in stops.size():
		var button: Button = stops[index]
		button.focus_next = button.get_path_to(stops[(index + 1) % stops.size()])
		button.focus_previous = button.get_path_to(stops[posmod(index - 1, stops.size())])
	for index in chapter_buttons.size():
		var button := chapter_buttons[index]
		button.focus_neighbor_top = button.get_path_to(chapter_buttons[maxi(index - 1, 0)])
		button.focus_neighbor_bottom = button.get_path_to(stops[index + 1])
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = button.get_path_to(back)
	back.focus_neighbor_right = NodePath(".")
	back.focus_neighbor_bottom = NodePath(".")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
