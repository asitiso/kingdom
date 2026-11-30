extends SceneTree

const Game = preload("res://scripts/game.gd")
const Arena = preload("res://scripts/arena.gd")
const Unit = preload("res://scripts/unit.gd")
const STEP := 1.0 / 60.0

var game: Game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	var fixture := "user://opening-combat-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	check_frost_lesson()
	check_natural_lesson()
	check_first_frost_opportunity()
	check_first_golem_reaction_window()
	check_golem_dodge()
	check_golem_contact(1.0, false)
	check_golem_contact(0.75, true)
	check_leon_passing_frames()
	check_party_spacing()
	check_boss_escape_visibility()
	if "--forest-art" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await check_forest_art()
	for path in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Opening combat checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func check_forest_art() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	await create_timer(0.55).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ground := forest_sample(image, Rect2(315, 166, 156, 157))
	var ruins := forest_sample(image, Rect2(295, 78, 260, 51))
	print("Forest ground luma %.4f, bright area %.2f%%, distant ruins luma %.4f" %
		[ground.x, 100.0 * ground.y, ruins.x])
	expect(ground.x > 0.63 and ground.x < 0.70 and ground.y < 0.09,
		"forest combat grass keeps its daylight without competing with skill effects")
	expect(ruins.x > 0.613 and ruins.x < 0.630, "the distant ruins keep their light")
	battle.select(2)
	battle.heroes[2].at = Vector2(470, 442)
	battle.range_slot = 0
	battle.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	image = root.get_texture().get_image()
	var scale := Vector2(image.get_size()) / Vector2(800, 450)
	var sample := Rect2i(Vector2(499, 272) * scale, Vector2(9, 9) * scale)
	var outline := false
	var blue := false
	for y in range(sample.position.y, sample.end.y):
		for x in range(sample.position.x, sample.end.x):
			var pixel := image.get_pixel(x, y)
			outline = outline or pixel.get_luminance() < 0.42
			blue = blue or (pixel.b > pixel.r + 0.08 and pixel.b > pixel.g + 0.04)
	expect(outline and blue, "the forest aim ring renders a dark edge beside its blue stroke")

func forest_sample(image: Image, reference: Rect2) -> Vector2:
	var scale := Vector2(image.get_size()) / Vector2(800, 450)
	var bounds := Rect2i(reference.position * scale, reference.size * scale)
	var sum := 0.0
	var bright := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var luma := image.get_pixel(x, y).get_luminance()
			sum += luma
			bright += int(luma >= 0.76)
	return Vector2(sum, bright) / bounds.get_area()

func check_party_spacing() -> void:
	for stage in ["forest", "boss"]:
		game.go(stage, false)
		var battle := game.arena
		battle.set_process(false)
		var leader := battle.heroes[0]
		var guard := battle.heroes[3]
		var target := battle.foes[0]
		target.at = Vector2(640, 445)
		for index in range(1, battle.foes.size()):
			battle.foes[index].hp = 0
		leader.at = Vector2(590, 445)
		guard.at = leader.at
		guard.attack_wait = 0.6
		for tick in 24:
			battle._hero_turn(guard, 3, STEP)
		var gap := ((guard.at - leader.at) * Vector2(1, 0.8)).length()
		expect(gap >= 43.0 and leader.at == Vector2(590, 445)
			and guard.at.distance_to(target.at) <= float(guard.info.reach),
			"%s cooldown spacing separates stacked allies and keeps the guard in range" % stage)
		guard.attack_wait = 0.0
		battle._hero_turn(guard, 3, STEP)
		var hp := target.hp
		guard.swing = Unit.RELEASE_TIME
		battle._hero_turn(guard, 3, STEP)
		expect(target.hp == hp - int(guard.info.damage) and guard.windup_target == null,
			"%s the guard finishes one strike from the new spot" % stage)
		if stage == "boss":
			guard.cancel_attack()
			guard.at = leader.at
			guard.attack_wait = 0.6
			target.warning = 0.2
			target.warning_at = Vector2(623, 498)
			target.warning_radius = 38.0
			for tick in 24:
				battle._hero_turn(guard, 3, STEP)
			expect(guard.at.y < leader.at.y and not battle._warning_area_contains(target, guard.at),
				"the guard chooses the other side when one spacing position lies inside a late warning")

