extends RefCounted

enum Motion { MOVING, NEEDS_GUARD, THREATENED, WAYPOINT }

const ROUTE := [Vector2(285, 458), Vector2(632, 451), Vector2(1048, 448)]
const MAX_HP := 230
const SPEED := 64.0
const GUARD_DISTANCE := 176.0
const THREAT_DISTANCE := 138.0

var at: Vector2 = ROUTE[0]
var hp := MAX_HP
var leg := 0
var motion := Motion.MOVING
var hit_time := 0.0

func step(dt: float, guarded: bool, threatened: bool) -> void:
	hit_time = maxf(0.0, hit_time - dt)
	if arrived():
		motion = Motion.WAYPOINT
	elif threatened:
		motion = Motion.THREATENED
	elif not guarded:
		motion = Motion.NEEDS_GUARD
	else:
		motion = Motion.MOVING
		at = at.move_toward(ROUTE[leg + 1], SPEED * dt)

func arrived() -> bool:
	return at == ROUTE[leg + 1]

func progress() -> float:
	var first: Vector2 = ROUTE[0]
	var middle: Vector2 = ROUTE[1]
	var end: Vector2 = ROUTE[2]
	var distance := first.distance_to(at) if leg == 0 else first.distance_to(middle) + middle.distance_to(at)
	return clampf(distance / (first.distance_to(middle) + middle.distance_to(end)), 0.0, 1.0)

func hurt(power: int) -> int:
	var actual := mini(hp, power)
	hp -= actual
	hit_time = 0.24
	return actual
