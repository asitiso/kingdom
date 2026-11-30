extends SceneTree

const Game = preload("res://scripts/game.gd")
const SceneWait = preload("res://tests/scene_wait.gd")
const Third = Game.ThirdPrologue

var game: Game
var capture_dir := ""
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		capture_dir = args[0]
		DirAccess.make_dir_recursive_absolute(capture_dir)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://third-prologue-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + ".settings"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	var sequel_path := game._sequel_save_path()
	expect(Game.Checkpoint.save(game.save_path, "far_shore_post") == OK, "the part one fixture is valid")
	var story := ConfigFile.new()
	story.set_value("sequel", "checkpoint", Game.SequelProgress.WILLOW_ARCHIVE_RESCUED)
	story.set_value("sequel", "outer_lead", Game.SequelProgress.LIGHTHOUSE_SENDER)
	expect(story.save(sequel_path) == OK, "the pre-completion part two fixture is valid")
	game.go("title", false, 0, false)
	expect(not game.hud.has_node("TitleThirdContinue"), "the title hides part three before the part-two ending")
	await _open_part_two_record()
	expect(is_instance_valid(game.modal) and not game.modal.has_node("ThirdPrologueEntry"),
		"rescuing the archive alone does not unlock part three")
	story.set_value("sequel", "checkpoint", Game.SequelProgress.WILLOW_ARCHIVE_LETTERS_RETURNED)
	expect(story.save(sequel_path) == OK, "the completed part two fixture is valid")
	var main_hash := FileAccess.get_sha256(game.save_path)
	var sequel_hash := FileAccess.get_sha256(sequel_path)
	expect(Third.save_repair(game._third_save_path(), Third.FOOTWAY) == ERR_UNAVAILABLE,
		"repair work is locked before the bridge has been cleared")
	expect(Third.save_control_post(game._third_save_path(), false) == ERR_UNAVAILABLE,
		"the control post is locked before the repair choice")
	expect(Third.save_watch_order(game._third_save_path(), Third.EVACUATE) == ERR_UNAVAILABLE,
		"the watch-room order is locked before the battle")
	expect(Third.save_mission(game._third_save_path(), false) == ERR_UNAVAILABLE,
		"the bell terrace is locked before the watch-room order")
	expect(Third.save_envelope_trace(game._third_save_path()) == ERR_UNAVAILABLE,
		"the envelope cannot be traced before the mission is cleared")
	expect(Third.save_first_letter(game._third_save_path()) == ERR_UNAVAILABLE,
		"the first letter cannot be sent before the trace")
	await _check_title_third_start()
	await _open_part_two_record()
	game.safe_l = 44
	game.safe_r = 48
	game.safe_b = 16
	if await _open_prologue():
		game.modal.get_meta(&"system_back").call()
		expect(game.modal.has_node("ThirdPrologueEntry"), "system back returns to the existing replies")
	if await _open_prologue():
		if await _play_prologue([1, 0], true):
			tap(game.modal.get_node("ThirdRouteBack"))
			var record := Third.progress(game._third_save_path())
			var entry := game.modal.get_node("ThirdPrologueEntry") as Button
			expect(entry.text == "3편 진입로 선택" and record.get("bridge_routes_opened", false)
				and record.opening_clues == 3 and record.route.is_empty(),
				"opening the route choice saves its place without selecting a route")
			var routes_hash := FileAccess.get_sha256(game._third_save_path())
			game.go("title", false, 0, false)
			var resume := game.hud.get_node("TitleThirdContinue") as Button
			tap(resume)
			await SceneWait.after_preparation(game)
			expect(resume.text == "3편 이어하기\n유리골 진입로 선택" and game.modal.name == &"ThirdBridgeRoutes",
				"the title resumes directly at the open route choice")
			await _open_part_two_record()
			entry = game.modal.get_node("ThirdPrologueEntry") as Button
			tap(entry)
			await SceneWait.after_preparation(game)
			if expect(game.modal.name == &"ThirdBridgeRoutes" and FileAccess.get_sha256(game._third_save_path()) == routes_hash,
				"the replies reopen the choice without replaying dialogue or writing the save"):
				await capture("third-bridge-routes-resumed")
				await _play_post_road()
	if await _open_prologue():
		if await _play_prologue([0, 1], false):
			await _play_steps()
	expect(FileAccess.get_sha256(game.save_path) == main_hash and FileAccess.get_sha256(sequel_path) == sequel_hash,
		"the third prologue, battles and victory preserve both previous story slots")
	for path in [game.save_path, sequel_path, game.settings_path, game._third_save_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	game.silence()
	game.queue_free()
	await process_frame
	print("Third prologue checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func _check_title_third_start() -> void:
	for insets: Vector4 in [Vector4(44, 48, 14, 16), Vector4(210, 215, 22, 20)]:
		game.go("title", false, 0, false)
		game.page.remove_child(game.hud)
		game.hud.queue_free()
		game.safe_l = insets.x
		game.safe_r = insets.y
		game.safe_t = insets.z
		game.safe_b = insets.w
		game._build_hud()
		game._title()
		var shortcut := game.hud.get_node("TitleThirdContinue") as Button
		var safe_area := Game.FULL.grow_individual(-game.safe_l, -game.safe_t, -game.safe_r, -game.safe_b)
		expect(safe_area.encloses(shortcut.get_global_rect()) and shortcut.size.y >= 52, "the shortcut fits inside the title safe area")
		for child in game.hud.get_children():
			if child is Button and child != shortcut:
				expect(not shortcut.get_global_rect().intersects(child.get_global_rect()), "part-three shortcut avoids " + str(child.name))
		if insets.x == 44:
			if not capture_dir.is_empty():
				await create_timer(0.46).timeout
			await capture("third-title-start")
			expect(shortcut.text == "3편 시작", "the unlocked title offers the prologue before the first third-part save")
			expect(not game.hud.get_node("TitleThirdPractice").visible, "the title keeps practice hidden before completion")
			tap(shortcut)
			await SceneWait.after_preparation(game)
			expect(game.stage == "title" and game.modal.name == &"ThirdPrologueOpening",
				"one title tap opens part three without visiting the part-two replies")
			game.modal.get_meta(&"system_back").call()
			expect(not is_instance_valid(game.modal) and shortcut.has_focus() and not FileAccess.file_exists(game._third_save_path()),
				"canceling restores title focus without creating a checkpoint")

func _open_part_two_record() -> void:
	game.go("title", false, 0, false)
	var resume := game.hud.get_node("TitleSequelContinue") as Button
	tap(resume)
	await SceneWait.after_preparation(game)
	tap(game.village_next)
	await SceneWait.after_preparation(game)

func _open_prologue() -> bool:
	var entry := game.modal.get_node_or_null("ThirdPrologueEntry") as Button
	if not expect(entry != null and entry.visible, "the delivered letters unlock the part three prologue"):
		return false
	tap(entry)
	await SceneWait.after_preparation(game)
	return expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdPrologueOpening"
		and game.modal.get_node("OpeningLetterArt").texture.resource_path == Game.ThirdPrologue.BACKDROP,
		"the actual entry opens the commissioned mountain relay backdrop")

func _play_prologue(order: Array[int], captures: bool) -> bool:
	tap(game.story_next)
	tap(game.story_next)
	expect(game.story_title.text == Game.ThirdPrologue.KEEPER and game.story_photo.texture != null
		and game.story_photo.texture.resource_path.ends_with("dana.webp"), "Dan-a appears with her own dialogue portrait")
	if captures:
		await capture("third-prologue-dana")
	tap(game.story_next)
	if not expect(game.modal.name == &"ThirdPrologueClues", "the dialogue opens the two-clue investigation"):
		return false
	var advance := game.modal.get_node("ThirdFindRoute") as Button
	expect(advance.disabled, "the route is gated by the two different clues")
	var first := game.modal.get_node("ThirdClue%d" % order[0]) as Button
	var second := game.modal.get_node("ThirdClue%d" % order[1]) as Button
	var safe_area := Game.FULL.grow_individual(-game.safe_l, 0, -game.safe_r, -game.safe_b)
	expect(safe_area.encloses(first.get_global_rect()) and safe_area.encloses(second.get_global_rect())
		and safe_area.encloses(advance.get_global_rect()), "the clue and continue buttons fit inside the safe margins")
	tap(first)
	if captures:
		var saved := FileAccess.get_sha256(game._third_save_path())
		game.modal.get_meta(&"system_back").call()
		game.go("title", false, 0, false)
		var resume := game.hud.get_node("TitleThirdContinue") as Button
		tap(resume)
		await SceneWait.after_preparation(game)
		if not expect(resume.text == "3편 이어하기\n연락소 단서 조사" and game.modal.name == &"ThirdPrologueClues",
			"the title opens the relay investigation directly after one clue"):
			return false
		advance = game.modal.get_node("ThirdFindRoute") as Button
		first = game.modal.get_node("ThirdClue%d" % order[0]) as Button
		second = game.modal.get_node("ThirdClue%d" % order[1]) as Button
		expect(advance.disabled and first.text.ends_with("✓") and not second.text.ends_with("✓") and second.has_focus()
			and game.modal.get_node("ClueDetail").text == Third.CLUES[order[0]][1],
			"the read clue and its description return with focus on the unread clue")
		await capture("third-relay-resumed")
		tap(first)
		expect(FileAccess.get_sha256(game._third_save_path()) == saved, "reopening a read relay clue does not rewrite progress")
		await _open_part_two_record()
		tap(game.modal.get_node("ThirdPrologueEntry"))
		await SceneWait.after_preparation(game)
		advance = game.modal.get_node("ThirdFindRoute") as Button
		first = game.modal.get_node("ThirdClue%d" % order[0]) as Button
		second = game.modal.get_node("ThirdClue%d" % order[1]) as Button
	tap(first)
	var detail := game.modal.get_node("ClueDetail") as Label
	expect(advance.disabled and detail.text == Game.ThirdPrologue.CLUES[order[0]][1],
		"tapping the same clue twice does not unlock the route")
	tap(second)
	expect(not advance.disabled and detail.text == Game.ThirdPrologue.CLUES[order[1]][1],
		"reading the other clue enables the route in either reading order")
	expect(not Third.progress(game._third_save_path()).get("bridge_routes_opened", false),
		"reading both clues leaves the investigation checkpoint until the route screen opens")
	if captures:
		await capture("third-prologue-clues")
	tap(advance)
	expect(game.modal.name == &"ThirdPrologueEnd" and game.story_copy.text.contains("유리골 다리"),
		"the combined clues identify the bridge")
	tap(game.story_next)
	tap(game.story_next)
	if not expect(game.modal.name == &"ThirdBridgeRoutes", "finishing the investigation opens the route choice"):
		return false
	for name: String in ["ThirdRoute0", "ThirdRoute1", "ThirdRouteBack"]:
		expect(safe_area.encloses(game.modal.get_node(name).get_global_rect()), "safe route-screen button " + name)
	if captures:
		await capture("third-bridge-routes")
	return true

func _play_post_road() -> void:
	tap(game.modal.get_node("ThirdRoute1"))
	await SceneWait.after_preparation(game)
	if not expect(game.stage == Third.BRIDGE and is_instance_valid(game.arena), "the lower road opens a full battle"):
		return
	var battle := game.arena
	battle.set_process(false)
	await _check_third_help(Third.BRIDGE_TITLE, ["첫 종", "망루 사수"])
	expect(battle.focus == 0 and battle.heroes[0].at == Third.ROUTES[Third.POST_ROAD][2][0],
		"the lower road spreads the party with Leon selected")
	var point := Vector2(540, 501)
	tap_at(point)
	expect(battle.move_destination().is_equal_approx(point), "a screen touch moves the active hero on the bridge deck")
	var scout := battle.foes[0]
	_tick_until(battle, func() -> bool: return scout.warning > 0.0)
	expect(scout.warning > 0.0 and battle.impact_source_name(scout).ends_with("첫 종"),
		"the first bell has its own readable windup")
	expect(scout.current_pose().resource_path.ends_with("ironwing_scout_attack.png"),
		"the warning uses the commissioned anticipation sprite")
	if scout.warning > 0.0:
		await capture("third-bridge-first-bell")
	_tick_until(battle, func() -> bool: return battle.first_bridge_bell_rang)
	expect(battle.first_bridge_bell_rang and battle.foes.size() == 4 and battle.foes[3].info.id == Third.REINFORCEMENT,
		"missing the first bell brings in exactly one tower archer")
	for unit in battle.heroes:
		unit.hp = 0
	battle.step(1.0 / 60.0)
	await create_timer(0.88).timeout
	var retry: Button
	if is_instance_valid(game.modal):
		for child in game.modal.get_children():
			if child is Button and child.text == "다시 도전":
				retry = child
	if expect(retry != null, "defeat offers an in-place retry"):
		tap(retry)
		await SceneWait.after_preparation(game)
		expect(game.arena != battle and game.arena.foes.size() == 3
			and game.third_bridge_route == Third.POST_ROAD, "retry restores the chosen deployment and resets the bell")
	await _open_part_two_record()
	var entry := game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 이어하기", "the reply screen offers to resume a started bridge battle")
	game.go("title", false, 0, false)
	var shortcut := game.hud.get_node("TitleThirdContinue") as Button
	expect(shortcut.text == "3편 이어하기\n유리골 다리 전투"
		and shortcut.accessibility_description.contains("유리골 다리 전투"),
		"the title names the saved battle visually and for assistive technology")
	tap(shortcut)
	await SceneWait.after_preparation(game)
	expect(game.stage == Third.BRIDGE and game.third_bridge_route == Third.POST_ROAD,
		"one title tap restarts the selected lower-road battle")
	expect(game._pause_checkpoint_status(true) == "3편 이어하기 · " + Third.BRIDGE_TITLE,
		"the main third-part battle shows its own checkpoint in pause")
	expect(Third.progress(game._third_save_path()).get("cleared", true) == false, "defeat and retry leave the bridge uncleared")
	battle = game.arena
	battle.set_process(false)
	_tick_until(battle, func() -> bool: return battle.first_bridge_bell_rang)
	_fight_to_result(battle)
	expect(battle.resolved and battle.won, "the lower-road fight remains winnable after the archer arrives")
	await create_timer(0.88).timeout
	await SceneWait.after_preparation(game)
	expect(Third.progress(game._third_save_path()).get("bell_rang", false),
		"the ringing outcome is recorded after victory")
	expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdBridgeAftermath"
		and game.story_copy.text.contains("첫 종이 울렸는데도"), "the aftermath acknowledges the bell that rang")
	var back_button := game.modal.get_node("ThirdBridgeBack") as Button
	expect(back_button.text == "타이틀로", "the battle result names the matching return destination")
	tap(back_button)
	shortcut = game.hud.get_node("TitleThirdContinue") as Button
	expect(game.stage == "title" and not is_instance_valid(game.modal) and shortcut.has_focus()
		and shortcut.text == "3편 이어하기\n유리골 다리 기록",
		"returning after victory restores focus and refreshes the named checkpoint")
	await _open_part_two_record()
	tap(game.modal.get_node("ThirdPrologueEntry"))
	await SceneWait.after_preparation(game)
	await _play_repair(Third.BELL_ROPE, false)
	await _open_part_two_record()
	expect(DirAccess.remove_absolute(game._third_save_path()) == OK, "start a fresh fixture for the second route")
	await _open_part_two_record()