func check_boss_escape_visibility() -> void:
	game.go("boss", false)
	var battle := game.arena
	battle.set_process(false)
	var near := 0
	var obscured := 0
	for step in 720:
		battle.step(STEP)
		if step % 6 != 0:
			continue
		var sample_near := false
		var sample_obscured := false
		for back in battle.heroes:
			if back.hp <= 0:
				continue
			var height := battle._height(back)
			var head := Rect2(back.at - Vector2(0.15, 0.93) * height, Vector2(0.30, 0.25) * height)
			for front in battle.heroes:
				if front.hp <= 0 or front.at.y <= back.at.y:
					continue
				var delta := (front.at - back.at) * Vector2(1, 0.8)
				sample_near = sample_near or delta.length() < 47.0
				var size := battle._height(front)
				var body := Rect2(front.at - Vector2(0.22, 0.91) * size, Vector2(0.44, 0.82) * size)
				sample_obscured = sample_obscured or head.intersection(body).get_area() > head.get_area() * 0.22
		near += int(sample_near)
		obscured += int(sample_obscured)
	print("Opening boss samples, close %d / 120, obscured %d / 120" % [near, obscured])
	expect(near <= 60, "boss movement retains the opening party spacing")
	expect(obscured <= 2, "boss movement avoids obscuring more allies than the old opening")

func check_frost_lesson() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	var leon := battle.heroes_by_id["leon"]
	var edda := battle.heroes_by_id["edda"]
	var enemy := battle.foes[0]
	leon.at = Vector2(465, 448)
	edda.at = Vector2(410, 490)
	enemy.at = Vector2(635, 436)
	game._refresh_battle()
	expect(game.objective.text.contains("에다") and game.objective.text.contains("서리 매듭")
		and game.combo_button.disabled, "forest points to a reachable freeze before offering the combo")
	var cue := game.hud.get_node_or_null("OpeningBattleCue") as Panel
	expect(cue != null and game.objective.get_theme_font_size("font_size") >= 24
		and cue.size.y <= 48.0 and cue.get_rect().end.y < game.party_buttons[0].position.y,
		"the opening lesson has large text without growing into the party controls")
	var setup_width := cue.size.x if cue != null else 0.0
	tap(game.party_buttons[2].get_global_rect().get_center())
	edda.cooldowns[0] = 1.0
	game._refresh_battle()
	expect(not game.objective.text.contains("서리 매듭"), "the setup hint hides when the freeze is on cooldown")
	edda.cooldowns[0] = 0.0
	enemy.hp = 10
	game._refresh_battle()
	expect(not game.objective.text.contains("서리 매듭"), "a freeze that kills its only target offers no combo setup")
	enemy.hp = enemy.max_hp
	game._refresh_battle()
	tap(game.skill_buttons[0].get_global_rect().get_center())
	game._refresh_battle()
	expect(enemy.frozen > 0.0 and not game.combo_button.disabled and game.objective.text.contains("서리 분쇄"),
		"a real freeze immediately offers the matching combo")
	expect(cue != null and cue.size.x < setup_width and game.objective.get_line_count() == 1,
		"the shorter combo cue uses only the needed battlefield width")
	leon.at.x = 250.0
	game._refresh_battle()
	expect(game.combo_button.disabled and not game.objective.text.contains("서리 분쇄"), "an out-of-range combo clears the invitation")
	leon.at.x = 465.0
	game._refresh_battle()
	tap(game.combo_button.get_global_rect().get_center())
	expect(battle.linked and enemy.hp == 0, "the recommended combo can be used through its normal touch button")
	battle.combo_wait = 0.0
	edda.cooldowns[0] = 0.0
	battle.foes[1].at = Vector2(655, 410)
	battle.foes[1].frozen = 2.0
	game.cue_timeout = 0.0
	game._refresh_battle()
	expect(not game.objective.text.contains("서리 분쇄") and not game.objective.text.contains("서리 매듭"),
		"the lesson stops after the first successful frost combo for this battle")

