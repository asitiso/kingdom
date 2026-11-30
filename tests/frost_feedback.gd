extends SceneTree

const Arena = preload("res://scripts/arena.gd")
const Game = preload("res://scripts/game.gd")
const REFERENCE_SIZE := Vector2(1280, 720)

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
	var fixture := "user://frost-feedback-%d" % OS.get_process_id()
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
	var leon := battle.heroes_by_id["leon"]
	var edda := battle.heroes_by_id["edda"]
	var foe := battle.foes[0]
	var rear_foe := battle.foes[1]
	leon.at = Vector2(461, 424)
	edda.at = Vector2(418, 488)
	foe.at = Vector2(635, 448)
	rear_foe.at = Vector2(872, 389)
	for other in battle.foes:
		other.attack_wait = 10.0
	tap(game.party_buttons[2].get_global_rect().get_center())
	tap(game.skill_buttons[0].get_global_rect().get_center())
	game._refresh_battle()
	expect(is_equal_approx(foe.frozen, Arena.FREEZE_SECONDS) and not game.combo_button.disabled,
		"a real skill tap freezes the target without changing the combo requirement")
	expect(game.combo_prompt.text == "빙결 4.4초", "the combo card shows the frozen target's time when the skill lands")

	foe.tick(0.65)
	battle._age_effects(0.65)
	game._refresh_battle()
	if not capture_dir.is_empty():
		var frame := await frame_for("frozen")
		var pixels := frost_pixels(frame, foe.at)
		print("Frozen footing cyan pixels: ", pixels)
		expect(pixels > 20, "the effect still marks the feet after the cast flash")
		expect(frost_pixels(frame, rear_foe.at) < 8, "an unfrozen enemy has no frost footing")

	battle.simulation_speed = 0.75
	foe.frozen = 0.9
	game._refresh_battle()
	expect(game.combo_prompt.text == "빙결 1.2초", "the card shows real remaining time at 75 percent speed")
	if not capture_dir.is_empty():
		await frame_for("late")

	rear_foe.at = Vector2(530, 365)
	rear_foe.frozen = 2.2
	battle.order_target = null
	game._refresh_battle()
	expect(battle.combo_target("frost") == rear_foe and game.combo_prompt.text == "빙결 3.0초",
		"when two enemies are frozen the card uses the one Frost Break will actually hit")

	rear_foe.at = Vector2(872, 389)
	rear_foe.frozen = 0.0
	foe.tick(1.0)
	game._refresh_battle()
	expect(game.combo_button.disabled and not game.combo_prompt.text.contains("초"), "the countdown clears at thaw")
	if not capture_dir.is_empty():
		var frame := await frame_for("thawed")
		print("Thawed footing cyan pixels: ", frost_pixels(frame, foe.at))
		expect(frost_pixels(frame, foe.at) < 8, "the frost footing disappears at thaw")

	await check_targeted_frost()
	await check_targeted_pierce()

	for file in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(file)
	game.queue_free()
	await process_frame
	print("Frost feedback checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func check_targeted_frost() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	await create_timer(0.45).timeout
	battle.heroes_by_id["leon"].at = Vector2(456, 447)
	var near_enemy := battle.foes[0]
	var far_enemy := battle.foes[1]
	near_enemy.at = Vector2(612, 398)
	far_enemy.at = Vector2(738, 486)
	near_enemy.frozen = 1.1
	far_enemy.frozen = 2.5
	game._refresh_battle()
	expect(battle.combo_target("frost") == near_enemy, "without an order Frost Break uses the closest frozen foe")
	var label := Rect2()
	for entry in battle.health_plates():
		if entry.unit == far_enemy:
			label = entry.rect
	tap(label.get_center())
	game._refresh_battle()
	expect(battle.order_target == far_enemy, "the normal enemy label selects the farther target")
	expect(battle.combo_target("frost") == far_enemy and game.combo_prompt.text == "빙결 2.5초",
		"an eligible selected foe takes priority and supplies the countdown")
	if not capture_dir.is_empty():
		await frame_for("targeted")

	var button := game.combo_button.get_global_rect().get_center()
	finger(button, true)
	far_enemy.frozen = 0.0
	game._refresh_battle()
	expect(battle.combo_target("frost") == near_enemy, "a thawed selection leaves the nearby frozen enemy available")
	finger(button, false)
	expect(not battle.linked and battle.combo_wait == 0.0 and near_enemy.hp == near_enemy.max_hp
		and game.cue_text.contains("연계 대상이 바뀌었습니다"),
		"if the shown target changes during a tap the combo does not redirect")

	far_enemy.frozen = 2.5
	var far_position := far_enemy.at
	far_enemy.at.x += 90.0
	game._refresh_battle()
	expect(battle.combo_target("frost") == near_enemy, "an out-of-range selection cannot block the nearby combo")
	far_enemy.at = far_position
	battle.combo_wait = 0.0
	near_enemy.hp = near_enemy.max_hp
	near_enemy.frozen = 1.1
	battle.order_attack(far_enemy)
	game._refresh_battle()
	tap(button)
	expect(battle.linked and far_enemy.hp == 0 and near_enemy.hp == near_enemy.max_hp,
		"releasing on the still-frozen selection hits that enemy")
	if not capture_dir.is_empty():
		await frame_for("target-hit")

func check_targeted_pierce() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	await create_timer(0.45).timeout
	battle.heroes_by_id["leon"].at = Vector2(425, 445)
	battle.heroes_by_id["rian"].at = Vector2(470, 435)
	game._select_hero(1)
	var first := battle.foes[0]
	var second := battle.foes[1]
	first.at = Vector2(580, 395)
	second.at = Vector2(665, 470)
	first.marked = 1.0
	game._refresh_battle()
	expect(game.shown_combo == "pierce" and battle.combo_target("pierce") == first,
		"Pierce starts with the first marked enemy")
	expect(game.combo_button.accessibility_description.contains(first.info.name),
		"the ready Pierce button identifies the named enemy")
	if not capture_dir.is_empty():
		await frame_for("pierce-ready")
	var point := game.combo_button.get_global_rect().get_center()
	finger(point, true)
	first.marked = 0.0
	second.marked = 2.0
	game._refresh_battle()
	finger(point, false)
	expect(game.combo_button.accessibility_description.contains(second.info.name),
		"when the eligible target changes the Pierce button identifies the new enemy")
	expect(battle.combo_wait == 0.0 and second.hp == second.max_hp
		and game.cue_text.contains("연계 대상이 바뀌었습니다"),
		"holding Pierce across a target change preserves damage and cooldown until a new tap")
	if not capture_dir.is_empty():
		await frame_for("pierce-target-changed")
	tap(point)
	expect(battle.combo_wait > 0.0 and second.hp < second.max_hp and first.hp == first.max_hp,
		"a fresh Pierce tap hits the newly marked enemy")
	game._refresh_battle()
	expect(game.combo_button.accessibility_description.is_empty(), "the target hint clears during combo cooldown")

func tap(at: Vector2) -> void:
	for pressed in [true, false]:
		finger(at, pressed)

func finger(at: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * at
	touch.pressed = pressed
	Input.parse_input_event(touch)
	Input.flush_buffered_events()

func frame_for(name: String) -> Image:
	game.arena.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var result := frame.save_png(capture_dir.path_join(name + ".png"))
	if result != OK:
		failures += 1
		push_error(error_string(result))
	return frame

func frost_pixels(frame: Image, at: Vector2) -> int:
	var scale := Vector2(frame.get_size()) / REFERENCE_SIZE
	var bounds := Rect2i(Vector2i((at - Vector2(67, 22)) * scale), Vector2i(Vector2(134, 32) * scale))
	var count := 0
	for x in range(bounds.position.x, bounds.end.x):
		for y in range(bounds.position.y, bounds.end.y):
			var color := frame.get_pixel(x, y)
			if color.b > 0.65 and color.g > 0.51 and color.b - color.r > 0.17:
				count += 1
	return count

func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
