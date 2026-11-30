extends Node2D

enum Link { RELAY, BRIDGE, ALLEY, FLOOD }

const LINK_NAMES := ["종루 우회선", "파란 다리", "물잠긴 골목", "침수 수로"]
const SOURCE := Vector2(306, 341)
const RELAY := Vector2(625, 266)
const BRIDGE := Vector2(937, 256)
const ALLEY := Vector2(934, 412)
const ROUTES := [
	[SOURCE, Vector2(410, 324), Vector2(485, 292), Vector2(544, 272), RELAY],
	[RELAY, Vector2(718, 248), Vector2(803, 250), BRIDGE],
	[RELAY, Vector2(677, 307), Vector2(761, 338), Vector2(853, 385), ALLEY],
	[SOURCE, Vector2(398, 367), Vector2(516, 395), Vector2(628, 407), Vector2(753, 418)],
]
const POWERED := Color("#ffe28c")
const INACTIVE := Color("#8b9eb0")
const FLOODED := Color("#ffa18d")

var enabled: Array[bool] = [false, false, false, false]

func configure(restored: bool) -> void:
	enabled.assign([restored, restored, restored, false])
	queue_redraw()

func toggle(link: int) -> void:
	enabled[link] = not enabled[link]
	queue_redraw()

func energized(link: int) -> bool:
	return enabled[link] and (link == Link.RELAY or link == Link.FLOOD or enabled[Link.RELAY])

func connected_addresses() -> int:
	return int(energized(Link.BRIDGE)) + int(energized(Link.ALLEY))

func can_restore() -> bool:
	return connected_addresses() == 2 and not enabled[Link.FLOOD]

func _draw() -> void:
	for index in ROUTES.size():
		var points := PackedVector2Array(ROUTES[index])
		if energized(index):
			var color := FLOODED if index == Link.FLOOD else POWERED
			draw_polyline(points, Color(color, 0.25), 13.0, true)
			draw_polyline(points, color, 4.0, true)
		else:
			for step in range(1, points.size()):
				draw_dashed_line(points[step - 1], points[step], INACTIVE, 2.0, 9.0, true, true)
	for index in 3:
		var point: Vector2 = ROUTES[index].back()
		draw_circle(point, 8.0, Color("#243246"), true, -1.0, true)
		draw_circle(point, 4.5, POWERED if energized(index) else INACTIVE, true, -1.0, true)
	draw_circle(SOURCE, 5.0, POWERED, true, -1.0, true)
