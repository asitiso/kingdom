extends SceneTree

const BellAttack = preload("res://scripts/bell_attack.gd")
const Game = preload("res://scripts/game.gd")

var game: Game
var capture_dir := ""
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		capture_dir = args[0]
		DirAccess.make_dir_recursive_absolute(capture_dir)
	game = load("res://scenes/main.tscn").instantiate()
	var fixture := "user://enemy-drag-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	await create_timer(0.45).timeout
	var enemy := battle.foes[0]
	enemy.at = Vector2(756, 444)
	battle.heroes[0].at = Vector2(535, 427)
	var enemy_at := enemy.at - Vector2(0, 42)
	var safe := Vector2(463, 519)
	var pause_at := game.battle_pause_button.get_global_rect().get_center()

	finger(enemy_at, true)
	expect(battle.order_target == enemy, "pressing a foe still gives immediate attack feedback")
	drag(enemy_at + Vector2(4, 3))
	expect(battle.order_target == enemy, "small touch drift keeps the attack order")
	drag(pause_at)
	expect(battle.order_target == enemy and game.modal == null, "crossing the HUD does not turn an attack into movement")
	drag(safe)
	finger(safe, false)
	expect(battle.order_target == null and battle.move_destination().is_equal_approx(safe),
		"dragging from a foe to the floor becomes a move without lifting and tapping again")
	await capture("drag")

	var plate := Rect2()
	for label in battle.health_plates():
		if label.unit == enemy:
			plate = label.rect
	finger(Vector2(30, 359), true)
	finger(plate.get_center(), true, 1)
	drag(safe, 1)
	finger(Vector2(30, 359), false)
	var new_destination := Vector2(486, 507)
	drag(new_destination, 1)
	finger(new_destination, false, 1)
	expect(battle.order_target == null and battle.move_destination().is_equal_approx(new_destination),
		"a second-index finger can steer a gesture that starts on an enemy nameplate")

	finger(enemy_at, true)
	finger(safe, false)
	expect(battle.order_target == null and battle.move_destination().is_equal_approx(safe),
		"the final ground position works even when the platform coalesces the drag")
	finger(enemy_at, true)
	finger(safe, false, 0, true)
	expect(battle.order_target == enemy and battle.move_destination() == Vector2.INF,
		"a canceled touch cannot convert an attack to movement")

	finger(enemy_at, true)
	finger(safe, true, 1)
	drag(new_destination)
	finger(new_destination, false)
	finger(safe, false, 1)
	expect(battle.move_destination().is_equal_approx(safe), "a new ground command takes precedence over a held attack")

	game.go("bell_tower", false)
	battle = game.arena
	battle.set_process(false)
	var light: Vector2 = BellAttack.LIGHTS[0]
	var badge := battle._light_badge(light).get_center()
	finger(badge, true)
	drag(Vector2(460, 521))
	finger(Vector2(460, 521), false)
	expect(battle.move_destination().is_equal_approx(light), "dragging from a refuge label preserves its explicit interaction")

	for file in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(file)
	game.queue_free()
	await process_frame
	print("Enemy drag checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func finger(at: Vector2, pressed: bool, index := 0, canceled := false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * at
	touch.pressed = pressed
	touch.index = index
	touch.canceled = canceled
	Input.parse_input_event(touch)
	Input.flush_buffered_events()

func drag(at: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform() * at
	event.index = index
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	game.arena.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var status := root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png"))
	if status != OK:
		failures += 1
		push_error(error_string(status))

func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
