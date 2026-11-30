extends SceneTree

const SceneWait = preload("res://tests/scene_wait.gd")

const Game = preload("res://scripts/game.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Arena = preload("res://scripts/arena.gd")
const OUTPUT := "res://docs/screenshots/coastal-expansion/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if Checkpoint.describe("sluice_lookout").is_empty():
		push_error("The lookout checkpoint is missing.")
		quit(1)
		return
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://sluice-lookout-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + "-settings.cfg"
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	var dyke := Equipment.grant_reward(Equipment.grant_reward({}, "coastal_arrival"), "dyke_clear")
	game.stage = "epilogue"
	game._commit_equipment(func(_state: Dictionary) -> Dictionary: return dyke, "coastal_harbor")
	game.go("coastal_harbor", false, 0, false)
	_expect(not game.hud.has_node("LookoutDeparture"), "the lookout is locked before the tide corridor is clear")
	var tide := Equipment.grant_reward(dyke, "tide_corridor_clear")
	game._commit_equipment(func(_state: Dictionary) -> Dictionary: return tide)
	game.go("coastal_harbor", false, 0, false)
	(game.hud.get_node("LookoutDeparture") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	var arena := game.arena
	arena.set_process(false)
	_expect(game.stage == "sluice_lookout" and Checkpoint.read(game.save_path) == "sluice_lookout",
		"the unlocked lookout is committed before departure")
	var guard := arena.foes[0]
	var inside := arena.foes[1]
	var outside := arena.foes[2]
	var leon := arena.heroes[0]
	_expect(arena.lookout_protects(inside) and not arena.lookout_protects(outside), "one watcher is covered and the other is exposed")
	game._refresh_battle()
	_expect(_plate_title(arena, inside).ends_with("방호") and _plate_title(arena, outside) == "바깥 수압사수",
		"the front marks the protected watcher and leaves the outer watcher clear")
	var flank := game.hud.get_node_or_null("LookoutFlank") as Button
	var evade := game.hud.get_node_or_null("LookoutEvade") as Button
	_expect(flank != null and flank.visible and flank.text == "방패 뒤로",
		"the front exposes a direct route behind the guard")
	await _capture("live-lookout-flank-ready")
	_expect(evade != null and not evade.visible, "water-shot evasion stays hidden in clear ground")
	if evade != null:
		var spawn := leon.at
		guard.warning_at = spawn
		guard.warning_radius = 45.0
		guard.warning = 1.15
		game._refresh_battle()
		_expect(not evade.visible, "a shield attack alone does not show a water-shot action")
		guard.warning = 0.0
		var safe_goal := spawn + Vector2(112, 0)
		arena.move_on_ground(safe_goal)
		outside.warning_at = spawn
		outside.warning_radius = 45.0
		outside.warning = 1.15
		game._refresh_battle()
		_expect(not evade.visible, "a reachable existing escape needs no extra tap")
		arena.order_attack(outside)
		outside.warning = 0.01
		game._refresh_battle()
		_expect(not evade.visible, "an imminent hit with no reachable escape hides the button")
		outside.warning = 1.15
		inside.warning_at = spawn + Vector2(0, 38)
		inside.warning_radius = 45.0
		inside.warning = 1.0
		game._refresh_battle()
		_expect(evade.visible and not flank.visible and evade.text == "수압탄 피하기",
			"an actionable warning takes the existing encounter action slot")
		arena.queue_redraw()
		await _capture("live-lookout-water-evade")
		evade.pressed.emit()
		var escape := arena.move_destination()
		_expect(Arena.LOOKOUT_FIELD.has_point(escape) and not arena._warning_area_contains(outside, escape)
			and not arena._warning_area_contains(inside, escape) and arena.order_target == null and not evade.visible,
			"one press moves clear of both water shots without an extra command")
		var hp := leon.hp
		for frame in 75:
			var dt := 1.0 / 60.0
			arena._hero_turn(leon, 0, dt)
			for watcher in [inside, outside]:
				if watcher.warning > 0:
					arena._enemy_turn(watcher, dt)
		_expect(leon.hp == hp and not arena.goal_active, "the escape finishes without taking either warned hit")
		leon.at = spawn
		inside.warning = 0.0
		outside.warning = 0.0
		game._refresh_battle()
		var crossing := spawn + Vector2(100, 0)
		var landing := spawn + Vector2(210, 0)
		arena.move_on_ground(landing)
		outside.warning_at = crossing
		outside.warning_radius = 30.0
		outside.attacks = 1
		outside.warning = 0.10
		game._refresh_battle()
		_expect(not evade.visible and not game.impact_warning.visible, "the same path needs no action when the shot lands early")
		outside.warning = spawn.distance_to(crossing) / float(leon.info.speed)
		game._refresh_battle()
		_expect(evade.visible and not flank.visible and not arena._warning_area_contains(outside, leon.at),
			"the evade button appears before entering a circle that will strike mid-route")
		_expect(game.impact_warning.visible and game.impact_warning_text.text.contains("경로 위험")
			and game.impact_warning_source.text == "바깥 수압사수 · 수압탄",
			"the upper warning names the projected attack before entering the circle")
		arena.queue_redraw()
		await _capture("live-lookout-water-route-risk")
		await _capture("live-lookout-water-route-alert")
		evade.pressed.emit()
		arena._hero_turn(leon, 0, 1.0 / 60.0)
		game._refresh_battle()
		_expect(leon.at == spawn and not arena.goal_active and not evade.visible and not game.impact_warning.visible,
			"one press holds the current safe position and clears the previous movement")
		arena.move_on_ground(landing)
		game._refresh_battle()
		var warning_target := game.impact_warning.get_node("TargetEnemy") as Button
		warning_target.button_down.emit()
		warning_target.pressed.emit()
		_expect(arena.order_target == outside, "the projected warning selects the named shooter")
		arena.move_on_ground(landing)
		game._refresh_battle()
		warning_target.button_down.emit()
		outside.warning = 0.0
		warning_target.pressed.emit()
		_expect(arena.order_target == null, "an expired route warning cannot redirect a touch in progress")
		outside.attacks = 0
		arena.move_on_ground(spawn)
		arena._hero_turn(leon, 0, 1.0 / 60.0)
		game._refresh_battle()
	if flank != null:
		var preferred := arena.lookout_flank_destination()
		inside.warning_at = preferred
		inside.warning_radius = 30.0
		inside.warning = 1.0
		var alternate := arena.lookout_flank_destination()
		outside.warning_at = alternate
		outside.warning_radius = 30.0
		outside.warning = 1.0
		_expect(alternate != Vector2.INF and alternate != preferred and arena.lookout_flank_destination() == Vector2.INF,
			"one warned landing is avoided and two warned landings suppress the route")
		inside.warning = 0.0
		outside.warning = 0.0
		inside.warning_at = leon.at.lerp(preferred, 0.5)
		inside.warning_radius = 24.0
		var impact_time := leon.at.distance_to(preferred) / float(leon.info.speed) * 0.5
		inside.warning = impact_time
		var route_around := arena.lookout_flank_destination()
		_expect(route_around == alternate,
			"a warning that strikes mid-route sends the hero to the opposite landing")
		inside.warning = 0.10
		_expect(arena.lookout_flank_destination() == preferred,
			"a warning that resolves before the hero reaches it allows the closer route")
		inside.warning = impact_time
		outside.warning_at = leon.at.lerp(alternate, 0.5)
		outside.warning_radius = 24.0
		outside.warning = leon.at.distance_to(alternate) / float(leon.info.speed) * 0.5
		game._refresh_battle()
		_expect(arena.lookout_flank_destination() == Vector2.INF and not flank.visible,
			"two unsafe paths hide the shortcut even though both landing points are clear")
		arena.queue_redraw()
		await _capture("live-lookout-route-blocked")
		inside.warning = 0.0
		outside.warning = 0.0
		game._refresh_battle()
		var start := leon.at
		flank.pressed.emit()
		var destination := arena.move_destination()
		_expect(Arena.LOOKOUT_FIELD.has_point(destination) and not arena.lookout_protects(inside, destination)
			and arena.order_target == null, "one touch sets a rear destination without selecting an enemy")
		await _capture("live-lookout-flank-route")
		for frame in 180:
			if not arena.goal_active:
				break
			arena._hero_turn(leon, 0, 1.0 / 60.0)
		game._refresh_battle()
		_expect(not arena.goal_active and _plate_title(arena, inside).ends_with("후방") and not flank.visible,
			"walking to the marked destination exposes full rear damage")
		arena.queue_redraw()
		await _capture("live-lookout-flank-arrived")
		leon.at = start
		game._refresh_battle()
	await _capture("live-lookout-cover")
	var front_hp := inside.hp
	var outside_hp := outside.hp
	arena._deal(inside, 20, "", leon.at)
	arena._deal(outside, 20, "", leon.at)
	_expect(inside.hp == front_hp - 7 and outside.hp == outside_hp - 20, "the shield limits frontal damage to the covered watcher only")
	leon.at = Vector2(868, 382)
	front_hp = inside.hp
	arena._deal(inside, 20, "", leon.at)
	_expect(inside.hp == front_hp - 20, "an attack from behind the shield bypasses its protection")
	leon.at = Vector2(448, 430)
	var rian := arena.heroes[1]
	rian.at = Vector2(853, 393)
	arena.select(1)
	game._refresh_battle()
	_expect(_plate_title(arena, inside).ends_with("후방") and game.lookout_stat.text == "리안 · 후방 공격 가능"
		and game.objective.text.contains("후방에서"),
		"the rear attack is shown for the selected shooter")
	arena.queue_redraw()
	await _capture("live-lookout-rear")
	arena.select(0)
	game._refresh_battle()
	_expect(_plate_title(arena, inside).ends_with("방호"), "switching to the front restores the protected status")
	arena.select(1)
	front_hp = inside.hp
	arena.order(inside.at)
	_expect(arena.order_target == inside, "the inner watcher can be tapped without selecting the outer watcher")
	_expect(arena.cast(0, inside.at) and inside.hp == front_hp - 33, "Rian's rear-positioned arrow deals full damage")
	rian.at = Arena.DYKE_START[1]
	arena.effects.clear()
	var edda := arena.heroes[2]
	edda.at = Vector2(559, 440)
	arena.select(2)
	_expect(arena.cast(0, guard.at) and not arena.lookout_protects(inside), "Edda's actual frost skill opens the shield")
	game._refresh_battle()
	_expect(_plate_title(arena, inside).ends_with("방호 해제"), "frost shows that the watcher is open from any direction")
	_expect(flank != null and not flank.visible, "there is no flank prompt while frost removes the shield protection")
	arena.queue_redraw()
	await _capture("live-lookout-open")
	for frame in 1440:
		if arena.resolved:
			break
		if frame % 18 == 0:
			var target := guard if guard.hp > 0 else (outside if outside.hp > 0 else inside)
			arena.order_attack(target)
			arena.quick_cast(1)
		arena.step(1.0 / 60.0)
	_expect(arena.won, "the lookout can be won with starter gear and normal attacks")
	await create_timer(0.85).timeout
	_expect(game.stage == "coastal_harbor" and game.equipment_state.stones == 8, "first victory returns to port and awards two stones")
	await _capture("live-lookout-reward")
	var next_battle: Button
	for child in game.modal.get_children():
		if child is Button and child.text == "마지막 나루로":
			next_battle = child
			break
	_expect(next_battle != null, "a first lookout victory offers the ferry by name")
	if next_battle != null:
		next_battle.pressed.emit()
		await SceneWait.after_preparation(game)
		_expect(game.stage == "last_ferry" and Checkpoint.read(game.save_path) == "last_ferry",
			"one press on the result saves and starts the ferry")
		game.go("coastal_harbor", false)
	_expect(Equipment.grant_reward(game.equipment_state, "sluice_lookout_clear").is_empty(),
		"the same lookout reward cannot be granted twice")
	game.go("title", false)
	game._continue_play()
	_expect(game.stage == "coastal_harbor" and game.hud.has_node("LookoutDeparture") and game.equipment_state.stones == 8,
		"continue restores the lookout route and reward")
	(game.hud.get_node("LookoutDeparture") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	game.arena.set_process(false)
	for foe in game.arena.foes:
		foe.hp = 0
	game.arena.step(0.016)
	await create_timer(0.85).timeout
	if is_instance_valid(game.modal) and game.modal.name == "CoastalRematchResult":
		(game.modal.get_node("SecondaryAction") as Button).pressed.emit()
	_expect(game.stage == "coastal_harbor" and game.equipment_state.stones == 8 and not is_instance_valid(game.modal),
		"winning a lookout rematch returns to port with no duplicate reward")
	_check_normal_start(game)
	for fixture in [game.save_path, game.settings_path]:
		if FileAccess.file_exists(fixture):
			DirAccess.remove_absolute(fixture)
	game.queue_free()
	await process_frame
	print("Sluice lookout checks: %d failure(s)" % failures)
	quit(int(failures != 0))

func _plate_title(arena: Arena, enemy: Arena.Unit) -> String:
	for plate in arena.health_plates():
		if plate.unit == enemy:
			return plate.title
	return ""

func _capture(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	var capture_index := args.find("--capture-cover")
	var flank_capture := "--capture-flank" in args and name.begins_with("live-lookout-flank-")
	flank_capture = flank_capture or ("--capture-flank-safety" in args and name == "live-lookout-route-blocked")
	flank_capture = flank_capture or ("--capture-water-evade" in args and name == "live-lookout-water-evade")
	flank_capture = flank_capture or ("--capture-water-route" in args and name == "live-lookout-water-route-risk")
	flank_capture = flank_capture or ("--capture-route-alert" in args and name == "live-lookout-water-route-alert")
	if "--capture" not in args and not flank_capture and not (capture_index >= 0 and name in ["live-lookout-cover", "live-lookout-rear", "live-lookout-open"]):
		return
	await create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var suffix := "-" + args[capture_index + 1] if capture_index >= 0 and capture_index + 1 < args.size() else ""
	_expect(frame.save_png(OUTPUT + "%s-%d%s.png" % [name, frame.get_width(), suffix]) == OK, "captured " + name)

func _check_normal_start(game: Game) -> void:
	var passive := Arena.new()
	passive.configure(game.original_party, game.enemies, "sluice_lookout")
	for frame in 2400:
		if passive.resolved:
			break
		passive.step(1.0 / 60.0)
	var arena := Arena.new()
	arena.configure(game.original_party, game.enemies, "sluice_lookout")
	for frame in 2400:
		if arena.resolved:
			break
		if frame % 18 == 0:
			var target := arena.foes[2] if arena.foes[2].hp > 0 else (
				arena.foes[0] if arena.foes[0].hp > 0 else arena.foes[1])
			var active := arena.heroes[arena.focus]
			if arena.incoming_attack(active) != null:
				var offset := -62.0 if active.at.y > 433 else 62.0
				arena.move_on_ground(Vector2(active.at.x, active.at.y + offset).clamp(Vector2(206, 351), Vector2(974, 514)))
			elif not arena.goal_active:
				arena.order_attack(target)
				arena.quick_cast(0)
		arena.step(1.0 / 60.0)
	_expect(arena.won, "an exposed-first policy wins from an untouched starter encounter")
	_expect(not passive.won or arena.clock < passive.clock * 0.8, "target selection and evasion substantially improve the starter sample")
	print("Sluice lookout starter samples: active %.1fs, passive %.1fs (%s)." % [arena.clock, passive.clock, "win" if passive.won else "unwon"])
	passive.free()
	arena.free()

func _expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