func _play_steps() -> void:
	tap(game.modal.get_node("ThirdRoute0"))
	await SceneWait.after_preparation(game)
	if not expect(game.stage == Third.BRIDGE and is_instance_valid(game.arena), "stone steps open the battlefield"):
		return
	var battle := game.arena
	battle.set_process(false)
	expect(battle.focus == 1 and battle.heroes[1].at == Third.ROUTES[Third.STEPS][2][1]
		and battle.heroes[1].info.id == "ina", "stone steps start with Ina near the scout")
	var shortcut := game.third_interrupt_button
	expect(is_instance_valid(shortcut) and not shortcut.visible, "an interrupt is offered only after a warning appears")
	var scout := battle.foes[0]
	tap_at(scout.at - Vector2(0, 46))
	expect(battle.order_target == scout, "the scout can be selected through its sprite with a screen touch")
	_tick_until(battle, func() -> bool: return scout.warning > 0.0)
	if not expect(scout.warning > 0.0, "a controlled opening reaches the warning with Ina in range"):
		return
	battle.select(0)
	var remaining := scout.warning
	var ina := battle.heroes[1]
	var ina_position := ina.at
	game._refresh_battle()
	if not expect(shortcut.visible and shortcut.text == "이나 · 첫 종 끊기", "the first bell offers an interruption with Leon selected"):
		return
	var deadline := "첫 종 %.1f초" % game._battle_countdown(remaining)
	expect(game.objective.text.begins_with(deadline) and game.objective.text.contains("끊기 버튼"),
		"the first-bell deadline suggests the ready shortcut during an opening notice")
	ina.at = Vector2.ZERO
	game._refresh_battle()
	expect(not shortcut.visible and game.objective.text.begins_with(deadline) and game.objective.text.contains("증원"),
		"an out-of-range Ina still leaves the first-bell deadline and a reinforcement warning")
	await capture("third-first-bell-fallback")
	ina.at = ina_position
	ina.cooldowns[0] = 1.0
	game._refresh_battle()
	expect(not shortcut.visible and game.objective.text.begins_with(deadline),
		"the countdown keeps guiding evasion while Ina's skill is cooling down")
	ina.cooldowns[0] = 0.0
	tap(game.aim_picker)
	game._refresh_battle()
	expect(not shortcut.visible and game.objective.text.begins_with("조준할 스킬"),
		"manual aim selection keeps its own instruction above the countdown")
	tap(game.aim_picker)
	game._refresh_battle()
	var point := shortcut.get_global_rect().get_center()
	screen_touch(point, true)
	scout.warning = 0.0
	game._refresh_battle()
	screen_touch(point, false)
	expect(ina.cooldowns[0] == 0.0 and scout.frozen == 0.0, "releasing after the warning disappears does not spend a skill")
	expect(not game.objective.text.begins_with(deadline), "the first-bell countdown clears when the warning ends")
	scout.warning = remaining
	var previous_order := battle.foes[1]
	battle.order_attack(previous_order)
	game._refresh_battle()
	await capture("third-interrupt-first-bell")
	tap(shortcut)
	expect(scout.warning == 0.0 and scout.frozen > 0.0 and battle.heroes[1].cooldowns[0] > 0.0,
		"one touch interrupts and freezes the scout")
	expect(battle.focus == 0 and battle.order_target == previous_order and not shortcut.visible,
		"the interrupt keeps Leon and his target while removing the spent action")
	await capture("third-bridge-interrupted")
	_fight_to_result(battle)
	expect(battle.resolved and battle.won, "the full fight is winnable with normal damage and player commands")
	expect(not battle.first_bridge_bell_rang and battle.foes.size() == 3,
		"interrupting the warning keeps the archer away for the entire fight")
	await create_timer(0.88).timeout
	await SceneWait.after_preparation(game)
	var record := Third.progress(game._third_save_path())
	expect(record.get("cleared", false) and record.get("route", "") == Third.STEPS
		and not record.get("bell_rang", true), "victory persists in the dedicated third story file")
	if expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdBridgeAftermath",
			"victory opens the aftermath scene"):
		tap(game.story_next)
		tap(game.story_next)
		expect(game.story_copy.text.contains("마루"), "the bridge outcome sets up the missing repairer")
		tap(game.modal.get_node("ThirdBridgeBack"))
		await SceneWait.after_preparation(game)
		var entry := game.modal.get_node("ThirdPrologueEntry") as Button
		expect(entry.text == "3편 다리 기록", "a finished battle returns to the replies with its record available")
		tap(entry)
		await SceneWait.after_preparation(game)
		expect(game.modal.name == &"ThirdBridgeAftermath" and not is_instance_valid(game.arena),
			"reopening a finished record shows its aftermath without a battle")
		await _play_repair(Third.FOOTWAY, true)

func _play_repair(repair: String, captures: bool) -> void:
	if not expect(await _open_repair(), "the aftermath opens the repair yard and both choices"):
		return
	var flank := game.modal.get_node("ThirdRepairOption0") as Button
	var delay := game.modal.get_node("ThirdRepairOption1") as Button
	expect(flank.accessibility_description.contains("감시기 가까이")
		and delay.accessibility_description.contains("첫 봉쇄 경보가 늦어집니다"),
		"the repair options preview the flank and delayed warning before commitment")
	if captures:
		await capture("third-repair-choices")
		tap(game.modal.get_node("ThirdRepairOptionBack"))
		await SceneWait.after_preparation(game)
		var pending := Third.progress(game._third_save_path())
		var entry := game.modal.get_node("ThirdPrologueEntry") as Button
		expect(pending.repair.is_empty() and pending.get("repair_choices_opened", false)
			and entry.text == "3편 수리 순서 선택", "leaving preserves the open repair choice without committing an option")
		var pending_hash := FileAccess.get_sha256(game._third_save_path())
		tap(entry)
		await SceneWait.after_preparation(game)
		if not expect(game.modal.name == &"ThirdRepairChoices" and FileAccess.get_sha256(game._third_save_path()) == pending_hash,
			"the replies reopen the repair options directly without writing the save"):
			if not await _open_repair():
				return
		await capture("third-repair-choices-resumed")
	var index := 0 if repair == Third.FOOTWAY else 1
	tap(game.modal.get_node("ThirdRepairOption%d" % index))
	var record := Third.progress(game._third_save_path())
	expect(record.cleared and record.repair == repair
		and record.bell_rang == (repair == Third.BELL_ROPE), "saving the repair keeps the bridge and bell outcome")
	expect(game.modal.name == &"ThirdRepairResult" and game.story_copy.text == Third.REPAIRS[repair][2],
		"the repair choice reveals its own outcome")
	var before := FileAccess.get_sha256(game._third_save_path())
	var other := Third.FOOTWAY if repair == Third.BELL_ROPE else Third.BELL_ROPE
	expect(Third.save_repair(game._third_save_path(), repair) == OK
		and Third.save_repair(game._third_save_path(), other) == ERR_ALREADY_IN_USE
		and FileAccess.get_sha256(game._third_save_path()) == before, "repeated taps cannot change or rewrite the chosen repair")
	tap(game.story_next)
	expect(game.story_copy.text.contains("동쪽 통제소"), "both outcomes point to the control post")
	tap(game.modal.get_node("ThirdRepairBack"))
	await SceneWait.after_preparation(game)
	var entry := game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 수리 기록", "the replies offer direct access to the saved repair")
	tap(entry)
	await SceneWait.after_preparation(game)
	expect(game.modal.name == &"ThirdRepairResult" and game.story_copy.text == Third.REPAIRS[repair][2]
		and not is_instance_valid(game.arena), "continuing from the replies restores the repair outcome without replaying the battle or choice")
	await _play_control_post(repair, captures)

