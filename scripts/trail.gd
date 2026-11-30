extends Node2D

signal changed
signal investigated(index: int)

const UI = preload("res://scripts/ui.gd")
const Unit = preload("res://scripts/unit.gd")
const FLOOR := [
	Vector2(367, 273), Vector2(892, 273), Vector2(1045, 306), Vector2(1130, 376),
	Vector2(1146, 472), Vector2(1090, 552), Vector2(202, 552), Vector2(146, 496),
	Vector2(159, 376), Vector2(234, 317)
]
const OFFSETS := [Vector2(50, 6), Vector2(0, -40), Vector2(-63, 14), Vector2(-17, 48)]
enum ClueState { AVAILABLE, APPROACHING, COMPLETE }
const CLUE_COLORS := [Color("#e7bc7a"), Color("#bfe8ff"), Color("#a9dda0")]
const CLUES := [
	{"id":"tracks", "point":Vector2(345, 405), "name":"갈라진 발자국", "role":1, "action":"정찰", "benefit":"지원 궁수 체력 감소"},
	{"id":"rune", "point":Vector2(640, 463), "name":"서리 문양", "role":2, "action":"해독", "benefit":"거인의 돌갑옷 약화"},
	{"id":"ward", "point":Vector2(921, 382), "name":"기울어진 표지석", "role":3, "action":"방호", "benefit":"아군 전원 보호막 24"}
]

var party: Array[Unit] = []
var prepared: Array[String] = []
var focus := 0
var waiting := -1
var destination := -1
var at := Vector2(219, 467)
var goal := at
var elapsed := 0.0
var ground := PackedVector2Array(FLOOR)
var clue_frames: Array[StyleBoxFlat] = []

func configure(specs: Array, previous: Array[String]) -> void:
	prepared.assign(previous)
	for color in CLUE_COLORS:
		clue_frames.append(UI.frame(Color("#242039"), color, 7, 2))
	for i in specs.size():
		party.append(Unit.new(specs[i], at + OFFSETS[i], true, Unit.ArtSet.WALKING))

func order(point: Vector2) -> void:
	for index in CLUES.size():
		var clue: Dictionary = CLUES[index]
		var anchor: Vector2 = clue.point
		if Rect2(anchor - Vector2(95, 110), Vector2(190, 134)).has_point(point):
			_approach_clue(index)
			queue_redraw()
			changed.emit()
			return
	if Geometry2D.is_point_in_polygon(point, ground):
		waiting = -1
		destination = -1
		goal = point
		queue_redraw()
		changed.emit()

func approach_nearest_clue() -> void:
	if active_clue() >= 0:
		return
	var nearest := -1
	var best_distance := INF
	for index in CLUES.size():
		if prepared.has(CLUES[index].id):
			continue
		var distance := at.distance_squared_to(_clue_approach(index))
		if distance < best_distance:
			nearest = index
			best_distance = distance
	if nearest >= 0:
		_approach_clue(nearest)
		select(CLUES[nearest].role)

func stop_clue_approach() -> void:
	if destination < 0:
		return
	destination = -1
	goal = at
	queue_redraw()
	changed.emit()

func _approach_clue(index: int) -> void:
	waiting = -1
	destination = index
	goal = _clue_approach(index)

func _clue_approach(index: int) -> Vector2:
	var anchor: Vector2 = CLUES[index].point
	return _ground_point(anchor + Vector2(-82, 52))

func _ground_point(point: Vector2) -> Vector2:
	if Geometry2D.is_point_in_polygon(point, ground):
		return point
	# The painted clearing is convex, so followers can walk straight to an edge point.
	var closest := Vector2.ZERO
	var best_distance := INF
	for index in ground.size():
		var edge_point := Geometry2D.get_closest_point_to_segment(point, ground[index], ground[(index + 1) % ground.size()])
		var distance := point.distance_squared_to(edge_point)
		if distance < best_distance:
			closest = edge_point
			best_distance = distance
	return closest

func select(index: int) -> void:
	focus = index
	queue_redraw()
	if waiting >= 0 and CLUES[waiting].role == focus:
		_resolve(waiting)
	else:
		changed.emit()

func active_clue() -> int:
	return waiting if waiting >= 0 else destination

func assist_target() -> int:
	var index := active_clue()
	if index < 0:
		return -1
	var clue: Dictionary = CLUES[index]
	return index if focus != int(clue.role) and not prepared.has(clue.id) else -1

func assist() -> void:
	var index := assist_target()
	if index >= 0:
		select(CLUES[index].role)