func check_natural_lesson() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	for _step in 480:
		battle.step(STEP)
		game._refresh_battle()
		if game.objective.text.begins_with("에다를 선택"):
			break
	expect(battle.clock < 8.0 and game.objective.text.begins_with("에다를 선택"),
		"the lesson becomes actionable in the normal opening formation before eight seconds")
	print("Natural first freeze invitation: %.2fs" % battle.clock)
	tap(game.party_buttons[2].get_global_rect().get_center())
	for _step in 18:
		battle.step(STEP)
	tap(game.skill_buttons[0].get_global_rect().get_center())
	game._refresh_battle()
	expect(game.objective.text.contains("서리 분쇄") and not game.combo_button.disabled,
		"normal movement leaves time to switch companions, freeze and reach the combo")
	tap(game.combo_button.get_global_rect().get_center())
	expect(battle.linked, "the taught sequence completes in the normal forest formation")

func begin_first_frost() -> Unit:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	for _step in 480:
		battle.step(STEP)
		game._refresh_battle()
		if game.objective.text.begins_with("에다를 선택"):
			break
	for _step in 45:
		battle.step(STEP)
	tap(game.party_buttons[2].get_global_rect().get_center())
	for _step in 24:
		battle.step(STEP)
	tap(game.skill_buttons[0].get_global_rect().get_center())
	game._refresh_battle()
	return battle.combo_target("frost")

func check_first_frost_opportunity() -> void:
	var target := begin_first_frost()
	expect(target != null, "the ordinary first freeze finds a Frost Break target")
	if target == null:
		return
	var battle := game.arena
	for _step in 240:
		battle.step(STEP)
	game._refresh_battle()
	expect(target.hp > 0 and target.frozen > 0.0 and battle.combo_target("frost") == target
		and not game.combo_button.disabled, "four seconds after casting the same first Frost Break target is still available")
	tap(game.combo_button.get_global_rect().get_center())
	expect(battle.linked and target.hp == 0, "the delayed Frost Break button still finishes its original target")

	target = begin_first_frost()
	battle = game.arena
	if target == null:
		return
	target.hp = 1
	for plate in battle.health_plates():
		if plate.unit == target:
			var bounds: Rect2 = plate.rect
			tap(bounds.get_center())
			break
	for _step in 90:
		battle.step(STEP)
	expect(target.hp == 0, "tapping the frozen enemy again lets ordinary attacks finish it")

	target = begin_first_frost()
	if target == null:
		return
	target.hp = 1
	tap(game.skill_buttons[1].get_global_rect().get_center())
	expect(target.hp == 0, "a deliberate attack skill can finish the reserved enemy")

	target = begin_first_frost()
	battle = game.arena
	if target == null:
		return
	target.hp = 1
	for _step in 360:
		battle.step(STEP)
	expect(target.hp == 0, "ordinary attacks finish the enemy after it thaws")