func _play_control_post(repair: String, captures: bool) -> void:
	expect(Third.save_control_post(game._third_save_path(), true) == ERR_UNAVAILABLE,
		"the unvisited control post cannot be marked cleared")
	tap(game.story_next)
	tap(game.story_next)
	await SceneWait.after_preparation(game)
	if not expect(game.stage == Third.CONTROL_POST and is_instance_valid(game.arena), "the repair record leads directly to a second battle"):
		return
	var battle := game.arena
	battle.set_process(false)
	var flank := repair == Third.FOOTWAY
	if flank:
		await _check_third_help(Third.CONTROL_TITLE, ["봉쇄 경보", "썰물 매듭"])
	var formation := Third.FLANK_START if flank else Third.CONTROL_START
	var warden := battle.foes[0]
	expect(battle.foes.size() == 4 and warden.info.id == Third.GATE_WARDEN
		and warden.current_pose().resource_path.ends_with("gear_warden.png"), "the control post has four opponents and its own warden sprite")
	expect(battle.heroes[1].at == formation[1] and battle.focus == 1
		and warden.attack_wait == (Third.CONTROL_ALERT_DELAY if flank else Third.CUT_ROPE_ALERT_DELAY),
		"the earlier repair changes deployment or the first alarm delay")
	var entry_record := Third.progress(game._third_save_path())
	expect(entry_record.control_started and not entry_record.control_cleared, "entry saves the battle checkpoint")
	if not flank:
		for hero in battle.heroes:
			hero.hp = 0
		battle.step(1.0 / 60.0)
		await create_timer(0.88).timeout
		var retry: Button
		if is_instance_valid(game.modal):
			for child in game.modal.get_children():
				if child is Button and child.text == "다시 도전":
					retry = child
		if expect(retry != null, "a control-post loss offers a retry"):
			tap(retry)
			await SceneWait.after_preparation(game)
			expect(game.arena != battle and game.arena.foes[0].attack_wait == Third.CUT_ROPE_ALERT_DELAY,
				"retry restores the repair choice and resets the first alarm")
		await _open_part_two_record()
		var entry := game.modal.get_node("ThirdPrologueEntry") as Button
		expect(entry.text == "3편 이어하기", "the reply screen offers to resume the control post")
		tap(entry)
		await SceneWait.after_preparation(game)
		battle = game.arena
		battle.set_process(false)
		warden = battle.foes[0]
		expect(battle.is_east_control_post and warden.attack_wait == Third.CUT_ROPE_ALERT_DELAY,
			"continuing restores the cut-rope delay")
	_tick_until(battle, func() -> bool: return warden.warning > 0.0)
	expect(warden.warning > 0.0 and battle.impact_source_name(warden).ends_with("봉쇄 경보")
		and (battle.clock < 3.0 if flank else battle.clock >= 5.9),
		"the warden's first warning follows the repair-specific schedule")
	expect(warden.current_pose().resource_path.ends_with("gear_warden_attack.png"),
		"the coming alarm changes the warden's stance")
	if captures:
		await capture("third-control-warden")
	if flank:
		for plate in battle.health_plates():
			if plate.unit == warden:
				tap_at(plate.rect.get_center())
				break
		expect(battle.order_target == warden, "touching the warden's nameplate selects it even near another foe")
		game._refresh_battle()
		var shortcut := game.third_interrupt_button
		if expect(shortcut.visible and shortcut.text == "이나 · 경보 끊기", "the control-post alarm offers an interruption"):
			expect(game.objective.text.begins_with("봉쇄 경보 ") and game.objective.text.contains("끊기 버튼"),
				"the control-post objective shows the alarm countdown and the ready action")
			tap(shortcut)
			expect(warden.warning <= 0.0 and warden.frozen > 0.0, "the warden's alarm can be stopped in one touch")
			expect(battle.third_warning_interruptions == 1, "a stopped control-post alarm is counted once")
	else:
		battle._enemy_turn(warden, warden.warning + 0.01)
		expect(battle.third_warning_releases == 1 and battle.third_warning_interruptions == 0,
			"an alarm that is allowed to resolve is counted as a release")
	_fight_to_result(battle)
	expect(battle.resolved and battle.won, "the fight reaches victory through ordinary combat in either entry")
	await create_timer(0.88).timeout
	await SceneWait.after_preparation(game)
	expect(Third.progress(game._third_save_path()).control_cleared, "victory persists to the dedicated file")
	if not expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdControlRecord", "victory opens the control log"):
		return
	tap(game.story_next)
	expect(game.story_copy.text.contains("온휘"), "the recovered log names Overseer Onhwi")
	if captures:
		await capture("third-control-log")
	tap(game.modal.get_node("ThirdControlBack"))
	await SceneWait.after_preparation(game)
	var entry := game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 통제소 기록", "the replies link to the completed control post")
	tap(entry)
	await SceneWait.after_preparation(game)
	expect(game.modal.name == &"ThirdControlRecord" and not is_instance_valid(game.arena),
		"the completed record resumes without restarting a battle")
	await _play_watch_room(repair, captures)

func _play_watch_room(repair: String, captures: bool) -> void:
	if not await _open_watch_room(repair, captures):
		return
	var escort := game.modal.get_node("ThirdWatchOrder0") as Button
	var bell := game.modal.get_node("ThirdWatchOrder1") as Button
	expect(escort.accessibility_description.contains("두 구간에 걸쳐 호위")
		and bell.accessibility_description.contains("수호기의 충전")
		and bell.accessibility_description.contains("안전 지대"),
		"the watch options preview the convoy and bell mechanics before commitment")
	var order := Third.EVACUATE if repair == Third.FOOTWAY else Third.HOLD_BELL
	if captures:
		await capture("third-watch-orders")
		tap(game.modal.get_node("ThirdWatchOrderBack"))
		await SceneWait.after_preparation(game)
		var pending := Third.progress(game._third_save_path())
		expect(pending.watch_order.is_empty() and pending.get("watch_choices_opened", false),
			"leaving preserves the open watch choice without assigning either mission")
		var pending_hash := FileAccess.get_sha256(game._third_save_path())
		game.go("title", false, 0, false)
		var resume := game.hud.get_node("TitleThirdContinue") as Button
		tap(resume)
		await SceneWait.after_preparation(game)
		expect(resume.text == "3편 이어하기\n감시실 지시 선택" and game.modal.name == &"ThirdWatchOrders",
			"the title directly reopens the watch-room options")
		await _open_part_two_record()
		tap(game.modal.get_node("ThirdPrologueEntry"))
		await SceneWait.after_preparation(game)
		if not expect(game.modal.name == &"ThirdWatchOrders" and FileAccess.get_sha256(game._third_save_path()) == pending_hash,
			"the replies reopen both watch orders without replaying or rewriting the checkpoint"):
			if not await _open_watch_room(repair, false):
				return
		await capture("third-watch-orders-resumed")
	var index := 0 if order == Third.EVACUATE else 1
	tap(game.modal.get_node("ThirdWatchOrder%d" % index))
	var record := Third.progress(game._third_save_path())
	expect(record.watch_order == order and record.control_cleared and record.repair == repair,
		"the watch order persists beside the completed battle and earlier repair")
	expect(game.modal.name == &"ThirdWatchResult" and game.story_copy.text == Third.WATCH_ORDERS[order][2],
		"Onhwi gives instructions for the chosen priority")
	var before := FileAccess.get_sha256(game._third_save_path())
	var other := Third.HOLD_BELL if order == Third.EVACUATE else Third.EVACUATE
	expect(Third.save_watch_order(game._third_save_path(), order) == OK
		and Third.save_watch_order(game._third_save_path(), other) == ERR_ALREADY_IN_USE
		and FileAccess.get_sha256(game._third_save_path()) == before, "repeated input cannot replace or rewrite an assigned order")
	tap(game.modal.get_node("ThirdWatchBack"))
	await SceneWait.after_preparation(game)
	var entry := game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 감시실 기록", "the replies link to the watch-room record")
	tap(entry)
	await SceneWait.after_preparation(game)
	expect(game.modal.name == &"ThirdWatchResult" and game.story_copy.text == Third.WATCH_ORDERS[order][2]
		and not is_instance_valid(game.arena), "the saved instructions reopen directly without combat or a repeated choice")
	await _play_third_mission(order)

func _play_third_mission(order: String) -> void:
	expect(Third.save_mission(game._third_save_path(), true) == ERR_UNAVAILABLE,
		"an unvisited mission cannot be cleared")
	tap(game.story_next)
	await SceneWait.after_preparation(game)
	if not expect(game.stage == Third.THIRD_BELL and is_instance_valid(game.arena), "the assigned priority opens a playable mission"):
		return
	var battle := game.arena
	battle.set_process(false)
	var evacuation := order == Third.EVACUATE
	expect(battle.is_third_evacuation == evacuation and Third.progress(game._third_save_path()).mission_started,
		"the mission and its selected objective are saved")
	if evacuation:
		await _check_third_help(Third.EVACUATION_TITLE, ["호위 시작", "피난처"], false, "third-help-evacuation")
		expect(battle.escort != null and battle.bell == null, "the evacuation uses a protected wagon")
		expect(game.third_interrupt_button == null or not game.third_interrupt_button.visible,
			"the escort route offers no interruption before it starts")
		var start := battle.escort.at
		for frame in 6:
			battle.step(1.0 / 60.0)
		expect(battle.escort.at == start and not battle.outer_escort_started, "the wagon waits for a deliberate start")
		battle.order_attack(battle.foes[0])
		expect(not battle.escort_resume_after_attack, "an attack before escort start does not queue a return")
		await capture("third-bell-evacuation")
		tap(game.escort_button)
		battle.step(1.0 / 60.0)
		expect(battle.outer_escort_started and battle.escort.at.x > start.x, "the touch HUD starts the convoy")
		await _check_escort_return(battle)
		await _check_escort_interrupt(battle)
		_fight_to_result(battle, true)
		if expect(battle.escort.leg == 1 and not battle.resolved, "the escort reaches the live second leg"):
			game._refresh_battle()
			var legacy_badge := Rect2(994, 520, 108, 25)
			expect(legacy_badge.intersects(game.aim_picker.get_global_rect()), "the old refuge banner intersects the aim control")
			var badge := battle._route_badge_rect()
			expect(not Game.Arena._plate_overlaps(badge, battle.hud_obstacles)
				and absf(badge.get_center().x - Game.EscortWagon.ROUTE[2].x) < 1.0
				and absf(badge.get_center().y - Game.EscortWagon.ROUTE[2].y) < 52.0,
				"the refuge label stays near its destination and clear of the battle HUD")
			var overlapping_plate := false
			for plate in battle.health_plates():
				overlapping_plate = overlapping_plate or badge.intersects(plate.rect)
			expect(not overlapping_plate, "tappable nameplates leave the refuge label visible")
			await capture("third-escort-refuge-visible")
	else:
		expect(battle.bell != null and battle.escort == null, "the bell route opens a charge fight with refuges")
		await _open_part_two_record()
		var entry := game.modal.get_node("ThirdPrologueEntry") as Button
		expect(entry.text == "3편 이어하기", "the replies offer to resume an active mission")
		tap(entry)
		await SceneWait.after_preparation(game)
		battle = game.arena
		battle.set_process(false)
		expect(battle.bell != null and game.third_mission_order == order, "resume restores the same bell objective")
		await _check_third_help(Third.BELL_TITLE, ["집중 공격", "안전 지대로"], true, "third-help-bell")
		_tick_until(battle, func() -> bool: return battle.bell.charge_left > 0.0)
		var guardian := battle.foes[0]
		expect(battle.bell.charge_left > 0.0 and battle.bell_attack_name() == "셋째 종"
			and guardian.info.id == Third.BELL_GUARDIAN, "the new guardian charges the third bell")
		expect(guardian.current_pose(Game.Unit.Pose.READY).resource_path.ends_with("third_bell_guardian_attack.png"),
			"the third bell uses the commissioned charge stance")
		await capture("third-bell-charge")
		await process_frame
		var shortcut := game.third_interrupt_button
		expect(shortcut.visible and shortcut.text == "이나 · 셋째 종 끊기"
			and not shortcut.get_global_rect().intersects(game.bell_refuge_button.get_global_rect()),
			"the bell shortcut and the refuge control remain available side by side")
		var ina := battle.heroes_by_id["ina"] as Game.Unit
		ina.cooldowns[0] = 2.0
		game._refresh_battle()
		expect(not shortcut.visible and game.objective.text.begins_with("셋째 종 ")
			and game.objective.text.contains("안전 지대로") and game.bell_refuge_button.visible,
			"the third-bell countdown directs the player to refuge during Ina's cooldown")
		await capture("third-bell-refuge-fallback")
		ina.cooldowns[0] = 0.0
		game._refresh_battle()
		if expect(game.bell_refuge_button.visible, "the charge shows a refuge shortcut for an exposed hero"):
			tap(game.bell_refuge_button)
			expect(battle.bell.in_light(battle.move_destination()), "the refuge shortcut sends Ina into a protected circle")
		var refuge := battle.move_destination()
		tap(shortcut)
		expect(battle.bell.charge_left == 0.0 and guardian.frozen > 0.0, "one touch interrupts the third bell with Ina's freeze")
		expect(battle.third_warning_interruptions == 1, "a stopped third bell is counted once")
		expect(refuge != Vector2.INF and battle.move_destination() == refuge, "interrupting preserves an already-issued movement order")
	_fight_to_result(battle)
	expect(battle.resolved and battle.won, "both missions can be completed using ordinary commands")
	if evacuation:
		expect(battle.escort.progress() >= 1.0 and battle.escort.hp > 0 and battle.wave == 2,
			"the wagon clears both legs and arrives intact")
		expect(game.objective.text.contains("피난처에 도착"), "arrival immediately replaces an outdated battle cue")
		await capture("third-escort-arrival-badges")
	await create_timer(0.88).timeout
	await SceneWait.after_preparation(game)
	var record := Third.progress(game._third_save_path())
	expect(record.mission_cleared and record.watch_order == order, "victory preserves the chosen order and unlocks the mission record")
	if not expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdMissionResult", "victory opens the mission aftermath"):
		return
	expect(game.story_copy.text.contains("피난처" if evacuation else "종루 장치"), "the aftermath reflects the completed objective")
	tap(game.story_next)
	expect(game.story_copy.text.contains("빈 봉투"), "both paths reveal the blank envelope")
	tap(game.modal.get_node("ThirdMissionBack"))
	await SceneWait.after_preparation(game)
	var entry := game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 종루 기록", "the replies link to the named mission record")
	tap(entry)
	await SceneWait.after_preparation(game)
	expect(game.modal.name == &"ThirdMissionResult" and not is_instance_valid(game.arena),
		"the mission record reopens without replaying combat")
	await _play_return_room(evacuation)

