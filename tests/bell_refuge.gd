extends SceneTree

const Arena = preload("res://scripts/arena.gd")
const BellAttack = preload("res://scripts/bell_attack.gd")
const Game = preload("res://scripts/game.gd")
const Unit = preload("res://scripts/unit.gd")
const STEP := 1.0 / 60.0

var failures := 0
var game: Game

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check_distant_ally(1.0)
	check_distant_ally(0.75)
	check_close_ally()
	check_staying_and_interrupt()
	game = load("res://scenes/main.tscn").instantiate()
	var fixture := "user://bell-tower-touch-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	await check_manual_refuge()
	check_manual_overrides()
	for path in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Bell refuge checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func tower() -> Arena:
	var party: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/party.json"))
	party[1] = JSON.parse_string(FileAccess.get_file_as_string("res://data/sera.json"))
	var foes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	var arena := Arena.new()
	arena.configure(party, foes, "bell_tower")
	for hero in arena.heroes:
		hero.attack_wait = 60.0
	for index in range(1, arena.foes.size()):
		arena.foes[index].hp = 0
	arena.foes[0].attack_wait = 60.0
	arena.bell.wait = 0.0
	arena._step_bell(STEP)
	return arena

func check_distant_ally(speed: float) -> void:
	var arena := tower()
	var doran := arena.heroes_by_id["doran"]
	var leader := arena.heroes[arena.focus]
	var doran_start := Vector2(647, 315)
	var leader_start := Vector2(664, 327)
	doran.at = doran_start
	leader.at = leader_start
	arena.foes[0].at = Vector2(650, 333)
	var step := STEP * speed
	var first_move := 0.0
	var reached := false
	for tick in 360:
		arena._hero_turn(doran, 3, step)
		arena._hero_turn(leader, arena.focus, step)
		if first_move == 0.0 and not doran.at.is_equal_approx(doran_start):
			first_move = arena.bell.charge_left
		reached = reached or arena.bell.in_light(doran.at)
		arena._step_bell(step)
		if arena.bell.charge_left == 0.0:
			break
	expect(first_move > 1.1 and reached and doran.hp == doran.max_hp,
		"the distant slow ally starts early enough to avoid the bell at %.0f%% speed" % (speed * 100.0))
	expect(leader.at == leader_start and leader.hp == leader.max_hp - BellAttack.TOLL_DAMAGE,
		"the selected hero relies on player input at %.0f%% speed" % (speed * 100.0))
	print("Distant guardian %.0f%% starts at %.2fs left, HP %d/%d" % [speed * 100.0, first_move, doran.hp, doran.max_hp])
	arena.free()

func check_close_ally() -> void:
	var arena := tower()
	var edda := arena.heroes_by_id["edda"]
	var keeper := arena.foes[0]
	edda.at = Vector2(451, 464)
	keeper.at = Vector2(580, 464)
	edda.attack_wait = 0.0
	arena.bell.charge_left = 1.0
	arena._hero_turn(edda, 2, STEP)
	expect(edda.windup_target == keeper and edda.at == Vector2(451, 464),
		"a nearby ranged ally can keep attacking while there is ample time to reach safety")
	arena.bell.charge_left = 0.25
	arena._hero_turn(edda, 2, STEP)
	expect(edda.at.x < 451.0 and edda.windup_target == null, "an urgent retreat takes precedence over an unfinished strike")
	arena.free()

func check_staying_and_interrupt() -> void:
	var arena := tower()
	var doran := arena.heroes_by_id["doran"]
	var keeper := arena.foes[0]
	doran.at = Vector2(428, 464)
	keeper.at = Vector2(650, 464)
	arena.bell.charge_left = 0.9
	arena._hero_turn(doran, 3, STEP)
	expect(doran.at == Vector2(428, 464), "a melee ally stays inside the lit area rather than chasing during the charge")
	arena.bell.on_hit(0, true)
	arena._hero_turn(doran, 3, STEP)
	expect(doran.at.x > 428.0, "interruption restores the ally's normal pursuit immediately")

	var edda := arena.heroes_by_id["edda"]
	edda.at = BellAttack.LIGHTS[0]
	edda.attack_wait = 0.0
	keeper.at = Vector2(530, 464)
	arena.bell.charge_left = 0.9
	arena._hero_turn(edda, 2, STEP)
	expect(edda.windup_target == keeper and edda.at == BellAttack.LIGHTS[0], "a ranged ally attacks from safety without stepping out")
	arena.free()

func manual_tower() -> Arena:
	game.go("bell_tower", false)
	var arena := game.arena
	arena.set_process(false)
	arena.heroes[arena.focus].at = Vector2(495, 446)
	for hero in arena.heroes:
		hero.attack_wait = 60.0
	for foe in arena.foes:
		foe.attack_wait = 60.0
	arena.bell.wait = 0.0
	arena._step_bell(STEP)
	game._refresh_battle()
	tap(game.boss_target_button.get_global_rect().get_center())
	return arena