func check_first_golem_reaction_window() -> void:
	game.go("boss", false)
	var battle := game.arena
	battle.set_process(false)
	var hero := battle.heroes[0]
	var boss := battle.boss_unit()
	tap(Vector2(635, 420))
	for _step in 240:
		battle.step(STEP)
		if battle.incoming_attack(hero) == boss:
			break
	game._refresh_battle()
	expect(boss.attacks == 1 and battle.incoming_attack(hero) == boss
		and game.impact_warning_text.text.contains("2.3초"),
		"the first natural golem warning advertises the longer reaction window")
	expect(game.objective.get_theme_font_size("font_size") >= 24 and game.objective.text.contains("붉은 범위")
		and game.objective.get_line_count() == 1,
		"the golem dodge instruction stays large and fits in one line")
	for _step in 96:
		battle.step(STEP)
	var before := hero.hp
	tap(Vector2(660, 312))
	for _step in 60:
		battle.step(STEP)
	expect(boss.warning == 0.0 and hero.hp == before and hero.at.distance_to(Vector2(660, 312)) < 2.0,
		"a ground tap 1.6 seconds after the first warning still escapes the hit")
	boss.attack_wait = 0.0
	for _step in 60:
		battle.step(STEP)
		if boss.attacks == 2:
			break
	expect(boss.attacks == 2 and is_equal_approx(boss.warning_total, float(boss.info.windup)),
		"the second golem warning uses its regular timing")

func check_golem_dodge() -> void:
	var safe := Vector2(390, 430)
	boss_setup()
	var battle := game.arena
	var boss := battle.foes[0]
	var hero := battle.heroes[0]
	tap(game.boss_target_button.get_global_rect().get_center())
	tap(safe)
	for _step in 78:
		battle.step(STEP)
	expect(hero.at.distance_to(safe) <= 2.0 and boss.warning > 0 and battle.order_target == null,
		"a fast retreat waits safely until the warning ends")
	for _step in 89:
		battle.step(STEP)
	expect(battle.order_target == boss and hero.hp == hero.max_hp and hero.at.distance_to(safe) > 20.0,
		"the first boss resumes the same attack after a safe dodge without a third tap")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	tap(game.boss_target_button.get_global_rect().get_center())
	finger(safe, true)
	var drag := InputEventScreenDrag.new()
	drag.position = root.get_final_transform() * Vector2(380, 440)
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	finger(Vector2(380, 440), false)
	finish_dodge(battle)
	expect(battle.order_target == boss, "steering the same dodge gesture keeps the pending target")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	tap(game.boss_target_button.get_global_rect().get_center())
	finger(Vector2(575, 430), true)
	drag = InputEventScreenDrag.new()
	drag.position = root.get_final_transform() * safe
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	finger(safe, false)
	finish_dodge(battle)
	expect(battle.order_target == boss, "a drag can begin inside the danger circle and end as a safe dodge")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	tap(game.boss_target_button.get_global_rect().get_center())
	tap(safe)
	tap(Vector2(410, 500))
	finish_dodge(battle)
	expect(battle.order_target == null, "a new position cancels automatic re-targeting")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	tap(game.boss_target_button.get_global_rect().get_center())
	tap(safe)
	battle.preview(0)
	battle.range_slot = -1
	finish_dodge(battle)
	expect(battle.order_target == null, "opening and canceling an aim dismisses previous attack resumption")

	boss_setup()
	battle = game.arena
	tap(game.boss_target_button.get_global_rect().get_center())
	tap(safe)
	tap(game.skill_buttons[2].get_global_rect().get_center())
	finish_dodge(battle)
	expect(battle.heroes[0].shield > 0 and battle.order_target == null,
		"a successful quick support skill supersedes the pending attack")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	tap(game.boss_target_button.get_global_rect().get_center())
	tap(safe)
	boss.attacks += 1
	boss.warning_at = Vector2(1130, 340)
	boss.warning = 4.0
	boss.warning_total = 4.0
	finish_dodge(battle)
	expect(battle.order_target == boss and boss.warning > 0.0,
		"a later warning in a different area does not delay the earlier dodge's counterattack")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	tap(game.boss_target_button.get_global_rect().get_center())
	tap(safe)
	battle.heroes[2].hp = battle.heroes[2].max_hp
	game._refresh_battle()
	tap(game.party_buttons[2].get_global_rect().get_center())
	finish_dodge(battle)
	expect(battle.order_target == null and battle.focus == 2, "switching companions clears the retained order")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	var add := battle._spawn(battle.enemy_bank.goblin, Vector2(930, 510), false)
	battle.foes.append(add)
	battle.order_attack(add)
	tap(safe)
	add.hp = 0
	finish_dodge(battle)
	expect(battle.order_target == null, "a defeated target cannot be selected again after the dodge")

	boss_setup()
	battle = game.arena
	boss = battle.foes[0]
	add = battle._spawn(battle.enemy_bank.goblin, Vector2(930, 510), false)
	battle.foes.append(add)
	tap(game.boss_target_button.get_global_rect().get_center())
	tap(safe)
	tap(add.at - Vector2(0, 50))
	expect(battle.order_target == add and not battle.counterattack_pending(), "selecting a different enemy takes precedence over the pending attack")