func _play_return_room(evacuation: bool) -> void:
	if not await _open_return_room():
		return
	var first_index := 0 if evacuation else 1
	var second_index := 1 - first_index
	if evacuation:
		await capture("third-return-room")
	tap(game.modal.get_node("ThirdReturnClue%d" % first_index))
	tap(game.modal.get_node("ThirdReturnBack"))
	await SceneWait.after_preparation(game)
	var partial := Third.progress(game._third_save_path())
	expect(not partial.envelope_traced and partial.get("envelope_clues", 0) == 1 << first_index,
		"the investigation saves the exact clue read without recording a deduction")
	var entry := game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 봉투 조사", "the replies label identifies the unfinished investigation")
	if evacuation:
		game.go("title", false, 0, false)
		var resume := game.hud.get_node("TitleThirdContinue") as Button
		tap(resume)
		await SceneWait.after_preparation(game)
		expect(resume.text == "3편 이어하기\n반송실 단서 조사" and game.modal.name == &"ThirdReturnInvestigation"
			and game.modal.get_node("ThirdReturnClue0").text.ends_with("✓"),
			"the title reopens the saved investigation in one tap")
		await _open_part_two_record()
		entry = game.modal.get_node("ThirdPrologueEntry") as Button
	tap(entry)
	await SceneWait.after_preparation(game)
	if not expect(game.modal.name == &"ThirdReturnInvestigation", "a read clue resumes in the return room without the mission recap"):
		if not await _open_return_room():
			return
	var first := game.modal.get_node("ThirdReturnClue%d" % first_index) as Button
	var second := game.modal.get_node("ThirdReturnClue%d" % second_index) as Button
	var correct := game.modal.get_node("ThirdReturnStampRoom") as Button
	var wrong := game.modal.get_node("ThirdReturnControlPost") as Button
	var art := game.modal.get_node("ReturnEvidenceArt") as TextureRect
	var detail := game.modal.get_node("ReturnEvidenceText") as Label
	expect(first.text.ends_with("✓") and not second.text.ends_with("✓") and detail.text == Third.RETURN_CLUES[first_index][1]
		and game.get_viewport().gui_get_focus_owner() == second,
		"the restored clue remains marked and the unread clue gets focus")
	if evacuation:
		await capture("third-return-resumed")
	expect(correct.disabled and wrong.disabled, "deduction requires opening the two independent sources")
	var safe_area := Game.FULL.grow_individual(-game.safe_l, -game.safe_t, -game.safe_r, -game.safe_b)
	for button in [first, second, correct, wrong, game.modal.get_node("ThirdReturnBack")]:
		expect(safe_area.encloses(button.get_global_rect()), "safe envelope button %s" % button.name)
	var partial_hash := FileAccess.get_sha256(game._third_save_path())
	tap(first)
	tap(first)
	expect(correct.disabled and wrong.disabled and detail.text == Third.RETURN_CLUES[first_index][1]
		and FileAccess.get_sha256(game._third_save_path()) == partial_hash,
		"repeating one clue neither unlocks a conclusion nor rewrites the save")
	if evacuation:
		expect(art.texture.resource_path == Third.ENVELOPE_ART, "selecting the envelope opens the commissioned close-up")
	tap(second)
	expect(not correct.disabled and not wrong.disabled and detail.text == Third.RETURN_CLUES[second_index][1],
		"the player can compare the clues in either order")
	var older := FileAccess.get_sha256(game._third_save_path())
	tap(wrong)
	expect(game.modal.name == &"ThirdReturnInvestigation" and not correct.disabled
		and detail.text.contains("네모") and FileAccess.get_sha256(game._third_save_path()) == older,
		"an incorrect match explains the mark and keeps both clues without writing progress")
	tap(game.modal.get_node("ThirdReturnClue0"))
	if evacuation:
		await capture("third-return-envelope")
	else:
		tap(game.modal.get_node("ThirdReturnBack"))
		await SceneWait.after_preparation(game)
		tap(game.modal.get_node("ThirdPrologueEntry"))
		await SceneWait.after_preparation(game)
		if not expect(game.modal.name == &"ThirdReturnInvestigation", "both saved clues return directly to the choice"):
			return
		correct = game.modal.get_node("ThirdReturnStampRoom") as Button
		expect(not correct.disabled and game.modal.get_node("ThirdReturnClue0").text.ends_with("✓")
			and game.modal.get_node("ThirdReturnClue1").text.ends_with("✓")
			and FileAccess.get_sha256(game._third_save_path()) == older, "restoring both clues enables the deduction without rewriting the save")
	tap(correct)
	var record := Third.progress(game._third_save_path())
	expect(record.envelope_traced and record.mission_cleared, "the correct deduction adds a checkpoint after the completed mission")
	if not expect(game.modal.name == &"ThirdEnvelopeRecord" and game.story_copy.text.contains("교대패"), "the receipt links Dan-a to the envelope"):
		return
	var saved := FileAccess.get_sha256(game._third_save_path())
	expect(Third.save_envelope_trace(game._third_save_path()) == OK
		and FileAccess.get_sha256(game._third_save_path()) == saved, "revisiting a solved trace does not rewrite it")
	expect(Third.save_first_letter(game._third_save_path()) == ERR_UNAVAILABLE
		and FileAccess.get_sha256(game._third_save_path()) == saved, "the receipt alone does not dispatch a letter")
	tap(game.modal.get_node("ThirdEnvelopeBack"))
	await SceneWait.after_preparation(game)
	entry = game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 봉투 기록", "the replies link to the recovered receipt")
	tap(entry)
	await SceneWait.after_preparation(game)
	expect(game.modal.name == &"ThirdEnvelopeRecord" and not is_instance_valid(game.arena),
		"the saved receipt returns directly without combat or a repeated deduction")
	await _play_stamp_room(evacuation)

func _play_stamp_room(evacuation: bool) -> void:
	if not await _open_stamp_room():
		return
	var path := game._third_save_path()
	var draft := Third.progress(path)
	expect(draft.get("letter_prepared", false) and not draft.letter_sent,
		"reading the draft saves its place without dispatching the warning")
	var draft_hash := FileAccess.get_sha256(path)
	expect(Third.save_letter_draft(path) == OK and FileAccess.get_sha256(path) == draft_hash,
		"recording the same draft twice does not rewrite its checkpoint")
	if evacuation:
		await capture("third-stamp-letter")
		tap(game.modal.get_node("ThirdStampBack"))
		await SceneWait.after_preparation(game)
		expect(not Third.progress(path).letter_sent, "leaving the draft does not complete the story")
		var entry := game.modal.get_node("ThirdPrologueEntry") as Button
		expect(entry.text == "3편 첫 편지", "the replies identify the unsent letter")
		tap(entry)
		await SceneWait.after_preparation(game)
		if not expect(game.modal.name == &"ThirdFirstLetter" and game.modal.get_node("FirstWarningText").text == Third.FIRST_WARNING,
			"reopening the draft skips the receipt and the stamp-room dialogue"):
			if not await _open_stamp_room():
				return
		expect(FileAccess.get_sha256(path) == draft_hash, "opening the saved draft does not write it again")
		await capture("third-stamp-resumed")
	else:
		game.go("title", false, 0, false)
		var resume := game.hud.get_node("TitleThirdContinue") as Button
		var safe_area := Game.FULL.grow_individual(-game.safe_l, -game.safe_t, -game.safe_r, -game.safe_b)
		var minimum := resume.get_combined_minimum_size()
		expect(safe_area.encloses(resume.get_global_rect()) and minimum.x <= 198.0 and minimum.y <= 52.0,
			"the title destination fits inside the touch target and safe area")
		if not capture_dir.is_empty():
			await create_timer(0.46).timeout
		await capture("third-title-resume-draft")
		tap(resume)
		await SceneWait.after_preparation(game)
		if not expect(resume.text == "3편 이어하기\n옛 소인실 · 첫 편지" and game.modal.name == &"ThirdFirstLetter",
			"title resume opens the draft without marking it sent"):
			if not await _open_stamp_room():
				return
	tap(game.modal.get_node("ThirdStampSend"))
	await SceneWait.after_preparation(game)
	var record := Third.progress(path)
	expect(record.letter_sent and record.envelope_traced and record.mission_cleared
		and record.watch_order == (Third.EVACUATE if evacuation else Third.HOLD_BELL),
		"stamping the warning completes part three without losing its branch history")
	if not expect(game.modal.name == &"ThirdLetterDispatched"
		and game.modal.get_node("StampImpressionArt").texture.resource_path == Third.STAMP_IMPRESSION, "the dispatch shows Dan-a stamping the first letter"):
		return
	if evacuation:
		await capture("third-stamp-dispatch")
	tap(game.modal.get_node("ThirdDispatchContinue"))
	await SceneWait.after_preparation(game)
	if not expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdEpilogue"
		and game.modal.get_node("OpeningLetterArt").texture.resource_path.ends_with("third_departure_epilogue.webp"),
		"the letter opens the commissioned epilogue"):
		return
	var outcome := game.story_copy.text
	expect(outcome.contains("밧줄" if evacuation else "온휘의 신호"), "the ending recalls the chosen mission")
	if evacuation:
		await capture("third-story-finale")
	var sent := FileAccess.get_sha256(path)
	expect(Third.save_first_letter(path) == OK and FileAccess.get_sha256(path) == sent,
		"the warning cannot be resent or rewrite the completed save")
	for line in 3:
		tap(game.story_next)
	await SceneWait.after_preparation(game)
	# Rebuild the ordinary title route before using its ending link.
	await _open_part_two_record()
	var entry := game.modal.get_node("ThirdPrologueEntry") as Button
	expect(entry.text == "3편 엔딩 다시 보기", "the standard title route exposes the completed ending")
	tap(entry)
	await SceneWait.after_preparation(game)
	expect(game.modal.name == &"ThirdEpilogue" and game.story_copy.text == outcome
		and FileAccess.get_sha256(path) == sent, "replaying the ending opens the same branch without modifying the save")
	game.go("title", false, 0, false)
	var shortcut := game.hud.get_node("TitleThirdContinue") as Button
	expect(shortcut.text == "3편 엔딩 다시 보기", "the title changes its shortcut to the ending after completion")
	if evacuation:
		if not capture_dir.is_empty():
			await create_timer(0.46).timeout
		await capture("third-title-ending")
	tap(shortcut)
	await SceneWait.after_preparation(game)
	expect(game.stage == "title" and game.modal.name == &"ThirdEpilogue" and game.story_copy.text == outcome,
		"one title tap opens the saved ending for the chosen branch")
	for line in 3:
		tap(game.story_next)
	expect(game.stage == "title" and not is_instance_valid(game.modal) and shortcut.has_focus()
		and FileAccess.get_sha256(path) == sent, "the ending returns directly to the title without writing progress")
	if evacuation:
		tap(shortcut)
	else:
		await _open_part_two_record()
		tap(game.modal.get_node("ThirdPrologueEntry"))
	await SceneWait.after_preparation(game)
	await _play_third_practice(evacuation, sent)
	if evacuation:
		await _check_title_third_practice(sent)

