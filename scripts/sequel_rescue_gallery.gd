extends "res://scripts/village.gd"

signal escort_arrived

const COURIER := 1
const EXIT := 2
const FOLLOW_GAP := 55.0
const SAFE_COURIER_POINT := Vector2(167, 466)

var escorting := false
var arrival_reported := false
var courier_facing := -1.0
var courier_step := 0.0

func move_courier(point: Vector2) -> void:
	var prior: Vector2 = people[COURIER][2]
	people[COURIER][2] = point
	resident_plates[COURIER].position += point - prior
	queue_redraw()

func both_at_exit() -> bool:
	var center := meeting_point(EXIT)
	var courier: Vector2 = people[COURIER][2]
	return hero.at.distance_to(center) <= 38.0 and courier.distance_to(center) <= 81.0

func _process(delta: float) -> void:
	super._process(delta)
	if not escorting:
		return
	var courier: Vector2 = people[COURIER][2]
	var target := Vector2(hero.at.x, maxf(ground.position.y, hero.at.y - 14.0))
	var gap := courier.distance_to(target) - FOLLOW_GAP
	var next := courier.move_toward(target, clampf(gap, 0.0, delta * 238.0))
	courier_step = absf(sin(time * 12.0)) * 3.0 if next != courier else 0.0
	if next != courier:
		if not is_equal_approx(next.x, courier.x):
			courier_facing = signf(next.x - courier.x)
		move_courier(next)
	if not arrival_reported and both_at_exit():
		arrival_reported = true
		escort_arrived.emit()

func _person(art: Texture2D, point: Vector2, height: float, direction: float, tint := Color.WHITE) -> void:
	if art != null and art == resident_art[COURIER]:
		super._person(art, point - Vector2(0, courier_step), height, courier_facing, tint)
	else:
		super._person(art, point, height, direction, tint)