func boss_setup() -> void:
	game.go("boss", false)
	var battle := game.arena
	battle.set_process(false)
	var hero := battle.heroes[0]
	var boss := battle.foes[0]
	hero.at = Vector2(635, 430)
	boss.at = Vector2(805, 430)
	for index in range(1, battle.heroes.size()):
		battle.heroes[index].hp = 0
	boss.attack_wait = 0.0
	battle.step(STEP)
	game._refresh_battle()

func finish_dodge(battle: Arena) -> void:
	for _step in 140:
		battle.step(STEP)

func check_leon_passing_frames() -> void:
	var leon := game.arena.heroes[0]
	leon.tick(0.25)
	leon.walked = true
	leon.gait = 4.0
	leon.look_toward(Vector2(1, 1))
	expect(leon.current_pose().resource_path.ends_with("/leon_pass_alt.png"),
		"Leon's alternate footfall uses the new front passing frame")
	leon.look_toward(Vector2(1, -1))
	expect(leon.current_pose().resource_path.ends_with("/leon_rear_pass_alt.png"),
		"Leon's alternate footfall also uses new art when moving away")

func check_golem_contact(speed: float, rear: bool) -> void:
	boss_setup()
	var battle := game.arena
	var boss := battle.foes[0]
	var hero := battle.heroes[0]
	hero.at.y = 350.0 if rear else 500.0
	boss.look_toward(hero.at - boss.at)
	boss.warning_at = hero.at
	battle.simulation_speed = speed
	var health := hero.hp
	var direction_suffix := "_rear" if rear else ""
	expect(boss.pose_kind() == Unit.Pose.READY and hero.hp == health, "raised fist holds damage until contact at speed %.2f" % speed)
	var until_impact := ceili(battle.real_seconds(boss.warning) / STEP) + 1
	for _step in until_impact:
		battle._process(STEP)
		if boss.warning <= 0.0:
			break
	var after := health - int(boss.info.damage)
	var contact := battle.effects.any(func(fx: Dictionary) -> bool: return fx.kind == "stone_contact")
	expect(boss.pose_kind() == Unit.Pose.IMPACT and hero.hp == after and contact,
		"contact pose, stone impact effect and unchanged damage land together at speed %.2f" % speed)
	game._refresh_battle()
	expect(game.objective.text.contains("강타 종료"), "contact ends the obsolete dodge instruction at speed %.2f" % speed)
	for _step in 12:
		battle._process(STEP)
	expect(boss.current_pose().resource_path.ends_with(direction_suffix + "_recover.png") and hero.hp == after,
		"the raised-off-ground recovery has a dedicated sprite and spends no extra damage at speed %.2f" % speed)

func tap(at: Vector2) -> void:
	for pressed in [true, false]:
		finger(at, pressed)

func finger(at: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * at
	touch.pressed = pressed
	Input.parse_input_event(touch)
	Input.flush_buffered_events()

func expect(condition: bool, description: String) -> void:
	print("PASS " if condition else "FAIL ", description)
	if not condition:
		failures += 1