func _check_title_third_practice(save_hash: String) -> void:
	game.go("title", false, 0, false)
	var shortcut := game.hud.get_node_or_null("TitleThirdPractice") as Button
	if not expect(shortcut != null and shortcut.visible, "after completion the title offers direct mission practice"):
		return
	var ending := game.hud.get_node("TitleThirdContinue") as Button
	expect(not shortcut.get_global_rect().intersects(ending.get_global_rect()), "the title practice and ending buttons do not overlap")
	var saved_equipment: Dictionary = Game.Checkpoint.progress(game.save_path).equipment
	var saved_gold: int = saved_equipment.get("gold", 0)
	game.equipment_state.gold = saved_gold + 99
	tap(shortcut)
	await SceneWait.after_preparation(game)
	if not expect(game.modal.name == &"ThirdTitlePractice", "the title opens a mission chooser without entering the epilogue"):
		return
	expect(game.equipment_state.get("gold", 0) == saved_gold, "the direct title path loads the active save equipment state")
	await capture("third-title-practice-menu")
	tap(game.modal.get_node("ThirdTitleMission2"))
	await SceneWait.after_preparation(game)
	if not expect(game.modal.name == &"ThirdPracticeVariant", "the third mission offers a condition chooser"):
		return
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	await SceneWait.after_preparation(game)
	var selected_mission := game.modal.get_node_or_null("ThirdTitleMission2") as Button
	expect(selected_mission != null and selected_mission.has_focus(), "Escape from a condition chooser restores the selected mission")
	if selected_mission == null:
		tap(game.modal.get_node("ThirdPracticeVariantOptionBack"))
		await SceneWait.after_preparation(game)
	escape.pressed = false
	root.push_input(escape, true)
	escape.pressed = true
	root.push_input(escape, true)
	expect(game.modal == null and shortcut.has_focus(), "Escape from the mission chooser restores the title shortcut")
	escape.pressed = false
	root.push_input(escape, true)
	if game.modal != null:
		tap(game.modal.get_node("ThirdTitleMissionBack"))
	tap(shortcut)
	await SceneWait.after_preparation(game)
	tap(game.modal.get_node("ThirdTitleMission1"))
	await SceneWait.after_preparation(game)
	if not expect(game._in_third_practice() and game.arena.bell != null, "the title chooser opens the bell battle"):
		return
	var battle := game.arena
	battle.set_process(false)
	_tick_until(battle, func() -> bool: return battle.bell.charge_left > 0.0)
	battle._step_bell(battle.bell.charge_left + 0.01)
	expect(battle.third_warning_releases == 1 and battle.third_warning_interruptions == 0,
		"a third bell that rings is counted as a release")
	escape.pressed = true
	root.push_input(escape, true)
	if expect(is_instance_valid(game.modal) and game.modal.name == &"PauseMenu" and not battle.is_processing(),
			"the first Escape pauses the current battle"):
		var pause_menu := game.modal
		escape.echo = true
		root.push_input(escape, true)
		expect(game.modal == pause_menu and not battle.is_processing(), "holding Escape leaves the battle paused")
		escape.echo = false
		escape.pressed = false
		root.push_input(escape, true)
		escape.pressed = true
		root.push_input(escape, true)
		expect(game.modal == null and game.arena == battle and battle.is_processing(),
			"a second Escape resumes the same battle")
		if game.modal == pause_menu:
			game._resume()
	escape.pressed = false
	root.push_input(escape, true)
	battle.set_process(false)
	tap(game.battle_pause_button)
	expect(not game.modal.has_node("ThirdPauseChangeCondition"), "a fixed-condition bell practice does not offer a condition change")
	tap(game.modal.get_node("SecondaryAction"))
	tap(_modal_button("임무 선택"))
	await SceneWait.after_preparation(game)
	if not expect(game.stage == "title" and game.modal.name == &"ThirdTitlePractice",
		"leaving from pause returns to the title mission chooser"):
		return
	expect((game.modal.get_node("ThirdTitleMission1") as Button).has_focus(), "leaving practice from pause restores the active mission")
	tap(game.modal.get_node("ThirdTitleMission0"))
	await SceneWait.after_preparation(game)
	if not expect(game._in_third_practice() and game.arena.is_third_evacuation, "the title chooser opens the wagon mission"):
		return
	battle = game.arena
	battle.set_process(false)
	tap(game.escort_button)
	_fight_to_result(battle)
	await create_timer(0.88).timeout
	if not expect(battle.won and game.modal.name == &"ThirdPracticeResult", "the title practice can reach victory"):
		return
	expect(game.modal.get_node("DialogBody").text.contains("수레 체력 %d/%d · 도달률 100%%" %
		[battle.escort.hp, Game.EscortWagon.MAX_HP]), "the convoy result reports surviving wagon health and progress")
	var convoy_record := game.modal.get_node_or_null("ThirdPracticeBestTime") as Label
	var wagon_hp: int = battle.escort.hp
	var goal_copy := "전술 목표 달성" if wagon_hp * 4 >= Game.EscortWagon.MAX_HP * 3 else "전술 목표 미달성"
	expect(convoy_record != null and convoy_record.text.ends_with(goal_copy),
		"the convoy result grades the wagon health alongside the clear time")
	if roundi(battle.clock * 10.0) == game.third_practice_best.get(Third.EVACUATE + "/", 0):
		expect(convoy_record != null and not convoy_record.text.begins_with("이번 "),
			"the result displays equal clear and record times only once")
	battle.escort.hp = 172
	expect(not game._third_practice_goal_met(Third.EVACUATE, true), "172 HP falls below the convoy goal")
	battle.escort.hp = 173
	expect(game._third_practice_goal_met(Third.EVACUATE, true), "173 HP meets the convoy goal")
	battle.escort.hp = wagon_hp
	var refuge := battle._route_badge_rect()
	expect(not refuge.intersects(battle._wagon_badge()) and not Game.Arena._plate_overlaps(refuge, battle.hud_obstacles),
		"the refuge and wagon labels stay readable at the actual arrival")
	var lower_control := Rect2(990.0, 480.0, 117, 48)
	battle.hud_obstacles.append(lower_control)
	var lifted := battle._route_badge_rect()
	expect(not lifted.intersects(lower_control) and not lifted.intersects(battle._wagon_badge()),
		"the destination label can move above the wagon when a lower control leaves no space")
	battle.hud_obstacles.pop_back()
	var convoy_previous := game.modal.get_node_or_null("ThirdPracticePrevious") as Label
	expect(convoy_previous != null and not convoy_previous.get_global_rect().intersects(
		_modal_button("다시 체험").get_global_rect()), "the prior convoy result fits above the victory controls")
	await capture("third-practice-convoy-summary")
	tap(_modal_button("임무 선택"))
	await SceneWait.after_preparation(game)
	if not expect(game.modal.name == &"ThirdTitlePractice", "the practice result also returns to mission selection"):
		return
	var bridge := game.modal.get_node_or_null("ThirdTitleMission2") as Button
	var control := game.modal.get_node_or_null("ThirdTitleMission3") as Button
	if expect(bridge != null and control != null, "the title chooser offers the earlier bridge and control-post battles"):
		var progress := game.modal.get_node_or_null("ThirdTitleMissionBest2") as Label
		expect(progress != null and progress.text == "조건 클리어 0/2" and bridge.accessibility_description.contains(progress.text),
			"an unplayed bridge shows zero cleared conditions in the list")
		var checkpoint := Third.progress(game._third_save_path())
		var earlier := [Third.BRIDGE, Third.CONTROL_POST]
		for index in earlier.size():
			var entry := game.modal.get_node("ThirdTitleMission%d" % (index + 2)) as Button
			tap(entry)
			await SceneWait.after_preparation(game)
			if not expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdPracticeVariant" and game.stage == "title",
				"earlier encounters offer both conditions before launching"):
				return
			var saved := game.modal.get_node("ThirdPracticeVariantOption0") as Button
			var other := game.modal.get_node("ThirdPracticeVariantOption1") as Button
			expect(saved.text.ends_with("· 본편") and not other.text.ends_with("· 본편"),
				"the condition chooser identifies the saved story choice")
			expect(not game.modal.has_node("ThirdPracticeVariantOptionBest0") and not game.modal.has_node("ThirdPracticeVariantOptionBest1"),
				"conditions without a clear do not show a record label")
			if index == 0:
				await capture("third-practice-bridge-variants")
			else:
				await capture("third-practice-control-variants")
			tap(other)
			await SceneWait.after_preparation(game)
			if not expect(game._in_third_practice() and game.stage == earlier[index]
				and (game.third_bridge_route != checkpoint.route if index == 0 else game.third_control_repair != checkpoint.repair),
				"practice can use a different condition from the saved story"):
				return
			battle = game.arena
			battle.set_process(false)
			if index == 0:
				tap(game.battle_pause_button)
				var paused := game.modal
				var switch := paused.get_node_or_null("ThirdPauseChangeCondition") as Button
				if not expect(switch != null, "bridge practice can change condition while paused"):
					return
				expect(not switch.get_global_rect().intersects(paused.get_node("BattleRestartButton").get_global_rect()),
					"the condition change has a separate touch target")
				await capture("third-practice-pause-condition")
				tap(switch)
				game.modal.get_meta(&"system_back").call()
				expect(game.modal == paused and switch.has_focus() and game.arena == battle,
					"canceling condition change preserves the same paused battle")
				tap(switch)
				tap(_modal_button("조건 선택"))
				await SceneWait.after_preparation(game)
				if not expect(game.stage == "title" and game.modal.name == &"ThirdPracticeVariant"
					and game.modal.get_node("ThirdPracticeVariantOption1").text.ends_with("· 방금 플레이"),
					"confirming the change returns straight to the prior battle's two conditions"):
					return
				tap(game.modal.get_node("ThirdPracticeVariantOption1"))
				await SceneWait.after_preparation(game)
				battle = game.arena
				battle.set_process(false)
			if index == 0:
				expect(battle.heroes[1].at == Third.ROUTES[game.third_bridge_route][2][1],
					"the bridge practice uses the selected alternate deployment")
			else:
				var flank := game.third_control_repair == Third.FOOTWAY
				var formation := Third.FLANK_START if flank else Third.CONTROL_START
				expect(battle.heroes[1].at == formation[1] and battle.foes[0].attack_wait ==
					(Third.CONTROL_ALERT_DELAY if flank else Third.CUT_ROPE_ALERT_DELAY),
					"the control-post practice uses the selected formation and alarm timing")
			_fight_to_result(battle)
			await create_timer(0.88).timeout
			if not expect(battle.won and game.modal.name == &"ThirdPracticeResult",
				"replaying the earlier battle finishes in practice mode"):
				return
			var result: String = game.modal.get_node("DialogBody").text
			var variant := game.third_bridge_route if index == 0 else game.third_control_repair
			var record_key: String = earlier[index] + "/" + variant
			var time := roundi(battle.clock * 10.0)
			var best_label := game.modal.get_node_or_null("ThirdPracticeBestTime") as Label
			var goal_met := not battle.first_bridge_bell_rang if index == 0 else (
				battle.third_warning_interruptions > 0 and battle.third_warning_releases == 0)
			expect(best_label != null and best_label.text.contains(Game.ChapterReplay.format_time(time))
				and best_label.text.ends_with("전술 목표 달성" if goal_met else "전술 목표 미달성"),
				"practice victory shows the condition's fastest clear and evaluates its tactical goal")
			var metric := "망루 사수 합류" if battle.first_bridge_bell_rang else "망루 사수 미합류"
			if index == 1:
				metric = "봉쇄 경보 중단"
			expect(result.contains(metric) and result.contains("연습 조건"), "the result shows the objective and selected condition")
			expect(not game.modal.has_node("ThirdPracticePrevious"), "the first attempt in a condition has no previous result")
			var remaining_name := "돌계단" if index == 0 else str(Third.REPAIRS[checkpoint.repair][0])
			var next_condition := _modal_button(remaining_name + " 도전")
			expect(next_condition != null, "the first victory offers the remaining condition by name")
			if next_condition != null:
				var bounds := next_condition.get_global_rect()
				expect(bounds.size.y >= 48 and not bounds.intersects(_modal_button("임무 선택").get_global_rect())
					and not bounds.intersects(_modal_button("다시 체험").get_global_rect()),
					"the remaining condition has a separate touch target on both maps")
			if index == 1:
				var selected := game.third_control_repair
				var previous_metric := result.get_slice("\n", 1)
				tap(_modal_button("다시 체험"))
				await SceneWait.after_preparation(game)
				expect(game._in_third_practice() and game.third_control_repair == selected,
					"retry keeps the selected alternate repair")
				battle = game.arena
				battle.set_process(false)
				battle._finish(false)
				await create_timer(0.88).timeout
				expect(game.modal.has_node("BattleHelpButton"), "changing conditions is available alongside defeat help")
				expect(game.modal.get_node("DialogBody").text.contains("봉쇄 경보 중단 0회 · 발동 0회"),
					"a new attempt starts with fresh alarm counts even on defeat")
				var kept_best := game.modal.get_node_or_null("ThirdPracticeBestTime") as Label
				expect(kept_best != null and kept_best.text.contains(Game.ChapterReplay.format_time(time))
					and kept_best.text.ends_with("전술 목표 미달성"), "defeat preserves the victory record and misses the goal")
				var settings := ConfigFile.new()
				expect(settings.load(game.settings_path) == OK
					and settings.get_value("third_practice_best", record_key, 0) == time,
					"the deferred settings write stores the best under its exact condition")
				var previous := game.modal.get_node_or_null("ThirdPracticePrevious") as Label
				expect(previous != null and previous.text == "직전 승리 · " + previous_metric,
					"a repeat presents the previous result from exactly the same condition")
				if previous != null:
					expect(not previous.get_global_rect().intersects(_modal_button("다시 체험").get_global_rect()),
						"the previous result stays above the retry control")
					await capture("third-practice-previous-result")
			var change := _modal_button("조건 바꾸기") if index == 1 else next_condition
			if not expect(change != null, "the result gives a way to try the other condition"):
				return
			expect(not change.get_global_rect().intersects(_modal_button("다시 체험").get_global_rect())
				and not change.get_global_rect().intersects(_modal_button("임무 선택").get_global_rect()),
				"the result actions keep separate touch areas")
			await capture("third-practice-change-condition-defeat" if index == 1 else "third-practice-next-condition")
			tap(change)
			await SceneWait.after_preparation(game)
			if index == 1:
				if not expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdPracticeVariant"
					and game.stage == "title", "changing conditions bypasses the mission list"):
					return
				var last := game.modal.get_node("ThirdPracticeVariantOption1") as Button
				var next := game.modal.get_node("ThirdPracticeVariantOption0") as Button
				expect(last.text.ends_with("· 방금 플레이") and next.has_focus(),
					"after the alternate condition the chooser marks it and focuses the story condition")
				tap(game.modal.get_node("ThirdPracticeVariantOptionBack"))
				await SceneWait.after_preparation(game)
				entry = game.modal.get_node("ThirdTitleMission3") as Button
				progress = game.modal.get_node_or_null("ThirdTitleMissionBest3") as Label
				expect(progress != null and progress.text == "조건 클리어 1/2 · %s 남음" % remaining_name,
					"winning one repair route shows one clear and names the remaining repair")
				await capture("third-title-practice-partial-progress")
				tap(entry)
				await SceneWait.after_preparation(game)
				tap(game.modal.get_node("ThirdPracticeVariantOption0"))
				await SceneWait.after_preparation(game)
			expect(game._in_third_practice() and game.stage == earlier[index]
				and (game.third_bridge_route == checkpoint.route if index == 0 else game.third_control_repair == checkpoint.repair),
				"one tap after victory starts the remaining bridge route" if index == 0 else
					"condition selection starts the remaining control-post repair")
			battle = game.arena
			battle.set_process(false)
			_fight_to_result(battle)
			await create_timer(0.88).timeout
			expect(not game.modal.has_node("ThirdPracticePrevious"), "switching conditions does not show the other condition's result")
			tap(_modal_button("조건 바꾸기") if index == 0 else _modal_button("임무 선택"))
			await SceneWait.after_preparation(game)
			if index == 0:
				var former := game.modal.get_node("ThirdPracticeVariantOption0") as Button
				var other_condition := game.modal.get_node("ThirdPracticeVariantOption1") as Button
				expect(former.text.ends_with("· 본편 · 방금 플레이") and other_condition.has_focus(),
					"after the story condition the alternate condition gets focus without starting")
				await capture("third-practice-last-condition")
				tap(game.modal.get_node("ThirdPracticeVariantOptionBack"))
				await SceneWait.after_preparation(game)
			if not expect(game.modal.name == &"ThirdTitlePractice", "the earlier battle returns to the same chooser"):
				return
	tap(game.modal.get_node("ThirdTitleMissionBack"))
	var restored := game.hud.get_node("TitleThirdPractice") as Button
	expect(game.stage == "title" and not is_instance_valid(game.modal) and restored.has_focus()
		and FileAccess.get_sha256(game._third_save_path()) == save_hash,
		"closing the chooser restores title focus and keeps the ending save byte for byte")
	var records: Variant = game.get("third_practice_best")
	if records is Dictionary:
		await create_timer(0.42).timeout
		var before_reload: Dictionary = records.duplicate()
		records.clear()
		game._load_settings()
		expect(before_reload.size() == 6 and records == before_reload,
			"loading settings restores all six distinct practice records")
		tap(restored)
		await SceneWait.after_preparation(game)
		var convoy := game.modal.get_node_or_null("ThirdTitleMissionBest0") as Label
		var bell_record := game.modal.get_node_or_null("ThirdTitleMissionBest1") as Label
		expect(convoy != null and bell_record != null
			and convoy.text.ends_with(Game.ChapterReplay.format_time(records[Third.EVACUATE + "/"]))
			and bell_record.text.ends_with(Game.ChapterReplay.format_time(records[Third.HOLD_BELL + "/"])),
			"the mission list shows the two loaded direct-entry records")
		for index in [2, 3]:
			var entry := game.modal.get_node("ThirdTitleMission%d" % index) as Button
			var progress := game.modal.get_node_or_null("ThirdTitleMissionBest%d" % index) as Label
			expect(progress != null and progress.text == "조건 클리어 2/2" and entry.accessibility_description.contains(progress.text)
				and not progress.get_global_rect().intersects(entry.get_global_rect()),
				"the mission list restores full clear progress beside a readable touch target")
		await capture("third-title-practice-records")
		tap(game.modal.get_node("ThirdTitleMission3"))
		await SceneWait.after_preparation(game)
		var checkpoint := Third.progress(game._third_save_path())
		var alternate := Third.BELL_ROPE if checkpoint.repair == Third.FOOTWAY else Third.FOOTWAY
		for index in 2:
			var condition: String = checkpoint.repair if index == 0 else alternate
			var card := game.modal.get_node("ThirdPracticeVariantOption%d" % index) as Button
			var label := game.modal.get_node_or_null("ThirdPracticeVariantOptionBest%d" % index) as Label
			var expected := "최단 클리어 " + Game.ChapterReplay.format_time(records[Third.CONTROL_POST + "/" + condition])
			expect(label != null and label.text == expected and card.accessibility_description.contains(expected)
				and not label.get_global_rect().intersects(card.get_global_rect()),
				"each selectable condition shows its own loaded record and readable touch target")
		await capture("third-practice-condition-records")
		tap(game.modal.get_node("ThirdPracticeVariantOptionBack"))
		await SceneWait.after_preparation(game)
		tap(game.modal.get_node("ThirdTitleMissionBack"))

