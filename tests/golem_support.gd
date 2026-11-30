extends SceneTree

const Game = preload("res://scripts/game.gd")
const STEP := 1.0 / 60.0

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
	var fixture := "user://golem-support-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	game.go("boss", false)
	var battle := game.arena
	battle.set_process(false)
	await create_timer(0.45).timeout
	var boss := battle.foes[0]
	var button := game.hud.get_node_or_null("BossSupportTarget") as Button
	expect(button != null and not button.visible, "the support shortcut is hidden until the armor phase")

	boss.hp = floori(boss.max_hp * 0.6)
	battle.step(STEP)
	var soldier := battle.foes[1]
	var archer := battle.foes[2]
	boss.at = Vector2(754, 423)
	soldier.at = Vector2(880, 357)
	archer.at = Vector2(954, 488)
	battle.heroes[0].at = Vector2(518, 424)
	battle.order_attack(boss)
	game._refresh_battle()
	expect(battle.boss_protected() and button != null and button.visible and button.text.contains("2명"),
		"the armor phase exposes a one-tap action for its two reinforcements")
	var marked := battle.health_plates().filter(func(plate: Dictionary) -> bool: return plate.get("golem_support", false))
	expect(marked.size() == 2 and marked.all(func(plate: Dictionary) -> bool: return plate.unit in [soldier, archer]),
		"only the two reinforcements are marked to match the shortcut")
	expect(game.objective.text.contains("지원군 2명"), "the live instruction names the two remaining reinforcements")
	var cue := game.hud.get_node_or_null("OpeningBattleCue") as Panel
	var font_size := game.objective.get_theme_font_size("font_size")
	var copy_width := game.objective.get_theme_font("font").get_string_size(game.objective.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	expect(cue != null and cue.get_global_rect().end.x < button.get_global_rect().position.x and copy_width <= game.objective.size.x,
		"the armor instruction fits beside the support-target button")
	await capture("armor")
	var hp_before := boss.hp
	battle._deal(boss, 100)
	expect(hp_before - boss.hp == 18, "the normal armor still absorbs the same share of damage")
	battle._age_effects(1.0)

	var point := button.get_global_rect().get_center() if button != null else Vector2.ZERO
	battle.preview(0)
	game._refresh_battle()
	expect(button != null and not button.visible and battle.range_slot == 0, "skill aim keeps the contextual shortcut out of the way")
	battle.range_slot = -1
	game._refresh_battle()
	if button != null:
		tap(point)
	game._refresh_battle()
	expect(battle.order_target == soldier and button != null and button.text.contains("다른 지원군"),
		"one tap switches from the armored boss to the nearer soldier")
	if button != null:
		tap(point)
	game._refresh_battle()
	expect(battle.order_target == archer, "the second press can deliberately switch to the other reinforcement")

	battle.order_attack(boss)
	game._refresh_battle()
	if button != null:
		finger(point, true)
	battle._deal(soldier, soldier.hp)
	expect(not battle.effects.any(is_armor_break), "defeating the first reinforcement does not shatter the armor")
	soldier.tick(0.72)
	battle._age_effects(1.0)
	game._refresh_battle()
	if button != null:
		finger(point, false)
	expect(battle.order_target == boss and button != null and button.text.contains("1명"),
		"a defeated target cannot redirect a pending press to the surviving enemy")
	if button != null:
		tap(point)
	game._refresh_battle()
	expect(battle.order_target == archer and button != null and not button.visible,
		"one fresh tap targets the last reinforcement and removes the redundant shortcut")
	battle._deal(archer, archer.hp)
	archer.tick(0.72)
	var shatter := battle.effects.filter(is_armor_break)
	expect(shatter.size() == 1 and is_equal_approx(shatter[0].pos.x, boss.at.x) and shatter[0].pos.y < boss.at.y,
		"the last reinforcement triggers one shatter at the golem's body")
	game._refresh_battle()
	battle._age_effects(0.21)
	await capture("shatter")
	battle._age_effects(0.25)
	await capture("falling")
	tap(game.boss_target_button.get_global_rect().get_center())
	expect(battle.order_target == boss and battle.effects.any(is_armor_break),
		"the boss accepts an attack order while the stone fragments are still on screen")
	battle._deal(archer, 9)
	expect(battle.effects.filter(is_armor_break).size() == 1, "damage to an already defeated reinforcement cannot replay the shatter")
	battle._age_effects(1.0)
	expect(not battle.effects.any(is_armor_break), "the shatter clears on the battle clock")
	game._refresh_battle()
	hp_before = boss.hp
	battle._deal(boss, 100)
	expect(not battle.boss_protected() and hp_before - boss.hp == 100 and not game.boss_stat.text.contains("방호"),
		"the last reinforcement clears the armor and restores full damage")
	game._refresh_battle()
	expect(game.objective.text.contains("돌갑옷이 깨졌습니다"), "the objective immediately announces that the armor has broken")
	await capture("cleared")

	for file in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(file)
	game.queue_free()
	await process_frame
	print("Golem support checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func is_armor_break(effect: Dictionary) -> bool:
	return effect.kind == "golem_armor_break"

func tap(at: Vector2) -> void:
	for pressed in [true, false]:
		finger(at, pressed)

func finger(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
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
