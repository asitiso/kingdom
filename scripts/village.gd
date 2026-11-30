extends Node2D

signal met(index: int)
signal approach_changed

const UI = preload("res://scripts/ui.gd")
const Unit = preload("res://scripts/unit.gd")
const GROUND := Rect2(130, 310, 1020, 260)
const OPENING_FLOOR := [
	Vector2(160, 281), Vector2(530, 249), Vector2(887, 263), Vector2(1112, 303),
	Vector2(1161, 415), Vector2(1161, 590), Vector2(138, 590), Vector2(115, 466)
]
const PEOPLE := [
	["bram", "우편장 브람", Vector2(325, 346)],
	["mira", "제빵사 미라", Vector2(671, 398)],
	["orr", "파수꾼 오르", Vector2(980, 475)]
]
const PLATE_FONT_SIZE := 22
const OPENING_RESIDENT_LIGHT := {
	"bram": Color(1.11, 1.16, 1.21),
	"orr": Color(1.16, 1.20, 1.25)
}

var people: Array
var visited: Array[bool] = []
var hero: Unit
var resident_art: Array[Texture2D] = []
var goal := Vector2(290, 516)
var ground := GROUND
var floor_outline := PackedVector2Array()
var show_resident_plates := false
var show_visited_marks := false
var resident_plates: Array[Rect2] = []
var nameplate_frame: StyleBoxFlat
var objective_frame: StyleBoxFlat
var resident := -1
var objective_resident := -1
var blocked_residents: Array[int] = []
var time := 0.0
var drawn_hero_at := Vector2.INF
var drawn_destination := Vector2.INF
var drawn_walking := false
var drawn_objective := -1
var drawn_visited: Array[bool] = []

func configure(spec: Dictionary, residents: Array = PEOPLE, walkable := GROUND) -> void:
	people = residents
	ground = walkable
	visited.resize(people.size())
	visited.fill(false)
	hero = Unit.new(spec, goal, true, Unit.ArtSet.WALKING)

func _ready() -> void:
	for person in people:
		resident_art.append(null if String(person[0]).is_empty() else load(resident_art_path(person[0])))
	if show_resident_plates:
		nameplate_frame = UI.frame(Color("#242039"), Color("#8e796c"), 7)
		objective_frame = UI.frame(Color("#30253a"), UI.GOLD, 7, 2)
		for index in people.size():
			var foot: Vector2 = people[index][2]
			var title_width := UI.HEADING.get_string_size(people[index][1], HORIZONTAL_ALIGNMENT_LEFT, -1, PLATE_FONT_SIZE).x
			var width := maxf(126.0, ceilf(title_width) + 44.0)
			resident_plates.append(Rect2(foot - Vector2(width * 0.5, _person_height(index) + 48.0), Vector2(width, 35)))

static func resident_art_path(id: String) -> String:
	return "res://assets/sprites/%s.png" % id

func order(point: Vector2) -> void:
	for index in people.size():
		var foot: Vector2 = people[index][2]
		var height := _person_height(index)
		var reaches_label := not resident_plates.is_empty() and resident_plates[index].has_point(point)
		if reaches_label or Rect2(foot - Vector2(62, height + 40), Vector2(124, height + 55)).has_point(point):
			approach_resident(index)
			return
	var on_ground := ground.has_point(point) if floor_outline.is_empty() else Geometry2D.is_point_in_polygon(point, floor_outline)
	if on_ground:
		goal = point
		_set_resident(-1)

func meeting_point(index: int) -> Vector2:
	var foot: Vector2 = people[index][2]
	return (foot + Vector2(-30, 47)).clamp(ground.position, ground.end)

func approach_resident(index: int) -> void:
	if index in blocked_residents:
		return
	goal = meeting_point(index)
	_set_resident(index)

func stop_approach() -> void:
	goal = hero.at
	_set_resident(-1)

func _set_resident(index: int) -> void:
	if resident == index:
		return
	resident = index
	approach_changed.emit()

func move_destination() -> Vector2:
	return goal if hero.at.distance_squared_to(goal) > 4.0 else Vector2.INF