func _play_third_practice(played_evacuation: bool, save_hash: String) -> void:
	tap(game.story_next)
	var ending_line := game.story_copy.text
	var inverse_copy := "종루 전투 체험" if played_evacuation else "피난 수레 호위 체험"
	var button := game.modal.get_node("ThirdPracticeEntry") as Button
	expect(button.text == inverse_copy, "the ending still offers the skipped mission directly")
	if played_evacuation:
		await capture("third-practice-entry")
	tap(button)
	await SceneWait.after_preparation(game)
	if not expect(game._in_third_practice() and is_instance_valid(game.arena)
			and game.arena.is_third_evacuation != played_evacuation, "the shortcut opens the full alternate mission"):
		return
	var battle := game.arena
	battle.set_process(false)
	if played_evacuation:
		await _check_third_help(Third.BELL_TITLE, ["집중 공격", "안전 지대로"])
	if not played_evacuation:
		tap(game.battle_pause_button)
		var status := game.modal.get_node("PauseCheckpoint") as Label
		expect(status.text == "3편 임무 체험 · 저장된 결말 유지", "pause identifies the alternate mission as practice")
		tap(game.modal.get_node("SecondaryAction"))
		game.modal.get_meta(&"system_back").call()
		expect(game.modal.name == &"PauseMenu" and game._in_third_practice(), "canceling exit stays in the practice pause")
		tap(game.modal.get_node("SecondaryAction"))
		tap(_modal_button("엔딩으로"))
		await SceneWait.after_preparation(game)
		expect(game.modal.name == &"ThirdEpilogue" and game.story_copy.text == ending_line,
			"leaving from pause resumes the saved ending at the same line")
		tap(game.modal.get_node("ThirdPracticeEntry"))
		await SceneWait.after_preparation(game)
		battle = game.arena
		battle.set_process(false)
		battle.escort.hp = 0
		battle.step(1.0 / 60.0)
		await create_timer(0.88).timeout
		if not expect(game.modal.name == &"ThirdPracticeResult", "the failed alternate mission offers practice results"):
			return
		var defeat := game.modal
		var defeat_help := defeat.get_node_or_null("BattleHelpButton") as Button
		if expect(defeat_help != null, "the defeat provides an immediate explanation before retrying"):
			tap(defeat_help)
			_expect_third_help(Third.EVACUATION_TITLE, ["호위 시작", "피난처"])
			tap(game.modal.get_node("BattleHelp/Back"))
			expect(game.modal == defeat and defeat_help.has_focus(), "closing help restores the defeat and its focused control")
		tap(_modal_button("다시 체험"))
		await SceneWait.after_preparation(game)
		expect(game.arena != battle and game._in_third_practice() and game.arena.escort.hp > 0,
			"retry rebuilds the same alternate mission with a fresh wagon")
		battle = game.arena
		battle.set_process(false)
		tap(game.escort_button)
	_fight_to_result(battle)
	expect(battle.resolved and battle.won, "the alternate mission is playable through victory")
	await create_timer(0.88).timeout
	if not expect(game.modal.name == &"ThirdPracticeResult", "victory shows a practice result instead of advancing the story"):
		return
	var result: String = game.modal.get_node("DialogBody").text
	expect(result.contains("셋째 종 중단" if played_evacuation else "수레 체력"),
		"the alternate mission result shows tactical feedback for its actual objective")
	if played_evacuation:
		var bell_record := game.modal.get_node_or_null("ThirdPracticeBestTime") as Label
		var bell_goal := battle.third_warning_interruptions > 0 and battle.third_warning_releases == 0
		expect(bell_record != null and bell_record.text.ends_with(
			"전술 목표 달성" if bell_goal else "전술 목표 미달성"), "the alternate bell victory grades interruptions and releases")
		await capture("third-practice-result")
	tap(_modal_button("엔딩으로"))
	await SceneWait.after_preparation(game)
	var expected_stage := "title" if played_evacuation else Game.SequelPrologue.BRIDGE_RECALL
	expect(game.stage == expected_stage and game.modal.name == &"ThirdEpilogue" and game.story_copy.text == ending_line
		and not game._in_third_practice(), "return from practice restores the precise point in the original epilogue")
	expect(FileAccess.get_sha256(game._third_save_path()) == save_hash,
		"both directions of mission practice preserve the completed branch byte for byte")
	var replay := game.modal.get_node_or_null("ThirdPracticeReplay") as Button
	if not expect(replay != null, "the ending also offers another run of the original mission"):
		return
	var alt := game.modal.get_node("ThirdPracticeEntry") as Button
	var safe := Game.FULL.grow_individual(-game.safe_l, -game.safe_t, -game.safe_r, -game.safe_b)
	expect(replay.text == ("피난 수레 다시 하기" if played_evacuation else "종루 전투 다시 하기")
		and safe.encloses(replay.get_global_rect()) and not replay.get_global_rect().intersects(alt.get_global_rect()),
		"both mission buttons fit in the ending and label their distinct destinations")
	if played_evacuation:
		await capture("third-practice-both-missions")
	tap(replay)
	await SceneWait.after_preparation(game)
	if not expect(game._in_third_practice() and is_instance_valid(game.arena) and game.arena.is_third_evacuation == played_evacuation,
		"the additional shortcut opens the original mission in practice mode"):
		return
	battle = game.arena
	battle.set_process(false)
	if played_evacuation:
		tap(game.escort_button)
	_fight_to_result(battle)
	expect(battle.won, "the original mission can be won again in practice")
	await create_timer(0.88).timeout
	if not expect(game.modal.name == &"ThirdPracticeResult", "replaying the original mission returns a practice result"):
		return
	if played_evacuation:
		tap(_modal_button("다시 체험"))
		await SceneWait.after_preparation(game)
		expect(game._in_third_practice() and game.arena.is_third_evacuation and game.arena.escort.hp == Game.EscortWagon.MAX_HP,
			"retry reopens the original mission with a fresh wagon")
		game._leave_third_practice()
	else:
		tap(_modal_button("엔딩으로"))
	await SceneWait.after_preparation(game)
	expect(game.stage == expected_stage and game.modal.name == &"ThirdEpilogue" and game.story_copy.text == ending_line
		and FileAccess.get_sha256(game._third_save_path()) == save_hash,
		"the original mission replay also returns to the same line and preserves the save")

