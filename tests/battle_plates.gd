extends SceneTree

const Game = preload("res://scripts/game.gd")
const Arena = preload("res://scripts/arena.gd")
const UI = preload("res://scripts/ui.gd")
const Unit = preload("res://scripts/unit.gd")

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
	var fixture := "user://battle-plates-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()

	await check_encounter("forest", 36)
	await check_encounter("escort_bridge", 192)
	await check_encounter("void_gate", 120)
	await check_boss_overlap()
	await check_ferry_warning_priority()
	await check_haeon_lamp_warning()
	await check_other_lamp_warning(Game.SequelPrologue.DAWN_REPLY_POST, 108)
	await check_other_lamp_warning(Game.SequelPrologue.WILLOW_SAND_CREW_RESCUE, 120)

	for path in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Battle plate checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func check_encounter(stage: String, frames: int) -> void:
	game.go(stage, false)
	var arena := game.arena
	arena.set_process(false)
	await process_frame
	for _tick in frames:
		arena.step(1.0 / 60.0)
	game._refresh_battle()

	var plates := arena.health_plates()
	var leader := arena.heroes[arena.focus]
	var boss := arena.boss_unit()
	var living_foes := arena.foes.filter(func(foe: Unit) -> bool: return foe.hp > 0 and foe != boss)
	expect(plates.size() == living_foes.size() + 1 and plates[0].unit == leader,
		"%s retains every current character label" % stage)
	var readable := true
	for plate in plates:
		var name: String = plate.unit.info.name
		var title_width := UI.HEADING.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var padding := 30.0 if plate.escort_blocker or plate.golem_support else 10.0
		readable = readable and plate.rect.size.x >= title_width + padding and plate.rect.size.y >= 35.0
	expect(readable, "%s nameplates fit 22px bold names with priority marker space" % stage)

	var overlaps := 0
	var blocked_area := 0.0
	var units := arena.heroes + arena.foes
	for plate in plates:
		var rect: Rect2 = plate.rect
		for unit in units:
			if unit.hp <= 0:
				continue
			var height := arena._height(unit)
			var upper_body := Rect2(unit.at - Vector2(height * 0.2, height * 0.95), Vector2(height * 0.4, height * 0.4))
			var area := rect.intersection(upper_body).get_area()
			if area > 0.0:
				overlaps += 1
				blocked_area += area
	print("%s at %.1fs: %d upper-body overlaps, %.0f total area" % [stage, arena.clock, overlaps, blocked_area])
	expect(overlaps == 0, "%s labels leave character upper bodies clear" % stage)
	if stage == "forest":
		var obscured := false
		for ally in arena.heroes:
			var head := Rect2(ally.at - Vector2(18, 94), Vector2(36, 47))
			for front in arena.heroes:
				if front.at.y > ally.at.y:
					var body := Rect2(front.at - Vector2(30, 95), Vector2(60, 92))
					obscured = obscured or head.intersection(body).get_area() > head.get_area() * 0.2
		expect(not obscured, "the opening forest formation keeps all four allies legible")

	if not capture_dir.is_empty():
		await create_timer(0.45).timeout
		arena.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_png(capture_dir.path_join(stage + ".png"))
		if result != OK:
			push_error("Battle plate capture failed: %s" % error_string(result))
			failures += 1

	var label: Dictionary = plates[1]
	var target_rect: Rect2 = label.rect
	expect(arena._hit_enemy(target_rect.get_center(), plates) == label.unit,
		"%s hit testing with the rendered plate layout selects the same enemy" % stage)
	tap(target_rect.get_center())
	expect(arena.order_target == label.unit, "%s tapping an enemy label still orders an attack" % stage)
	var enemy: Unit = label.unit
	enemy.at = Vector2(arena.health_plate_area.get_center().x, arena.health_plate_area.end.y + 8)
	arena.order_target = null
	tap(enemy.at)
	expect(arena.order_target == enemy, "%s tapping an enemy below the label area still orders an attack" % stage)

