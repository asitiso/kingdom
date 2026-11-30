extends Control

signal selected(entry: String)
signal closed()
signal mode_requested()

const UI = preload("res://scripts/ui.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const ChapterEight = preload("res://scripts/chapter_eight.gd")
const CHAPTERS := [
	["village", "존재하지 않는 마을"],
	["fog_city", "기억을 훔치는 사람들"],
	["fortress_gate", "무너진 왕실 근위대"],
	["lower_chapel", "기억을 부르는 노래"],
	["star_observatory", "별을 읽는 소년"],
	["joint_archive", "다섯 왕국의 죄"],
	["river_waystation", "함께 기억한다는 것"],
	["forgotten_capital", "잊혀진 왕국의 길"]
]
const BATTLES := ["forest", "boss", "canal", "bell_tower", "escort_bridge", "memory_nave", "beacon_platform",
	"war_memory", "reunion_crossing", "void_gate"]

var _load_preview: Callable

static func preview_paths() -> Array[String]:
	var paths: Array[String] = []
	for entry: Array in CHAPTERS:
		paths.append(_preview_path(entry[0], false))
	for entry: String in BATTLES:
		paths.append(_preview_path(entry, true))
	return paths

static func _preview_path(entry: String, battles: bool) -> String:
	var folder := "battle_previews" if battles else "chapter_previews"
	return "res://assets/%s/%s.webp" % [folder, entry]

static func final_record_key(formation: String) -> String:
	return "void_gate_" + formation

static func format_time(tenths: int) -> String:
	return "%.1f초" % (tenths * 0.1)

func configure(area: Rect2, load_preview: Callable, battles := false, focus_entry := "", records: Dictionary[String, int] = {}) -> void:
	_load_preview = load_preview
	UI.place(self, area)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.panel(self, Rect2(Vector2.ZERO, size))
	var guide := "도입 대화 없이 전투를 시작합니다." if battles else "장을 누르면 첫 장면으로 이동합니다."
	var chapter_tab := Rect2(size.x - 416, 16, 190, 56)
	var battle_tab := Rect2(size.x - 214, 16, 190, 56)
	UI.label(self, Rect2(24, 15, chapter_tab.position.x - 40, 52), "다시 하기", 39, UI.PAPER, true)
	UI.label(self, Rect2(25, 66, chapter_tab.position.x - 40, 32), guide, 21, UI.MUTED)
	var current_tab := UI.panel(self, battle_tab if battles else chapter_tab, Color("#ecc07b"), Color("#ffdfa2"))
	current_tab.name = "ReplayCurrentMode"
	var current_name := "전투 다시 하기" if battles else "장 다시 하기"
	var current_label := UI.label(current_tab, Rect2(Vector2.ZERO, current_tab.size), current_name, 22, UI.INK, true)
	current_label.name = "ModeLabel"
	current_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var switch := UI.button(self, chapter_tab if battles else battle_tab, "장 다시 하기" if battles else "전투 다시 하기",
		mode_requested.emit, false, 22)
	switch.name = "ReplayModeButton"
	var columns := 2 if battles else 4
	var entries := BATTLES.size() if battles else CHAPTERS.size()
	var rows := ceili(float(entries) / columns)
	var gap := 12.0
	var width := (size.x - 48.0 - gap * (columns - 1)) / columns
	var height := (size.y - 192.0 - gap * (rows - 1)) / rows
	var cards: Array[Button] = []
	for index in entries:
		var row := floori(float(index) / columns)
		var x := 24.0 + (index % columns) * (width + gap)
		var y := 111.0 + row * (height + gap)
		var bounds := Rect2(x, y, width, height)
		cards.append(_battle_card(BATTLES[index], bounds, records) if battles else _chapter_card(index, bounds))
	var back := UI.button(self, Rect2(24, size.y - 58, 150, 46), "뒤로", closed.emit, false, 20)
	_wire_focus(cards, back, switch, columns)
	var preferred := get_node_or_null(focus_entry) as Button if not focus_entry.is_empty() else null
	(preferred if preferred != null else cards[0]).grab_focus()

func _chapter_card(index: int, area: Rect2) -> Button:
	var chapter: Array = CHAPTERS[index]
	var entry: String = chapter[0]
	var number := "제%d장" % (index + 1)
	var card := UI.button(self, area, "", selected.emit.bind(entry))
	card.name = entry
	card.accessibility_name = "%s %s 다시 하기" % [number, chapter[1]]
	var width := area.size.x
	var image_bottom := area.size.y - 47.0
	var preview := UI.backdrop(card, Rect2(6, 6, width - 12, image_bottom - 6), _load_preview.call(_preview_path(entry, false)))
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.panel(card, Rect2(13, image_bottom - 33, 65, 27), Color("#1c2b45"), Color("#b99a6d"))
	var tag := UI.label(card, Rect2(13, image_bottom - 33, 65, 27), number, 17, Color("#ffdd9b"))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.label(card, Rect2(15, image_bottom + 3, width - 30, 40), chapter[1], 22, UI.PAPER, true)
	return card

func _battle_card(entry: String, area: Rect2, records: Dictionary[String, int]) -> Button:
	var location := Checkpoint.describe(entry)
	var chapter_index: int = location.chapter_index
	var chapter := "최종장" if entry == "void_gate" else "제%d장" % (chapter_index + 1)
	var card := UI.button(self, area, "", selected.emit.bind(entry))
	card.name = entry
	card.accessibility_name = "%s %s 전투 다시 하기" % [chapter, location.place]
	var image := UI.backdrop(card, Rect2(6, 6, 108, area.size.y - 12), _load_preview.call(_preview_path(entry, true)))
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.label(card, Rect2(129, 3, area.size.x - 144, 24), chapter, 17, Color("#ffdd9b"))
	UI.label(card, Rect2(128, 25, area.size.x - 143, area.size.y - 27), location.place, 24, UI.PAPER, true)
	var record_text := _battle_record_text(entry, records)
	if not record_text.is_empty():
		var record := UI.label(card, Rect2(128, 3, area.size.x - 146, 24), record_text, 18, Color("#ffdd9b"))
		record.name = "BestTime"
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.accessibility_name += ", " + record_text
	return card

func _battle_record_text(entry: String, records: Dictionary[String, int]) -> String:
	if entry != "void_gate":
		var best: int = records.get(entry, 0)
		return "최고 " + format_time(best) if best > 0 else ""
	var recorded := 0
	for formation: String in ChapterEight.FORMATIONS:
		if records.get(final_record_key(formation), 0) > 0:
			recorded += 1
	return "기록 %d/%d" % [recorded, ChapterEight.FORMATIONS.size()] if recorded > 0 else ""

func _wire_focus(cards: Array[Button], back: Button, switch: Button, columns: int) -> void:
	var stops := cards.duplicate()
	stops.append(back)
	stops.append(switch)
	for index in stops.size():
		var button: Button = stops[index]
		button.focus_next = button.get_path_to(stops[(index + 1) % stops.size()])
		button.focus_previous = button.get_path_to(stops[posmod(index - 1, stops.size())])
	for index in cards.size():
		var card := cards[index]
		var column := index % columns
		card.focus_neighbor_left = card.get_path_to(card if column == 0 else cards[index - 1])
		card.focus_neighbor_right = card.get_path_to(card if column == columns - 1 or index + 1 == cards.size() else cards[index + 1])
		card.focus_neighbor_top = card.get_path_to(switch if index < columns else cards[index - columns])
		card.focus_neighbor_bottom = card.get_path_to(cards[index + columns] if index + columns < cards.size() else back)
	var last_index := cards.size() - 1
	back.focus_neighbor_top = back.get_path_to(cards[last_index - last_index % columns])
	back.focus_neighbor_bottom = NodePath(".")
	back.focus_neighbor_left = NodePath(".")
	back.focus_neighbor_right = NodePath(".")
	switch.focus_neighbor_top = NodePath(".")
	switch.focus_neighbor_left = NodePath(".")
	switch.focus_neighbor_right = NodePath(".")
	switch.focus_neighbor_bottom = switch.get_path_to(cards[0])

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