func _modal_button(caption: String) -> Button:
	for child in game.modal.get_children():
		if child is Button and child.text == caption:
			return child
	return null

func _check_third_help(title: String, keywords: Array[String], from_pause := false, screenshot := "") -> void:
	var battle := game.arena
	var shortcut := game.battle_help_button
	if not expect(is_instance_valid(shortcut) and not shortcut.get_global_rect().intersects(game.battle_speed_button.get_global_rect())
		and not shortcut.get_global_rect().intersects(game.battle_pause_button.get_global_rect()), "the third-part help fits beside speed and pause"):
		return
	battle.set_process(true)
	var time_before := battle.clock
	if from_pause:
		tap(game.battle_pause_button)
		shortcut = game.modal.get_node("BattleHelpButton") as Button
	var previous := game.modal
	tap(shortcut)
	if not _expect_third_help(title, keywords):
		battle.set_process(false)
		return
	var back := game.modal.get_node("BattleHelp/Back") as Button
	expect(not battle.is_processing() and back.has_focus(), "opening help pauses the fight and focuses its close action")
	if not screenshot.is_empty():
		await capture(screenshot)
	expect(battle.clock == time_before, "reviewing help leaves the battle clock unchanged")
	tap(back)
	if from_pause:
		expect(game.modal == previous and not battle.is_processing() and shortcut.has_focus(), "closing help preserves the previous pause")
		tap(game.modal.get_node("ResumeAction"))
	else:
		expect(not is_instance_valid(game.modal) and battle.is_processing() and shortcut.has_focus(), "closing direct help resumes the same battle")
	battle.set_process(false)

func _expect_third_help(title: String, keywords: Array[String]) -> bool:
	var panel := game.modal.get_node_or_null("BattleHelp") if is_instance_valid(game.modal) else null
	if not expect(panel != null, "the battle help opens on the first touch"):
		return false
	var tactics: String = panel.get_node("Tactics").text
	expect(panel.get_node("Encounter").text == title and tactics.contains(keywords[0]) and tactics.contains(keywords[1]),
		"the help matches the current mission: " + title)
	return true

func _open_stamp_room() -> bool:
	if not expect(game.modal.name == &"ThirdEnvelopeRecord", "the stamp room is reached from the envelope receipt"):
		return false
	for line in 3:
		tap(game.story_next)
	await SceneWait.after_preparation(game)
	if not expect(game.modal.name == &"ThirdStampMeeting"
		and game.modal.get_node("OpeningLetterArt").texture.resource_path.ends_with("third_stamp_room.webp"),
		"the meeting uses the commissioned stamp room background"):
		return false
	tap(game.story_next)
	expect(game.story_title.text == Third.FUTURE_KEEPER and game.story_copy.text.contains("첫 편지를 쓴 건 저")
		and game.story_photo.texture.resource_path.ends_with("dana.webp"), "the future Dan-a identifies herself as the first sender")
	for line in 3:
		tap(game.story_next)
	if not expect(game.modal.name == &"ThirdFirstLetter"
		and game.modal.get_node("FirstWarningText").text == Third.FIRST_WARNING, "the player can review the original warning before sending"):
		return false
	var safe_area := Game.FULL.grow_individual(-game.safe_l, -game.safe_t, -game.safe_r, -game.safe_b)
	for name: String in ["ThirdStampSend", "ThirdStampBack"]:
		expect(safe_area.encloses(game.modal.get_node(name).get_global_rect()), "safe first-letter button " + name)
	return true

func _open_return_room() -> bool:
	if not expect(game.modal.name == &"ThirdMissionResult", "the return room opens from the mission result"):
		return false
	tap(game.story_next)
	tap(game.story_next)
	await SceneWait.after_preparation(game)
	return expect(game.modal.name == &"ThirdReturnInvestigation"
		and (game.modal.get_node("ReturnEvidenceArt") as TextureRect).texture.resource_path.ends_with("third_return_room.webp"),
		"the investigation loads its own return-room artwork")

func _open_watch_room(repair: String, captures: bool) -> bool:
	if not expect(game.modal.name == &"ThirdControlRecord", "the watch room is reached from the control log"):
		return false
	for line in 3:
		tap(game.story_next)
	await SceneWait.after_preparation(game)
	if not expect(game.modal.name == &"ThirdWatchMeeting"
			and game.modal.get_node("OpeningLetterArt").texture.resource_path.ends_with("third_watch_room.webp")
			and game.story_photo.texture.resource_path.ends_with("onhwi.webp"), "Onhwi appears in the new watch room with his own portrait"):
		return false
	if captures:
		await capture("third-watch-onhwi")
	tap(game.story_next)
	expect(game.story_copy.text == Third.WATCH_EVIDENCE[repair][0][1], "Leon presents the clue obtained from the saved repair")
	tap(game.story_next)
	expect(game.story_copy.text == Third.WATCH_EVIDENCE[repair][1][1], "Onhwi answers the presented evidence")
	tap(game.story_next)
	tap(game.story_next)
	if not expect(game.modal.name == &"ThirdWatchOrders", "the player can set the next priority"):
		return false
	var safe_area := Game.FULL.grow_individual(-game.safe_l, -game.safe_t, -game.safe_r, -game.safe_b)
	for name: String in ["ThirdWatchOrder0", "ThirdWatchOrder1", "ThirdWatchOrderBack"]:
		var button := game.modal.get_node(name) as Button
		expect(not button.disabled and safe_area.encloses(button.get_global_rect()), "available watch-room button " + name)
	return true

func _open_repair() -> bool:
	if not expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdBridgeAftermath",
			"the repair yard is reached from the bridge recap"):
		return false
	for line in 3:
		tap(game.story_next)
	await SceneWait.after_preparation(game)
	if not expect(is_instance_valid(game.modal) and game.modal.name == &"ThirdRepairMeeting"
			and game.modal.get_node("OpeningLetterArt").texture.resource_path.ends_with("third_repair_yard.webp"),
			"the meeting loads the commissioned repair yard backdrop"):
		return false
	tap(game.story_next)
	expect(game.story_title.text == Third.MARU and game.story_photo.texture != null
		and game.story_photo.texture.resource_path.ends_with("maru.webp"), "Maru appears with the dedicated portrait")
	await capture("third-repair-maru")
	for line in 3:
		tap(game.story_next)
	if not expect(game.modal.name == &"ThirdRepairChoices", "Maru hands the repair decision to the player"):
		return false
	var safe_area := Game.FULL.grow_individual(-game.safe_l, -game.safe_t, -game.safe_r, -game.safe_b)
	for name: String in ["ThirdRepairOption0", "ThirdRepairOption1", "ThirdRepairOptionBack"]:
		expect(safe_area.encloses(game.modal.get_node(name).get_global_rect()), "safe repair-screen button " + name)
	return true

