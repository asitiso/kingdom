extends RefCounted

enum Transition { NONE, BEGINS, RINGS }

const SECONDS := 3.1
const INTERRUPT_DAMAGE := 100
const TOLL_DAMAGE := 38
const LIGHT_RADIUS := 92.0
const LIGHTS := [Vector2(347, 464), Vector2(949, 475)]
const LIGHT_AXES := Vector2(1.0, 1.45)
const REFUGE_INSET := 12.0

var wait := 3.4
var charge_left := 0.0
var pressure_left := 0
var lights := LIGHTS

func step(dt: float, can_begin: bool) -> Transition:
	if charge_left > 0.0:
		charge_left = maxf(0.0, charge_left - dt)
		if charge_left == 0.0:
			pressure_left = 0
			wait = 5.6
			return Transition.RINGS
	elif can_begin:
		wait = maxf(0.0, wait - dt)
		if wait == 0.0:
			charge_left = SECONDS
			pressure_left = INTERRUPT_DAMAGE
			return Transition.BEGINS
	return Transition.NONE

func on_hit(damage: int, frozen: bool) -> bool:
	if charge_left <= 0.0:
		return false
	pressure_left = maxi(0, pressure_left - damage)
	if pressure_left > 0 and not frozen:
		return false
	cancel()
	wait = 5.6
	return true

func cancel() -> void:
	charge_left = 0.0
	pressure_left = 0

func in_light(point: Vector2) -> bool:
	var light := closest_light(point)
	return ((point - light) * LIGHT_AXES).length_squared() <= LIGHT_RADIUS * LIGHT_RADIUS

func closest_light(point: Vector2) -> Vector2:
	var best: Vector2 = lights[0]
	for light: Vector2 in lights:
		if ((point - light) * LIGHT_AXES).length_squared() < ((point - best) * LIGHT_AXES).length_squared():
			best = light
	return best

func refuge_entry(point: Vector2) -> Vector2:
	var closest := point
	var best_distance := INF
	for light: Vector2 in lights:
		var offset := point - light
		var scale := minf(1.0, (LIGHT_RADIUS - REFUGE_INSET) / maxf(1.0, (offset * LIGHT_AXES).length()))
		var entry := light + offset * scale
		var distance := point.distance_squared_to(entry)
		if distance < best_distance:
			closest = entry
			best_distance = distance
	return closest
