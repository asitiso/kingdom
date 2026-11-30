extends Node2D

const REDRAW_RATE := 30.0

var clock := 0.0
var hue: Color = Color("#ffe6a3")

func _process(dt: float) -> void:
	var previous_frame := floori(clock * REDRAW_RATE)
	clock += dt
	if floori(clock * REDRAW_RATE) != previous_frame:
		queue_redraw()

func _draw() -> void:
	for i in 30:
		var offset := float(i) * 37.713
		var x := fposmod(offset * 5.48 - clock * (7.0 + i % 5), 1280.0)
		var y := fposmod(offset * 9.1 - clock * (4.0 + i % 6), 720.0)
		var alpha := (0.5 + sin(clock * 0.9 + offset) * 0.5) * 0.57
		draw_circle(Vector2(x, y), 1.1 + i % 3 * 0.47, Color(hue, alpha), true, -1, true)