func check_manual_refuge() -> void:
	var arena := manual_tower()
	var hero := arena.heroes[arena.focus]
	var start := hero.at
	tap(game.bell_refuge_button.get_global_rect().get_center())
	var entry := arena.bell.refuge_entry(start)
	expect(arena.move_destination().is_equal_approx(entry)
		and start.distance_to(entry) < start.distance_to(BellAttack.LIGHTS[0]) - 50.0,
		"the refuge shortcut stops just inside the lit area and avoids a long run to its center")
	print("Refuge walk distance: center %.1f, ordered %.1f" % [
		start.distance_to(BellAttack.LIGHTS[0]), start.distance_to(arena.move_destination())])
	for _frame in 72:
		arena.step(STEP)
	game._refresh_battle()
	expect(arena.bell.in_light(hero.at) and arena.bell.charge_left > 0.0
		and arena.order_target == null and arena.counterattack_pending(),
		"a single shortcut tap keeps the selected hero safe and queues the prior enemy")
	expect(game.objective.text.begins_with("안전 지대") and game.objective.text.contains("다시 공격"),
		"the HUD confirms safety and says the selected target will be attacked again")
	var waiting_at := hero.at
	await capture("waiting")
	finish_bell(arena)
	for _frame in 20:
		arena.step(STEP)
	game._refresh_battle()
	expect(arena.order_target == arena.foes[0] and hero.hp == hero.max_hp
		and hero.at.distance_to(waiting_at) > 25.0,
		"after the toll the hero returns to the same target with no third tap")
	print("Shortcut and counterattack: target taps before the bell 1, after the bell ",
		int(arena.order_target != arena.foes[0]), ", hero HP ", hero.hp, "/", hero.max_hp)
	await capture("release")

	arena = manual_tower()
	var light: Vector2 = BellAttack.LIGHTS[0]
	tap(arena._light_badge(light).get_center())
	arena._deal(arena.foes[0], BellAttack.INTERRUPT_DAMAGE)
	for _frame in 75:
		arena.step(STEP)
	expect(arena.bell.charge_left == 0.0 and arena.order_target == arena.foes[0],
		"tapping the light label also resumes the prior attack after a bell interruption")

func check_manual_overrides() -> void:
	var arena := manual_tower()
	tap(game.bell_refuge_button.get_global_rect().get_center())
	var light: Vector2 = BellAttack.LIGHTS[1]
	var badge := arena._light_badge(light)
	expect(not game.bell_refuge_button.get_global_rect().intersects(badge),
		"the right refuge label is reachable while the shortcut is still visible")
	tap(badge.get_center())
	expect(arena.move_destination() == light, "touching the opposite label really changes the refuge destination")
	finish_bell(arena)
	expect(arena.order_target == arena.foes[0],
		"choosing the opposite light while evading retains the original target")

	arena = manual_tower()
	tap(game.bell_refuge_button.get_global_rect().get_center())
	var ground := Vector2(402, 471)
	tap(ground)
	expect(arena.move_destination().distance_to(ground) < 1.0, "the new tap orders movement on bare ground inside the light")
	finish_bell(arena)
	expect(arena.order_target == null and not arena.counterattack_pending(),
		"a separate ground order cancels automatic attack resumption")

	arena = manual_tower()
	tap(game.bell_refuge_button.get_global_rect().get_center())
	tap(game.party_buttons[2].get_global_rect().get_center())
	finish_bell(arena)
	expect(arena.focus == 2 and arena.order_target == null and not arena.counterattack_pending(),
		"switching companions cancels the saved order")

	arena = manual_tower()
	tap(game.bell_refuge_button.get_global_rect().get_center())
	arena.preview(0)
	arena.range_slot = -1
	finish_bell(arena)
	expect(arena.order_target == null and not arena.counterattack_pending(),
		"a new aiming action cancels the saved attack even when aim is canceled")

	arena = manual_tower()
	tap(game.bell_refuge_button.get_global_rect().get_center())
	var archer := arena.foes[1]
	tap(archer.at - Vector2(0, 39))
	finish_bell(arena)
	expect(arena.order_target == archer and not arena.counterattack_pending(),
		"a newly selected enemy takes precedence over the saved target")

	arena = manual_tower()
	tap(game.bell_refuge_button.get_global_rect().get_center())
	arena.foes[0].hp = 0
	finish_bell(arena)
	expect(arena.order_target == null and not arena.counterattack_pending(),
		"a defeated enemy is never targeted again")

	arena = manual_tower()
	arena.bell.charge_left = STEP * 2.0
	tap(game.bell_refuge_button.get_global_rect().get_center())
	finish_bell(arena)
	var hero := arena.heroes[arena.focus]
	expect(hero.hp == hero.max_hp - BellAttack.TOLL_DAMAGE and arena.order_target == null
		and not arena.counterattack_pending(),
		"a late dodge still takes damage and drops the saved target")

func finish_bell(arena: Arena) -> void:
	for _frame in 220:
		arena.step(STEP)
		if arena.bell.charge_left <= 0.0 and not arena.goal_active:
			arena.step(STEP)
			return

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
	var result := root.get_texture().get_image().save_png(args[0].path_join(name + ".png"))
	if result != OK:
		push_error("Bell capture failed: %s" % error_string(result))
		failures += 1

func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