func move_destination() -> Vector2:
	return goal if at.distance_squared_to(goal) > 4.0 else Vector2.INF

func _process(dt: float) -> void:
	elapsed += dt
	var redraw := at != goal or active_clue() >= 0
	at = at.move_toward(goal, 212.0 * dt)
	for i in party.size():
		var unit := party[i]
		var was_walking := unit.walked
		unit.tick(dt)
		var offset: Vector2 = OFFSETS[i]
		if i == focus:
			offset = OFFSETS[0]
		elif i == 0:
			offset = OFFSETS[focus]
		unit.walk(_ground_point(at + offset), 262.0, dt)
		redraw = redraw or was_walking or unit.walked
	if destination >= 0 and move_destination() == Vector2.INF:
		var reached := destination
		destination = -1
		_resolve(reached)
	if redraw:
		queue_redraw()

func _resolve(index: int) -> void:
	var clue: Dictionary = CLUES[index]
	if prepared.has(clue.id):
		changed.emit()
		return
	if focus != int(clue.role):
		waiting = index
		changed.emit()
		return
	waiting = -1
	prepared.append(clue.id)
	changed.emit()
	investigated.emit(index)

func _draw() -> void:
	if party.is_empty():
		return
	for index in CLUES.size():
		var clue: Dictionary = CLUES[index]
		var point: Vector2 = clue.point
		var state := _clue_state(index)
		var glow: Color = CLUE_COLORS[state]
		var pulse := sin(elapsed * 3.0) if state == ClueState.APPROACHING else 0.0
		draw_set_transform(point, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 31.0, Color(glow, 0.15), true, -1, true)
		draw_arc(Vector2.ZERO, 29.0 + pulse * 2.5, 0.0, TAU, 40, Color(glow, 0.82), 2.4, true)
		draw_set_transform(Vector2.ZERO)
		var center := point - Vector2(0, 10.0 + pulse * 3.0)
		var glyph := PackedVector2Array([center + Vector2(0, -10), center + Vector2(8, 0), center + Vector2(0, 10), center + Vector2(-8, 0)])
		draw_colored_polygon(glyph, glow)
	var ordered: Array[Unit] = party.duplicate()
	ordered.sort_custom(func(a: Unit, b: Unit) -> bool: return a.at.y < b.at.y)
	for unit in ordered:
		var art := unit.current_pose()
		if art == null:
			continue
		var depth := UI.exploration_sprite_scale(unit.at.y)
		var height := (109.0 if unit.info.id == "doran" else 99.0) * depth
		var width := float(art.get_width()) / art.get_height() * height
		UI.draw_contact_shadow(self, unit.at + Vector2(0, 1), height * 0.29)
		if unit == party[focus]:
			draw_set_transform(unit.at, 0.0, Vector2(depth, depth * 0.42))
			draw_arc(Vector2.ZERO, 31.0, 0.0, TAU, 40, Color("#d1ebff"), 2.6, true)
		draw_set_transform(unit.at, 0.0, Vector2(unit.sprite_flip(), 1.0))
		draw_texture_rect(art, Rect2(-width * 0.5, -height, width, height), false)
	draw_set_transform(Vector2.ZERO)
	var approach := move_destination()
	if approach != Vector2.INF:
		UI.draw_move_destination(self, approach)
	for index in CLUES.size():
		_draw_clue_label(index)

func _clue_state(index: int) -> ClueState:
	if prepared.has(CLUES[index].id):
		return ClueState.COMPLETE
	return ClueState.APPROACHING if active_clue() == index else ClueState.AVAILABLE

func _draw_clue_label(index: int) -> void:
	var clue: Dictionary = CLUES[index]
	var state := _clue_state(index)
	var color: Color = CLUE_COLORS[state]
	var point: Vector2 = clue.point
	var member: Unit = party[clue.role]
	var box := Rect2(point - Vector2(92, 105), Vector2(184, 53))
	draw_line(Vector2(point.x, box.end.y), point - Vector2(0, 23), Color(color, 0.76), 1.5, true)
	draw_style_box(clue_frames[state], box)
	draw_string(UI.HEADING, box.position + Vector2(3, 22), clue.name, HORIZONTAL_ALIGNMENT_CENTER, 178, 22, UI.PAPER)
	var detail: String = "조사 완료" if state == ClueState.COMPLETE else "%s · %s" % [member.info.name, clue.action]
	draw_string(UI.BODY, box.position + Vector2(3, 44), detail, HORIZONTAL_ALIGNMENT_CENTER, 178, 18, color)
