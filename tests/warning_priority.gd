extends SceneTree

const Game = preload("res://scripts/game.gd")
const Arena = preload("res://scripts/arena.gd")
const Unit = preload("res://scripts/unit.gd")
const REFERENCE_SIZE := Vector2(1280, 720)

var failures := 0
var game: Game
var capture_dir := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		capture_dir = args[0]
		DirAccess.make_dir_recursive_absolute(capture_dir)
	game = load("res://scenes/main.tscn").instantiate()
	var fixture := "user://warning-priority-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	game.go("forest", false)
	var arena := game.arena
	arena.set_process(false)
	await create_timer(0.45).timeout

	var first := arena.foes[0]
	var second := arena.foes[1]
	first.at = Vector2(643, 328)
	second.at = Vector2(832, 389)
	arena.heroes[0].at = Vector2(552, 447)
	arena.heroes[2].at = Vector2(706, 455)
	stage_warning(first, Vector2(490, 442), 110.0, 0.60)
	stage_warning(second, Vector2(630, 442), 116.0, 1.10)
	var first_edge := first.warning_at - Vector2(0, first.warning_radius / 1.45)
	var second_edge := second.warning_at - Vector2(0, second.warning_radius / 1.45)

	game._refresh_battle()
	expect(arena.incoming_attack(arena.heroes[0]) == first and game.impact_warning_source.text == first.info.name,
		"the HUD identifies the earliest attack that reaches Leon")
	if not capture_dir.is_empty():
		var frame := await frame_for("overlap")
		check_rims(frame, first_edge, second_edge, true, false, "overlap")

	tap(game.party_buttons[2].get_global_rect().get_center())
	game._refresh_battle()
	expect(arena.incoming_attack(arena.heroes[2]) == second and game.impact_warning_source.text == second.info.name,
		"switching to Edda changes the nearest hit to the archer")
	if not capture_dir.is_empty():
		var frame := await frame_for("switched")
		check_rims(frame, first_edge, second_edge, false, true, "switched")

	arena._interrupt_warning(second)
	game._refresh_battle()
	expect(arena.incoming_attack(arena.heroes[2]) == null and not game.impact_warning.visible,
		"interrupting Edda's threat hides the HUD warning")
	if not capture_dir.is_empty():
		var frame := await frame_for("interrupted")
		check_rims(frame, first_edge, second_edge, false, false, "interrupted")

	await check_war_lane()

	for file in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(file)
	game.queue_free()
	await process_frame
	print("Warning priority checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func stage_warning(foe: Unit, at: Vector2, radius: float, remaining: float) -> void:
	foe.warning = remaining
	foe.warning_total = 1.6
	foe.warning_at = at
	foe.warning_radius = radius

func check_war_lane() -> void:
	game.go("war_memory", false)
	var arena := game.arena
	arena.set_process(false)
	await create_timer(0.45).timeout
	var lead := arena.heroes[arena.focus]
	lead.at = Vector2(450, 444)
	var sweep := arena.foes[0]
	var lane := Rect2(Arena.WAR_FIELD.position, Vector2(Arena.WAR_FIELD.size.x * 0.5, Arena.WAR_FIELD.size.y))
	sweep.warning_lane = lane
	stage_warning(sweep, lane.get_center(), 0.0, 0.56)
	var other := arena.foes[1]
	stage_warning(other, Vector2(530, 442), 113.0, 1.16)
	game._refresh_battle()
	expect(arena.incoming_attack(lead) == sweep and game.impact_warning_source.text.contains("전쟁의 파동"),
		"the same priority rule identifies a sweep as the next hit")
	if not capture_dir.is_empty():
		var frame := await frame_for("lane")
		var lane_edge := Vector2(lane.position.x, lane.get_center().y)
		var circle_edge := other.warning_at - Vector2(0, other.warning_radius / 1.45)
		check_rims(frame, lane_edge, circle_edge, true, false, "lane")

func frame_for(name: String) -> Image:
	game.arena.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	expect(frame.save_png(capture_dir.path_join(name + ".png")) == OK, "capture " + name)
	return frame

func check_rims(frame: Image, first: Vector2, second: Vector2, expects_first: bool, expects_second: bool, name: String) -> void:
	var first_pixels := marked_pixels(frame, first)
	var second_pixels := marked_pixels(frame, second)
	print("%s cream-rim pixels, first / second: %d / %d" % [name, first_pixels, second_pixels])
	expect((first_pixels >= 8) == expects_first and (second_pixels >= 8) == expects_second,
		name + " emphasizes only the urgent attack boundary")

func marked_pixels(frame: Image, point: Vector2) -> int:
	var position := Vector2i(point * Vector2(frame.get_size()) / REFERENCE_SIZE)
	var count := 0
	for x in range(position.x - 5, position.x + 6):
		for y in range(position.y - 4, position.y + 5):
			var color := frame.get_pixel(x, y)
			if color.r > 0.91 and color.g > 0.76 and color.b > 0.72 and color.r - color.b > 0.08:
				count += 1
	return count

func tap(at: Vector2) -> void:
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * at
		touch.pressed = pressed
		Input.parse_input_event(touch)
		Input.flush_buffered_events()

func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