func check_boss_overlap() -> void:
	for stage in ["last_ferry", "void_gate"]:
		game.go(stage, false, 0, false)
		var arena := game.arena
		arena.set_process(false)
		arena.select(3)
		var hero := arena.heroes[3]
		var boss := arena.boss_unit()
		boss.at = Vector2(815, 462)
		hero.at = Vector2(795, 416)
		for index in range(1, arena.foes.size()):
			arena.foes[index].at = Vector2(1040 + index * 30, 407)
		arena.heroes[0].at = Vector2(875, 490)
		arena.heroes[1].at = Vector2(580, 419)
		arena.heroes[2].at = Vector2(660, 451)
		game._refresh_battle()
		var cue := game.hud.get_node("BattleCuePlate") as Panel
		var action := game.canal_seal_button if stage == "last_ferry" else game.final_combo_button
		var text_width := UI.HEADING.get_string_size(game.objective.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		expect(cue.visible and cue.mouse_filter == Control.MOUSE_FILTER_IGNORE and cue.size.x >= text_width + 20.0
			and cue.size.x < game.objective.size.x and cue.get_global_rect().end.x < action.get_global_rect().position.x,
			"%s keeps the objective readable on a compact plate clear of the main action" % stage)
		expect(arena._boss_hides_hero(hero),
			"%s reveals the selected hero behind the boss" % stage)
		if not capture_dir.is_empty():
			await create_timer(0.5).timeout
			arena.queue_redraw()
			await RenderingServer.frame_post_draw
			expect(root.get_texture().get_image().save_png(capture_dir.path_join(stage + "-boss-overlap.png")) == OK,
				"%s captures the same boss overlap" % stage)
		var hero_position := hero.at
		hero.at = Vector2(985, 416)
		expect(not arena._boss_hides_hero(hero), "%s leaves a separated hero alone" % stage)
		hero.at = Vector2(815, 480)
		expect(not arena._boss_hides_hero(hero), "%s leaves a hero in front alone" % stage)
		hero.at = hero_position
		arena.select(0)
		expect(not arena._boss_hides_hero(hero), "%s stops revealing the previous hero when focus changes" % stage)
		arena.select(3)
		var health := hero.hp
		hero.hp = 0
		expect(not arena._boss_hides_hero(hero), "%s does not reveal an incapacitated hero" % stage)
		hero.hp = health
		boss.hp = 0
		expect(not arena._boss_hides_hero(hero), "%s stops revealing the hero after the boss falls" % stage)

func check_ferry_warning_priority() -> void:
	game.go("last_ferry", false, 0, false)
	var arena := game.arena
	arena.set_process(false)
	for lamp in [0, 1]:
		arena.seal_order = lamp
		arena._open_seal()
	var keeper := arena.boss_unit()
	var watcher := arena.foes[-1]
	var hero := arena.heroes[0]
	hero.at = Vector2(550, 435)
	keeper.warning_lane = Rect2(205, 402, 855, 64)
	keeper.warning_total = 2.0
	keeper.warning = 0.7
	watcher.attacks = 1
	watcher.warning_at = hero.at + Vector2(30, 0)
	watcher.warning_radius = 100.0
	watcher.warning_total = 2.0
	watcher.warning = 1.5
	game._refresh_battle()
	expect(arena.incoming_attack(hero) == keeper and game.impact_warning_source.text.contains("밀물 파동"),
		"the earlier tidal surge is the active hero's warning")
	if not capture_dir.is_empty():
		await create_timer(0.45).timeout
		var urgent := await ferry_warning_frame("ferry-surge-first")
		expect(urgent >= 20, "the earlier tidal surge has the bright priority edge")
	watcher.warning = 0.35
	game._refresh_battle()
	expect(arena.incoming_attack(hero) == watcher and game.impact_warning_source.text.contains("수압탄"),
		"the pressure shot takes priority when it will land first")
	if not capture_dir.is_empty():
		var normal := await ferry_warning_frame("ferry-shot-first")
		expect(normal < 5, "the tidal lane returns to its ordinary edge when the shot takes priority")

func ferry_warning_frame(name: String) -> int:
	game.arena.queue_redraw()
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	expect(frame.save_png(capture_dir.path_join(name + ".png")) == OK, "captured " + name)
	var scale := Vector2(frame.get_size()) / Vector2(1280, 720)
	var matching := 0
	for x in range(roundi(245.0 * scale.x), roundi(315.0 * scale.x)):
		var pixel := frame.get_pixel(x, roundi(402.0 * scale.y))
		if absf(pixel.g - Arena.URGENT_WARNING_EDGE.g) < 0.04 and absf(pixel.b - Arena.URGENT_WARNING_EDGE.b) < 0.04:
			matching += 1
	return matching

func check_haeon_lamp_warning() -> void:
	game.go(Game.SequelPrologue.WILLOW_HAEON_DEFENSE, false, 0, false)
	var arena := game.arena
	arena.set_process(false)
	await process_frame
	arena.move_on_ground(Vector2(547, 460))
	for _tick in 138:
		arena.step(1.0 / 60.0)
	game._refresh_battle()
	var threat := arena.dawn_post_lamp_threat()
	expect(threat != null and Arena.lamp_leap_time(threat) > 0.0, "Haeon combat produces a real pending lamp leap")
	if threat == null or Arena.lamp_leap_time(threat) <= 0.0:
		return
	var warning := Arena.lamp_leap_button_rect(threat)
	var plates := arena.health_plates()
	expect(not plates.any(func(plate: Dictionary) -> bool: return warning.intersects(plate.rect)),
		"Haeon health plates leave the lamp leap badge readable")
	if not capture_dir.is_empty():
		await create_timer(0.45).timeout
		arena.queue_redraw()
		await RenderingServer.frame_post_draw
		expect(root.get_texture().get_image().save_png(capture_dir.path_join("haeon-lamp-warning.png")) == OK,
			"captured Haeon's lamp leap badge and health plates")
	var guard_plate := plates.filter(func(plate: Dictionary) -> bool: return plate.unit == arena.foes[1])
	if guard_plate.is_empty():
		expect(false, "Haeon's nearby guard keeps a tappable health plate")
		return
	tap(guard_plate[0].rect.get_center())
	expect(arena.order_target == arena.foes[1], "Haeon's nearby guard keeps a tappable health plate")
	var ina := arena.heroes_by_id["ina"]
	ina.cooldowns[0] = 2.0
	game._refresh_battle()
	tap(warning.get_center())
	expect(arena.order_target == threat and ina.cooldowns[0] == 2.0 and threat.warning > 0.0,
		"the field badge targets the raider while Ina cannot cast")
	arena.order_attack(arena.foes[1])
	ina.cooldowns[0] = 0.0
	arena.preview(0)
	game._refresh_battle()
	expect(not game.lamp_leap_button.visible and arena.range_slot == 0,
		"aiming a skill keeps the field shortcut out of the way")
	arena.range_slot = -1
	game._refresh_battle()
	var stale_press := InputEventMouseButton.new()
	stale_press.button_index = MOUSE_BUTTON_LEFT
	stale_press.position = warning.get_center()
	stale_press.pressed = true
	root.push_input(stale_press, true)
	var remaining := threat.warning
	threat.warning = 0.0
	stale_press.pressed = false
	root.push_input(stale_press, true)
	expect(ina.cooldowns[0] == 0.0 and arena.order_target == arena.foes[1],
		"a field tap cannot cast or retarget after the lamp leap expires")
	threat.warning = remaining
	game._refresh_battle()
	tap(warning.get_center())
	expect(threat.warning == 0.0 and ina.cooldowns[0] > 0.0 and arena.order_target == arena.foes[1],
		"tapping the field badge interrupts the lamp leap without changing the current target")

func check_other_lamp_warning(stage: String, frames: int) -> void:
	game.go(stage, false, 0, false)
	var arena := game.arena
	arena.set_process(false)
	await process_frame
	arena.move_on_ground(Vector2(547, 460))
	for _tick in frames:
		arena.step(1.0 / 60.0)
	game._refresh_battle()
	var threat := arena.dawn_post_lamp_threat()
	expect(threat != null and Arena.lamp_leap_time(threat) > 0.0, "%s has a pending leap to defend against" % stage)
	if threat == null or Arena.lamp_leap_time(threat) <= 0.0:
		return
	var guard := arena.foes[1]
	arena.order_attack(guard)
	var ina := arena.heroes_by_id["ina"]
	if not capture_dir.is_empty():
		await create_timer(0.45).timeout
		arena.queue_redraw()
		await RenderingServer.frame_post_draw
		expect(root.get_texture().get_image().save_png(capture_dir.path_join(stage + "-lamp-warning.png")) == OK,
			"captured the field warning in " + stage)
	tap(Arena.lamp_leap_button_rect(threat).get_center())
	expect(threat.warning == 0.0 and ina.cooldowns[0] > 0.0 and arena.order_target == guard,
		"%s field warning can interrupt a leap without changing the target" % stage)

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
