extends SceneTree

const Arena = preload("res://scripts/arena.gd")
const Game = preload("res://scripts/game.gd")
const Unit = preload("res://scripts/unit.gd")
const STEP := 1.0 / 60.0

var game: Game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	var fixture := "user://final-visibility-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	Game.Checkpoint.save(game.save_path, "void_opening")
	game.go("title", false)
	var title_preparation := game.next_scene_to_prepare
	game.go("forgotten_capital", false, 0, false)
	var capital_preparation := game.next_scene_to_prepare
	var final_art := game._scene_art_paths(capital_preparation)
	expect(title_preparation == capital_preparation,
		"continuing the saved opening prepares the same final approach from the title")
	expect("res://assets/backdrops/void_opening.webp" in final_art
		and "res://assets/backdrops/void_gate.webp" in final_art,
		"the capital starts preparing both final scenes")
	for path in Unit.sprite_paths(Arena.FINAL_REINFORCEMENT_ID, false):
		expect(path in final_art, "the final approach prepares reinforcement art: " + path)
	game.go("void_opening", false, 0, false)
	expect(game.next_scene_to_prepare == capital_preparation,
		"crossing into the opening continues the capital's preparation")
	var covers_every_formation := true
	for formation: Dictionary in Game.ChapterEight.FORMATIONS.values():
		for member: String in formation.members:
			for path in Unit.sprite_paths(member, true):
				covers_every_formation = covers_every_formation and path in final_art
	expect(covers_every_formation, "the final opening prepares every selectable formation")
	game.go("void_gate", false)
	var arena := game.arena
	arena.set_process(false)
	await create_timer(0.45).timeout

	expect(ResourceLoader.has_cached("res://assets/backdrops/eightfold_combo.webp"),
		"the final battle prepares the combination artwork before the barrier can break")
	var core := arena.boss_unit()
	expect(readable_midtones(core, 0.26) >= 0.42, "the core's obsidian facets retain visible midtones")
	expect(readable_midtones(arena.foes[1], 0.29) >= 0.42, "the shade's cloth retains visible midtones")
	var blocked := Vector3i.ZERO
	var warning_times := Vector3.ZERO
	for tick in range(1, 361):
		arena.step(STEP)
		for index in arena.foes.size():
			if warning_times[index] == 0.0 and arena.foes[index].warning > 0.0:
				warning_times[index] = arena.clock
		if tick % 6 == 0:
			for index in arena.foes.size():
				if is_obscured(arena, arena.foes[index]):
					blocked[index] += 1
		if tick == 120:
			game._refresh_battle()
			await capture("opening")
			expect(core.warning > 0.0, "the first core warning is still active at the comparison frame")
			tap(feature_bounds(arena, core).get_center())
			expect(arena.order_target == core, "tapping the exposed core targets the boss on the field")
			arena.order_target = null
		elif tick == 240:
			game._refresh_battle()
			await capture("first-attacks")
		elif tick == 1:
			game._refresh_battle()
			await capture("idle")

	print("Opening occluded samples out of 60 per enemy: ", blocked)
	print("First warnings, core / shade / archer: %.2f / %.2f / %.2f" % [warning_times.x, warning_times.y, warning_times.z])
	expect(blocked.x == 0, "the core's center is visible in every opening sample")
	expect(blocked.y == 0 and blocked.z == 0, "the main features of both support enemies stay visible")
	expect(warning_times.x > 1.05 and warning_times.x < 1.4
		and warning_times.y > 2.6 and warning_times.y < 3.3
		and warning_times.z > 2.6 and warning_times.z < 3.3,
		"the boss telegraphs first and both support enemies still reach their first attack on time")
	arena._deal(core, core.max_hp)
	game._refresh_battle()
	game._use_final_combo()
	await create_timer(1.4).timeout
	arena.set_process(false)
	var reinforcement := arena.foes[-1]
	var reinforcement_plate: Dictionary = {}
	for plate in arena.health_plates():
		if plate.unit == reinforcement:
			reinforcement_plate = plate
			break
	expect(game.modal == null and arena.foes.size() == 4 and reinforcement.info.id == Arena.FINAL_REINFORCEMENT_ID
		and reinforcement.warning == 0.0 and reinforcement.attack_wait > 2.0,
		"the delayed reinforcement is on the field when the cut-in ends")
	expect(not reinforcement_plate.is_empty() and arena._hit_enemy(reinforcement_plate.rect.get_center()) == reinforcement,
		"the reinforcement has a readable and tappable nameplate")
	await capture("reinforcement")
	arena._finish(true)
	await create_timer(0.85).timeout
	expect(Game.Checkpoint.read(game.save_path) == "new_road"
		and ResourceLoader.has_cached("res://assets/backdrops/epilogue_departure.webp"),
		"final victory saves the next chapter and prepares the epilogue departure art")

	for path in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Final visibility checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func readable_midtones(unit: Unit, threshold: float) -> float:
	var image := unit.front_art[Unit.Pose.IDLE].get_image()
	var opaque := 0
	var readable := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a < 0.82:
				continue
			opaque += 1
			if pixel.get_luminance() > threshold:
				readable += 1
	return float(readable) / maxi(opaque, 1)

