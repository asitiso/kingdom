extends SceneTree

const Game = preload("res://scripts/game.gd")
const ChapterReplay = preload("res://scripts/chapter_replay.gd")
const STEP := 1.0 / 60.0
const BATTLE_LIMIT := 120.0

var game: Game
var output: String
var actions := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	game = load("res://scenes/main.tscn").instantiate()
	var key := "user://quality-review-%d" % OS.get_process_id()
	game.save_path = key + "-checkpoint.cfg"
	game.settings_path = key + "-settings.cfg"
	root.add_child(game)
	await process_frame
	if "--passive" in args or DisplayServer.get_name() == "headless":
		game.silence()
		game.tracks.clear()
		for stage: String in ChapterReplay.BATTLES:
			await sample_battle(stage, false)
			await sample_battle(stage, true)
	else:
		output = args[0] if not args.is_empty() else "user://quality-review-captures"
		DirAccess.make_dir_recursive_absolute(output)
		print("PROCESS ", OS.get_process_id(), " WINDOW ", root.size)
		await play_opening()
		for stage in ["boss", "bell_tower", "void_gate"]:
			game.go(stage, false)
			await sample_frames(stage)
			await capture(stage + "-live")
	game.silence()
	for path in [game.save_path, game.settings_path]:
		for suffix in ["", ".tmp"]:
			DirAccess.remove_absolute(path + suffix)
	game.queue_free()
	await process_frame
	print("Quality review probe: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)

func sample_battle(stage: String, issue_target: bool) -> void:
	game.go(stage, false)
	var arena := game.arena
	arena.set_process(false)
	for connection in arena.ended.get_connections():
		arena.ended.disconnect(connection.callable)
	if issue_target:
		arena.order_attack(arena.foes[0])
	var clustered := 0
	var samples := 0
	for tick in roundi(BATTLE_LIMIT / STEP):
		arena.step(STEP)
		if tick % 12 == 0:
			samples += 1
			if allies_overlap():
				clustered += 1
		if arena.resolved:
			break
	var outcome := ("win" if arena.won else "loss") if arena.resolved else "timeout"
	var hp: Array[int] = []
	for ally in arena.heroes:
		hp.append(ally.hp)
	print("BATTLE ", stage, " ", "target-once" if issue_target else "idle", " ", outcome,
		" %.1fs hp=%s close=%d/%d" % [arena.clock, str(hp), clustered, samples])
	await process_frame

func allies_overlap() -> bool:
	var allies := game.arena.heroes
	for index in allies.size():
		if allies[index].hp <= 0:
			continue
		for other in range(index + 1, allies.size()):
			if allies[other].hp > 0 and allies[index].at.distance_to(allies[other].at) < 32.0:
				return true
	return false

func play_opening() -> void:
	await sample_frames("title")
	await capture("title-live")
	var started := Time.get_ticks_msec()
	var primary := root.gui_get_focus_owner() as Button
	if not verify(primary != null, "title focus"):
		return
	tap(primary.get_global_rect().get_center())
	if not verify(game.stage == "village", "touch opens village"):
		return
	await capture("village-live")
	await approach_opening_resident()
	if not verify(is_instance_valid(game.modal) and game.modal.has_node("OpeningLetterArt"), "Bram opens the letter directly"):
		return
	print("OPENING letter %.2fs taps=%d" % [(Time.get_ticks_msec() - started) / 1000.0, actions])
	await capture("letter-live")
	await read_opening_lines(3)
	if not verify(game.village_next.text.contains("오르"), "the letter leads to Orr"):
		return
	await capture("orr-objective-live")
	await approach_opening_resident("orr-walk-live")
	if not verify(is_instance_valid(game.modal) and game.story_title.text.contains("오르"), "touch reaches Orr's clue"):
		return
	await read_opening_lines(1)
	if not verify(not game.village.visited[1] and game.village_next.text.begins_with("숲길로"), "the first path does not require Mira"):
		return
	await capture("forest-departure-live")
	tap(game.village_next.get_global_rect().get_center())
	await read_opening_lines(3)
	if not verify(game.stage == "forest" and not is_instance_valid(game.modal), "forest combat follows the read-through"):
		return
	print("OPENING live-forest %.2fs taps=%d" % [(Time.get_ticks_msec() - started) / 1000.0, actions])
	await capture("forest-live")
	var arena := game.arena
	var old := arena.heroes[arena.focus].at
	tap(old + Vector2(105, 15))
	await create_timer(0.36).timeout
	verify(arena.heroes[arena.focus].at.distance_to(old) > 25.0, "floor touch moves an ally")
	tap(game.party_buttons[2].get_global_rect().get_center())
	verify(arena.focus == 2, "character card switches to Edda")
	var enemy := arena.foes[0]
	if enemy.hp > 0:
		tap(enemy.at - Vector2(0, 30))
		verify(arena.order_target == enemy, "enemy tap sets attack order")
	await sample_frames("forest")

func approach_opening_resident(capture_name := "") -> void:
	tap(game.village_next.get_global_rect().get_center())
	if not capture_name.is_empty():
		await capture(capture_name)
	for _frame in 240:
		if is_instance_valid(game.modal):
			break
		await process_frame

func read_opening_lines(count: int) -> void:
	for index in count:
		await create_timer(2.3).timeout
		var target: Control = game.story_copy if index < count - 1 else game.story_next
		tap(target.get_global_rect().get_center())

func sample_frames(stage: String) -> void:
	await create_timer(0.8).timeout
	var samples: Array[float] = []
	var last := Time.get_ticks_usec()
	var stop := last + 2400000
	while last < stop:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - last) / 1000.0)
		last = now
	samples.sort()
	print("FRAME ", stage, " count=", samples.size(), " median_ms=%.2f p95_ms=%.2f fps=%d" %
		[samples[samples.size() / 2], samples[floori((samples.size() - 1) * 0.95)], Engine.get_frames_per_second()])

func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK, "capture " + name)

func tap(point: Vector2) -> void:
	actions += 1
	for down in [true, false]:
		var input := InputEventScreenTouch.new()
		input.position = root.get_final_transform() * point
		input.pressed = down
		Input.parse_input_event(input)
		Input.flush_buffered_events()

func verify(value: bool, label: String) -> bool:
	print("PASS " if value else "FAIL ", label)
	if not value:
		failures += 1
	return value
