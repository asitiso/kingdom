extends SceneTree

const Game = preload("res://scripts/game.gd")
const Arena = preload("res://scripts/arena.gd")
const Unit = preload("res://scripts/unit.gd")

var game: Game
var battle: Arena
var edda: Unit
var first: Unit
var second: Unit
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	var fixture := "user://warning-drag-%d" % OS.get_process_id()
	game.save_path = fixture + "-progress.cfg"
	game.settings_path = fixture + "-settings.cfg"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()

	setup("forest")
	await create_timer(0.45).timeout
	var warning := warning_point()
	begin_drag(warning)
	expect(battle.aim_enemy == first and edda.cooldowns[0] == 0.0
		and game.objective.text.contains("공격 중단 1명"), "drag previews the exact imminent attacker before spending the skill")
	await capture("preview")
	touch(warning, false)
	expect(first.frozen > 0.0 and second.frozen == 0.0 and battle.order_target == first
		and edda.cooldowns[0] > 0.0, "releasing interrupts the displayed attacker with one gesture")
	game._refresh_battle()
	expect(not game.objective.text.contains("시전하세요"), "the cast instruction disappears when the skill is spent")
	print("Freeze after one gesture: ", first.frozen > 0.0)
	await capture("release")

	setup("forest")
	warning = warning_point()
	begin_drag(warning)
	first.warning = 0.0
	touch(warning, false)
	expect(edda.cooldowns[0] == 0.0 and battle.range_slot == 0 and battle.order_target == second,
		"an expired warning cannot redirect the cast before a draw")

	setup("forest")
	warning = warning_point()
	begin_drag(warning)
	first.warning = 0.0
	game._refresh_battle()
	expect(battle.aim_enemy == null, "changing warnings removes the old cast preview")
	first.warning = 0.55
	game._refresh_battle()
	touch(warning, false)
	expect(edda.cooldowns[0] == 0.0 and battle.range_slot == 0, "the original warning returning still requires fresh aim")

	setup("forest")
	warning = warning_point()
	begin_drag(warning)
	first.warning = 0.0
	game._refresh_battle()
	drag(Vector2(610, 410))
	drag(warning)
	touch(warning, false)
	expect(second.frozen > 0.0 and battle.order_target == second, "leaving and re-entering deliberately selects the new threat")

	setup("forest")
	first.at = Vector2(1054, 376)
	warning = warning_point()
	begin_drag(warning)
	touch(warning, false)
	expect(edda.cooldowns[0] == 0.0 and battle.range_slot == 0
		and game.cue_text.contains("사거리 밖"), "an out-of-range warning preserves aim and cooldown")

	setup("forest")
	warning = warning_point()
	begin_drag(warning, 2)
	touch(warning, false)
	expect(edda.cooldowns[2] == 0.0 and battle.range_slot == 2 and battle.order_target == second,
		"releasing a support skill on an enemy warning does not cast")

	setup("escort_bridge")
	var wagon_warning := (game.wagon_impact_warning.get_node("TargetEnemy") as Button).get_global_rect().get_center()
	begin_drag(wagon_warning)
	expect(game.impact_warning.visible and battle.aim_enemy == first,
		"dragging to the wagon warning selects its own attacker while both warnings are visible")
	touch(wagon_warning, false)
	expect(first.frozen > 0.0 and second.frozen == 0.0, "only the enemy threatening the wagon is frozen")

	for path in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Warning drag checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func setup(stage: String) -> void:
	game.go(stage, false)
	battle = game.arena
	battle.set_process(false)
	battle.select(2)
	edda = battle.heroes[2]
	first = battle.foes[0]
	second = battle.foes[1]
	edda.at = Vector2(472, 430)
	first.at = Vector2(731, 363)
	second.at = Vector2(623, 523)
	first.warning_at = edda.at
	second.warning_at = edda.at
	for foe in [first, second]:
		foe.warning_total = 1.8
		foe.warning_radius = 72.0
	first.warning = 0.55
	second.warning = 0.95
	if battle.escort != null:
		battle.escort.at = Vector2(472, 315)
		first.warning_at = battle.escort.at
	battle.order_attack(second)
	game._refresh_battle()

func warning_point() -> Vector2:
	return (game.impact_warning.get_node("TargetEnemy") as Button).get_global_rect().get_center()

func begin_drag(point: Vector2, slot := 0) -> void:
	touch(game.skill_buttons[slot].get_global_rect().get_center(), true)
	drag(point)
	game._refresh_battle()

func touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func drag(point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform() * point
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func capture(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	battle.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(args[0].path_join(name + ".png")) == OK, "capture " + name)

func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