func feature_bounds(arena: Arena, unit: Unit) -> Rect2:
	var height := arena._height(unit)
	var center := 0.50 if unit == arena.boss_unit() else 0.71
	return Rect2(unit.at - Vector2(height * 0.16, height * (center + 0.16)), Vector2.ONE * height * 0.32)

func is_obscured(arena: Arena, unit: Unit) -> bool:
	var feature := feature_bounds(arena, unit)
	for front in arena.foes:
		if front.hp <= 0 or front.at.y <= unit.at.y:
			continue
		var height := arena._height(front)
		var body := Rect2(front.at - Vector2(height * 0.31, height * 0.86), Vector2(height * 0.62, height * 0.81))
		if feature.intersection(body).get_area() > feature.get_area() * 0.2:
			return true
	return false

func tap(at: Vector2) -> void:
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * at
		touch.pressed = pressed
		Input.parse_input_event(touch)
		Input.flush_buffered_events()

func capture(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	game.arena.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if name == "idle":
		check_backdrop(image)
	var status := image.save_png(args[0].path_join(name + ".png"))
	if status != OK:
		failures += 1
		push_error(error_string(status))

func check_backdrop(image: Image) -> void:
	var portal := backdrop_sample(image, Rect2(305, 57, 190, 117))
	var floor := backdrop_sample(image, Rect2(305, 204, 174, 108))
	var clouds := backdrop_sample(image, Rect2(0, 90, 58, 125))
	print("Portal bright magenta: %.2f%%, floor contrast: %.4f, floor and cloud luminance: %.4f / %.4f" %
		[portal.magenta_fraction * 100.0, floor.deviation, floor.mean, clouds.mean])
	expect(portal.magenta_fraction > 0.012 and portal.magenta_fraction < 0.045,
		"portal highlights stay visible without dominating the frame")
	expect(floor.deviation < 0.049 and floor.mean > 0.59, "the combat floor has softer detail while staying readable behind dark units")
	expect(clouds.mean > 0.665 and clouds.mean < 0.690, "the grade leaves the bright outer clouds intact")

func backdrop_sample(image: Image, reference: Rect2) -> Dictionary:
	var scale := Vector2(image.get_size()) / Vector2(800, 450)
	var bounds := Rect2i(reference.position * scale, reference.size * scale)
	var count := bounds.get_area()
	var sum := 0.0
	var squares := 0.0
	var magenta := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var pixel := image.get_pixel(x, y)
			var luma := pixel.get_luminance()
			sum += luma
			squares += luma * luma
			if pixel.r > 200.0 / 255.0 and pixel.b > 165.0 / 255.0 and minf(pixel.r, pixel.b) - pixel.g > 35.0 / 255.0:
				magenta += 1
	var mean := sum / count
	return {"mean": mean, "deviation": sqrt(maxf(0.0, squares / count - mean * mean)), "magenta_fraction": float(magenta) / count}

func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