func _process(dt: float) -> void:
	time += dt
	hero.tick(dt)
	if move_destination() != Vector2.INF:
		hero.walk(goal, 255.0, dt)
	elif resident >= 0:
		var index := resident
		_set_resident(-1)
		visited[index] = true
		met.emit(index)
	# Only unplated residents use bobbing markers.
	if (resident_plates.is_empty() or hero.at != drawn_hero_at or hero.walked != drawn_walking
			or move_destination() != drawn_destination or objective_resident != drawn_objective
			or (show_visited_marks and visited != drawn_visited)):
		queue_redraw()

func _draw() -> void:
	drawn_hero_at = hero.at
	drawn_walking = hero.walked
	drawn_objective = objective_resident
	if show_visited_marks:
		drawn_visited.assign(visited)
	var order_y: Array[Vector2] = [Vector2(-1, hero.at.y)]
	for index in people.size():
		order_y.append(Vector2(index, people[index][2].y))
	order_y.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for row in order_y:
		var index := int(row.x)
		if index == -1:
			_person(hero.current_pose(), hero.at, 104.0 * _sprite_scale(hero.at.y), hero.sprite_flip())
			continue
		var foot: Vector2 = people[index][2]
		var height := _person_height(index)
		if index < resident_art.size():
			var light: Color = Color.WHITE if floor_outline.is_empty() else OPENING_RESIDENT_LIGHT.get(people[index][0], Color.WHITE)
			_person(resident_art[index], foot, height, 1.0, light)
		if not resident_plates.is_empty():
			continue
		var title: String = people[index][1]
		var width := UI.BODY.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_rect(Rect2(foot - Vector2(width * 0.5 + 10, height + 29), Vector2(width + 20, 26)), Color("#182337"))
		draw_string(UI.BODY, foot - Vector2(width * 0.5, height + 9), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.PAPER)
		if not visited[index] and (objective_resident < 0 or objective_resident == index):
			var center := foot - Vector2(0, height + 40 + sin(time * 3.0 + index) * 4)
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -8), center + Vector2(7, 0), center + Vector2(0, 8), center + Vector2(-7, 0)]), UI.GOLD)
	for index in resident_plates.size():
		_draw_resident_plate(index)
	drawn_destination = move_destination()
	if drawn_destination != Vector2.INF:
		UI.draw_move_destination(self, drawn_destination)

func _draw_resident_plate(index: int) -> void:
	var bounds := resident_plates[index]
	var main := index == objective_resident
	var read_mark := show_visited_marks and visited[index] and not main
	draw_style_box(objective_frame if main else nameplate_frame, bounds)
	var text_inset := 29.0 if main or read_mark else 6.0
	draw_string(UI.HEADING, bounds.position + Vector2(text_inset, 25), people[index][1],
		HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x - text_inset - 6.0, PLATE_FONT_SIZE, UI.PAPER)
	var center := bounds.position + Vector2(16, 17.5)
	if main:
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -7), center + Vector2(6, 0), center + Vector2(0, 7), center + Vector2(-6, 0)
		]), UI.GOLD)
	elif read_mark:
		draw_polyline(PackedVector2Array([center + Vector2(-5, 0), center + Vector2(-1, 4), center + Vector2(6, -5)]),
			Color("#b6d8bd"), 2.0, true)

func _person_height(index: int) -> float:
	var height := float(people[index][3]) if people[index].size() > 3 else 94.0
	return height * _sprite_scale(people[index][2].y)

func _sprite_scale(foot_y: float) -> float:
	return 1.0 if floor_outline.is_empty() else UI.exploration_sprite_scale(foot_y)

func _person(art: Texture2D, point: Vector2, height: float, direction: float, tint := Color.WHITE) -> void:
	if art == null:
		return
	var width := float(art.get_width()) / art.get_height() * height
	UI.draw_contact_shadow(self, point + Vector2(0, 1), height * 0.29)
	draw_set_transform(point, 0, Vector2(direction, 1.0))
	draw_texture_rect(art, Rect2(-width / 2, -height, width, height), false, tint)
	draw_set_transform(Vector2.ZERO)