func _check_escort_return(battle: Game.Arena) -> void:
	var shortcut := game.escort_target_button
	expect(not shortcut.visible, "the escort shortcut stays hidden while the route is clear")
	_tick_until(battle, func() -> bool: return battle.escort.motion == Game.Arena.EscortWagon.Motion.THREATENED)
	var foe := battle.nearest_escort_blocker()
	game._refresh_battle()
	if not expect(foe != null and shortcut.visible and battle.is_escort_blocker(foe)
		and battle.escort.motion == Game.Arena.EscortWagon.Motion.THREATENED,
		"an enemy stopping the wagon opens the escort shortcut"):
		return
	var closer := battle.foes[1] if battle.foes[0] == foe else battle.foes[0]
	var closer_position := closer.at
	closer.at = battle.escort.at
	expect(battle.nearest_escort_blocker() == closer, "among multiple blockers the shortcut chooses the closest to the wagon")
	closer.at = closer_position
	var old_warning := closer.warning
	var old_warning_at := closer.warning_at
	var old_radius := closer.warning_radius
	var ina := battle.heroes_by_id["ina"] as Game.Unit
	var old_cooldown := ina.cooldowns[0]
	ina.cooldowns[0] = 2.0
	closer.warning = 1.25
	closer.warning_at = battle.escort.at
	closer.warning_radius = 96.0
	game._refresh_battle()
	expect(battle.incoming_wagon_attack() == closer and battle.nearest_escort_blocker() == foe
		and shortcut.text == "수레 공격자 지정" and game.objective.text.contains("수레 피격까지"),
		"the lower shortcut prioritizes an incoming hit over a nearer road blocker")
	await capture("third-escort-attack-priority")
	var attack_button_center := shortcut.get_global_rect().get_center()
	screen_touch(attack_button_center, true)
	closer.warning = 0.0
	game._refresh_battle()
	screen_touch(attack_button_center, false)
	expect(battle.order_target == null, "a warning that ends while pressing the shortcut cannot retarget the touch")
	closer.warning = 1.25
	game._refresh_battle()
	tap(shortcut)
	expect(battle.order_target == closer and battle.escort_resume_after_attack,
		"one tap targets the wagon attacker and queues return to escort")
	battle.follow_wagon()
	closer.warning = old_warning
	closer.warning_at = old_warning_at
	closer.warning_radius = old_radius
	ina.cooldowns[0] = old_cooldown
	game._refresh_battle()
	expect(shortcut.text == "길을 막는 적 지정" and shortcut.visible,
		"the road-blocker action returns after the wagon warning clears")
	expect(not shortcut.get_global_rect().intersects(game.aim_picker.get_global_rect())
		and not shortcut.get_global_rect().intersects(game.escort_button.get_global_rect()),
		"the escort target fits beside the existing commands")
	tap(game.aim_picker)
	game._refresh_battle()
	expect(not shortcut.visible, "manual aiming keeps priority over blocker selection")
	tap(game.aim_picker)
	game._refresh_battle()
	var point := shortcut.get_global_rect().get_center()
	var previous_hp := foe.hp
	screen_touch(point, true)
	foe.hp = 0
	game._refresh_battle()
	screen_touch(point, false)
	expect(battle.order_target == null and battle.escort_follow, "a disappearing blocker cannot redirect an in-progress touch")
	foe.hp = previous_hp
	game._refresh_battle()
	await capture("third-escort-target")
	tap(shortcut)
	expect(battle.order_target == foe and battle.escort_resume_after_attack and not battle.escort_follow,
		"one touch selects the road blocker and queues an escort return")
	game._refresh_battle()
	expect(not shortcut.visible, "the same blocker no longer needs another selection")
	expect(game.escort_button.text == "지금 수레 곁으로", "the player can return to the wagon before the enemy falls")
	await capture("third-escort-return")
	var destination := Vector2(226, 530)
	tap_at(destination)
	expect(battle.move_destination().is_equal_approx(destination) and not battle.escort_resume_after_attack
		and not battle.escort_follow, "a manual destination replaces the queued return")
	game._refresh_battle()
	tap(shortcut)
	expect(battle.order_target == foe and not battle.goal_active, "a new target replaces the prior move")
	battle.preview(0)
	_tick_until(battle, func() -> bool: return battle.escort_follow)
	expect(foe.hp <= 0 and battle.escort_follow and not battle.escort_resume_after_attack
		and battle.order_target == null, "defeating the marked enemy resumes escort without another touch")
	expect(battle.range_slot == 0, "automatic return keeps a prepared skill")
	game._cancel_preview()
	game._refresh_battle()
	expect(game.escort_button.text == "수레 따라가는 중", "the wagon UI confirms the return")

func _check_escort_interrupt(battle: Game.Arena) -> void:
	var shortcut := game.third_interrupt_button
	if not expect(is_instance_valid(shortcut), "the escort has a dedicated freeze shortcut"):
		return
	var ina := battle.heroes_by_id["ina"] as Game.Unit
	var attacker: Game.Unit
	for foe in battle.foes:
		if foe.hp > 0 and foe.frozen <= 0.0 and not foe.warning_lane.has_area():
			attacker = foe
			break
	if not expect(attacker != null, "a living enemy remains to threaten the wagon"):
		return
	var competing_warnings := {}
	for foe in battle.foes:
		if foe != attacker:
			competing_warnings[foe] = foe.warning
			foe.warning = 0.0
	attacker.warning = 1.4
	attacker.warning_at = battle.escort.at
	attacker.warning_radius = 96.0
	var active := battle.heroes[battle.focus]
	var active_position := active.at
	active.at = battle.escort.at + Vector2(28, 0)
	game._refresh_battle()
	expect(battle.incoming_attack(active) == attacker and battle.incoming_wagon_attack() == attacker
		and game.wagon_impact_warning.visible and not game.impact_warning.visible
		and game.wagon_impact_warning_text.text.contains("수레와 " + active.info.name)
		and game.party_impact_badges[battle.focus].visible,
		"one incoming strike names the hero and wagon in one warning and keeps the party badge")
	for other: Game.Unit in competing_warnings:
		if other.hp <= 0 or other.frozen > 0.0 or other.warning_lane.has_area():
			continue
		var old_center := other.warning_at
		var old_radius := other.warning_radius
		active.at = battle.escort.at + Vector2(175, 0)
		other.warning = 1.2
		other.warning_at = active.at
		other.warning_radius = 30.0
		game._refresh_battle()
		expect(battle.incoming_attack(active) == other and battle.incoming_wagon_attack() == attacker
			and game.impact_warning.visible and game.wagon_impact_warning.visible
			and not game.impact_warning.get_global_rect().intersects(game.wagon_impact_warning.get_global_rect()),
			"separate attacks keep separate warnings and controls")
		other.warning = 0.0
		other.warning_at = old_center
		other.warning_radius = old_radius
		break
	active.at = active_position
	ina.at = attacker.at - Vector2(96, 0)
	ina.cooldowns[0] = 1.0
	game._refresh_battle()
	expect(not shortcut.visible and game.escort_target_button.visible,
		"target selection remains available if Ina is on cooldown")
	ina.cooldowns[0] = 0.0
	var ina_position := ina.at
	ina.at = Vector2.ZERO
	game._refresh_battle()
	expect(not shortcut.visible, "a distant Ina cannot interrupt the attack")
	ina.at = ina_position
	tap(game.aim_picker)
	game._refresh_battle()
	expect(not shortcut.visible, "manual aiming hides the wagon interrupt")
	tap(game.aim_picker)
	game._refresh_battle()
	if not expect(shortcut.visible and battle.incoming_wagon_attack() == attacker
		and not game.escort_target_button.visible
		and shortcut.get_global_rect() == game.escort_target_button.get_global_rect(),
		"the freeze replaces target selection in the same command area"):
		return
	var point := shortcut.get_global_rect().get_center()
	screen_touch(point, true)
	attacker.warning = 0.0
	game._refresh_battle()
	screen_touch(point, false)
	expect(ina.cooldowns[0] == 0.0, "a warning that ended during the touch does not spend the freeze")
	attacker.warning = 1.4
	var focus := battle.focus
	var following := battle.escort_follow
	var hp := battle.escort.hp
	game._refresh_battle()
	await capture("third-escort-shared-warning")
	tap(shortcut)
	expect(attacker.warning == 0.0 and attacker.frozen > 0.0 and ina.cooldowns[0] > 0.0 and battle.escort.hp == hp,
		"one touch freezes the attacker and cancels the hit")
	expect(battle.focus == focus and battle.escort_follow == following and battle.order_target == null,
		"the freeze preserves the current hero and follow order")
	await _check_frozen_wagon_blocker(battle, attacker)
	for foe in competing_warnings:
		foe.warning = competing_warnings[foe]

func _check_frozen_wagon_blocker(battle: Game.Arena, attacker: Game.Unit) -> void:
	var escort := battle.escort
	var original_at := escort.at
	var original_motion := escort.motion
	var active := battle.heroes[battle.focus]
	var original_guard := active.at
	var enemy_positions := {}
	var another: Game.Unit
	for foe in battle.foes:
		enemy_positions[foe] = foe.at
		foe.at = original_at + Vector2(280, 0)
		if foe != attacker and foe.hp > 0 and foe.frozen <= 0.0:
			another = foe
	active.at = original_at + Vector2(-28, 0)
	attacker.at = original_at + Vector2(26, 0)
	battle._step_escort(1.0 / 60.0)
	expect(escort.at != original_at and not battle.is_escort_blocker(attacker),
		"freezing the only nearby road blocker lets the wagon move")
	game._refresh_battle()
	await capture("third-escort-freeze-opens-road")
	if expect(another != null, "another living enemy can still block the wagon"):
		another.at = escort.at + Vector2(96, 0)
		var stopped_at := escort.at
		battle._step_escort(1.0 / 60.0)
		expect(escort.at == stopped_at and battle.nearest_escort_blocker() == another,
			"a second threat still blocks the wagon even beside a closer frozen foe")
	escort.at = Game.EscortWagon.ROUTE[1]
	battle._step_escort(1.0 / 60.0)
	expect(escort.leg == 0 and battle.is_escort_blocker(attacker),
		"the midpoint still requires clearing all enemies including frozen ones")
	expect(not battle._route_badge_rect().intersects(battle._wagon_badge()),
		"the paused wagon does not cover the midpoint label")
	escort.at = original_at
	escort.motion = original_motion
	active.at = original_guard
	for foe in enemy_positions:
		foe.at = enemy_positions[foe]

func _fight_to_result(battle: Game.Arena, stop_at_second_leg := false) -> void:
	for frame in 4800:
		if battle.resolved or (stop_at_second_leg and battle.escort.leg == 1):
			return
		if frame % 15 == 0:
			var danger := battle.incoming_attack(battle.heroes[battle.focus])
			if danger != null and battle.heroes[1].hp > 0 and battle.heroes[1].skill_ready(0):
				battle.select(1)
				battle.cast(0, danger.at, false, danger)
			else:
				for foe in battle.foes:
					if foe.hp > 0:
						if battle.order_target != foe:
							battle.order_attack(foe)
						break
		battle.step(1.0 / 60.0)

func _tick_until(battle: Game.Arena, condition: Callable) -> void:
	for frame in 480:
		if condition.call() or battle.resolved:
			return
		battle.step(1.0 / 60.0)

func capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	if is_instance_valid(game.arena):
		await create_timer(0.46).timeout
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK, "saved " + name)

func tap(button: Button) -> void:
	tap_at(button.get_global_rect().get_center())

func tap_at(point: Vector2) -> void:
	for pressed in [true, false]:
		screen_touch(point, pressed)

func screen_touch(point: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * point
	touch.pressed = pressed
	Input.parse_input_event(touch)
	Input.flush_buffered_events()

func expect(ok: bool, label: String) -> bool:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
	return ok
