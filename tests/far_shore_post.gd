extends SceneTree

const SceneWait = preload("res://tests/scene_wait.gd")

const Game = preload("res://scripts/game.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Arena = preload("res://scripts/arena.gd")
const Village = preload("res://scripts/village.gd")
const OUTPUT := "res://docs/screenshots/coastal-expansion/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if Checkpoint.describe("far_shore_post").is_empty():
		push_error("The far shore post office checkpoint is missing.")
		quit(1)
		return
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://far-shore-post-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + "-settings.cfg"
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	game.stage = "epilogue"
	var state := {}
	for id: String in Equipment.REWARD_ORDER.slice(0, 4):
		state = Equipment.grant_reward(state, id)
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return state, "coastal_harbor")
	game.go("coastal_harbor", false, 0, false)
	_expect(not game.hud.has_node("PostDeparture"), "the unlocked harbor does not expose the post office before the final delivery")
	game._commit_equipment(func(current: Dictionary) -> Dictionary: return Equipment.grant_reward(current, "last_ferry_clear"), "coastal_delivery")
	game.go("coastal_delivery", false, 0, false)
	for index in 3:
		game._advance_story()
	await SceneWait.after_preparation(game)
	game._resume()
	await _capture("live-post-unlock")
	_expect(_hud_has_text(game.hud, "주민 이야기 0/2") and _hud_has_text(game.hud, "우편장 마레"),
		"the harbor shows the initial post office objective")
	var departure := game.hud.get_node("PostDeparture") as Button
	var staging := game.save_path + ".tmp"
	DirAccess.make_dir_absolute(staging)
	departure.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "coastal_harbor" and Checkpoint.read(game.save_path) == "coastal_harbor",
		"a blocked save does not leave the harbor")
	DirAccess.remove_absolute(staging)
	_press(game.modal, "다시 시도")
	_expect(game.stage == "far_shore_post" and Checkpoint.read(game.save_path) == "far_shore_post",
		"the post office opens immediately after the successful retry")
	_expect(not game.hud.has_node("SequelPrologue"), "the sequel entry waits for both post office conversations")
	var village := game.village
	village.set_process(false)
	_expect(village.people.size() == 2 and village.objective_resident == 0, "both villagers have distinct plates and the first objective is highlighted")
	await _capture("live-post-office")
	var save_before_walk := FileAccess.get_file_as_bytes(game.save_path)
	village.order(village.resident_plates[0].get_center())
	_expect(game.village_next.text == "이동 중 · 멈추기", "the postmaster nameplate changes the objective shortcut into a stop action")
	village._process(0.2)
	await _capture("post-approach-stop-1.296")
	game.village_next.pressed.emit()
	_expect(village.resident == -1 and village.move_destination() == Vector2.INF and game.village_next.text == "우편장에게 가기"
		and FileAccess.get_file_as_bytes(game.save_path) == save_before_walk, "stopping the walk restores the post action without recording a visit")
	var start := village.hero.at
	village.order(Vector2(64, 340))
	_expect(village.goal == start, "tapping the scenery cannot move Leon outside the plaza")
	village.order(Vector2(455, 490))
	for index in 60:
		village._process(1.0 / 60.0)
	_expect(village.hero.at.distance_to(Vector2(455, 490)) < 3, "free movement follows an open plaza tap")
	village.order(village.resident_plates[1].get_center())
	for index in 200:
		if is_instance_valid(game.modal):
			break
		village._process(1.0 / 60.0)
	_expect(is_instance_valid(game.modal) and game.story_title.text.contains("토렌"),
		"tapping the ferryman plate walks to him and opens his own dialogue")
	DirAccess.make_dir_absolute(staging)
	game._advance_story()
	_expect(not Checkpoint.progress(game.save_path).get("coastal_post_visits", []).has("coastal_toren") and not village.visited[1],
		"a failed conversation save does not display the visited mark")
	DirAccess.remove_absolute(staging)
	_press(game.modal, "다시 시도")
	_expect(village.visited[1] and Checkpoint.progress(game.save_path).get("coastal_post_visits", []) == ["coastal_toren"],
		"the retried conversation is recorded once")
	_expect(root.gui_get_focus_owner() == game.village_next, "closing a post conversation restores focus to the remaining resident shortcut")
	(game.hud.get_node("HarborReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.hud, "주민 이야기 1/2") and _hud_has_text(game.hud, "우편장 마레"),
		"the harbor names the unvisited resident after an early return")
	await _capture("live-briefing-partial")
	(game.hud.get_node("PostDeparture") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	game.go("title", false)
	_expect(not game.hud.has_node("TitleWillowPractice"), "the title hides practice before the first sequel battle victory")
	_expect(not game.hud.has_node("TitleSequelContinue"), "the title hides sequel continue before there is a sequel save")
	game._continue_play()
	village = game.village
	village.set_process(false)
	_expect(game.stage == "far_shore_post" and village.visited[1] and village.objective_resident == 0,
		"continue restores the ferryman visit and the remaining objective")
	game.village_next.pressed.emit()
	for index in 200:
		if is_instance_valid(game.modal):
			break
		village._process(1.0 / 60.0)
	_expect(is_instance_valid(game.modal) and game.story_title.text.contains("마레"),
		"the objective shortcut leads directly to the postmaster")
	await _capture("live-post-dialogue")
	game._advance_story()
	_expect(village.objective_resident == -1 and village.visited.count(true) == 2, "both residents can be visited in either order")
	var post_hash := FileAccess.get_sha256(game.save_path)
	var sequel := game.hud.get_node_or_null("SequelPrologue") as Button
	_expect(sequel != null and sequel.visible, "the sequel entry unlocks when both residents have been heard")
	if sequel != null:
		sequel.pressed.emit()
		_expect(game.modal.has_node("OpeningLetterArt") and game.story_title.text == "우편장 마레",
			"the painted prologue opens on the existing postmaster")
		await _capture("sequel-opening-letter")
		while game.story_index < game.story_lines.size():
			game._advance_story()
		_expect(game.modal.has_node("SequelChoiceArt"), "the opening leads to an illustrated investigation choice")
		await _capture("sequel-investigation")
		_press(game.modal, "밀랍 인장")
		_expect("오늘 날짜" in game.story_copy.text, "inspecting the seal reveals recent activity at the harbor")
		game._advance_story()
		game._advance_story()
		_press(game.modal, "수문으로")
		await SceneWait.after_preparation(game)
		var lower_approach := game.arena.heroes[game.arena.focus].at
		_expect(lower_approach.y > Arena.SEQUEL_LAMP.y and game.arena.foes.size() == 4,
			"the seal enters from below the lamp with four active enemies")
		game._leave_sequel_battle()
		sequel = game.hud.get_node("SequelPrologue") as Button
		_expect(root.gui_get_focus_owner() == sequel, "leaving the prologue restores focus to its post office entry")
		sequel.pressed.emit()
		while game.story_index < game.story_lines.size():
			game._advance_story()
		_press(game.modal, "젖은 조수표")
		_expect("다음 썰물" in game.story_copy.text, "reading the tide chart reveals when the route opens")
		game._advance_story()
		_expect(game.story_title.text == "수로항법사 이나" and "등불귀뚜라미" in game.story_copy.text,
			"the clue leads into Ina's warning about the new enemies")
		await _capture("sequel-tide-discovery")
		game._advance_story()
		_press(game.modal, "수문으로")
		await SceneWait.after_preparation(game)
		var battle := game.arena
		battle.set_process(false)
		var ina := battle.heroes[battle.focus]
		var cricket := battle.foes[1]
		_expect(ina.info.id == "ina" and ina.at.y < lower_approach.y and ina.current_pose() != null
			and cricket.current_pose() != null and battle.foes[0].current_pose() != null,
			"the tide chart deploys playable Ina above the other route with original combat art")
		await _capture("sequel-sluice-battle-1.325")
		cricket.at = Arena.SEQUEL_LAMP + Vector2(75, 0)
		cricket.attack_wait = 0.0
		battle._enemy_turn(cricket, 0.016)
		_expect(cricket.warning_at == Arena.SEQUEL_LAMP and cricket.warning > 0.0,
			"the cricket warns at the actual objective before it can damage the signal")
		_expect(battle.cast(0, cricket.at, false, cricket) and cricket.warning == 0.0
			and battle.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH,
			"Ina's normal aimed freeze interrupts the leap without losing an ember")
		var other := battle.foes[2]
		other.at = Arena.SEQUEL_LAMP + Vector2(75, 0)
		other.attack_wait = 0.0
		battle._enemy_turn(other, 0.016)
		battle._enemy_turn(other, other.warning + 0.01)
		_expect(battle.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH - 1,
			"an unanswered leap costs an ember from the lamp")
		var sentry := battle.foes[0]
		var saved_ina_position := ina.at
		ina.at = Vector2(665, 340)
		sentry.at = Vector2(857, 341)
		sentry.attacks = 1
		sentry.attack_wait = 0.0
		battle._enemy_turn(sentry, 0.016)
		_expect(sentry.warning_lane.has_area() and not sentry.warning_lane.has_point(Vector2(780, 486)),
			"the sentry telegraphs an upper seal while the lower crossing stays open")
		if sentry.warning_lane.has_area():
			battle.queue_redraw()
			await _capture("sequel-gate-warning-1.326")
			ina.cooldowns[0] = 0.0
			_expect(battle.cast(0, sentry.at, false, sentry) and not sentry.warning_lane.has_area(),
				"the aimed freeze cancels the seal before it closes")
			sentry.frozen = 0.0
			sentry.attacks = 1
			sentry.attack_wait = 0.0
			battle._enemy_turn(sentry, 0.016)
			var health_before_seal := ina.hp
			battle._enemy_turn(sentry, sentry.warning + 0.01)
			_expect(ina.hp == health_before_seal and battle.sequel_gate() == Arena.SEQUEL_UPPER_GATE,
				"the completed seal blocks passage without being counted as a damaging strike")
			var leon := battle.heroes[0]
			var leon_start := leon.at
			leon.at = Vector2(680, 340)
			sentry.frozen = 2.0
			var dash := battle._skill_aim(leon, leon.info.skills[0], sentry.at, false, sentry)
			_expect("봉인된 통로" in dash.error and battle.combo_target("frost") != sentry,
				"neither a normal dash nor a frost combo can skip the sealed crossing")
			leon.at = leon_start
			sentry.frozen = 0.0
			battle.queue_redraw()
			await _capture("sequel-gate-sealed-1.326")
			battle.move_on_ground(Vector2(960, 344))
			var crossed_lower := false
			var entered_upper := false
			for step in 150:
				battle._hero_turn(ina, battle.focus, 1.0 / 60.0)
				if ina.at.x > 760 and ina.at.x < 810:
					entered_upper = entered_upper or ina.at.y <= 410.0
					crossed_lower = crossed_lower or ina.at.y > 410.0
			_expect(crossed_lower and not entered_upper and ina.at.distance_to(Vector2(960, 344)) < 4.0,
				"a tap across the seal routes via the lower crossing and reaches its original goal")
			battle.clock += Arena.SEQUEL_GATE_TIME
			_expect(not battle.sequel_gate().has_area(), "the sealed crossing reopens when the lock expires")
			ina.at = Vector2(680, 486)
			sentry.at = Vector2(858, 486)
			sentry.swing = 0.0
			sentry.attacks = 1
			sentry.attack_wait = 0.0
			battle._enemy_turn(sentry, 0.016)
			battle._enemy_turn(sentry, sentry.warning + 0.01)
			_expect(battle.sequel_gate() == Arena.SEQUEL_LOWER_GATE, "the seal tracks the lower approach when Ina draws it there")
			battle.move_on_ground(Vector2(960, 488))
			var crossed_upper := false
			var entered_lower := false
			for step in 150:
				battle._hero_turn(ina, battle.focus, 1.0 / 60.0)
				if ina.at.x > 760 and ina.at.x < 810:
					entered_lower = entered_lower or ina.at.y >= 410.0
					crossed_upper = crossed_upper or ina.at.y < 410.0
			_expect(crossed_upper and not entered_lower and ina.at.distance_to(Vector2(960, 488)) < 4.0,
				"a lower lock also preserves the target and moves the hero through the upper opening")
		ina.at = saved_ina_position
		for foe in battle.foes:
			foe.hp = 0
		battle.step(0.016)
		await create_timer(0.9).timeout
		_expect(_hud_has_text(game.modal, "일곱 번째 등불을 지켰습니다"),
			"winning while an ember remains acknowledges that the lamp was saved")
		if _hud_has_text(game.modal, "귀항선의 장부"):
			_press(game.modal, "귀항선 맞이하기")
			_expect(game.story_title.text == "종지기 루모" and "귀항선의 장부" in game.story_copy.text
				and game.modal.has_node("OpeningLetterArt") and game.story_photo.texture != null,
				"the lit route introduces Lumo with the log recovered aboard the ferry")
			await _capture("sequel-homecoming-lamp-1.327")
			(game.modal.get_meta(&"system_back") as Callable).call()
			_expect(_hud_has_text(game.modal, "일곱 번째 등불을 지켰습니다"),
				"back from the first homecoming line returns to the original battle result")
			_press(game.modal, "귀항선 맞이하기")
			game._advance_story()
			game._advance_story()
			_expect("검표탑으로" in game.story_next.text, "a recovered log gives direct access to the customs tower")
			game._advance_story()
			_expect(game.story_title.text == "검표관 벨란" and "귀항선" in game.story_copy.text,
				"Vellan acknowledges the ferry log in the direct route")
			game._finish_sequel_battle(true, true)
		else:
			_expect(false, "the lit victory explains the ferry arrives with the log")
		_press(game.modal, "다시 도전")
		battle = game.arena
		battle.set_process(false)
		_expect(battle.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH and battle.heroes[1].hp == battle.heroes[1].max_hp,
			"retry restarts the same route with full health and restores the lamp")
		battle.sequel_lamp_hits = 0
		for foe in battle.foes:
			foe.hp = 0
		battle.step(0.016)
		await create_timer(0.9).timeout
		_expect(_hud_has_text(game.modal, "수문을 열었습니다"), "the extinguished lamp produces the alternate victory")
		if _hud_has_text(game.modal, "안개 종"):
			_press(game.modal, "안개 종 울리기")
			_expect(game.story_title.text == "종지기 루모" and "외항 부표" in game.story_copy.text,
				"the bell guides the ferry in but the missing log stays at the outer buoy")
			await _capture("sequel-homecoming-bell-1.327")
			game._advance_story()
			_expect("검표관 벨란" in game.story_copy.text, "Ina explains why the ferry log matters to the next chapter")
			game._advance_story()
			_expect("먼저 외항 부표" in game.story_copy.text and "외항 부표 찾기" in game.story_next.text,
				"the unlit ending leads to a playable search instead of the direct tower route")
			game._advance_story()
			if game.modal != null and game.modal.has_node("OuterHarborArt"):
				await _capture("sequel-harbor-search-1.328")
				var wrong := game.modal.get_node("RopeBuoy") as Button
				wrong.pressed.emit()
				_expect(wrong.disabled and _hud_has_text(game.modal, "밧줄 고리뿐"),
					"the wrong buoy leaves a clear clue without forcing a restart")
				(game.modal.get_node("RibbonBuoy") as Button).pressed.emit()
				_expect(game.story_title.text == "검표관 벨란" and "부표" in game.story_copy.text
					and game.story_photo.texture != null,
					"the blue ribbon recovers the log and opens Vellan's illustrated audience")
				await _capture("sequel-harbor-customs-1.328")
				while game.story_index < game.story_lines.size():
					game._advance_story()
				if game.modal != null and game.modal.has_node("SequelChartArt"):
					await _check_sequel_chart(game, post_hash)
				else:
					_expect(false, "the customs audience leads into an interactive nautical chart")
			else:
				_expect(false, "the outer harbor search loaded with the three buoy targets")
		else:
			_expect(false, "the unlit victory offers to guide the ferry with a bell")
			_press(game.modal, "우편소로")
		sequel = game.hud.get_node("SequelPrologue") as Button
		var onward := game.hud.get_node_or_null("SequelVoyageContinue") as Button
		_expect(game.modal == null and root.gui_get_focus_owner() == (onward if onward != null else sequel)
			and FileAccess.get_sha256(game.save_path) == post_hash,
			"leaving the battle returns to the post office without changing part one's save")
	await _capture("live-post-completed")
	(game.hud.get_node("HarborReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	var restored := Checkpoint.progress(game.save_path)
	_expect(game.stage == "coastal_harbor" and restored.get("coastal_post_visits", []).size() == 2
		and restored.equipment.owned.has("sluice_seal"), "returning to the harbor keeps the visits and relic")
	_expect(_hud_has_text(game.hud, "주민 이야기 2/2") and _hud_has_text(game.hud, "후일담 완료")
		and (game.hud.get_node("PostDeparture") as Button).text.contains("다시"),
		"completing both conversations marks the epilogue complete and labels the return visit")
	await _capture("live-briefing-complete")
	game.go("title", false)
	game._continue_play()
	_expect(game.stage == "coastal_harbor" and _hud_has_text(game.hud, "해안 후일담 완료"),
		"continuing from the harbor keeps the completed epilogue summary")
	for fixture in [game.save_path, game.settings_path, game.save_path + ".sequel.cfg"]:
		if FileAccess.file_exists(fixture):
			DirAccess.remove_absolute(fixture)
	game.queue_free()
	await process_frame
	print("Far shore post checks: %d failure(s)" % failures)
	quit(int(failures != 0))

func _check_sequel_chart(game: Game, post_hash: String) -> void:
	var north := game.modal.get_node("ReefPassage") as Button
	north.pressed.emit()
	_expect(north.disabled and _hud_has_text(game.modal, "암초") and game.modal.has_node("MarkedChannel"),
		"an unsafe route explains the hazard while leaving the chart open")
	await _capture("sequel-chart-route-1.329")
	(game.modal.get_node("MarkedChannel") as Button).pressed.emit()
	_expect(_hud_has_text(game.modal, "가운데 수로") and game.modal.has_node("RisingTide"),
		"choosing the marked channel proceeds to the departure window")
	(game.modal.get_node("LowTide") as Button).pressed.emit()
	_expect(_hud_has_text(game.modal, "물 깊이가 부족") and FileAccess.get_sha256(game.save_path) == post_hash,
		"a tide rejected by the log can be retried without changing the existing campaign save")
	await _capture("sequel-chart-tide-1.329")
	var separate_save := game.save_path + ".sequel.cfg"
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	(game.modal.get_node("RisingTide") as Button).pressed.emit()
	_expect(_hud_has_text(game.modal, "출항 준비를 저장하지 못했습니다")
		and FileAccess.get_sha256(game.save_path) == post_hash and not FileAccess.file_exists(separate_save),
		"blocked sequel storage keeps both the chart checkpoint and part one's save consistent")
	DirAccess.remove_absolute(separate_save + ".tmp")
	if _hud_has_text(game.modal, "출항 준비를 저장하지 못했습니다"):
		_press(game.modal, "다시 저장")
	else:
		game._leave_sequel_battle()
		return
	var port_name := game.modal.find_child("ChartHarborName", true, false) as Label
	_expect(game.story_title.text == "검표관 벨란" and "물비늘 나루" in game.story_copy.text
		and port_name != null and port_name.text == "물비늘 나루",
		"charting a safe route puts the harbor name back on the chart")
	await _capture("sequel-chart-record-1.329")
	for remaining_line in range(game.story_index, game.story_lines.size()):
		game._advance_story()
	_expect(FileAccess.file_exists(separate_save) and game.story_title.text == "수로항법사 이나"
		and game.modal.has_node("OpeningLetterArt"), "the committed chart starts the first voyage from its own checkpoint")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await _capture("sequel-voyage-signal-1.330")
	_press(game.modal, "종 신호 보내기")
	_expect("루모" in game.story_title.text and "응답" in game.story_copy.text,
		"sending a bell signal raises an answering light")
	await _capture("sequel-voyage-arrival-1.330")
	game._advance_story()
	_expect("나루에 내리기" in game.story_next.text, "arrival offers playable landing after saving the departure point")
	game.go("title", false)
	var title_voyage_resume := game.hud.get_node_or_null("TitleSequelContinue") as Button
	_expect(title_voyage_resume != null, "the first voyage unlocks sequel continue on the title")
	if title_voyage_resume != null:
		game.coastal_post_visits.clear()
		title_voyage_resume.pressed.emit()
		await SceneWait.after_preparation(game)
		_expect(game.stage == "title" and game.modal.has_node("OpeningLetterArt") and game.story_title.text == "수로항법사 이나"
			and game.coastal_post_visits.size() == 2, "the title restores the first voyage and the saved post office visits")
		game.go("title", false)
	game._continue_play()
	await SceneWait.after_preparation(game)
	var resume := game.hud.get_node_or_null("SequelVoyageContinue") as Button
	_expect(resume != null and resume.visible and FileAccess.get_sha256(game.save_path) == post_hash,
		"reopening part one restores the sequel continue shortcut without playing the earlier scenes again")
	if resume != null:
		await _capture("sequel-voyage-resume-1.330")
		resume.pressed.emit()
		while game.story_index < game.story_lines.size():
			game._advance_story()
		_press(game.modal, "닻 내리고 대기")
		_expect("표지등 두 곳" in game.story_copy.text, "watching the lights opens a second arrival conversation")
		while game.story_index < game.story_lines.size():
			game._advance_story()
		await SceneWait.after_preparation(game)
	if game.stage != "sequel_landing":
		_expect(false, "disembarking opens the walkable sequel port")
		return
	var landing := game.village
	landing.set_process(false)
	_expect(landing.people.size() == 1 and landing.resident_art[0] != null and landing.objective_resident == 0,
		"landing loads a walkable courtyard and the illustrated recipient")
	await _capture("sequel-landing-port-1.331")
	var starting_point := landing.hero.at
	landing.order(Vector2(106, 190))
	_expect(landing.goal == starting_point, "the harbor scenery does not accept movement outside the courtyard")
	landing.order(Vector2(463, 496))
	for step in 60:
		landing._process(1.0 / 60.0)
	_expect(landing.hero.at.distance_to(Vector2(463, 496)) < 3.0, "touching open paving moves Leon freely")
	landing.order(landing.resident_plates[0].get_center())
	_expect(game.village_next.text.contains("멈추기"), "a touch on Lumo's label approaches the recipient")
	for step in 240:
		if is_instance_valid(game.modal):
			break
		landing._process(1.0 / 60.0)
	_expect(game.story_title.text == "레온" and "첫 우편" in game.story_copy.text,
		"meeting Lumo opens the delivery scene through normal movement")
	await _capture("sequel-landing-delivery-1.331")
	var landed_hash := FileAccess.get_sha256(separate_save)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	_expect(not landing.visited[0] and FileAccess.get_sha256(separate_save) == landed_hash
		and _hud_has_text(game.modal, "배달을 저장하지 못했습니다"),
		"a blocked delivery still resumes at the landing and does not mark the letter delivered")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.modal == null and landing.visited[0] and _hud_has_text(game.hud, "첫 우편 배달 완료"),
		"finishing the delivery marks Lumo and advances the separate checkpoint")
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	game.go("title", false)
	game._continue_play()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_landing" and game.village.visited[0]
		and FileAccess.get_sha256(game.save_path) == post_hash,
		"continuing after a restart lands at the port with the first delivery recorded")
	await _capture("sequel-landing-complete-1.331")
	var bell_action := game.village_next
	var can_visit_bell := bell_action.visible and bell_action.text == "종루로 가기"
	_expect(can_visit_bell, "a delivered letter unlocks the evening bell on the village HUD")
	if can_visit_bell:
		bell_action.pressed.emit()
		await SceneWait.after_preparation(game)
		_expect(game.story_title.text == "종지기 루모", "the bell tower opens with Lumo's instructions")
		while game.story_index < game.story_lines.size():
			game._advance_story()
		_expect(_hud_has_text(game.modal, "짧게 두 번"), "the signal is readable without audio")
		await _capture("sequel-bell-choice-1.332")
		var delivered_hash := FileAccess.get_sha256(separate_save)
		_press(game.modal, "길게 한 번")
		_expect(_hud_has_text(game.modal, "수로를 비우라는") and FileAccess.get_sha256(separate_save) == delivered_hash,
			"a wrong signal explains the rule without changing the checkpoint")
		DirAccess.make_dir_absolute(separate_save + ".tmp")
		_press(game.modal, "짧게 두 번")
		_expect(_hud_has_text(game.modal, "답신을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == delivered_hash,
			"a failed bell save preserves the delivery and offers a retry")
		DirAccess.remove_absolute(separate_save + ".tmp")
		_press(game.modal, "다시 저장")
		_expect("반송지" in game.story_copy.text and FileAccess.get_sha256(separate_save) != delivered_hash,
			"retrying saves the answered signal and reveals the return address")
		await _capture("sequel-bell-reveal-1.332")
		while game.story_index < game.story_lines.size():
			game._advance_story()
		(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
		(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
		await SceneWait.after_preparation(game)
		_expect(game.stage == "sequel_landing" and game.village.visited[0]
			and _hud_has_text(game.hud, "저녁 종 답신 완료") and FileAccess.get_sha256(game.save_path) == post_hash,
			"the answered bell stays complete on resume and the original campaign is untouched")
		await _investigate_erased_house(game, separate_save, post_hash)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()

func _investigate_erased_house(game: Game, separate_save: String, post_hash: String) -> void:
	var can_investigate := game.village_next.visible and game.village_next.text == "반송지 찾아가기"
	_expect(can_investigate, "a saved bell answer unlocks the erased house")
	if not can_investigate:
		return
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var knock := game.modal.get_node("KnockErasedDoor") as Button
	_expect(knock.disabled, "the door stays closed until both clues are found")
	var earlier_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "문패 살피기")
	_press(game.modal, "문패 · 확인함")
	_expect(knock.disabled, "rereading one clue does not stand in for the second clue")
	_press(game.modal, "광장으로")
	_expect(game.modal == null and FileAccess.get_sha256(separate_save) == earlier_hash,
		"leaving an unfinished investigation preserves the bell checkpoint")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	knock = game.modal.get_node("KnockErasedDoor") as Button
	_press(game.modal, "문틀 살피기")
	_expect(knock.disabled and _hud_has_text(game.modal, "키 자국"), "the doorframe can be examined first")
	_press(game.modal, "문패 살피기")
	_expect(not knock.disabled and _hud_has_text(game.modal, "붉은 밀랍"), "both clues enable the door action")
	await _capture("sequel-erased-house-clues-1.333")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	knock.pressed.emit()
	_expect(_hud_has_text(game.modal, "조사를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == earlier_hash,
		"blocked investigation saves preserve the answered bell")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.story_title.text == "미라" and FileAccess.get_sha256(separate_save) != earlier_hash,
		"retrying records Mira's testimony without inspecting again")
	await _capture("sequel-erased-house-mira-1.333")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await SceneWait.after_preparation(game)
	var archive_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "수로 기록소")
	_expect(archive_open, "the last line of Mira's testimony leads directly to the waterway archive")
	if not archive_open:
		return
	_press(game.modal, "광장으로")
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_landing" and game.village_next.text == "수로 기록소로"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the existing house checkpoint links directly to the archive")
	game._sequel_mail_talk(0)
	await SceneWait.after_preparation(game)
	_expect(game.story_title.text == "미라", "talking to Lumo still opens the testimony")
	game._resume_sequel_landing()
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var archive_art := game.modal.get_node("WaterwayArchiveArt") as TextureRect
	_expect(archive_art.texture != null, "the archive ledger opens with the finished illustration")
	await _capture("sequel-waterway-archive-ledger-1.334")
	var house_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "저녁 · 주소 불명")
	_expect(_hud_has_text(game.modal, "오전 회수 기록") and FileAccess.get_sha256(separate_save) == house_hash,
		"the evening return explains the time mismatch without changing progress")
	_press(game.modal, "오전 · 수신인 부재")
	_expect(_hud_has_text(game.modal, "주소가 남아") and FileAccess.get_sha256(separate_save) == house_hash,
		"the other morning return explains the reason mismatch")
	await _capture("sequel-waterway-archive-feedback-1.334")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "오전 · 주소 불명")
	_expect(_hud_has_text(game.modal, "편지를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == house_hash,
		"a save failure keeps the earlier checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect("수문 점검로" in game.story_copy.text and FileAccess.get_sha256(separate_save) != house_hash,
		"retrying directly reveals the recovered letter")
	await _capture("sequel-waterway-archive-letter-1.334")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await SceneWait.after_preparation(game)
	var inspection_open := game.stage == "sequel_inspection_walkway"
	_expect(inspection_open, "the recovered letter leads directly to the walkable sluice inspection route")
	if not inspection_open:
		return
	await _cross_sequel_inspection(game, separate_save, post_hash)

func _cross_sequel_inspection(game: Game, separate_save: String, post_hash: String) -> void:
	var walkway := game.village
	walkway.set_process(false)
	await _capture("sequel-inspection-walkway-start-1.335")
	var start := walkway.hero.at
	walkway.order(Vector2(930, 490))
	walkway.order(walkway.resident_plates[1].get_center())
	_expect(walkway.goal == start and walkway.resident == -1, "the closed crossing rejects both floor and bag taps on the far side")
	game.village_next.pressed.emit()
	for step in 240:
		if is_instance_valid(game.modal):
			break
		walkway._process(1.0 / 60.0)
	_expect(game.story_title.text == "수로항법사 이나", "the shortcut walks Leon to Ina")
	var letter_hash := FileAccess.get_sha256(separate_save)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	_expect(_hud_has_text(game.modal, "수문 조작을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == letter_hash,
		"a failed drain save leaves the crossing closed")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.modal == null and walkway.objective_resident == 1 and walkway.visited[0],
		"retrying opens the crossing and retargets the shortcut")
	await _capture("sequel-inspection-walkway-drained-1.335")
	(game.hud.get_node("SequelInspectionReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_inspection_walkway" and game.village.objective_resident == 1,
		"resuming the drained route skips the earlier conversation")
	walkway = game.village
	walkway.set_process(false)
	walkway.order(Vector2(930, 490))
	_expect(walkway.goal == Vector2(930, 490), "the same paving can be reached after the water is diverted")
	walkway.order(walkway.resident_plates[1].get_center())
	for step in 360:
		if is_instance_valid(game.modal):
			break
		walkway._process(1.0 / 60.0)
	_expect(walkway.hero.at.x > 750 and "우편 가방" in game.story_copy.text,
		"touching the bag's label walks across the route and opens its scene")
	await _capture("sequel-inspection-walkway-bag-1.335")
	var drained_hash := FileAccess.get_sha256(separate_save)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	_expect(not walkway.visited[1] and _hud_has_text(game.modal, "가방 확인을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == drained_hash, "a failed bag save leaves the drained checkpoint intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.modal == null and walkway.visited[1] and Game.SequelProgress.checkpoint(separate_save) == Game.SequelProgress.INSPECTION_CROSSED
		and FileAccess.get_sha256(game.save_path) == post_hash, "bag discovery is saved separately")
	(game.hud.get_node("SequelInspectionReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_inspection_walkway" and game.village.hero.at.x > 750
		and game.village.visited[1] and game.page.get_node_or_null("InspectionFlood") == null,
		"the completed checkpoint resumes on the far side with the water still diverted")
	await _signal_sequel_observatory(game, separate_save, post_hash)
	(game.hud.get_node("SequelInspectionReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)

func _signal_sequel_observatory(game: Game, separate_save: String, post_hash: String) -> void:
	var can_signal := game.village_next.visible and game.village_next.text == "전투 시작"
	_expect(can_signal, "the existing bag checkpoint unlocks the observatory approach")
	if not can_signal:
		return
	_expect("관측실 입구" in game.objective.text and "등불" in game.objective.text,
		"the observatory entry tells the player where and what to defend")
	await _capture("sequel-battle-entry-observatory-1.618")
	var guard_entry_hash := FileAccess.get_sha256(separate_save)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var lamp_defense := game.arena
	var lamp_defense_open := is_instance_valid(lamp_defense) and game.stage == "sequel_observatory_defense"
	_expect(lamp_defense_open, "the saved bag leads into a playable defense before the mirror puzzle")
	if not lamp_defense_open:
		return
	lamp_defense.set_process(false)
	_expect(lamp_defense.foes.size() == 2 and lamp_defense.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH
		and game.dawn_lamp_target.visible, "the fight starts with a full lamp and a shortcut to its first threat")
	await _capture("sequel-observatory-defense-1.613")
	lamp_defense.clock = 12.0
	game._pause()
	var pause := game.modal
	var save_return := pause.get_node_or_null("SequelPauseReturnToSave") as Button
	_expect(save_return != null, "story battle pause offers a direct return to the sequel save")
	if save_return != null:
		await _capture("sequel-pause-return-to-save-1.621")
		save_return.pressed.emit()
		_expect(_hud_has_text(game.modal, "점검로 우편 가방 기록") and _hud_has_text(game.modal, "전투의 처음부터"),
			"the confirmation names the record and explains that the battle resets")
		_press(game.modal, "돌아가기")
		_expect(game.modal == pause and save_return.has_focus() and game.arena == lamp_defense and lamp_defense.clock == 12.0,
			"back returns to the same paused battle with the same time and focus")
		(pause.get_node("SecondaryAction") as Button).pressed.emit()
		_expect(_hud_has_text(game.modal, "‘2편 이어하기’ · 점검로 우편 가방 기록")
			and _hud_has_text(game.modal, "전투의 처음부터"), "the title route explains what will restart")
		_press(game.modal, "돌아가기")
		save_return.pressed.emit()
		_press(game.modal, "저장 지점으로")
		await SceneWait.after_preparation(game)
		var returned := game.stage == "sequel_inspection_walkway" and not is_instance_valid(game.arena) and game.village_next.text == "전투 시작"
		_expect(returned and FileAccess.get_sha256(separate_save) == guard_entry_hash and FileAccess.get_sha256(game.save_path) == post_hash,
			"direct return skips title, preserves both saves and restores the approach")
		if not returned:
			return
		game.village_next.pressed.emit()
		await SceneWait.after_preparation(game)
		lamp_defense = game.arena
		if not is_instance_valid(lamp_defense):
			_expect(false, "the saved approach can launch a new battle")
			return
		lamp_defense.set_process(false)
		_expect(lamp_defense.clock < 12.0 and lamp_defense.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH,
			"reentering starts a fresh defense")
	lamp_defense.sequel_lamp_hits = 0
	lamp_defense.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "관측실 등불이 꺼졌습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == guard_entry_hash, "losing the lamp keeps the bag checkpoint and offers help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	lamp_defense = game.arena
	lamp_defense.set_process(false)
	game.dawn_lamp_target.button_down.emit()
	game.dawn_lamp_target.pressed.emit()
	_expect(lamp_defense.order_target == lamp_defense.dawn_post_lamp_threat(), "the HUD selects the actual lamp threat")
	var leaping_cricket := lamp_defense.dawn_post_lamp_threat()
	var lamp_ina := lamp_defense.heroes[1]
	var ina_position := lamp_ina.at
	var leap_lamp_hits := lamp_defense.sequel_lamp_hits
	var lamp_action := game.dawn_lamp_target
	lamp_defense.focus = 0
	lamp_ina.at = leaping_cricket.at - Vector2(170, 0)
	leaping_cricket.warning_at = Arena.SEQUEL_LAMP
	leaping_cricket.warning = 0.8
	lamp_ina.mute_left = 0.8
	game._refresh_battle()
	var lamp_tap := InputEventMouseButton.new()
	lamp_tap.button_index = MOUSE_BUTTON_LEFT
	lamp_tap.position = lamp_action.get_global_rect().get_center()
	lamp_tap.pressed = true
	root.push_input(lamp_tap, true)
	lamp_ina.mute_left = 0.0
	game._refresh_battle()
	lamp_tap.pressed = false
	root.push_input(lamp_tap, true)
	_expect(lamp_action.text.begins_with("이나 · 도약 끊기") and leaping_cricket.warning > 0.0 and is_zero_approx(lamp_ina.cooldowns[0]),
		"an observatory targeting press never becomes an interrupt when Ina recovers")
	await _capture("sequel-observatory-lamp-interrupt-1.630")
	lamp_tap.pressed = true
	root.push_input(lamp_tap, true)
	lamp_tap.pressed = false
	root.push_input(lamp_tap, true)
	_expect(leaping_cricket.warning <= 0.0 and lamp_ina.cooldowns[0] > 0.0
		and lamp_defense.focus == 0 and lamp_defense.order_target == leaping_cricket and lamp_defense.sequel_lamp_hits == leap_lamp_hits,
		"one press protects the observatory lamp while keeping the active ally and attack target")
	lamp_ina.at = ina_position
	lamp_defense.focus = 1
	var defense_second_wave := false
	for frame in 3700:
		if lamp_defense.resolved:
			break
		if frame % 12 == 0:
			var threat := lamp_defense.dawn_post_lamp_threat()
			if threat != null and lamp_defense.order_target != threat:
				lamp_defense.order_attack(threat)
			for slot in 3:
				lamp_defense.quick_cast(slot)
		lamp_defense.step(1.0 / 60.0)
		defense_second_wave = defense_second_wave or (lamp_defense.wave == 2 and lamp_defense.foes.size() == 3)
	_expect(defense_second_wave and lamp_defense.won and lamp_defense.sequel_lamp_hits > 0,
		"normal skills and threat selection preserve the lamp through both waves")
	var victory := game.page.get_node_or_null("SequelVictoryBanner") as Panel
	_expect(victory != null and _hud_has_text(victory, "전투 승리") and _hud_has_text(victory, "수문 아래 관측실")
		and victory.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the victory banner names the observatory with no new input required")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await _capture("sequel-victory-observatory-1.620")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "등불 방어를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == guard_entry_hash
		and not game.page.has_node("SequelVictoryBanner"),
		"blocked victory storage keeps the bag checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(Game.SequelProgress.checkpoint(separate_save) == "observatory_defense_cleared" and not is_instance_valid(game.arena)
		and is_instance_valid(game.modal) and game.modal.has_node("SendObservatorySignal"),
		"the saved victory opens the mirror puzzle without repeating the fight")
	if not is_instance_valid(game.modal) or not game.modal.has_node("SendObservatorySignal"):
		return
	var optics_hash := FileAccess.get_sha256(separate_save)
	var send := game.modal.get_node("SendObservatorySignal") as Button
	var beam := game.modal.get_node("ObservatoryBeam") as Line2D
	_expect(send.disabled and beam.get_point_count() == 3, "the initial beam misses the second mirror")
	await _capture("sequel-observatory-start-1.336")
	_press(game.modal, "두 번째 거울 · 배수창")
	_expect(send.disabled and _hud_has_text(game.modal, "첫 거울"), "redirecting the second mirror alone cannot send a signal")
	_press(game.modal, "점검로로")
	_expect(game.modal == null and FileAccess.get_sha256(separate_save) == optics_hash, "leaving a partial route preserves the completed defense")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	send = game.modal.get_node("SendObservatorySignal") as Button
	beam = game.modal.get_node("ObservatoryBeam") as Line2D
	_press(game.modal, "첫 거울 · 벽")
	_expect(send.disabled and beam.get_point_count() == 4 and _hud_has_text(game.modal, "배수창"),
		"the first mirror lights the second and exposes the next mismatch")
	_press(game.modal, "두 번째 거울 · 배수창")
	_expect(not send.disabled and _hud_has_text(game.modal, "수신 렌즈에 닿았습니다"), "both mirrors light the receiver and enable sending")
	await _capture("sequel-observatory-connected-1.336")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	send.pressed.emit()
	_expect(_hud_has_text(game.modal, "신호를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == optics_hash,
		"a blocked signal save preserves the completed defense")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.story_title.text == "네라" and game.story_photo.texture != null
		and FileAccess.get_sha256(separate_save) != optics_hash, "retrying reveals Nera and her portrait directly")
	await _capture("sequel-observatory-nera-1.336")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await SceneWait.after_preparation(game)
	var rescue_open := game.stage == "sequel_rescue_gallery"
	_expect(rescue_open, "Nera's reply leads directly to the rescue gallery")
	if not rescue_open:
		return
	await _rescue_sequel_nera(game, separate_save, post_hash)

func _rescue_sequel_nera(game: Game, separate_save: String, post_hash: String) -> void:
	var gallery := game.village
	gallery.set_process(false)
	await _capture("sequel-rescue-flooded-1.337")
	var start := gallery.hero.at
	gallery.order(gallery.resident_plates[1].get_center())
	gallery.order(gallery.resident_plates[2].get_center())
	_expect(gallery.goal == start and gallery.resident == -1, "Nera and the exit cannot be selected before opening the drain")
	game.village_next.pressed.emit()
	for step in 240:
		if is_instance_valid(game.modal):
			break
		gallery._process(1.0 / 60.0)
	_expect("배수문" in game.story_copy.text, "the first objective walks Leon to the drain wheel")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	_expect(game.modal == null and gallery.objective_resident == 1 and gallery.visited[0],
		"opening the drain makes Nera the new objective")
	gallery.order(gallery.resident_plates[1].get_center())
	for step in 360:
		if is_instance_valid(game.modal):
			break
		gallery._process(1.0 / 60.0)
	_expect(game.story_title.text == "네라", "Leon crosses to meet Nera in the refuge")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	var refuge: Vector2 = gallery.people[1][2]
	gallery.order(Vector2(620, gallery.hero.at.y))
	for step in 145:
		gallery._process(1.0 / 60.0)
	_expect(gallery.people[1][2].x < refuge.x - 150 and not is_instance_valid(game.modal),
		"Nera follows a free move and rescue is still incomplete mid-gallery")
	await _capture("sequel-rescue-escort-1.337")
	game.village_next.pressed.emit()
	for step in 360:
		if is_instance_valid(game.modal):
			break
		gallery._process(1.0 / 60.0)
	_expect(game.story_title.text == "네라" and gallery.people[1][2].x < 260 and gallery.hero.at.x < 260,
		"the arrival scene waits for both characters at the safety stairs")
	var drained_hash := FileAccess.get_sha256(separate_save)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	_expect(_hud_has_text(game.modal, "구출을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == drained_hash,
		"failed rescue save keeps the drained checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.modal == null and _hud_has_text(game.hud, "네라 구출 완료"), "retrying saves the rescue without walking again")
	await _capture("sequel-rescue-safe-1.337")
	(game.hud.get_node("SequelRescueReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelInspectionReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_rescue_gallery" and game.village.hero.at.x < 260 and game.village.people[1][2].x < 260
		and FileAccess.get_sha256(game.save_path) == post_hash, "rescue resumes with both characters safe and preserves part one")
	await _dispatch_sequel_reply(game, separate_save, post_hash)
	(game.hud.get_node("SequelRescueReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)

func _dispatch_sequel_reply(game: Game, separate_save: String, post_hash: String) -> void:
	var can_reunite := game.village_next.visible and game.village_next.text == "미라에게 돌아가기"
	_expect(can_reunite, "the old rescue checkpoint links to the reunion")
	if not can_reunite:
		return
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_title.text == "미라" and "엄마" in game.story_copy.text, "the reunion opens with Mira recognizing Nera")
	await _capture("sequel-first-reply-reunion-1.338")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	_press(game.modal, "돌아가기")
	_expect(game.modal == null and game.village_next.text == "답장 맡기기", "closing after the reunion keeps the route-selection checkpoint")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var send := game.modal.get_node("SequelReplyDispatch") as Button
	_expect(send.disabled, "a route must be selected before dispatch")
	_press(game.modal, "종루 윗길")
	_expect(not send.disabled and _hud_has_text(game.modal, "루모가 등불"), "the upper route previews Lumo's aid")
	_press(game.modal, "수로 아랫길")
	_expect(_hud_has_text(game.modal, "이나가 조수표"), "switching the pending choice previews Ina's aid")
	var use_upper := "--reply-upper" in OS.get_cmdline_user_args()
	if use_upper:
		_press(game.modal, "종루 윗길")
	var path_name := "종루 윗길" if use_upper else "수로 아랫길"
	var courier := "종지기 루모" if use_upper else "수로항법사 이나"
	await _capture("sequel-first-reply-choice-1.338")
	var reunion_hash := FileAccess.get_sha256(separate_save)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	send.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장 접수를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == reunion_hash,
		"failed dispatch does not consume the reunion checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.story_title.text == courier and path_name in game.story_copy.text, "retry submits the selected route and shows its courier")
	await _capture("sequel-first-reply-sent-1.338")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await SceneWait.after_preparation(game)
	var bridge_open := game.stage == "sequel_blue_bridge"
	_expect(bridge_open, "the reply receipt leads directly to the blue bridge")
	if not bridge_open:
		return
	(game.hud.get_node("SequelBridgeReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_landing" and _hud_has_text(game.hud, path_name), "the harbor displays the dispatched route")
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_title.text == courier and path_name in game.story_copy.text
		and FileAccess.get_sha256(game.save_path) == post_hash, "continuing restores the same receipt and preserves part one")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await SceneWait.after_preparation(game)
	await _deliver_at_blue_bridge(game, separate_save, post_hash, use_upper)
	game._prepare_sequel_rescue()
	await SceneWait.after_preparation(game)

func _deliver_at_blue_bridge(game: Game, separate_save: String, post_hash: String, use_upper: bool) -> void:
	var quay := game.village
	quay.set_process(false)
	var start := quay.hero.at
	var label := "등불로 가기" if use_upper else "조수표로 가기"
	_expect((start.x < 400 if use_upper else start.x > 950) and game.village_next.text == label,
		"the selected route has a distinct arrival and approach objective")
	await _capture("sequel-blue-bridge-arrival-1.339")
	quay.order(quay.resident_plates[1].get_center())
	_expect(quay.goal == start and quay.resident == -1, "the receiver cannot be approached before the route is open")
	game.village_next.pressed.emit()
	for step in 240:
		if is_instance_valid(game.modal):
			break
		quay._process(1.0 / 60.0)
	_expect(game.story_end_caption == ("등불 따라가기" if use_upper else "물살 기다리기"), "the prior choice changes the arrival action")
	var sent_hash := FileAccess.get_sha256(separate_save)
	while game.story_index < game.story_lines.size():
		game._advance_story()
	if not use_upper:
		_expect(is_instance_valid(game.modal) and _hud_has_text(game.modal, "물살이 잦아들기를")
			and FileAccess.get_sha256(separate_save) == sent_hash, "the lower route waits without committing progress")
		await create_timer(1.5).timeout
	_expect(game.modal == null and quay.objective_resident == 1 and FileAccess.get_sha256(separate_save) != sent_hash,
		"the completed arrival unlocks the walk to Haeeon")
	quay.order(quay.resident_plates[1].get_center())
	for step in 360:
		if is_instance_valid(game.modal):
			break
		quay._process(1.0 / 60.0)
	_expect(game.story_title.text == "레온" and "미라가 쓴 답장" in game.story_copy.text, "the recipient is reached by movement")
	var bridge_hash := FileAccess.get_sha256(separate_save)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	_expect(_hud_has_text(game.modal, "배달을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == bridge_hash,
		"failed handover leaves the arrival checkpoint intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.story_title.text == "해온" and game.story_photo.texture != null, "retry records the handover and shows Haeeon's reply")
	await _capture("sequel-blue-bridge-delivery-1.339")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	(game.hud.get_node("SequelBridgeReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_blue_bridge" and game.village.visited[1]
		and FileAccess.get_sha256(game.save_path) == post_hash, "delivery resumes next to Haeeon with the original save unchanged")
	_expect(game.village.people[0][1] == ("루모의 등불" if use_upper else "이나의 조수표"),
		"checkpoint updates retain the chosen bridge approach")
	await _open_pillar_mail(game, separate_save, post_hash)

func _open_pillar_mail(game: Game, separate_save: String, post_hash: String) -> void:
	var can_investigate := game.village_next.visible and game.village_next.text == "기둥으로 가기"
	_expect(can_investigate, "the delivered checkpoint leads from Haeeon to the bridge pillar")
	if not can_investigate:
		return
	var quay := game.village
	quay.set_process(false)
	game.village_next.pressed.emit()
	for step in 240:
		if is_instance_valid(game.modal):
			break
		quay._process(1.0 / 60.0)
	await SceneWait.after_preparation(game)
	var open := game.modal.get_node("OpenPillarMailbox") as Button
	_expect(quay.hero.at.x > 840 and open.disabled, "walking to the pillar opens the sealed mailbox")
	_press(game.modal, "등불")
	_expect(_hud_has_text(game.modal, "0 / 3") and open.disabled, "starting with the wrong mark does not unlock the box")
	_press(game.modal, "물결")
	_press(game.modal, "문패")
	_expect(_hud_has_text(game.modal, "1 / 3") and open.disabled, "wrong input keeps the accepted prefix")
	await _capture("sequel-pillar-mailbox-sealed-1.340")
	var delivered_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "다리 아래로")
	_expect(game.modal == null and FileAccess.get_sha256(separate_save) == delivered_hash,
		"leaving the unsolved mailbox keeps the prior checkpoint")
	game.village_next.pressed.emit()
	for step in 120:
		if is_instance_valid(game.modal):
			break
		quay._process(1.0 / 60.0)
	await SceneWait.after_preparation(game)
	open = game.modal.get_node("OpenPillarMailbox") as Button
	_press(game.modal, "물결")
	_press(game.modal, "등불")
	_press(game.modal, "문패")
	_expect(not open.disabled and _hud_has_text(game.modal, "3 / 3"), "following the inscription unlocks the mailbox")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	open.pressed.emit()
	_expect(_hud_has_text(game.modal, "회수를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == delivered_hash,
		"save failure preserves the delivery checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.story_title.text == "해온" and "봉투" in game.story_copy.text,
		"retry opens the mail directly and reveals who wrote it")
	await _capture("sequel-pillar-mailbox-open-1.340")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await SceneWait.after_preparation(game)
	var proof_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "검표탑 원장실")
	_expect(proof_open, "the recovered letters lead directly to the customs evidence board")
	if not proof_open:
		return
	_press(game.modal, "다리 아래로")
	(game.hud.get_node("SequelBridgeReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_blue_bridge" and game.village.hero.at.x > 840
		and FileAccess.get_sha256(game.save_path) == post_hash, "the recovered checkpoint resumes at the pillar and preserves part one")
	quay = game.village
	quay.order(quay.resident_plates[2].get_center())
	for step in 120:
		if is_instance_valid(game.modal):
			break
		quay._process(1.0 / 60.0)
	await SceneWait.after_preparation(game)
	_expect(game.story_title.text == "해온", "the recovered mail opens without solving the seal again")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	await SceneWait.after_preparation(game)
	await _compare_customs_proof(game, separate_save, post_hash)

func _compare_customs_proof(game: Game, separate_save: String, post_hash: String) -> void:
	var submit := game.modal.get_node("SubmitCustomsProof") as Button
	_expect(submit.disabled, "Vellan cannot be shown incomplete evidence")
	var mailbox_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "등불 · 재등록")
	_expect(_hud_has_text(game.modal, "편지를 먼저"), "the evidence board explains which side to choose first")
	_press(game.modal, "물잠긴 골목 · 등불")
	_press(game.modal, "물결 · 재등록")
	_expect(_hud_has_text(game.modal, "인장이 다릅니다") and submit.disabled, "a mismatched seal cannot verify the letter")
	_press(game.modal, "등불 · 정기 점검")
	_expect(_hud_has_text(game.modal, "정기 점검") and submit.disabled, "a matching seal still needs a re-registration record")
	_press(game.modal, "등불 · 재등록")
	_expect(_hud_has_text(game.modal, "1 / 2") and submit.disabled, "the first matched letter stays verified")
	await _capture("sequel-customs-proof-1.341")
	_press(game.modal, "파란 다리 · 물결")
	_press(game.modal, "물결 · 재등록")
	_expect(not submit.disabled and FileAccess.get_sha256(separate_save) == mailbox_hash,
		"both matching records enable the confrontation without changing progress yet")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	submit.pressed.emit()
	_expect(_hud_has_text(game.modal, "대조 결과를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == mailbox_hash, "failed evidence save keeps the mailbox checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.story_title.text == "검표관 벨란" and "예비 항로" in game.story_copy.text,
		"retry reveals Vellan's account and the link to the old routes")
	await _capture("sequel-customs-verdict-1.341")
	while game.story_index < game.story_lines.size() - 1:
		game._advance_story()
	_expect(game.story_next.text == "전투 시작" and not game.story_auto.visible,
		"the verdict pauses on an explicit battle start after the warning")
	await _capture("sequel-battle-entry-customs-1.618")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var customs_guard := game.arena
	var customs_guard_open := is_instance_valid(customs_guard) and game.stage == "sequel_customs_gallery_guard"
	_expect(customs_guard_open, "Vellan's key leads to a playable gallery encounter before the old beacon room")
	if not customs_guard_open:
		return
	customs_guard.set_process(false)
	var customs_guard_hash := FileAccess.get_sha256(separate_save)
	var gallery_warden := customs_guard.foes[0]
	var gallery_leader := customs_guard.heroes[customs_guard.focus]
	for support in customs_guard.foes.slice(1):
		support.attack_wait = 10.0
	gallery_leader.at = gallery_warden.at - Vector2(170, 0)
	gallery_warden.attack_wait = 0.0
	customs_guard._enemy_turn(gallery_warden, 1.0 / 60.0)
	game._refresh_battle()
	var gallery_lane := customs_guard.active_war_lane()
	_expect(customs_guard.foes.size() == 3 and gallery_lane.has_area() and game.war_dodge.visible,
		"the warden warns across half the gallery and offers a dodge button")
	await _capture("sequel-customs-gallery-guard-1.616")
	game.war_dodge.pressed.emit()
	_expect(customs_guard.goal_active and not customs_guard.in_war_lane(customs_guard.goal, gallery_lane),
		"the dodge targets the other half of the gallery")
	var gallery_safe_hp := gallery_leader.hp
	for frame in 230:
		if not customs_guard.active_war_lane().has_area():
			break
		customs_guard.step(1.0 / 60.0)
	_expect(gallery_leader.hp == gallery_safe_hp and customs_guard.war_exposed_left > 0.0,
		"crossing the lane avoids the pulse and opens the counterattack window")
	game._refresh_battle()
	var gallery_counter := game.hud.get_node_or_null("CustomsGalleryCounterTarget") as Button
	_expect(gallery_counter != null and gallery_counter.visible and not game.war_dodge.visible
		and game.objective.text.contains("수호기 공격"), "the dodge slot offers a counterattack after the sweep")
	if gallery_counter != null and gallery_counter.visible:
		await _capture("sequel-gallery-counter-1.625")
		var gallery_counter_tap := InputEventMouseButton.new()
		gallery_counter_tap.button_index = MOUSE_BUTTON_LEFT
		gallery_counter_tap.position = gallery_counter.get_global_rect().get_center()
		gallery_counter_tap.pressed = true
		root.push_input(gallery_counter_tap, true)
		var saved_opening := customs_guard.war_exposed_left
		customs_guard.war_exposed_left = 0.0
		game._refresh_battle()
		gallery_counter_tap.pressed = false
		root.push_input(gallery_counter_tap, true)
		_expect(customs_guard.order_target == null and not gallery_counter.visible,
			"the gallery counter tap cancels when the opening ends before release")
		customs_guard.war_exposed_left = saved_opening
		game._refresh_battle()
		gallery_counter_tap.pressed = true
		root.push_input(gallery_counter_tap, true)
		gallery_counter_tap.pressed = false
		root.push_input(gallery_counter_tap, true)
		game._refresh_battle()
		_expect(customs_guard.order_target == gallery_warden and not gallery_counter.visible
			and game.objective.text.contains("수호기 공격을 이어가세요"),
			"one tap targets the gallery keeper and hides the redundant counter button")
	for hero in customs_guard.heroes:
		hero.hp = 0
	customs_guard.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "검표탑 회랑을 통과하지 못했습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == customs_guard_hash, "defeat preserves the completed evidence match")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	customs_guard = game.arena
	customs_guard.set_process(false)
	for frame in 4200:
		if customs_guard.resolved:
			break
		if frame % 12 == 0 and not customs_guard.evade_war_lane():
			for slot in 3:
				customs_guard.quick_cast(slot)
		customs_guard.step(1.0 / 60.0)
	_expect(customs_guard.won, "ordinary movement and skills win the gallery encounter")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "회랑 통과를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == customs_guard_hash,
		"a blocked victory write preserves the evidence match")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(Game.SequelProgress.checkpoint(separate_save) == "customs_gallery_cleared" and not is_instance_valid(game.arena),
		"saving the victory opens the beacon route without replaying combat")
	var old_room_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "옛 표지실")
	_expect(old_room_open, "the saved victory leads to the old beacon room")
	if not old_room_open:
		return
	_press(game.modal, "다리 아래로")
	(game.hud.get_node("SequelBridgeReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "옛 표지실로" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the cleared gallery checkpoint links directly to the old beacon room")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	await _restore_old_beacons(game, separate_save, post_hash)

func _restore_old_beacons(game: Game, separate_save: String, post_hash: String) -> void:
	var restore := game.modal.get_node("RestoreBeaconAddresses") as Button
	var proof_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "파란 다리")
	_press(game.modal, "물잠긴 골목")
	_expect(restore.disabled and _hud_has_text(game.modal, "연결 0 / 2"), "the addresses need a live relay")
	_press(game.modal, "침수 수로")
	_press(game.modal, "종루 우회선")
	_expect(restore.disabled and _hud_has_text(game.modal, "침수 수로가 열려"), "both lit addresses cannot bypass the flood rule")
	await _capture("sequel-old-beacon-flood-1.342")
	_press(game.modal, "침수 수로")
	_expect(not restore.disabled and _hud_has_text(game.modal, "연결 2 / 2"), "closing the flooded route makes the links safe")
	_press(game.modal, "파란 다리")
	_expect(restore.disabled and _hud_has_text(game.modal, "연결 1 / 2"), "turning off a branch immediately retracts its connection")
	_press(game.modal, "파란 다리")
	await _capture("sequel-old-beacon-ready-1.342")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	restore.pressed.emit()
	_expect(_hud_has_text(game.modal, "복구를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == proof_hash,
		"failed restoration preserves the customs proof checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(game.story_title.text == "수로항법사 이나" and "두 집" in game.story_copy.text,
		"retry shows the restored addresses without relinking")
	await _capture("sequel-old-beacon-restored-1.342")
	while game.story_index < game.story_lines.size():
		game._advance_story()
	var dispatch_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "외곽 우편로")
	_expect(dispatch_open, "restoring the addresses opens the outer mail escort briefing")
	if not dispatch_open:
		return
	_press(game.modal, "다리 아래로")
	(game.hud.get_node("SequelBridgeReturn") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("SequelPostReturn") as Button).pressed.emit()
	(game.hud.get_node("SequelVoyageContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "외곽 우편로로" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the restoration checkpoint preserves the original campaign")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	await _escort_outer_mail(game, separate_save, post_hash)

func _escort_outer_mail(game: Game, separate_save: String, post_hash: String) -> void:
	var restored_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "호위 시작")
	await SceneWait.after_preparation(game)
	var arena := game.arena
	arena.set_process(false)
	_expect(arena.escort != null and arena.foes.size() == 3 and arena.foes[0].info.id == "bronze_route_watcher",
		"the escort begins with a new watcher and two supporting enemies")
	await _capture("sequel-outer-mail-start-1.343")
	var start := arena.escort.at
	for step in 60:
		arena.step(1.0 / 60.0)
	_expect(arena.escort.at == start, "the wagon waits for the player's first escort order")
	arena.escort.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "우편 수레가 멈췄습니다") and FileAccess.get_sha256(separate_save) == restored_hash,
		"defeat offers a retry and does not change sequel progress")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	arena = game.arena
	arena.set_process(false)
	arena.follow_wagon()
	var intercepted := false
	var second_wave := false
	for step in 4600:
		if arena.resolved:
			break
		for foe in arena.foes:
			if (foe.info.id == "bronze_route_watcher" and foe.warning > 0 and not intercepted
					and foe.warning_at.distance_to(arena.escort.at) < 22.0
					and arena.heroes[arena.focus].at.distance_to(foe.at) < 345.0):
				await _capture("sequel-outer-mail-warning-1.343")
				arena.cast(0, foe.at)
				intercepted = foe.warning <= 0.0
		arena.step(1.0 / 60.0)
		second_wave = second_wave or (arena.wave == 2 and arena.foes.size() == 3)
	_expect(intercepted and second_wave and arena.won, "a wagon-targeted warning can be interrupted and the two waves can be completed")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "외곽 배달 완료") and FileAccess.get_sha256(separate_save) != restored_hash,
		"victory records the wagon delivery")
	await _capture("sequel-outer-mail-result-1.343")
	_press(game.modal, "다리 아래로")
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "외곽 배달 기록" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the victory returns to the bridge and preserves the first campaign")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "외곽 배달 완료"), "the completed escort opens its result again")
	var outer_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "외곽 우편함으로")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "나루 심부름꾼 하람"), "the completed escort introduces Haram at the outer mailbox")
	if not _hud_has_text(game.modal, "나루 심부름꾼 하람"):
		_press(game.modal, "다리 아래로")
		await SceneWait.after_preparation(game)
		return
	for line in game.story_lines.size():
		game.story_next.pressed.emit()
	_expect(game.modal.get_node("ConfirmOuterLead").disabled, "tracing a lead requires an explicit choice")
	_press(game.modal, "등대섬 발신인")
	_expect(_hud_has_text(game.modal, "출발한 집") and FileAccess.get_sha256(separate_save) == outer_hash,
		"previewing the sender lead describes its evidence without saving")
	_press(game.modal, "쇠사슬 망루")
	_expect(_hud_has_text(game.modal, "통과 기록"), "the watchtower gives a distinct reason to investigate")
	var use_sender := "--reply-upper" in OS.get_cmdline_user_args()
	if use_sender:
		_press(game.modal, "등대섬 발신인")
	var expected_lead := "lighthouse_sender" if use_sender else "chain_tower_log"
	var selected_title := "등대섬 발신인" if use_sender else "쇠사슬 망루"
	await _capture("sequel-outer-reply-choice-1.344")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "이 단서부터 추적")
	_expect(_hud_has_text(game.modal, "추적 단서를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == outer_hash,
		"a failed lead save keeps the delivered checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	var progress := ConfigFile.new()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "outer_lead", "") == expected_lead,
		"retry preserves the last lead selected and saves it with the checkpoint")
	await _capture("sequel-outer-reply-result-1.344")
	_press(game.modal, "다리 아래로")
	await SceneWait.after_preparation(game)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "추적 단서 보기" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the investigation checkpoint resumes from the bridge with part one's save intact")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, selected_title), "reopening the lead shows the original selection")
	var titles := ["등대섬 관리인의 집", "쇠사슬 망루"] if use_sender else ["쇠사슬 망루", "등대섬 관리인의 집"]
	var objects := [["푸른 봉인", "덧문 표시"], ["통과 장부", "쇠사슬 도르래"]] if use_sender else [["통과 장부", "쇠사슬 도르래"], ["푸른 봉인", "덧문 표시"]]
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var first_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, titles[0]) and game.modal.has_node("ConfirmOuterSearch")
	_expect(first_open, "tracking a saved lead opens its own investigation scene")
	if not first_open:
		return
	var lead_hash := FileAccess.get_sha256(separate_save)
	for visit in 2:
		_expect(_hud_has_text(game.modal, titles[visit]), "investigation follows the selected visit order")
		var confirm: Button = game.modal.get_node("ConfirmOuterSearch")
		_press(game.modal, objects[visit][1])
		_expect(confirm.disabled, "one clue cannot finish a location")
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		game.modal.get_node("OuterClue0").gui_input.emit(tap)
		_expect(not confirm.disabled, "an artwork tap records the other clue")
		await _capture("sequel-outer-search-%d-1.345" % visit)
		if visit == 0:
			DirAccess.make_dir_absolute(separate_save + ".tmp")
			confirm.pressed.emit()
			_expect(_hud_has_text(game.modal, "조사를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == lead_hash,
				"a failed investigation save leaves the chosen lead intact")
			DirAccess.remove_absolute(separate_save + ".tmp")
			_press(game.modal, "다시 저장")
			_press(game.modal, "다리 아래로")
			await SceneWait.after_preparation(game)
			game._resume_sequel_checkpoint()
			await SceneWait.after_preparation(game)
			_expect(game.village_next.text == "추적 이어가기", "the first recorded investigation offers the remaining location")
			game.village_next.pressed.emit()
			await SceneWait.after_preparation(game)
			game.story_next.pressed.emit()
			await SceneWait.after_preparation(game)
		else:
			confirm.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "outer_investigation_done"
		and progress.get_value("sequel", "outer_lead", "") == expected_lead and FileAccess.get_sha256(game.save_path) == post_hash,
		"both visits are saved without changing the original lead or the first campaign")
	_expect(_hud_has_text(game.modal, "지워진 종탑"), "the findings converge on the lost bell tower")
	await _capture("sequel-outer-search-result-1.345")
	_press(game.modal, "다리 아래로")
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "조사 기록 보기", "the completed investigation offers its result from the bridge")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "지워진 종탑"), "the final investigation record reopens without repeating the searches")
	var search_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var tower_open := is_instance_valid(game.modal) and game.modal.has_node("RecordLostBellSignal")
	_expect(tower_open, "the investigation record leads to the erased bell tower")
	if not tower_open:
		return
	var record: Button = game.modal.get_node("RecordLostBellSignal")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	_press(game.modal, "시험 타종")
	_expect(record.disabled and _hud_has_text(game.modal, "응답 없음"), "a mismatched signal gives visible feedback without advancing")
	game.modal.get_node("LostBellHammer").gui_input.emit(tap)
	_press(game.modal, "덧문 · 울림 짧음")
	game.modal.get_node("LostBellBody").gui_input.emit(tap)
	_expect(not record.disabled and _hud_has_text(game.modal, "불빛 두 점"), "a low sustained toll draws a visible response")
	_press(game.modal, "덧문 · 울림 김")
	_expect(record.disabled, "adjusting a tested setting requires another trial")
	_press(game.modal, "덧문 · 울림 짧음")
	_press(game.modal, "시험 타종")
	await _capture("sequel-lost-bell-signal-1.346")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	record.pressed.emit()
	_expect(_hud_has_text(game.modal, "응답을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == search_hash,
		"a response save failure keeps the investigation checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "lost_bell_answered"
		and FileAccess.get_sha256(game.save_path) == post_hash, "retry stores the answer only in the sequel save")
	_press(game.modal, "다리 아래로")
	await SceneWait.after_preparation(game)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "종탑 응답 보기", "the solved bell offers a record after resuming")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "해식동굴"), "the saved answer reopens without tuning the bell")
	await _capture("sequel-lost-bell-result-1.346")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var cave_open := game.stage == "sequel_south_sea_cave" and is_instance_valid(game.village)
	_expect(cave_open, "the bell answer leads into a walkable sea cave")
	if not cave_open:
		return
	var cave = game.village
	cave.set_process(false)
	var cave_start: Vector2 = cave.goal
	cave.order(Vector2(650, 564))
	_expect(cave.goal == cave_start, "water taps cannot move the hero off the dry ledge")
	cave.order(Vector2(885, 378))
	_expect(cave.goal == cave_start and cave.objective_resident == 0, "the distant person waits while the lanterns are unchecked")
	cave.order(Vector2(430, 320))
	_expect(cave.resident == 0 and cave.goal != cave_start, "the lantern artwork is a direct approach target")
	for step in 150:
		cave._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	_expect(_hud_has_text(game.modal, "쌍등불") and cave.hero.at.distance_to(cave.meeting_point(0)) < 3.0,
		"the lantern can be examined after approaching it")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_south_sea_cave" and game.village.objective_resident == 1,
		"resuming after the lantern keeps the second objective")
	await _capture("sequel-south-cave-arrival-1.347")
	cave = game.village
	cave.set_process(false)
	game.village_next.pressed.emit()
	for step in 240:
		cave._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	_expect(_hud_has_text(game.modal, "등대지기 소라"), "the next objective reunites Ina with Sora")
	await _capture("sequel-south-cave-sora-1.347")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for line in game.story_lines.size():
		game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "재회를 저장하지 못했습니다"), "a failed reunion save can be retried")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "south_cave_reunion"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the reunion writes only the sequel checkpoint")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "재회 기록 보기", "the finished reunion offers a record without repeating both approaches")
	game.village_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "마지막 피난선"), "the saved story preserves Sora's next lead")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var rescue_open := is_instance_valid(game.arena) and game.stage == "sequel_refuge_lock"
	_expect(rescue_open, "Sora's account opens the final refugee ship encounter")
	if not rescue_open:
		return
	var rescue = game.arena
	rescue.set_process(false)
	_expect(rescue.boss_unit().info.id == "refuge_anchor_warden" and rescue.seal_count() == 2 and rescue.foes.size() == 3,
		"the refugee ship opens with the new boss, two lamps and two escorts")
	await _capture("sequel-refuge-lock-start-1.348")
	for hero in rescue.heroes:
		hero.hp = 0
	rescue.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "피난선"), "refuge ship defeat offers a retry")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	rescue = game.arena
	rescue.set_process(false)
	var routed := false
	var interrupted := false
	var reinforced := false
	for frame in 4500:
		if rescue.resolved:
			break
		var boss = rescue.boss_unit()
		var ina = rescue.heroes[rescue.focus]
		if boss.warning > 0.0 and boss.warning_lane.has_area():
			if not interrupted and ina.at.distance_to(boss.at) <= 340.0 and ina.cooldowns[0] <= 0.0:
				await _capture("sequel-refuge-lock-surge-1.348")
				rescue.cast(0, boss.at)
				interrupted = boss.warning <= 0.0
			elif frame % 5 == 0:
				rescue.evade_ferry_attack()
		if frame % 15 == 0 and rescue.seal_order < 0:
			if rescue.seal_count() > 0:
				routed = rescue.seek_nearest_seal() or routed
			elif interrupted:
				rescue.quick_cast(0)
		rescue.step(1.0 / 60.0)
		reinforced = reinforced or rescue.foes.size() == 4
	_expect(routed and interrupted and reinforced and rescue.won and rescue.seal_count() == 0,
		"lamp routing, Ina's freeze and the reinforcement lead to a fair full victory")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "구조를 저장하지 못했습니다"), "failed rescue save is retryable without combat")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "refuge_ship_rescued"
		and FileAccess.get_sha256(game.save_path) == post_hash, "rescuing the ship leaves part one data intact")
	await _capture("sequel-refuge-lock-result-1.348")
	_press(game.modal, "해식동굴로")
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "피난선 구조 기록", "the cave links back to the saved rescue result")
	game.village_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "마지막 피난선 구조 완료"), "an existing rescue never re-enters the battle")
	_press(game.modal, "새벽 나루로")
	await SceneWait.after_preparation(game)
	var dawn_open := game.stage == "sequel_refuge_dawn" and is_instance_valid(game.village)
	_expect(dawn_open, "a previous rescue opens the dawn harbor")
	if not dawn_open:
		return
	await _capture("sequel-refuge-dawn-arrival-1.349")
	var first_visit := 1 if use_sender else 0
	var harbor = game.village
	harbor.set_process(false)
	harbor.order(harbor.people[first_visit][2])
	for frame in 300:
		harbor._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	_expect(_hud_has_text(game.modal, "해온" if use_sender else "등대지기 소라"), "either harbor resident can be visited first")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "이야기를 저장하지 못했습니다"), "a failed testimony save offers retry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_refuge_dawn" and game.village.visited[first_visit]
		and game.village.objective_resident == 1 - first_visit, "resuming keeps the first story and offers the other resident")
	harbor = game.village
	harbor.set_process(false)
	game.village_next.pressed.emit()
	for frame in 300:
		harbor._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	game.story_next.pressed.emit()
	_expect(game.village_next.text == "귀항 장면 보기", "both conversations are required to view the homecoming scene")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "세 척"), "the finished rescue shows the three boats homecoming")
	await _capture("sequel-refuge-dawn-homecoming-1.349")
	for line in game.story_lines.size():
		game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "refuge_homecoming_recorded"
		and FileAccess.get_sha256(game.save_path) == post_hash, "homecoming closes in the sequel save only")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.hud.has_node("RefugeHomecomingReplay") and not game.village.visited.has(false),
		"the harbor reopens both completed visits and the cinematic record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var north_open := is_instance_valid(game.modal) and game.modal.has_node("NorthSluiceGate")
	_expect(north_open, "the completed homecoming gives direct access to the north sluice")
	if not north_open:
		return
	var north_hash := FileAccess.get_sha256(separate_save)
	var touch_gate := InputEventMouseButton.new()
	touch_gate.button_index = MOUSE_BUTTON_LEFT
	game.modal.get_node("NorthSluiceGate").gui_input.emit(touch_gate)
	_expect(_hud_has_text(game.modal, "철문이 잠겨") and FileAccess.get_sha256(separate_save) == north_hash,
		"the unbalanced iron gate blocks entry")
	_press(game.modal, "물높이 맞추기")
	_expect(_hud_has_text(game.modal, "유입을 먼저"), "the leveling lever cannot be used while inlet water flows")
	game.modal.get_node("NorthSluiceInlet").gui_input.emit(touch_gate)
	_press(game.modal, "물높이 맞추기")
	_expect(_hud_has_text(game.modal, "높이차 없음"), "closing the inlet allows equalization")
	_press(game.modal, "유입 다시 열기")
	_expect(_hud_has_text(game.modal, "높이차 있음"), "reopening the inlet invalidates the equalization")
	_press(game.modal, "유입 닫기")
	_press(game.modal, "물높이 맞추기")
	await _capture("sequel-north-sluice-ready-1.350")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "철문 올리기")
	_expect(_hud_has_text(game.modal, "수문 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == north_hash,
		"a failed gate save preserves the homecoming checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "제4부두") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "north_sluice_passed"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the open gate records the new lead in the sequel save")
	await _capture("sequel-north-sluice-passed-1.350")
	game.story_next.pressed.emit()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 수문 기록", "continuing offers the discovery without repeating the puzzle")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "제4부두"), "a saved north sluice record reopens")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var pier_open := game.stage == "sequel_fourth_wharf" and is_instance_valid(game.village)
	_expect(pier_open, "the opened north sluice leads to the walkable Fourth Wharf")
	if not pier_open:
		return
	var pier = game.village
	pier.set_process(false)
	var arrival: Vector2 = pier.goal
	pier.order(Vector2(620, 552))
	_expect(pier.goal == arrival, "the wharf rejects a destination in the water")
	pier.order(pier.people[1][2])
	_expect(pier.goal == arrival and pier.objective_resident == 0, "Yeonwoo waits for the forwarding envelope to be checked")
	pier.order(Vector2(463, 330))
	for frame in 240:
		pier._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	_expect(_hud_has_text(game.modal, "빈 인장"), "tapping the dispatch box approaches and finds its empty seal")
	game.story_next.pressed.emit()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_fourth_wharf" and game.village.objective_resident == 1,
		"the saved dispatch box resumes next to the second objective")
	await _capture("sequel-fourth-wharf-search-1.351")
	pier = game.village
	pier.set_process(false)
	game.village_next.pressed.emit()
	for frame in 260:
		pier._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	_expect(_hud_has_text(game.modal, "기록지기 연우"), "the shortcut walks to the records keeper")
	await _capture("sequel-fourth-wharf-yeonwoo-1.351")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for line in game.story_lines.size():
		game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "증언을 저장하지 못했습니다"), "a testimony save can be retried without walking again")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "fourth_wharf_testimony"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the forwarding testimony is stored separately from part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	game.village_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "봉인 창고"), "the testimony reopens with the warehouse lead")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var warehouse_open := game.stage == "sequel_sealed_warehouse" and is_instance_valid(game.arena)
	_expect(warehouse_open, "Yeonwoo's testimony opens the sealed warehouse encounter")
	if not warehouse_open:
		return
	var warehouse = game.arena
	warehouse.set_process(false)
	_expect(warehouse.foes[0].info.id == "seal_overseer" and warehouse.foes.size() == 3 and warehouse.seal_count() == 2,
		"the warehouse begins with the overseer, two guards and two seals")
	await _capture("sequel-sealed-warehouse-start-1.352")
	for foe in warehouse.foes:
		foe.hp = 0
	warehouse.step(1.0 / 60.0)
	_expect(not warehouse.resolved, "clearing the first enemies does not bypass the sealed letters")
	for hero in warehouse.heroes:
		hero.hp = 0
	warehouse.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "편지를 되찾지 못했습니다"), "the warehouse offers a retry after defeat")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	warehouse = game.arena
	warehouse.set_process(false)
	var ward_break := false
	var first_guard := false
	var second_guard := false
	for frame in 5200:
		if warehouse.resolved:
			break
		var overseer = warehouse.foes[0]
		var lead = warehouse.heroes[warehouse.focus]
		if not ward_break and overseer.warning_mutes and overseer.warning > 0.0 and lead.at.distance_to(overseer.at) < 345.0 and lead.cooldowns[0] <= 0.0:
			await _capture("sequel-sealed-warehouse-silence-1.352")
			warehouse.cast(0, overseer.at)
			ward_break = overseer.warning <= 0.0
		if frame % 15 == 0 and warehouse.seal_order < 0:
			if warehouse.seal_count() > 0:
				warehouse.seek_nearest_seal()
			elif ward_break:
				warehouse.quick_cast(0)
		warehouse.step(1.0 / 60.0)
		first_guard = first_guard or (warehouse.seal_count() == 1 and warehouse.foes.size() == 4)
		second_guard = second_guard or (warehouse.seal_count() == 0 and warehouse.foes.size() == 5)
	_expect(ward_break and first_guard and second_guard and warehouse.won, "a full battle interrupts silence, unlocks both reinforcements and wins")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "회수를 저장하지 못했습니다"), "the rescue of the letters offers a save retry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "warehouse_mail_recovered"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the warehouse victory stores sequel progress only")
	await _capture("sequel-sealed-warehouse-result-1.352")
	_press(game.modal, "제4부두로")
	await SceneWait.after_preparation(game)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	game.village_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "편지 회수 완료"), "the wharf reopens the warehouse result instead of restarting combat")
	_press(game.modal, "본청으로")
	await SceneWait.after_preparation(game)
	var bureau_open := is_instance_valid(game.modal) and game.modal.has_node("SubmitBureauOrder")
	_expect(bureau_open, "the recovered order takes the player to headquarters")
	if not bureau_open:
		return
	var submit: Button = game.modal.get_node("SubmitBureauOrder")
	var intact_hash := FileAccess.get_sha256(separate_save)
	var tap_document := InputEventMouseButton.new()
	tap_document.button_index = MOUSE_BUTTON_LEFT
	game.modal.get_node("BureauSignedOrder").gui_input.emit(tap_document)
	_expect(submit.disabled and _hud_has_text(game.modal, "사흘"), "the original is readable but needs the draft to compare it with")
	_press(game.modal, "보류 초안")
	_press(game.modal, "이 문서 제시")
	_expect(_hud_has_text(game.modal, "결재 인장이 없습니다") and FileAccess.get_sha256(separate_save) == intact_hash,
		"an unapproved draft explains the error without recording progress")
	_press(game.modal, "결재 원본")
	await _capture("sequel-bureau-order-1.353")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "이 문서 제시")
	_expect(_hud_has_text(game.modal, "대조를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == intact_hash,
		"a failed order save leaves the warehouse result intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "감찰관 류진") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "bureau_order_verified"
		and FileAccess.get_sha256(game.save_path) == post_hash, "retry opens the testimony and stores sequel progress only")
	await _capture("sequel-bureau-testimony-1.353")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "본청 증언 보기", "resuming opens the testimony without requiring another comparison")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	for line in game.story_lines.size() - 1:
		game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "인장실"), "the testimony identifies the next lead")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var press_room_open := is_instance_valid(game.modal) and game.modal.has_node("ReadStampImpression")
	_expect(press_room_open, "Ryujin's key opens the impression room")
	if not press_room_open:
		return
	var witness_hash := FileAccess.get_sha256(separate_save)
	var read_imprint: Button = game.modal.get_node("ReadStampImpression")
	var tap_press := InputEventMouseButton.new()
	tap_press.button_index = MOUSE_BUTTON_LEFT
	_expect(read_imprint.disabled, "the imprint cannot be read with both original settings")
	var lamp_first := "--reply-upper" in OS.get_cmdline_user_args()
	var first_target := "StampDeskLamp" if lamp_first else "StampScrewPress"
	game.modal.get_node(first_target).gui_input.emit(tap_press)
	_expect(read_imprint.disabled, "either device alone leaves part of the impression hidden")
	_press(game.modal, "압인기 들어 올리기" if lamp_first else "등불 옆으로 돌리기")
	_expect(not read_imprint.disabled and _hud_has_text(game.modal, "두 줄"), "both settings reveal two lines without requiring a fixed order")
	_press(game.modal, "등불 원위치")
	_expect(read_imprint.disabled, "reversing an adjustment hides the evidence again")
	_press(game.modal, "등불 옆으로 돌리기")
	await _capture("sequel-bureau-press-ready-1.354")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("StampImpressionSheet").gui_input.emit(tap_press)
	_expect(_hud_has_text(game.modal, "압인 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == witness_hash,
		"a failed imprint save preserves the testimony checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "중앙 조수탑") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "bureau_impression_recorded"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the imprint records the tide tower lead only in the sequel")
	await _capture("sequel-bureau-press-result-1.354")
	game.story_next.pressed.emit()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "인장실 기록 보기", "continuing links to the saved imprint")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "중앙 조수탑"), "the imprint can be reread without operating either device")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var tide_open := game.stage == "sequel_central_tide_tower" and is_instance_valid(game.arena)
	_expect(tide_open, "the imprint leads to a central tide tower battle")
	if not tide_open:
		return
	var tower = game.arena
	tower.set_process(false)
	_expect(tower.bell != null and tower.foes.size() == 3 and tower.foes[0].info.id == "tide_clock_guardian",
		"the guardian starts with two escorts and a wide charge attack")
	for hero in tower.heroes:
		hero.hp = 0
	tower.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "조수탑"), "defeat offers a tower retry")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	tower = game.arena
	tower.set_process(false)
	var pulse_stopped := false
	for frame in 5100:
		if tower.resolved:
			break
		var target = tower.foes[0]
		var navigator = tower.heroes[tower.focus]
		if tower.bell.charge_left > 0.0 and navigator.at.distance_to(target.at) < 340.0 and navigator.cooldowns[0] <= 0.0:
			if not pulse_stopped:
				await _capture("sequel-central-tide-charge-1.355")
			tower.cast(0, target.at)
			pulse_stopped = pulse_stopped or tower.bell.charge_left == 0.0
		elif frame == 0:
			tower.move_on_ground(Vector2(575, 393))
		elif frame % 20 == 0 and pulse_stopped:
			tower.quick_cast(0)
		tower.step(1.0 / 60.0)
	_expect(pulse_stopped and tower.won, "Ina can interrupt the pulse and win a full tower battle")
	await create_timer(0.9).timeout
	_expect(is_instance_valid(game.modal) and game.modal.has_node("TideTowerBrake") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "tide_tower_cleared", "victory opens the brake without stopping it automatically")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.modal.has_node("TideTowerBrake"), "the cleared battle resumes at the brake")
	await _capture("sequel-central-tide-brake-1.355")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	var tap_brake := InputEventMouseButton.new()
	tap_brake.button_index = MOUSE_BUTTON_LEFT
	game.modal.get_node("TideTowerBrake").gui_input.emit(tap_brake)
	_expect(_hud_has_text(game.modal, "정지를 저장하지 못했습니다"), "brake save failure can be retried")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "파란 다리") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "tide_tower_stopped"
		and FileAccess.get_sha256(game.save_path) == post_hash, "manual shutdown records the next destination only in the sequel")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var recall_open := game.stage == "sequel_blue_bridge_recall" and is_instance_valid(game.village)
	_expect(recall_open, "the stopped tower returns Leon to the Blue Bridge")
	if not recall_open:
		return
	var recall = game.village
	recall.set_process(false)
	var recall_start: Vector2 = recall.hero.at
	recall.order(Vector2(947, 331))
	_expect(recall.goal == recall_start and recall.objective_resident == 0, "the notice awaits Haeeon's address")
	recall.order(recall.people[0][2])
	for frame in 280:
		recall._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	_expect(_hud_has_text(game.modal, "파란 다리 04"), "Haeeon identifies the registered house")
	game.story_next.pressed.emit()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_blue_bridge_recall" and game.village.objective_resident == 1, "continuing resumes at the remaining notice")
	recall = game.village
	recall.set_process(false)
	game.village_next.pressed.emit()
	for frame in 280:
		recall._process(1.0 / 60.0)
		if is_instance_valid(game.modal):
			break
	var notice_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "파란 다리 06")
	_expect(_hud_has_text(game.modal, "집 번호") and FileAccess.get_sha256(separate_save) == notice_hash, "the wrong house number cannot cancel the order")
	_press(game.modal, "물잠긴 골목 04")
	_expect(_hud_has_text(game.modal, "구역") and FileAccess.get_sha256(separate_save) == notice_hash, "the matching number in a different district is also rejected")
	await _capture("sequel-blue-bridge-recall-notice-1.356")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "파란 다리 04")
	_expect(_hud_has_text(game.modal, "철회를 저장하지 못했습니다"), "a failed cancellation offers a retry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "수신 원부") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "bridge_recall_cancelled"
		and FileAccess.get_sha256(game.save_path) == post_hash, "cancellation preserves the bridge address and part one")
	await _capture("sequel-blue-bridge-recall-result-1.356")
	_press(game.modal, "다리로")
	game.village_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "수신 원부"), "the cancelled order can be read again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var incoming_open := is_instance_valid(game.modal) and game.modal.has_node("HoldIncomingCopies")
	_expect(incoming_open, "the cancelled bridge order leads to the incoming ledger")
	if not incoming_open:
		return
	var incoming_hash := FileAccess.get_sha256(separate_save)
	var pending: Button = game.modal.get_node("IncomingPending")
	var retired: Button = game.modal.get_node("IncomingCancelled")
	var resend: Button = game.modal.get_node("IncomingRetry")
	var hold: Button = game.modal.get_node("HoldIncomingCopies")
	_expect(hold.disabled, "nothing is selected initially")
	resend.pressed.emit()
	hold.pressed.emit()
	_expect(_hud_has_text(game.modal, "대기 중인 건이 더") and FileAccess.get_sha256(separate_save) == incoming_hash,
		"holding just one pending copy does not advance")
	pending.pressed.emit()
	retired.pressed.emit()
	hold.pressed.emit()
	_expect(_hud_has_text(game.modal, "철회가 끝난 기록") and retired.button_pressed, "an already cancelled record remains selected for correction")
	retired.pressed.emit()
	_expect(not retired.button_pressed and pending.button_pressed and resend.button_pressed, "correcting one selection keeps the other two")
	await _capture("sequel-incoming-ledger-selection-1.357")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	hold.pressed.emit()
	_expect(_hud_has_text(game.modal, "보류를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == incoming_hash,
		"a failed ledger save keeps the bridge cancellation checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "수송선 정박장") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "incoming_copies_held"
		and FileAccess.get_sha256(game.save_path) == post_hash, "both holds and the next lead are recorded only in the sequel")
	await _capture("sequel-incoming-ledger-result-1.357")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "수신 원부 기록", "continuing offers the receipt without repeating the selection")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "수송선 정박장"), "the final ledger record reopens")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var mooring_open := is_instance_valid(game.modal) and game.modal.has_node("HoldMooringCargo")
	_expect(mooring_open, "the previous ledger checkpoint opens the transport mooring")
	if not mooring_open:
		return
	var mooring_hash := FileAccess.get_sha256(separate_save)
	var cargo_submit: Button = game.modal.get_node("HoldMooringCargo")
	_expect(cargo_submit.disabled, "cargo hold requires inspecting a load first")
	_press(game.modal, "주황 천")
	_expect(_hud_has_text(game.modal, "동쪽 창고 07") and FileAccess.get_sha256(separate_save) == mooring_hash,
		"reading an orange manifest does not submit or save")
	cargo_submit.pressed.emit()
	_expect(_hud_has_text(game.modal, "물잠긴 골목 02가 빠져") and FileAccess.get_sha256(separate_save) == mooring_hash,
		"single-address cargo is rejected")
	_press(game.modal, "회녹색 천")
	cargo_submit.pressed.emit()
	_expect(_hud_has_text(game.modal, "동쪽 창고 07이 빠져"), "the other incorrect load explains which address is missing")
	var blue: Button = game.modal.get_node("MooringCargoBlue")
	blue.pressed.emit()
	_expect(_hud_has_text(game.modal, "동쪽 창고 07 · 물잠긴 골목 02") and not cargo_submit.disabled,
		"the large illustrated tap target reads both addresses")
	await _capture("sequel-transport-mooring-manifest-1.358")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	cargo_submit.pressed.emit()
	_expect(_hud_has_text(game.modal, "적재 보류를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == mooring_hash, "a failed hold preserves the ledger checkpoint")
	_press(game.modal, "돌아가기")
	cargo_submit = game.modal.get_node_or_null("HoldMooringCargo")
	_expect(cargo_submit != null and not cargo_submit.disabled
		and _hud_has_text(game.modal, "동쪽 창고 07 · 물잠긴 골목 02"),
		"back from a save error restores the selected cargo")
	if cargo_submit == null:
		DirAccess.remove_absolute(separate_save + ".tmp")
		return
	cargo_submit.pressed.emit()
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "북쪽 부표") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "mooring_cargo_held"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the hold and the next destination are recorded only in the sequel")
	await _capture("sequel-transport-mooring-result-1.358")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "정박장 기록", "continuing offers the mooring record directly")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "북쪽 부표"), "the final mooring record reopens")
	var patrol_entry_hash := FileAccess.get_sha256(separate_save)
	_expect(game.story_next.text == "전투 시작", "the mooring record labels the next action as combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var patrol_open := game.stage == "sequel_mooring_patrol" and is_instance_valid(game.arena)
	_expect(patrol_open, "the held cargo leads into a playable recovery bureau patrol before the buoy")
	if not patrol_open:
		return
	var patrol := game.arena
	patrol.set_process(false)
	_expect(patrol.foes.size() == 5 and patrol.heroes[1].info.id == "ina" and game.objective.text.contains("검표대"),
		"the pier fight opens with five threats, Ina and a readable objective")
	await _capture("sequel-mooring-patrol-1.608")
	var archer := patrol.foes[3]
	var archer_button := game.hud.get_node_or_null("MooringArcherTarget") as Button
	_expect(archer_button != null and archer_button.visible and game.objective.text.contains("뒤쪽 사수 지정"),
		"the mooring objective points to a visible touch shortcut")
	if archer_button != null:
		await _capture("sequel-mooring-archer-target-1.622")
		archer_button.button_down.emit()
		archer_button.pressed.emit()
		_expect(archer.info.id == "canal_archer" and patrol.order_target == archer and archer.info.name in archer_button.accessibility_name,
			"one touch targets the rear archer and identifies the enemy to accessible input")
		patrol.order_attack(null)
		archer_button.button_down.emit()
		archer.hp = 0
		game._refresh_battle()
		archer_button.pressed.emit()
		_expect(not archer_button.visible and patrol.order_target == null and game.objective.text.contains("남은 검표대"),
			"an eliminated archer hides the shortcut and a stale release never targets another foe")
	for hero in patrol.heroes:
		patrol._deal(hero, hero.hp + 10000, "검표대의 검격")
	patrol.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "정박장을 확보하지 못했습니다") and FileAccess.get_sha256(separate_save) == patrol_entry_hash,
		"patrol defeat preserves the cargo checkpoint")
	var defeat := game.modal
	_expect(_hud_has_text(defeat, "검표대의 검격") and _hud_has_text(defeat, "뒤쪽 사수를 노리세요"),
		"the patrol result preserves the attack and the next tactic together")
	await _capture("sequel-mooring-defeat-1.619")
	var help_button := defeat.get_node_or_null("BattleHelpButton") as Button
	_expect(help_button != null, "the patrol defeat offers a dedicated guide")
	if help_button != null:
		help_button.pressed.emit()
		var guide := game.modal.get_node("BattleHelp")
		_expect(_hud_has_text(guide, "썰물 매듭") and _hud_has_text(guide, "뒤쪽 사수"),
			"the patrol guide explains freezing the front line and targeting the rear")
		_press(guide, "뒤로")
		_expect(game.modal == defeat and help_button.has_focus() and patrol.resolved,
			"closing the patrol guide restores focus to the same defeat")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	patrol = game.arena
	patrol.set_process(false)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for frame in 4500:
		if patrol.resolved:
			break
		if frame % 15 == 0:
			for slot in 3:
				patrol.quick_cast(slot)
		patrol.step(1.0 / 60.0)
	_expect(patrol.won, "the new fight can be won with ordinary skills")
	var victory := game.page.get_node_or_null("SequelVictoryBanner") as Panel
	_expect(victory != null and _hud_has_text(victory, "북쪽 부표"), "the patrol victory tells the player to head to the north buoy")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "전투 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == patrol_entry_hash,
		"a blocked victory write keeps the cargo checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "mooring_patrol_cleared",
		"saving the victory records the new checkpoint without fighting again")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 부표로", "continuing after a patrol victory goes straight to the buoy")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var buoy_open := is_instance_valid(game.modal) and game.modal.has_node("NorthBuoyLens")
	_expect(buoy_open, "the saved victory leads to the north buoy")
	if not buoy_open:
		return
	var buoy_hash := FileAccess.get_sha256(separate_save)
	var lens: Button = game.modal.get_node("NorthBuoyLens")
	var horn: Button = game.modal.get_node("NorthBuoyHorn")
	horn.pressed.emit()
	_expect(_hud_has_text(game.modal, "파도 소리") and FileAccess.get_sha256(separate_save) == buoy_hash,
		"listening with the lens unaligned cannot advance")
	lens.pressed.emit()
	_expect(_hud_has_text(game.modal, "수면 아래") and FileAccess.get_sha256(separate_save) == buoy_hash,
		"direct lens interaction redirects the light without saving")
	_press(game.modal, "렌즈 원위치")
	horn.pressed.emit()
	_expect(_hud_has_text(game.modal, "파도 소리"), "restoring the lens removes the signal")
	_press(game.modal, "렌즈 돌리기")
	await _capture("sequel-north-buoy-aligned-1.359")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "나팔 듣기")
	_expect(_hud_has_text(game.modal, "답신을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == buoy_hash,
		"a failed reply write preserves the mooring checkpoint")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "수면 아래") and game.modal.has_node("NorthBuoyHorn"),
		"back from a save error preserves the redirected lens")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "나팔 듣기")
	_expect(_hud_has_text(game.modal, "가라앉은 배달소") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "north_buoy_replied"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the reply and its next lead are recorded only in the sequel")
	await _capture("sequel-north-buoy-reply-1.359")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "부표 답신 기록", "continuing offers the buoy reply directly")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "가라앉은 배달소"), "the saved reply reopens without touching the lens again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var post_room_open := is_instance_valid(game.modal) and game.modal.has_node("SunkenPostRoute")
	_expect(post_room_open, "the saved buoy reply leads to the sunken post office")
	if not post_room_open:
		return
	var sunken_hash := FileAccess.get_sha256(separate_save)
	var route_button: Button = game.modal.get_node("SunkenPostRoute")
	_expect(route_button.disabled, "the return route requires both clues")
	var keeper_target: Button = game.modal.get_node("SunkenPostKeeper")
	keeper_target.pressed.emit()
	_expect(_hud_has_text(game.modal, "수신인은 살아") and route_button.disabled, "Narin can be approached first")
	_press(game.modal, "부표로")
	await SceneWait.after_preparation(game)
	var buoy_returned := is_instance_valid(game.story_next) and _hud_has_text(game.modal, "가라앉은 배달소")
	_expect(buoy_returned, "leaving the investigation reopens the buoy reply")
	if not buoy_returned:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	route_button = game.modal.get_node("SunkenPostRoute")
	_press(game.modal, "보관함")
	_expect(_hud_has_text(game.modal, "동쪽 창고 07") and route_button.disabled
		and FileAccess.get_sha256(separate_save) == sunken_hash, "reading the rack first offers the other clue without saving")
	_press(game.modal, "나린에게 묻기")
	_expect(not route_button.disabled and FileAccess.get_sha256(separate_save) == sunken_hash,
		"the labeled buttons also unlock the route after both clues")
	await _capture("sequel-sunken-post-investigate-1.360")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	route_button.pressed.emit()
	_expect(_hud_has_text(game.modal, "우편로를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == sunken_hash, "a failed write preserves the buoy checkpoint")
	_press(game.modal, "돌아가기")
	route_button = game.modal.get_node("SunkenPostRoute")
	_expect(not route_button.disabled, "leaving the save error restores both clues")
	DirAccess.remove_absolute(separate_save + ".tmp")
	route_button.pressed.emit()
	_expect(_hud_has_text(game.modal, "귀환 우편로") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "sunken_post_route_marked"
		and FileAccess.get_sha256(game.save_path) == post_hash, "both clues lead to a sequel-only checkpoint")
	await _capture("sequel-sunken-post-result-1.360")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "배달소 기록", "continuing offers the sunken post record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "귀환 우편로"), "the saved route reopens without repeating either clue")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var return_route_open := is_instance_valid(game.modal) and game.modal.has_node("ReturnPostGate")
	_expect(return_route_open, "the post office record leads to the return route gate")
	if not return_route_open:
		return
	var return_hash := FileAccess.get_sha256(separate_save)
	var return_gate: Button = game.modal.get_node("ReturnPostGate")
	return_gate.pressed.emit()
	_expect(_hud_has_text(game.modal, "수압이 높아") and FileAccess.get_sha256(separate_save) == return_hash,
		"opening the gate under pressure is blocked")
	_press(game.modal, "수압 낮추기")
	_expect(_hud_has_text(game.modal, "수압 안정") and FileAccess.get_sha256(separate_save) == return_hash,
		"relieving pressure prepares the gate without saving")
	await _capture("sequel-return-post-route-ready-1.361")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	return_gate.pressed.emit()
	_expect(_hud_has_text(game.modal, "수문을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == return_hash, "a failed gate save preserves the previous milestone")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "수압 안정"), "returning from a save error preserves pressure relief")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "수문 열기")
	_expect(_hud_has_text(game.modal, "해안 분기소") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "return_post_gate_opened"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the open gate is saved without changing part one")
	await _capture("sequel-return-post-route-open-1.361")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "귀환 우편로 기록", "continuing offers the opened gate record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "해안 분기소"), "the open passage reappears without operating the wheel")
	_expect(game.story_next.text == "전투 시작", "the opened gate record labels the next action as combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var post_route_guard := game.arena
	var route_guard_open := is_instance_valid(post_route_guard) and game.stage == "sequel_return_post_guard"
	_expect(route_guard_open, "opening the gate leads to a playable lamp battle before the sorting station")
	if not route_guard_open:
		return
	post_route_guard.set_process(false)
	var route_guard_hash := FileAccess.get_sha256(separate_save)
	_expect(post_route_guard.seal_count() == 2 and post_route_guard.foes.size() == 3
		and post_route_guard.tide_watcher_protected(post_route_guard.foes[0])
		and post_route_guard.tide_watcher_protected(post_route_guard.foes[1]) and game.canal_seal_button.visible,
		"both watchers start shielded and the lamp shortcut is visible")
	await _capture("sequel-return-post-guard-1.614")
	var lamp_button := game.canal_seal_button
	var first_lamp := post_route_guard.seal_shortcut_target()
	var first_watcher := post_route_guard.foes[first_lamp]
	_expect(lamp_button.text == Arena.tide_lamp_side(first_lamp) + " 표지등으로"
		and first_watcher.info.name in lamp_button.accessibility_description,
		"the post route shortcut names the selected lamp and protected watcher")
	var route_tap := InputEventMouseButton.new()
	route_tap.position = lamp_button.get_global_rect().get_center()
	route_tap.button_index = MOUSE_BUTTON_LEFT
	route_tap.pressed = true
	root.push_input(route_tap, true)
	var route_leader := post_route_guard.heroes[post_route_guard.focus]
	first_watcher.warning_at = post_route_guard._seal_approach(first_lamp)
	first_watcher.warning_radius = 24.0
	first_watcher.warning = route_leader.at.distance_to(first_watcher.warning_at) / float(route_leader.info.speed) + 0.2
	route_tap.pressed = false
	root.push_input(route_tap, true)
	game._refresh_battle()
	_expect(post_route_guard.seal_order < 0 and lamp_button.text == Arena.tide_lamp_side(1 - first_lamp) + " 표지등으로",
		"an incoming attack changes the post route preview without redirecting a held press")
	first_watcher.warning = 0.0
	game._refresh_battle()
	lamp_button.pressed.emit()
	post_route_guard._open_seal()
	game.cue_timeout = 0.0
	game._refresh_battle()
	var lit_badge := post_route_guard._displayed_seal_badge(first_lamp)
	_expect(post_route_guard.seal_count() == 1 and not post_route_guard.tide_watcher_protected(first_watcher)
		and lamp_button.text == Arena.tide_lamp_side(1 - first_lamp) + " 표지등으로",
		"the first lamp exposes its watcher and keeps the other lamp available")
	await _capture("sequel-return-post-lamp-attack-1.628")
	_expect(post_route_guard.order(lit_badge.get_center()) == Arena.FieldOrder.ATTACK and post_route_guard.order_target == first_watcher,
		"tapping the lit lamp badge targets its exposed watcher")
	for hero in post_route_guard.heroes:
		hero.hp = 0
	post_route_guard.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "귀환 우편로를 확보하지 못했습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == route_guard_hash, "defeat retains the open gate and offers tactical help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	post_route_guard = game.arena
	post_route_guard.set_process(false)
	game.canal_seal_button.pressed.emit()
	_expect(post_route_guard.seal_order >= 0, "the existing one-touch shortcut starts movement to a lamp")
	var exposed_one_watcher := false
	for frame in 5000:
		if post_route_guard.resolved:
			break
		if frame % 10 == 0 and not post_route_guard.evade_tide_attack():
			if post_route_guard.seal_count() > 0 and post_route_guard.seal_order < 0:
				post_route_guard.seek_nearest_seal()
			for slot in 3:
				post_route_guard.quick_cast(slot)
		post_route_guard.step(1.0 / 60.0)
		if post_route_guard.seal_count() == 1:
			exposed_one_watcher = post_route_guard.foes.size() == 4 and (
				post_route_guard.tide_watcher_protected(post_route_guard.foes[0]) != post_route_guard.tide_watcher_protected(post_route_guard.foes[1]))
	_expect(exposed_one_watcher and post_route_guard.won and post_route_guard.seal_count() == 0,
		"the first lamp exposes one watcher and brings one reinforcement, and both lamps lead to victory")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "통로 확보를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == route_guard_hash,
		"a blocked victory write keeps the opened gate")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "return_post_guard_cleared",
		"retrying the write saves the victory without another battle")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "해안 분기소로", "continue offers the dispatch station after the saved fight")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var junction_open := is_instance_valid(game.modal) and game.modal.has_node("CoastalDispatchSend")
	_expect(junction_open, "the saved victory leads to the coastal dispatch station")
	if not junction_open:
		return
	var junction_hash := FileAccess.get_sha256(separate_save)
	var dispatch_button: Button = game.modal.get_node("CoastalDispatchSend")
	var east_slot: Button = game.modal.get_node("CoastalDispatchEast")
	var alley_slot: Button = game.modal.get_node("CoastalDispatchAlley")
	east_slot.pressed.emit()
	_expect(dispatch_button.disabled and _hud_has_text(game.modal, "편지를 먼저"), "a mailbox requires a selected letter")
	_press(game.modal, "동쪽 창고 07 편지")
	alley_slot.pressed.emit()
	_expect(_hud_has_text(game.modal, "주소가 다릅니다") and FileAccess.get_sha256(separate_save) == junction_hash,
		"the wrong mailbox does not consume the letter")
	east_slot.pressed.emit()
	_expect(dispatch_button.disabled and _hud_has_text(game.modal, "물잠긴 골목 02 편지가 선택"), "the other letter is selected after sorting the first")
	alley_slot.pressed.emit()
	_expect(not dispatch_button.disabled and FileAccess.get_sha256(separate_save) == junction_hash, "sorting both letters unlocks dispatch without saving early")
	await _capture("sequel-coastal-dispatch-sorted-1.362")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	dispatch_button.pressed.emit()
	_expect(_hud_has_text(game.modal, "발송을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == junction_hash,
		"a failed dispatch preserves the opened route checkpoint")
	_press(game.modal, "돌아가기")
	dispatch_button = game.modal.get_node("CoastalDispatchSend")
	_expect(not dispatch_button.disabled, "returning from a save error restores both sorted letters")
	DirAccess.remove_absolute(separate_save + ".tmp")
	dispatch_button.pressed.emit()
	_expect(_hud_has_text(game.modal, "수신 확인") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "coastal_letters_dispatched"
		and FileAccess.get_sha256(game.save_path) == post_hash, "dispatch advances only the sequel save")
	await _capture("sequel-coastal-dispatch-result-1.362")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "재발송 기록", "continuing offers the dispatch record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "수신 확인"), "the dispatch record reopens without sorting again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var east_receipt_open := is_instance_valid(game.modal) and game.modal.has_node("EastWarehouseSaebom")
	_expect(east_receipt_open, "the dispatch record leads to East Warehouse 07")
	if not east_receipt_open:
		return
	var east_hash := FileAccess.get_sha256(separate_save)
	var saebom: Button = game.modal.get_node("EastWarehouseSaebom")
	saebom.pressed.emit()
	_expect(_hud_has_text(game.modal, "아버지") and FileAccess.get_sha256(separate_save) == east_hash,
		"the letter handoff opens Saebom's story without saving early")
	await _capture("sequel-east-warehouse-handoff-1.363")
	_press(game.modal, "잠시만요")
	_expect(game.modal.has_node("EastWarehouseSaebom") and FileAccess.get_sha256(separate_save) == east_hash,
		"returning before the receipt preserves the dispatch checkpoint")
	_press(game.modal, "새봄에게 편지 건네기")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "수신증을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == east_hash,
		"a failed receipt save preserves the dispatch record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "수리 공방") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "east_warehouse_received"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the receipt and new lead are saved only in the sequel")
	await _capture("sequel-east-warehouse-receipt-1.363")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "동쪽 창고 수신증", "continuing offers the receipt")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "수리 공방"), "the receipt opens without repeating the handoff")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var workshop_open := is_instance_valid(game.modal) and game.modal.has_node("RepairWorkshopHani")
	_expect(workshop_open, "the warehouse receipt leads to the repair workshop")
	if not workshop_open:
		return
	var workshop_hash := FileAccess.get_sha256(separate_save)
	var hani: Button = game.modal.get_node("RepairWorkshopHani")
	hani.pressed.emit()
	_expect(_hud_has_text(game.modal, "수문 도면") and FileAccess.get_sha256(separate_save) == workshop_hash,
		"Hani recognizes the plans without writing a receipt yet")
	_press(game.modal, "잠시만요")
	_expect(game.modal.has_node("RepairWorkshopHani"), "the handoff can be cancelled before confirmation")
	game.story_next.pressed.emit()
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "수신을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == workshop_hash,
		"a failed write preserves the first delivery")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "두 주소") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "repair_workshop_received"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the second receipt completes both deliveries only in the sequel")
	await _capture("sequel-repair-workshop-receipt-1.364")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "두 주소 배달 기록", "continuing offers the completed delivery record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "두 주소"), "the final receipt reopens without repeating the handoff")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var alley_open := is_instance_valid(game.modal) and game.modal.has_node("AlleyDrainWheel")
	_expect(alley_open, "the two deliveries lead to the flooded alley")
	if not alley_open:
		return
	var alley_hash := FileAccess.get_sha256(separate_save)
	var drain_wheel: Button = game.modal.get_node("AlleyDrainWheel")
	drain_wheel.pressed.emit()
	_expect(_hud_has_text(game.modal, "도면부터") and FileAccess.get_sha256(separate_save) == alley_hash,
		"the drain warns when used before the plans are checked")
	_press(game.modal, "도면 확인")
	_expect(_hud_has_text(game.modal, "골목 전용 배수로") and FileAccess.get_sha256(separate_save) == alley_hash,
		"checking the blueprint reveals the outlet without saving")
	await _capture("sequel-alley-drain-ready-1.365")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	drain_wheel.pressed.emit()
	_expect(_hud_has_text(game.modal, "복구를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == alley_hash,
		"a failed restoration leaves both delivery receipts intact")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "골목 전용 배수로"), "the blueprint stays checked after a save error")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "배수로 열기")
	_expect(_hud_has_text(game.modal, "돌길") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "alley_drained"
		and FileAccess.get_sha256(game.save_path) == post_hash, "draining the alley saves only the sequel")
	await _capture("sequel-alley-drain-result-1.365")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "골목 복구 기록", "continue offers the restored alley")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "돌길"), "the restored view reopens without operating the drain again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var register_open := is_instance_valid(game.modal) and game.modal.has_node("CoastalRegisterBook")
	_expect(register_open, "the restored alley leads to the coastal register")
	if not register_open:
		return
	var register_hash := FileAccess.get_sha256(separate_save)
	_expect(_hud_has_text(game.modal, "동쪽 창고 07") and _hud_has_text(game.modal, "물잠긴 골목 02")
		and FileAccess.get_sha256(separate_save) == register_hash, "both receipts are visible without saving")
	await _capture("sequel-coastal-register-ready-1.366")
	_press(game.modal, "골목으로")
	await SceneWait.after_preparation(game)
	var restored_return := is_instance_valid(game.story_next) and _hud_has_text(game.modal, "돌길")
	_expect(restored_return and FileAccess.get_sha256(separate_save) == register_hash, "leaving before registration preserves alley restoration")
	if not restored_return:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var book: Button = game.modal.get_node("CoastalRegisterBook")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	book.pressed.emit()
	_expect(_hud_has_text(game.modal, "등록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == register_hash,
		"a failed registration preserves the restored alley milestone")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "두 주소") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "coastal_addresses_registered"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the completed register advances only the sequel")
	await _capture("sequel-coastal-register-result-1.366")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "해안 배달부 기록", "continue offers the completed register")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "두 주소") and not game.modal.has_node("CoastalRegisterBook"), "the record reopens without registering again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var replies_open := is_instance_valid(game.modal) and game.modal.has_node("CoastalReplySilver")
	_expect(replies_open, "the completed coastal register leads to the first replies")
	if not replies_open:
		return
	var reply_box_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "새봄의 답장")
	_expect(_hud_has_text(game.modal, "창고 문") and FileAccess.get_sha256(separate_save) == reply_box_hash,
		"Saebom's optional reply does not advance the checkpoint")
	_press(game.modal, "하늬의 답장")
	_expect(_hud_has_text(game.modal, "새 우편함"), "Hani's optional reply is distinct")
	var silver: Button = game.modal.get_node("CoastalReplySilver")
	silver.pressed.emit()
	_expect(_hud_has_text(game.modal, "북쪽 소금길") and FileAccess.get_sha256(separate_save) == reply_box_hash,
		"opening the silver letter reveals the road before saving")
	await _capture("sequel-coastal-replies-letter-1.367")
	_press(game.modal, "답장으로")
	_expect(game.modal.has_node("CoastalReplySilver") and FileAccess.get_sha256(separate_save) == reply_box_hash,
		"going back from the letter preserves the register checkpoint")
	_press(game.modal, "은빛 편지 열기")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "단서를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == reply_box_hash,
		"a failed clue write preserves the completed register")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "북쪽 소금길") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_road_letter_read"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the road clue advances only the sequel save")
	await _capture("sequel-coastal-replies-result-1.367")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은빛 편지 기록", "continuing offers the recorded silver letter")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "북쪽 소금길"), "the recorded lead reopens")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var salt_shore_open := is_instance_valid(game.modal) and game.modal.has_node("SaltRoadWait")
	_expect(salt_shore_open, "the silver letter leads to the northern shore at high tide")
	if not salt_shore_open:
		return
	var salt_hash := FileAccess.get_sha256(separate_save)
	_expect(not game.modal.has_node("SaltRoadFarMarker"), "the submerged causeway offers no crossing")
	await _capture("sequel-north-salt-road-high-1.368")
	_press(game.modal, "썰물 기다리기")
	var far_marker: Button = game.modal.get_node("SaltRoadFarMarker")
	far_marker.pressed.emit()
	_expect(_hud_has_text(game.modal, "가까운 표식부터") and FileAccess.get_sha256(separate_save) == salt_hash,
		"the far marker cannot skip the approach")
	_press(game.modal, "가까운 표식")
	_expect(_hud_has_text(game.modal, "마을 쪽 표식으로") and FileAccess.get_sha256(separate_save) == salt_hash,
		"reaching the first marker leaves the checkpoint intact")
	await _capture("sequel-north-salt-road-low-1.368")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	far_marker.pressed.emit()
	_expect(_hud_has_text(game.modal, "도착을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == salt_hash,
		"a failed arrival save leaves the silver letter milestone intact")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "마을 쪽 표식으로"), "returning from a save error keeps the first marker")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "마을 쪽 표식")
	_expect(_hud_has_text(game.modal, "지도에서 사라진 마을") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_road_crossed"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the crossing writes sequel progress only")
	await _capture("sequel-north-salt-road-arrival-1.368")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "소금길 도착 기록", "continue offers the saved arrival")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "지도에서 사라진 마을"), "the arrival reopens without recrossing")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var salt_sender_open := is_instance_valid(game.modal) and game.modal.has_node("SaltVillageSodam")
	_expect(salt_sender_open, "the arrival record leads to Sodam at the village gate")
	if not salt_sender_open:
		return
	var sender_hash := FileAccess.get_sha256(separate_save)
	var sodam: Button = game.modal.get_node("SaltVillageSodam")
	sodam.pressed.emit()
	_expect(_hud_has_text(game.modal, "제가 보냈어요") and FileAccess.get_sha256(separate_save) == sender_hash,
		"showing the silver letter identifies its sender before saving")
	await _capture("sequel-salt-village-sender-1.369")
	_press(game.modal, "잠시만요")
	_expect(game.modal.has_node("SaltVillageSodam") and FileAccess.get_sha256(separate_save) == sender_hash,
		"cancelling testimony preserves the crossing checkpoint")
	game.story_next.pressed.emit()
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "증언을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sender_hash,
		"a failed write preserves the crossing checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "염전 장부") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_village_sender_found"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the testimony and its lead advance only the sequel")
	await _capture("sequel-salt-village-testimony-1.369")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "소담의 증언 기록", "continuing offers the testimony")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "염전 장부"), "the testimony opens without showing the letter again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var salt_ledger_open := is_instance_valid(game.modal) and game.modal.has_node("SaltLedgerRecord")
	_expect(salt_ledger_open, "Sodam's testimony opens the saltworks ledger")
	if not salt_ledger_open:
		return
	var salt_ledger_hash := FileAccess.get_sha256(separate_save)
	var salt_record: Button = game.modal.get_node("SaltLedgerRecord")
	var berth: Button = game.modal.get_node("SaltLedgerBerth")
	berth.pressed.emit()
	_expect(_hud_has_text(game.modal, "바람막이 잔교") and salt_record.disabled
		and FileAccess.get_sha256(separate_save) == salt_ledger_hash, "the berth page can be read first without advancing")
	_press(game.modal, "주소 면")
	_expect(_hud_has_text(game.modal, "달염전 01") and not salt_record.disabled, "the address page unlocks recording both findings")
	await _capture("sequel-salt-ledger-ready-1.370")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	salt_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "장부 내용을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == salt_ledger_hash,
		"a failed ledger write leaves the sender checkpoint intact")
	_press(game.modal, "돌아가기")
	salt_record = game.modal.get_node("SaltLedgerRecord")
	_expect(not salt_record.disabled, "both pages stay read after a save error")
	DirAccess.remove_absolute(separate_save + ".tmp")
	salt_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "바람막이 잔교") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_ledger_traced"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the ledger records the berth only in the sequel")
	await _capture("sequel-salt-ledger-result-1.370")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "염전 장부 기록", "continue offers the completed ledger")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "달염전 01"), "the ledger record opens without reading the pages again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var berth_open := is_instance_valid(game.modal) and game.modal.has_node("WindbreakOrderBox")
	_expect(berth_open, "the ledger record leads to Windbreak Pier")
	if not berth_open:
		return
	var order_hash := FileAccess.get_sha256(separate_save)
	var order_box: Button = game.modal.get_node("WindbreakOrderBox")
	order_box.pressed.emit()
	_expect(_hud_has_text(game.modal, "백염 관문") and FileAccess.get_sha256(separate_save) == order_hash,
		"the sealed box reveals the diversion order before saving")
	await _capture("sequel-windbreak-pier-order-1.371")
	_press(game.modal, "잔교로")
	_expect(game.modal.has_node("WindbreakOrderBox") and FileAccess.get_sha256(separate_save) == order_hash,
		"leaving the order preview keeps the ledger checkpoint")
	game.story_next.pressed.emit()
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "지시서를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == order_hash,
		"a failed order write preserves the ledger checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "백염 관문") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "windbreak_order_read"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the diversion clue advances only the sequel")
	await _capture("sequel-windbreak-pier-result-1.371")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "항로 변경 기록", "continue offers the saved diversion")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "백염 관문"), "the diversion reopens without handling the box again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var white_gate_open := is_instance_valid(game.modal) and game.modal.has_node("WhiteGateCaptain")
	_expect(white_gate_open, "the diversion leads to Captain Danu at White Salt Gate")
	if not white_gate_open:
		return
	var captain_hash := FileAccess.get_sha256(separate_save)
	var captain: Button = game.modal.get_node("WhiteGateCaptain")
	captain.pressed.emit()
	_expect(_hud_has_text(game.modal, "쇠사슬") and FileAccess.get_sha256(separate_save) == captain_hash,
		"the order reveals the blockade without saving early")
	await _capture("sequel-white-gate-captain-1.372")
	_press(game.modal, "잠시만요")
	_expect(game.modal.has_node("WhiteGateCaptain") and FileAccess.get_sha256(separate_save) == captain_hash,
		"cancelling the meeting preserves the diversion checkpoint")
	game.story_next.pressed.emit()
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "제어실을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == captain_hash,
		"a failed location write preserves the diversion checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "제어실") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "white_gate_captain_met"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the control room lead advances only the sequel save")
	await _capture("sequel-white-gate-result-1.372")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "백염 관문 기록", "continuing offers the control room lead")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "제어실"), "the captain's record reopens without showing the order again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var white_control_open := is_instance_valid(game.modal) and game.modal.has_node("WhiteControlWinch")
	_expect(white_control_open, "Danu's record leads to the control room")
	if not white_control_open:
		return
	var control_hash := FileAccess.get_sha256(separate_save)
	var white_winch: Button = game.modal.get_node("WhiteControlWinch")
	white_winch.pressed.emit()
	_expect(_hud_has_text(game.modal, "신호종부터") and FileAccess.get_sha256(separate_save) == control_hash,
		"the chain cannot lift before signalling the ship")
	_press(game.modal, "신호종 울리기")
	_expect(_hud_has_text(game.modal, "단우가 응답") and FileAccess.get_sha256(separate_save) == control_hash,
		"the ship responds without saving the release")
	await _capture("sequel-white-control-ready-1.373")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	white_winch.pressed.emit()
	_expect(_hud_has_text(game.modal, "개방을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == control_hash,
		"a failed release leaves Danu's record intact")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "단우가 응답"), "the ship remains ready after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "쇠사슬 올리기")
	_expect(_hud_has_text(game.modal, "달염전") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "white_gate_chain_raised"
		and FileAccess.get_sha256(game.save_path) == post_hash, "raising the chain records the opening only in the sequel")
	await _capture("sequel-white-control-open-1.373")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "백염 관문 개방 기록", "continuing resumes the opened channel")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "달염전"), "the open channel reappears without ringing the bell")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var supply_open := is_instance_valid(game.modal) and game.modal.has_node("SaltSupplyConfirm")
	_expect(supply_open, "the white gate leads to the supply ship's route choice")
	if not supply_open:
		return
	var supply_hash := FileAccess.get_sha256(separate_save)
	var supply_confirm: Button = game.modal.get_node("SaltSupplyConfirm")
	_expect(supply_confirm.disabled, "the ship waits until a route is chosen")
	_press(game.modal, "등불 항로")
	_expect(_hud_has_text(game.modal, "큰 물결") and not supply_confirm.disabled, "the direct route previews the open water")
	var supply_cliff: Button = game.modal.get_node("SaltSupplyCliff")
	supply_cliff.pressed.emit()
	_expect(_hud_has_text(game.modal, "우회") and FileAccess.get_sha256(separate_save) == supply_hash,
		"the artwork can switch routes without committing")
	await _capture("sequel-salt-supply-choice-1.374")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	supply_confirm.pressed.emit()
	_expect(_hud_has_text(game.modal, "항로를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == supply_hash,
		"a failed write preserves the open gate record")
	_press(game.modal, "돌아가기")
	supply_confirm = game.modal.get_node("SaltSupplyConfirm")
	_expect(not supply_confirm.disabled and _hud_has_text(game.modal, "우회"), "back from the error restores the selected route")
	DirAccess.remove_absolute(separate_save + ".tmp")
	supply_confirm.pressed.emit()
	_expect(_hud_has_text(game.modal, "절벽 안쪽") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_supply_arrived"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the sheltered route and arrival save only in the sequel")
	await _capture("sequel-salt-supply-arrival-1.374")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "보급선 도착 기록", "continue offers the saved supply ship arrival")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "절벽 안쪽"), "the selected route reappears on resume")
	_expect(game.story_next.text == "전투 시작", "the supply ship arrival labels the next action as combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var salt_guard_open := game.stage == "sequel_salt_cargo_escort" and is_instance_valid(game.arena)
	_expect(salt_guard_open, "the saved supply arrival leads to a playable wagon escort before unloading")
	if not salt_guard_open:
		return
	var salt_guard := game.arena
	salt_guard.set_process(false)
	var salt_guard_hash := FileAccess.get_sha256(separate_save)
	var salt_wagon_start := salt_guard.escort.at
	salt_guard.step(1.0 / 60.0)
	_expect(salt_guard.foes.size() == 3 and salt_guard.escort.at == salt_wagon_start
		and game.escort_button.text == "호위 시작", "the provisions wait for the first escort order")
	await _capture("sequel-salt-cargo-escort-1.610")
	var salt_target := game.hud.get_node_or_null("SaltEscortTarget") as Button
	_expect(salt_target != null and not salt_target.visible, "the salt escort shortcut waits for the first escort order")
	if salt_target != null:
		game.escort_button.pressed.emit()
		var blocker := salt_guard.foes[0]
		var attacker := salt_guard.foes[1]
		blocker.at = salt_guard.escort.at + Vector2(36, 0)
		attacker.at = salt_guard.escort.at + Vector2(300, 0)
		game._refresh_battle()
		_expect(salt_target.visible and salt_target.text == "길을 막는 적 지정", "the shortcut targets the nearest blocker without an incoming attack")
		var salt_target_tap := InputEventMouseButton.new()
		salt_target_tap.button_index = MOUSE_BUTTON_LEFT
		salt_target_tap.position = salt_target.get_global_rect().get_center()
		salt_target_tap.pressed = true
		root.push_input(salt_target_tap, true)
		attacker.warning = 0.7
		attacker.warning_at = salt_guard.escort.at
		attacker.warning_radius = 96.0
		game._refresh_battle()
		salt_target_tap.pressed = false
		root.push_input(salt_target_tap, true)
		_expect(salt_target.text == "수레 공격자 지정" and salt_guard.order_target == null,
			"an imminent hit takes priority and a held press never switches targets on release")
		await _capture("sequel-salt-escort-target-1.627")
		salt_target_tap.pressed = true
		root.push_input(salt_target_tap, true)
		salt_target_tap.pressed = false
		root.push_input(salt_target_tap, true)
		_expect(salt_guard.order_target == attacker and salt_guard.escort_resume_after_attack,
			"one tap targets the impending attacker and queues a return to the wagon")
		salt_guard.move_on_ground(salt_guard.escort.at - Vector2(32, 0))
		_expect(not salt_guard.escort_resume_after_attack and salt_guard.goal_active,
			"a manual move overrides the scheduled return")
		game._refresh_battle()
		salt_target_tap.pressed = true
		root.push_input(salt_target_tap, true)
		salt_target_tap.pressed = false
		root.push_input(salt_target_tap, true)
		attacker.hp = 0
		salt_guard.step(1.0 / 60.0)
		_expect(salt_guard.escort_follow and not salt_guard.escort_resume_after_attack,
			"defeating the shortcut target resumes following the wagon")
	salt_guard.escort.hp = 0
	salt_guard.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "보급 수레가 멈췄습니다") and FileAccess.get_sha256(separate_save) == salt_guard_hash,
		"losing the wagon preserves the selected route and arrival")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	salt_guard = game.arena
	salt_guard.set_process(false)
	game.escort_button.pressed.emit()
	var salt_reinforcements := false
	for frame in 4800:
		if salt_guard.resolved:
			break
		if frame % 15 == 0:
			for slot in 3:
				salt_guard.quick_cast(slot)
			if not salt_guard.escort_follow:
				salt_guard.follow_wagon()
		salt_guard.step(1.0 / 60.0)
		if not salt_reinforcements and salt_guard.wave == 2:
			var rear_archer := salt_guard.foes.back() as Arena.Unit
			salt_reinforcements = rear_archer.info.id == "canal_archer" and rear_archer.at.x < salt_guard.escort.at.x
	_expect(salt_reinforcements and salt_guard.won and salt_guard.escort.hp > 0,
		"attack skills and escort movement win both legs with the wagon alive")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "호위 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == salt_guard_hash,
		"a victory save error preserves the arrival checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "salt_cargo_escorted"
		and progress.get_value("sequel", "supply_route", "") == "cliff", "victory resumes without duplicating the fight or changing the route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "짐 넘기러 가기", "continue skips the completed escort and opens unloading")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var cargo_open := is_instance_valid(game.modal) and game.modal.has_node("SaltCargoMaterials")
	_expect(cargo_open, "the supply ship arrival leads to unloading")
	if not cargo_open:
		return
	var unloading_hash := FileAccess.get_sha256(separate_save)
	var materials: Button = game.modal.get_node("SaltCargoMaterials")
	materials.pressed.emit()
	materials.pressed.emit()
	_expect(_hud_has_text(game.modal, "인수 1/2") and FileAccess.get_sha256(separate_save) == unloading_hash,
		"materials can go first and cannot count twice")
	await _capture("sequel-salt-cargo-progress-1.375")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "식량 넘기기")
	_expect(_hud_has_text(game.modal, "인수를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == unloading_hash,
		"a failed delivery preserves the arrival checkpoint")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "인수 2/2") and _hud_has_text(game.modal, "두 묶음"),
		"returning from a save error keeps both handoffs")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "인수 다시 저장")
	_expect(_hud_has_text(game.modal, "보급이 다시") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_cargo_delivered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "cargo delivery preserves both route history and part one")
	await _capture("sequel-salt-cargo-result-1.375")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "달염전 보급 기록", "continuing offers the cargo receipt")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "보급이 다시"), "the receipt reopens without unloading again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var salt_map_open := is_instance_valid(game.modal) and game.modal.has_node("SaltMapRestore")
	_expect(salt_map_open, "the cargo receipt leads to the coastal map")
	if not salt_map_open:
		return
	var salt_map_hash := FileAccess.get_sha256(separate_save)
	var restore_salt: Button = game.modal.get_node("SaltMapRestore")
	_press(game.modal, "잔교 쪽")
	_expect(restore_salt.disabled and _hud_has_text(game.modal, "정박지") and FileAccess.get_sha256(separate_save) == salt_map_hash,
		"the berth cannot be entered as the village address")
	var salt_location: Button = game.modal.get_node("SaltMapVillage")
	salt_location.pressed.emit()
	_expect(not restore_salt.disabled and _hud_has_text(game.modal, "소금길 끝"), "the illustrated salt pans locate the old address")
	await _capture("sequel-salt-map-ready-1.376")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	restore_salt.pressed.emit()
	_expect(_hud_has_text(game.modal, "지도를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == salt_map_hash,
		"a failed map write preserves the delivery checkpoint")
	_press(game.modal, "돌아가기")
	restore_salt = game.modal.get_node("SaltMapRestore")
	_expect(not restore_salt.disabled, "returning from a write error preserves the matched location")
	DirAccess.remove_absolute(separate_save + ".tmp")
	restore_salt.pressed.emit()
	_expect(_hud_has_text(game.modal, "달염전 01") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_village_mapped"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "mapping the village preserves the earlier route and part one")
	await _capture("sequel-salt-map-result-1.376")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "달염전 지도 기록", "continuing offers the restored map")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "달염전 01") and not game.modal.has_node("SaltMapRestore"), "the map reopens without another match")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var salt_post_open := is_instance_valid(game.modal) and game.modal.has_node("SaltPostBox")
	_expect(salt_post_open, "the restored map leads to Dalyeomjeon's outgoing post")
	if not salt_post_open:
		return
	var salt_post_hash := FileAccess.get_sha256(separate_save)
	var salt_postbox: Button = game.modal.get_node("SaltPostBox")
	salt_postbox.pressed.emit()
	_expect(_hud_has_text(game.modal, "주소부터") and FileAccess.get_sha256(separate_save) == salt_post_hash,
		"posting waits for address verification")
	_press(game.modal, "편지 확인")
	_expect(_hud_has_text(game.modal, "해안 우편소") and _hud_has_text(game.modal, "달염전 01"),
		"reviewing the letter shows both endpoints")
	await _capture("sequel-salt-post-ready-1.377")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	salt_postbox.pressed.emit()
	_expect(_hud_has_text(game.modal, "발송을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == salt_post_hash,
		"a failed write leaves the restored map intact")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "해안 우편소"), "the address verification is preserved after a save error")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "우편함에 넣기")
	_expect(_hud_has_text(game.modal, "첫 편지") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "salt_first_post_sent"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "posting writes only sequel progress and preserves the route")
	await _capture("sequel-salt-post-result-1.377")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "달염전 첫 편지 기록", "continue offers the outgoing receipt")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "첫 편지"), "the receipt reopens without posting again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var coastal_receipt_open := is_instance_valid(game.modal) and game.modal.has_node("CoastalReceiptRecord")
	_expect(coastal_receipt_open, "the first letter leads to the coastal receiving counter")
	if not coastal_receipt_open:
		return
	var coastal_receipt_hash := FileAccess.get_sha256(separate_save)
	var coastal_receipt_record: Button = game.modal.get_node("CoastalReceiptRecord")
	var notice: Button = game.modal.get_node("CoastalReceiptNotice")
	notice.pressed.emit()
	_expect(_hud_has_text(game.modal, "공식 해도") and coastal_receipt_record.disabled
		and FileAccess.get_sha256(separate_save) == coastal_receipt_hash, "the notice can be read first without advancing")
	_press(game.modal, "도착 편지")
	_expect(_hud_has_text(game.modal, "배달 완료") and not coastal_receipt_record.disabled, "both documents unlock the comparison")
	await _capture("sequel-coastal-receipt-ready-1.378")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	coastal_receipt_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "대조 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == coastal_receipt_hash, "a failed write preserves the first letter checkpoint")
	_press(game.modal, "돌아가기")
	coastal_receipt_record = game.modal.get_node("CoastalReceiptRecord")
	_expect(not coastal_receipt_record.disabled, "both comparisons survive a failed save")
	DirAccess.remove_absolute(separate_save + ".tmp")
	coastal_receipt_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "서쪽 해도탑") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "coastal_receipt_compared"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the chart tower lead saves without changing the old route or part one")
	await _capture("sequel-coastal-receipt-result-1.378")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "해도 대조 기록", "continue offers the chart mismatch record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "서쪽 해도탑"), "the comparison reopens without reading again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var west_open := is_instance_valid(game.modal) and game.modal.has_node("WestChartProof")
	_expect(west_open, "the chart mismatch record leads to the West Chart Tower")
	if not west_open:
		return
	var chart_hash := FileAccess.get_sha256(separate_save)
	var proof: Button = game.modal.get_node("WestChartProof")
	proof.pressed.emit()
	_expect(_hud_has_text(game.modal, "먼저 시험 인쇄") and FileAccess.get_sha256(separate_save) == chart_hash,
		"reading the empty tray does not advance")
	_press(game.modal, "시험 인쇄")
	_expect(_hud_has_text(game.modal, "달염전 표기 없음") and FileAccess.get_sha256(separate_save) == chart_hash,
		"the print reveals the omission before the record is saved")
	await _capture("sequel-west-chart-proof-1.379")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	proof.pressed.emit()
	_expect(_hud_has_text(game.modal, "인쇄본을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == chart_hash,
		"a failed print record preserves the coastal comparison")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "달염전 표기 없음"), "the printed chart stays available after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "인쇄본 확인")
	_expect(_hud_has_text(game.modal, "원판 교체실") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_chart_proof_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the proof saves only in the sequel and preserves the route")
	await _capture("sequel-west-chart-result-1.379")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "해도탑 인쇄 기록", "continue offers the printed proof")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "원판 교체실"), "the print record opens without another print")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var plate_room_open := is_instance_valid(game.modal) and game.modal.has_node("ChartPlateInstall")
	_expect(plate_room_open, "the print record leads to the plate workshop")
	if not plate_room_open:
		return
	var plate_hash := FileAccess.get_sha256(separate_save)
	var install_plate: Button = game.modal.get_node("ChartPlateInstall")
	_press(game.modal, "예전 동판")
	_expect(install_plate.disabled and _hud_has_text(game.modal, "달 표식이 없습니다")
		and FileAccess.get_sha256(separate_save) == plate_hash, "the old plate cannot be reinstalled")
	var correct_plate: Button = game.modal.get_node("ChartPlateRestored")
	correct_plate.pressed.emit()
	_expect(not install_plate.disabled and _hud_has_text(game.modal, "소금길"), "the moon-marked plate can be installed")
	await _capture("sequel-chart-plate-ready-1.380")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	install_plate.pressed.emit()
	_expect(_hud_has_text(game.modal, "교체를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == plate_hash,
		"a failed plate write preserves the earlier proof")
	_press(game.modal, "돌아가기")
	install_plate = game.modal.get_node("ChartPlateInstall")
	_expect(not install_plate.disabled, "the selected plate stays available after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	install_plate.pressed.emit()
	_expect(_hud_has_text(game.modal, "달염전 01") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_chart_plate_replaced"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the corrected chart preserves the old route and part one")
	await _capture("sequel-chart-plate-result-1.380")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "새 해도 기록", "continue offers the corrected chart")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "달염전 01") and not game.modal.has_node("ChartPlateInstall"), "the corrected chart reopens without another installation")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var dispatch_open := is_instance_valid(game.modal) and game.modal.has_node("ChartDispatchSend")
	_expect(dispatch_open, "the corrected chart leads to the dispatch pier")
	if not dispatch_open:
		return
	var dispatch_hash := FileAccess.get_sha256(separate_save)
	var send: Button = game.modal.get_node("ChartDispatchSend")
	_expect(send.disabled, "dispatch requires choosing a boat")
	_press(game.modal, "물고기 깃발")
	_expect(send.disabled and _hud_has_text(game.modal, "어선") and FileAccess.get_sha256(separate_save) == dispatch_hash,
		"the fishing boat cannot carry the chart")
	game.modal.get_node("ChartDispatchPilot").pressed.emit()
	_expect(not send.disabled and _hud_has_text(game.modal, "안내선"), "the crescent pennant identifies the pilot")
	await _capture("sequel-chart-dispatch-ready-1.381")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	send.pressed.emit()
	_expect(_hud_has_text(game.modal, "발송을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == dispatch_hash,
		"a failed dispatch keeps the corrected chart")
	_press(game.modal, "돌아가기")
	send = game.modal.get_node("ChartDispatchSend")
	_expect(not send.disabled, "the selected pilot stays available after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	send.pressed.emit()
	_expect(_hud_has_text(game.modal, "서쪽 암초") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_chart_dispatched"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "dispatch records the next clue and preserves prior saves")
	await _capture("sequel-chart-dispatch-result-1.381")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "해도 발송 기록", "continue offers the dispatch record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "서쪽 암초") and not game.modal.has_node("ChartDispatchSend"), "the dispatch record opens without sending the chart again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var reef_open := is_instance_valid(game.modal) and game.modal.has_node("WestReefRecord")
	_expect(reef_open, "the dispatch record leads to the western reef")
	if not reef_open:
		return
	var reef_hash := FileAccess.get_sha256(separate_save)
	var reef_record: Button = game.modal.get_node("WestReefRecord")
	_expect(reef_record.disabled and _hud_has_text(game.modal, "조사 0/2"), "the reef starts with both clues unexamined")
	_press(game.modal, "끌린 자국")
	_press(game.modal, "끌린 자국")
	_expect(reef_record.disabled and _hud_has_text(game.modal, "조사 1/2") and _hud_has_text(game.modal, "동굴")
		and FileAccess.get_sha256(separate_save) == reef_hash, "repeated inspection does not count twice")
	game.modal.get_node("WestReefChain").pressed.emit()
	_expect(not reef_record.disabled and _hud_has_text(game.modal, "조사 2/2") and _hud_has_text(game.modal, "절단면"),
		"the other clue completes the investigation in reverse order")
	await _capture("sequel-west-reef-ready-1.382")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	reef_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "조사를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == reef_hash,
		"a failed reef write keeps the dispatch record")
	_press(game.modal, "돌아가기")
	reef_record = game.modal.get_node("WestReefRecord")
	_expect(not reef_record.disabled and _hud_has_text(game.modal, "조사 2/2"), "both traces stay examined after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	reef_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "해식 동굴") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_reef_traced"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the reef record preserves the route and part one")
	await _capture("sequel-west-reef-result-1.382")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "서쪽 암초 기록", "continue offers the reef investigation")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "해식 동굴") and not game.modal.has_node("WestReefRecord"), "the reef record reopens without another investigation")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var west_cave_open := is_instance_valid(game.modal) and game.modal.has_node("WestCaveLedge")
	_expect(west_cave_open, "the reef record leads to the sea cave")
	if not west_cave_open:
		return
	var cave_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "위쪽 발판")
	_expect(_hud_has_text(game.modal, "먼저 조수 눈금") and FileAccess.get_sha256(separate_save) == cave_hash, "the cave asks for a tide reading before crossing")
	game.modal.get_node("WestCaveGauge").pressed.emit()
	_expect(_hud_has_text(game.modal, "낮은 길이 잠겼"), "the gauge identifies the flooded passage")
	_press(game.modal, "낮은 길")
	_expect(_hud_has_text(game.modal, "발을 디딜 수 없습니다") and FileAccess.get_sha256(separate_save) == cave_hash,
		"choosing the flooded passage keeps the existing save")
	await _capture("sequel-west-cave-blocked-1.383")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestCaveLedge").pressed.emit()
	_expect(_hud_has_text(game.modal, "횡단을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == cave_hash,
		"failing to save the crossing keeps the reef record")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "조수 눈금 확인"), "the tide reading is retained after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestCaveLedge").pressed.emit()
	_expect(_hud_has_text(game.modal, "푸른 불빛") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_cave_ledge_crossed"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "crossing preserves the route and part one")
	await _capture("sequel-west-cave-result-1.383")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "해식 동굴 기록", "continue offers the cave crossing record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "푸른 불빛") and not game.modal.has_node("WestCaveLedge"), "the cave record opens without another crossing")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var hoist_open := is_instance_valid(game.modal) and game.modal.has_node("WestBuoyWinch")
	_expect(hoist_open, "the cave record leads to the buoy hoist")
	if not hoist_open:
		return
	var hoist_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "도르래 돌리기")
	_expect(_hud_has_text(game.modal, "먼저 줄을") and FileAccess.get_sha256(separate_save) == hoist_hash, "the winch requires the line before hauling")
	var line: Button = game.modal.get_node("WestBuoyLine")
	line.pressed.emit()
	_expect(line.button_pressed and _hud_has_text(game.modal, "줄을 걸었습니다") and FileAccess.get_sha256(separate_save) == hoist_hash,
		"attaching the line readies the winch without saving")
	await _capture("sequel-west-buoy-ready-1.384")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestBuoyWinch").pressed.emit()
	_expect(_hud_has_text(game.modal, "회수를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == hoist_hash,
		"a failed buoy write preserves the cave record")
	_press(game.modal, "돌아가기")
	line = game.modal.get_node("WestBuoyLine")
	_expect(line.button_pressed and _hud_has_text(game.modal, "줄을 걸었습니다"), "the line stays attached after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestBuoyWinch").pressed.emit()
	_expect(_hud_has_text(game.modal, "봉인 고리") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_buoy_recovered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "buoy recovery preserves the route and part one")
	await _capture("sequel-west-buoy-result-1.384")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "부표 회수 기록", "continue offers the buoy recovery record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "봉인 고리") and not game.modal.has_node("WestBuoyWinch"), "the recovery record reopens without hauling again")
	_expect(game.story_next.text == "전투 시작", "the buoy recovery record labels the next action as combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var buoy_guard := game.arena
	var buoy_guard_open := is_instance_valid(buoy_guard) and game.stage == "sequel_west_buoy_guard"
	_expect(buoy_guard_open, "the recovered buoy leads into a playable defense before the seal inspection")
	if not buoy_guard_open:
		return
	buoy_guard.set_process(false)
	var buoy_guard_hash := FileAccess.get_sha256(separate_save)
	var inspector := buoy_guard.foes[0]
	var buoy_navigator := buoy_guard.heroes[buoy_guard.focus]
	buoy_navigator.at = inspector.at - Vector2(210, 0)
	inspector.attack_wait = 0.0
	buoy_guard._enemy_turn(inspector, 1.0 / 60.0)
	game._refresh_battle()
	_expect(buoy_guard.foes.size() == 4 and inspector.warning > 0.0 and inspector.warning_mutes,
		"the inspector telegraphs a silence wave with three supporting foes")
	await _capture("sequel-west-buoy-guard-1.615")
	buoy_guard.focus = 0
	var previous_target := buoy_guard.foes[1]
	buoy_guard.order_attack(previous_target)
	game._refresh_battle()
	var wave_button := game.hud.get_node_or_null("BuoyWaveInterrupt") as Button
	_expect(wave_button != null and wave_button.visible, "a ready Ina exposes the silence shortcut while controlling another ally")
	if wave_button != null:
		await _capture("sequel-buoy-wave-interrupt-1.623")
		var buoy_wave_tap := InputEventMouseButton.new()
		buoy_wave_tap.button_index = MOUSE_BUTTON_LEFT
		buoy_wave_tap.position = wave_button.get_global_rect().get_center()
		buoy_wave_tap.pressed = true
		root.push_input(buoy_wave_tap, true)
		buoy_navigator.mute_left = 1.0
		game._refresh_battle()
		buoy_wave_tap.pressed = false
		root.push_input(buoy_wave_tap, true)
		_expect(not wave_button.visible and inspector.warning > 0.0 and is_zero_approx(buoy_navigator.cooldowns[0]),
			"losing Ina's readiness mid-press cancels a silence shortcut without spending the skill")
		buoy_navigator.mute_left = 0.0
		game._refresh_battle()
		buoy_wave_tap.pressed = true
		root.push_input(buoy_wave_tap, true)
		buoy_wave_tap.pressed = false
		root.push_input(buoy_wave_tap, true)
		_expect(inspector.warning <= 0.0 and inspector.frozen > 0.0 and buoy_navigator.cooldowns[0] > 0.0 and not wave_button.visible,
			"one touch freezes the inspector and spends Ina's normal cooldown before the silence lands")
		_expect(buoy_guard.focus == 0 and buoy_guard.order_target == previous_target,
			"interrupting preserves the active ally and existing attack order")
	for hero in buoy_guard.heroes:
		hero.hp = 0
	buoy_guard.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "부표를 지키지 못했습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == buoy_guard_hash, "defeat preserves the recovery record and offers help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	buoy_guard = game.arena
	buoy_guard.set_process(false)
	for frame in 4200:
		if buoy_guard.resolved:
			break
		if frame % 15 == 0:
			for slot in 3:
				buoy_guard.quick_cast(slot)
		buoy_guard.step(1.0 / 60.0)
	_expect(buoy_guard.won, "ordinary skills are sufficient to win the buoy defense")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "부표 방어를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == buoy_guard_hash,
		"blocked victory storage preserves the recovered buoy")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "west_buoy_guard_cleared",
		"retrying the save records the victory without another fight")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "봉인 살피기", "continue offers the seal inspection after the saved defense")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var seal_open := is_instance_valid(game.modal) and game.modal.has_node("WestSealRecord")
	_expect(seal_open, "the saved buoy defense leads to the seal inspection")
	if not seal_open:
		return
	var seal_hash := FileAccess.get_sha256(separate_save)
	var seal_record: Button = game.modal.get_node("WestSealRecord")
	_expect(seal_record.disabled, "the seal cannot be recorded before a match")
	game.modal.get_node("WestSealSocket").pressed.emit()
	_expect(_hud_has_text(game.modal, "물결이 두 줄"), "inspecting the socket describes the engraved mark")
	_press(game.modal, "닻 표찰")
	_expect(seal_record.disabled and _hud_has_text(game.modal, "어선 계류장") and FileAccess.get_sha256(separate_save) == seal_hash,
		"the anchor tag does not match the socket")
	game.modal.get_node("WestSealWaves").pressed.emit()
	_expect(not seal_record.disabled and _hud_has_text(game.modal, "조수 관측소"), "the matching tag identifies the tide observatory")
	await _capture("sequel-west-seal-ready-1.385")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	seal_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "대조를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == seal_hash,
		"a failed seal write preserves the buoy recovery")
	_press(game.modal, "돌아가기")
	seal_record = game.modal.get_node("WestSealRecord")
	_expect(not seal_record.disabled and _hud_has_text(game.modal, "조수 관측소"), "the match is restored after a failed seal write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	seal_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "수거 기록") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_buoy_seal_matched"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the seal record preserves the route and part one")
	await _capture("sequel-west-seal-result-1.385")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "부표 봉인 기록", "continue offers the seal match record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "수거 기록") and not game.modal.has_node("WestSealRecord"), "the seal record opens without matching again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var observatory_open := is_instance_valid(game.modal) and game.modal.has_node("WestObservatoryLedger")
	_expect(observatory_open, "the seal record leads to the tide observatory")
	if not observatory_open:
		return
	var observatory_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "수거 장부")
	_expect(_hud_has_text(game.modal, "먼저 신호") and FileAccess.get_sha256(separate_save) == observatory_hash,
		"the observatory asks for the signal time before matching the ledger")
	game.modal.get_node("WestObservatoryReplay").pressed.emit()
	_expect(_hud_has_text(game.modal, "한밤중") and _hud_has_text(game.modal, "붉은 신호"), "replay reveals the time and the red signal")
	await _capture("sequel-west-observatory-ready-1.386")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestObservatoryLedger").pressed.emit()
	_expect(_hud_has_text(game.modal, "장부를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == observatory_hash,
		"a failed ledger write keeps the seal result")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "한밤중") and _hud_has_text(game.modal, "붉은 신호"), "the signal time is retained after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestObservatoryLedger").pressed.emit()
	_expect(_hud_has_text(game.modal, "기록통") and _hud_has_text(game.modal, "제3신호대") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_observatory_log_read"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the ledger identifies the cylinder and preserves old saves")
	await _capture("sequel-west-observatory-result-1.386")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "조수 관측소 기록", "continue offers the observatory record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "제3신호대") and not game.modal.has_node("WestObservatoryLedger"), "the observatory record opens without replay")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var signal_open := is_instance_valid(game.modal) and game.modal.has_node("WestSignalHigh")
	_expect(signal_open, "the ledger opens the third signal tower approach")
	if not signal_open:
		return
	var signal_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "작은 종")
	_expect(_hud_has_text(game.modal, "큰 종부터") and _hud_has_text(game.modal, "호출 0/2")
		and FileAccess.get_sha256(separate_save) == signal_hash, "the high bell alone cannot open the tower")
	game.modal.get_node("WestSignalLow").pressed.emit()
	_press(game.modal, "큰 종")
	_expect(_hud_has_text(game.modal, "호출 1/2") and FileAccess.get_sha256(separate_save) == signal_hash,
		"repeating the low bell does not count as the high bell")
	await _capture("sequel-west-signal-ready-1.387")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestSignalHigh").pressed.emit()
	_expect(_hud_has_text(game.modal, "호출을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == signal_hash,
		"a failed tower write preserves the observatory record")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "호출 1/2"), "the low bell remains confirmed after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestSignalHigh").pressed.emit()
	_expect(_hud_has_text(game.modal, "걸쇠") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_signal_tower_answered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the answered call opens the door and keeps prior saves")
	await _capture("sequel-west-signal-result-1.387")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "제3신호대 기록", "continue offers the third signal tower record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "걸쇠") and not game.modal.has_node("WestSignalHigh"), "the opened tower can be revisited without ringing again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var keeper_open := is_instance_valid(game.modal) and game.modal.has_node("WestSignalShowCopy")
	_expect(keeper_open, "the opened tower leads to the signal keeper")
	if not keeper_open:
		return
	var keeper_hash := FileAccess.get_sha256(separate_save)
	game.modal.get_node("WestSignalShowCopy").pressed.emit()
	_expect(_hud_has_text(game.modal, "신호지기 마렌") and game.story_photo.texture != null
		and FileAccess.get_sha256(separate_save) == keeper_hash, "showing the ledger starts Maren's portrait dialogue without saving")
	await _capture("sequel-west-keeper-meeting-1.388")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "지난밤") and _hud_has_text(game.modal, "암초"), "Maren distinguishes last night's signal from her warning")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "증언 남기기" and _hud_has_text(game.modal, "기록통"), "Maren offers to open the recording cylinder")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "증언을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == keeper_hash,
		"failing to save the testimony keeps the tower record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "증언 남기기" and _hud_has_text(game.modal, "기록통"), "retry restores the last testimony page")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "기록통") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_signal_keeper_met"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the testimony preserves the route and part one")
	await _capture("sequel-west-keeper-result-1.388")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "마렌의 증언", "continue offers the signal keeper's testimony")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "기록통") and not game.modal.has_node("WestSignalShowCopy"), "the testimony can be read without showing the copy again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var cylinder_open := is_instance_valid(game.modal) and game.modal.has_node("WestCylinderTwins")
	_expect(cylinder_open, "Maren's testimony leads to the cylinder and chart")
	if not cylinder_open:
		return
	var cylinder_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "쌍탑")
	_expect(_hud_has_text(game.modal, "먼저 기록통") and FileAccess.get_sha256(separate_save) == cylinder_hash,
		"selecting the source first asks the player to open the cylinder")
	game.modal.get_node("WestCylinderOpen").pressed.emit()
	_expect(_hud_has_text(game.modal, "단서는 ‘불이 꺼진 두 탑’"), "the cylinder reveals the landmark clue")
	_press(game.modal, "외등대")
	_expect(_hud_has_text(game.modal, "탑이 하나") and FileAccess.get_sha256(separate_save) == cylinder_hash,
		"the lit single tower cannot match the recorded signal")
	await _capture("sequel-west-cylinder-ready-1.389")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestCylinderTwins").pressed.emit()
	_expect(_hud_has_text(game.modal, "발신처를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == cylinder_hash,
		"a failed signal write preserves Maren's testimony")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "단서는 ‘불이 꺼진 두 탑’"), "the cylinder stays open after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestCylinderTwins").pressed.emit()
	_expect(_hud_has_text(game.modal, "검은 모래톱") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_signal_source_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the source record preserves the route and part one")
	await _capture("sequel-west-cylinder-result-1.389")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "붉은 신호의 발신처", "continue offers the signal source record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "검은 모래톱") and not game.modal.has_node("WestCylinderTwins"), "the signal source opens without solving again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var sandbar_open := is_instance_valid(game.modal) and game.modal.has_node("WestSandbarLand")
	_expect(sandbar_open, "the signal source leads to the black sandbar")
	if not sandbar_open:
		return
	var sandbar_hash := FileAccess.get_sha256(separate_save)
	var land: Button = game.modal.get_node("WestSandbarLand")
	_expect(land.disabled, "landing requires choosing a mooring")
	_press(game.modal, "바깥 여울")
	_expect(land.disabled and _hud_has_text(game.modal, "파도가") and FileAccess.get_sha256(separate_save) == sandbar_hash,
		"the exposed shoal cannot be used for landing")
	game.modal.get_node("WestSandbarPier").pressed.emit()
	_expect(not land.disabled and _hud_has_text(game.modal, "잔교에 배를 댈"), "the sheltered pier can receive the boat")
	await _capture("sequel-west-sandbar-ready-1.390")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	land.pressed.emit()
	_expect(_hud_has_text(game.modal, "상륙을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sandbar_hash,
		"a failed landing preserves the signal source checkpoint")
	_press(game.modal, "돌아가기")
	land = game.modal.get_node("WestSandbarLand")
	_expect(not land.disabled and _hud_has_text(game.modal, "잔교에 배를 댈"), "the pier stays selected after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	land.pressed.emit()
	_expect(_hud_has_text(game.modal, "금속 발자국") and _hud_has_text(game.modal, "수호기") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_sandbar_landed"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the landing preserves the route and part one")
	await _capture("sequel-west-sandbar-result-1.390")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "검은 모래톱 상륙 기록", "continue offers the sandbar landing")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "수호기") and not game.modal.has_node("WestSandbarLand"), "the tower entrance opens without another landing")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var warden_open := is_instance_valid(game.modal) and game.modal.has_node("WestWardenLens")
	_expect(warden_open, "the landing leads to the twin tower warden")
	if not warden_open:
		return
	var warden_hash := FileAccess.get_sha256(separate_save)
	var warden_art: TextureRect = game.modal.get_node("WestWardenArt")
	var active_art := warden_art.texture
	_press(game.modal, "수호기 지나가기")
	_expect(_hud_has_text(game.modal, "길을 막고") and FileAccess.get_sha256(separate_save) == warden_hash,
		"the active warden blocks the passage")
	await _capture("sequel-west-warden-active-1.391")
	game.modal.get_node("WestWardenLens").pressed.emit()
	_expect(warden_art.texture != active_art and _hud_has_text(game.modal, "길을 비켰습니다")
		and FileAccess.get_sha256(separate_save) == warden_hash, "shielding the lens changes the artwork without saving")
	await _capture("sequel-west-warden-clear-1.391")
	_press(game.modal, "렌즈 열기")
	_press(game.modal, "수호기 지나가기")
	_expect(warden_art.texture == active_art and _hud_has_text(game.modal, "길을 막고")
		and FileAccess.get_sha256(separate_save) == warden_hash, "opening the cover restores the active warden")
	_press(game.modal, "렌즈 가리기")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestWardenPass").pressed.emit()
	_expect(_hud_has_text(game.modal, "통과를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == warden_hash,
		"a failed passage write keeps the landing")
	_press(game.modal, "돌아가기")
	warden_art = game.modal.get_node("WestWardenArt")
	_expect(warden_art.texture != active_art and _hud_has_text(game.modal, "길을 비켰습니다"), "the cover remains closed after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestWardenPass").pressed.emit()
	_expect(_hud_has_text(game.modal, "위층") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_warden_passed"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the warden record preserves the route and part one")
	await _capture("sequel-west-warden-result-1.391")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "쌍탑 수호기 기록", "continue offers the warden passage")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "위층") and not game.modal.has_node("WestWardenPass"), "the warden record opens without another passage")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var transmitter_open := is_instance_valid(game.modal) and game.modal.has_node("WestTransmitterCut")
	_expect(transmitter_open, "the warden record leads to the transmitter room")
	if not transmitter_open:
		return
	var transmitter_hash := FileAccess.get_sha256(separate_save)
	var live_art: TextureRect = game.modal.get_node("WestTransmitterArt")
	var live_texture := live_art.texture
	game.modal.get_node("WestTransmitterGuide").pressed.emit()
	_expect(live_art.texture == live_texture and _hud_has_text(game.modal, "항로등은 켜 두세요")
		and FileAccess.get_sha256(separate_save) == transmitter_hash, "the navigation light is preserved")
	await _capture("sequel-west-transmitter-live-1.392")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestTransmitterCut").pressed.emit()
	_expect(_hud_has_text(game.modal, "차단을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == transmitter_hash,
		"a failed transmitter write keeps the warden record")
	_press(game.modal, "돌아가기")
	live_art = game.modal.get_node("WestTransmitterArt")
	_expect(live_art.texture == live_texture and _hud_has_text(game.modal, "붉은 송신기"), "returning after failure restores the two working lights")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "붉은 송신 차단")
	var cut_art: TextureRect = game.modal.get_node("OpeningLetterArt")
	_expect(cut_art.texture != live_texture and _hud_has_text(game.modal, "흰 돛의 배") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_transmitter_cut"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "cutting the red signal reveals the ship and preserves the old saves")
	await _capture("sequel-west-transmitter-result-1.392")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "쌍탑 송신 차단 기록", "continue offers the transmitter record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "흰 돛의 배") and not game.modal.has_node("WestTransmitterCut"), "the transmitter record opens without cutting again")
	_expect(game.story_next.text == "전투 시작", "the transmitter record labels the next action as combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var tower_guard := game.arena
	var tower_guard_open := is_instance_valid(tower_guard) and game.stage == "sequel_west_warning_guard"
	_expect(tower_guard_open, "cutting the signal leads into a playable fight on the way to the warning balcony")
	if not tower_guard_open:
		return
	tower_guard.set_process(false)
	var tower_guard_hash := FileAccess.get_sha256(separate_save)
	tower_guard.bell.wait = 0.0
	tower_guard.step(1.0 / 60.0)
	game._refresh_battle()
	_expect(tower_guard.foes.size() == 4 and tower_guard.bell_attack_name() == "망루 파동"
		and tower_guard.bell.charge_left > 0.0 and game.bell_refuge_button.visible,
		"the warden's named pulse opens the refuge control")
	await _capture("sequel-west-warning-guard-1.611")
	game.bell_refuge_button.pressed.emit()
	_expect(tower_guard.goal_active and tower_guard.bell.in_light(tower_guard.goal),
		"the refuge control moves the active hero toward the lit terrace")
	var tower_wave := game.hud.get_node_or_null("TowerWaveInterrupt") as Button
	var tower_ina := tower_guard.heroes[1]
	var tower_warden := tower_guard.foes[0]
	_expect(tower_wave != null and not tower_wave.visible and game.bell_refuge_button.visible,
		"the tower keeps the refuge available when Ina is too far to interrupt")
	tower_guard.heroes[0].at = tower_ina.at
	tower_ina.at = tower_warden.at - Vector2(180, 0)
	tower_guard.focus = 0
	var previous_foe := tower_guard.foes[1]
	tower_guard.order_attack(previous_foe)
	game._refresh_battle()
	_expect(tower_wave != null and tower_wave.visible and game.bell_refuge_button.visible
		and not tower_wave.get_global_rect().intersects(game.bell_refuge_button.get_global_rect()),
		"the tower shows distinct interrupt and refuge controls when both are available")
	if tower_wave != null and tower_wave.visible:
		await _capture("sequel-tower-wave-interrupt-1.624")
		var wave_tap := InputEventMouseButton.new()
		wave_tap.button_index = MOUSE_BUTTON_LEFT
		wave_tap.position = tower_wave.get_global_rect().get_center()
		wave_tap.pressed = true
		root.push_input(wave_tap, true)
		wave_tap.pressed = false
		root.push_input(wave_tap, true)
		_expect(tower_guard.bell.charge_left == 0.0 and tower_ina.cooldowns[0] > 0.0 and tower_warden.frozen > 0.0
			and not tower_wave.visible, "one touch interrupts the tower pulse using normal freeze and cooldown")
		_expect(tower_guard.focus == 0 and tower_guard.order_target == previous_foe,
			"the tower shortcut keeps the active ally and attack order")
	for hero in tower_guard.heroes:
		hero.hp = 0
	tower_guard.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "경고 망루를 확보하지 못했습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == tower_guard_hash, "defeat keeps the completed transmitter puzzle and offers help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	tower_guard = game.arena
	tower_guard.set_process(false)
	var guard_pulse_stopped := false
	for frame in 4800:
		if tower_guard.resolved:
			break
		var warden := tower_guard.foes[0]
		var navigator := tower_guard.heroes[tower_guard.focus]
		if tower_guard.bell.charge_left > 0.0 and navigator.at.distance_to(warden.at) < 340.0 and navigator.cooldowns[0] <= 0.0:
			tower_guard.cast(0, warden.at)
			guard_pulse_stopped = guard_pulse_stopped or tower_guard.bell.charge_left == 0.0
		elif frame == 0:
			tower_guard.move_on_ground(Vector2(572, 397))
		elif frame % 20 == 0 and guard_pulse_stopped:
			for slot in 3:
				tower_guard.quick_cast(slot)
		tower_guard.step(1.0 / 60.0)
	_expect(guard_pulse_stopped and tower_guard.won, "Ina interrupts the pulse and the party wins through ordinary combat")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "망루 확보를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == tower_guard_hash,
		"blocked victory storage keeps the transmitter checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "west_warning_guard_cleared",
		"retrying the save records the victory without another fight")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "경고 망루로", "continue offers the warning balcony after the saved victory")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var warning_open := is_instance_valid(game.modal) and game.modal.has_node("WestShipWarningLight")
	_expect(warning_open, "the saved victory leads to the warning balcony")
	if not warning_open:
		return
	var warning_hash := FileAccess.get_sha256(separate_save)
	var warning_art: TextureRect = game.modal.get_node("WestShipWarningArt")
	var inbound_art := warning_art.texture
	_press(game.modal, "답신 확인")
	_expect(_hud_has_text(game.modal, "먼저 경고등") and FileAccess.get_sha256(separate_save) == warning_hash, "no answer is recorded before warning the ship")
	await _capture("sequel-west-ship-warning-inbound-1.393")
	game.modal.get_node("WestShipWarningLight").pressed.emit()
	_expect(warning_art.texture != inbound_art and _hud_has_text(game.modal, "선회") and FileAccess.get_sha256(separate_save) == warning_hash,
		"the warning shows the ship turning before the answer is recorded")
	await _capture("sequel-west-ship-warning-turned-1.393")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("WestShipWarningReply").pressed.emit()
	_expect(_hud_has_text(game.modal, "답신을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == warning_hash,
		"a failed warning write preserves the transmitter record")
	_press(game.modal, "돌아가기")
	warning_art = game.modal.get_node("WestShipWarningArt")
	_expect(warning_art.texture != inbound_art and _hud_has_text(game.modal, "선회"), "the ship stays turned after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestShipWarningReply").pressed.emit()
	_expect(_hud_has_text(game.modal, "안전한 물길") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_ship_warned"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the ship's answer preserves the route and part one")
	await _capture("sequel-west-ship-warning-result-1.393")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "흰 돛의 배 답신", "continue offers the ship's answer")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "안전한 물길") and not game.modal.has_node("WestShipWarningReply"), "the ship's answer reopens without warning again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var captain_open := is_instance_valid(game.modal) and game.modal.has_node("WestCaptainListen")
	_expect(captain_open, "the ship's reply leads to the captain's cabin")
	if not captain_open:
		return
	var seon_hash := FileAccess.get_sha256(separate_save)
	game.modal.get_node("WestCaptainListen").pressed.emit()
	_expect(_hud_has_text(game.modal, "선장 세온") and _hud_has_text(game.modal, "달염전")
		and game.story_photo.texture != null and FileAccess.get_sha256(separate_save) == seon_hash,
		"Seon's first page displays his portrait and keeps the reply checkpoint")
	await _capture("sequel-west-captain-meeting-1.394")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "도선 신호") and _hud_has_text(game.modal, "똑같"), "Seon explains why the forged signal worked")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "증언 기록" and _hud_has_text(game.modal, "항해일지"), "Seon offers the voyage log after explaining the signal")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "선장의 증언을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == seon_hash,
		"a failed captain write retains the ship reply")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "증언 기록" and _hud_has_text(game.modal, "항해일지"), "a failed write restores the captain's last page")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "항해일지") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_captain_met"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the captain's testimony preserves the route and part one")
	await _capture("sequel-west-captain-result-1.394")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "선장 세온의 증언", "continue offers the captain's testimony")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "항해일지") and not game.modal.has_node("WestCaptainListen"), "the testimony reopens without another conversation")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var voyage_log_open := is_instance_valid(game.modal) and game.modal.has_node("WestVoyageLogRecord")
	_expect(voyage_log_open, "the captain's testimony leads to the voyage log")
	if not voyage_log_open:
		return
	var log_hash := FileAccess.get_sha256(separate_save)
	var log_record: Button = game.modal.get_node("WestVoyageLogRecord")
	_expect(log_record.disabled, "recording is blocked until the clues are matched")
	game.modal.get_node("WestVoyageLogBook").pressed.emit()
	var reading: Control = game.modal.get_node("WestVoyageReading")
	_expect(reading.visible and _hud_has_text(reading, "04:00") and _hud_has_text(reading, "북동쪽"),
		"the voyage log reveals both the time and bearing")
	game.modal.get_node("WestVoyageLogRelay").pressed.emit()
	_expect(log_record.disabled and FileAccess.get_sha256(separate_save) == log_hash, "the right buoy cannot compensate for the wrong time")
	_press(game.modal, "시각 02:00")
	_press(game.modal, "남서 부표")
	_expect(log_record.disabled and _hud_has_text(game.modal, "남서쪽") and FileAccess.get_sha256(separate_save) == log_hash,
		"the right time cannot compensate for the wrong buoy")
	game.modal.get_node("WestVoyageLogRelay").pressed.emit()
	_expect(not log_record.disabled and _hud_has_text(game.modal, "일치합니다"), "the time and bearing together identify the relay")
	await _capture("sequel-west-voyage-log-ready-1.395")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	log_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "중계점을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == log_hash,
		"the failed write preserves the captain's testimony")
	_press(game.modal, "돌아가기")
	log_record = game.modal.get_node("WestVoyageLogRecord")
	_expect(not log_record.disabled and _hud_has_text(game.modal, "일치합니다"), "both clues are retained after the failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	log_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "중계 부표") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_voyage_log_matched"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the voyage log preserves the route and part one")
	await _capture("sequel-west-voyage-log-result-1.395")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북동 중계 부표 기록", "continue offers the relay's location")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "중계 부표") and not game.modal.has_node("WestVoyageLogRecord"), "the relay location opens without matching again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var relay_open := is_instance_valid(game.modal) and game.modal.has_node("WestRelayReflector")
	_expect(relay_open, "the voyage log leads to the northeast relay")
	if not relay_open:
		return
	var relay_hash := FileAccess.get_sha256(separate_save)
	var relay_art: TextureRect = game.modal.get_node("WestRelayArt")
	var before_turn := relay_art.texture
	game.modal.get_node("WestRelayReflector").pressed.emit()
	_expect(_hud_has_text(game.modal, "먼저 잠금 고리") and relay_art.texture == before_turn
		and FileAccess.get_sha256(separate_save) == relay_hash, "the reflector cannot turn while locked")
	game.modal.get_node("WestRelayLock").pressed.emit()
	_press(game.modal, "표찰 기록")
	_expect(_hud_has_text(game.modal, "먼저 반사판") and FileAccess.get_sha256(separate_save) == relay_hash,
		"unlocking alone does not expose the maintenance tag")
	await _capture("sequel-west-relay-unlocked-1.396")
	game.modal.get_node("WestRelayReflector").pressed.emit()
	_expect(relay_art.texture != before_turn and _hud_has_text(game.modal, "검은 닻")
		and FileAccess.get_sha256(separate_save) == relay_hash, "turning the reflector exposes the tag without saving")
	await _capture("sequel-west-relay-revealed-1.396")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "표찰 기록")
	_expect(_hud_has_text(game.modal, "표찰을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == relay_hash,
		"a failed tag write keeps the voyage log")
	_press(game.modal, "돌아가기")
	relay_art = game.modal.get_node("WestRelayArt")
	_expect(relay_art.texture != before_turn and _hud_has_text(game.modal, "검은 닻"), "the tag stays exposed after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("WestRelayTag").pressed.emit()
	_expect(_hud_has_text(game.modal, "검은 닻 정비소") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "west_relay_tag_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the tag record preserves the route and part one")
	await _capture("sequel-west-relay-result-1.396")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "중계 부표 정비 표찰", "continue offers the maintenance tag record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "검은 닻 정비소") and not game.modal.has_node("WestRelayReflector"), "the tag record opens without turning the reflector again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var shop_open := is_instance_valid(game.modal) and game.modal.has_node("BlackAnchorRecord")
	_expect(shop_open, "the relay tag leads to the black anchor workshop")
	if not shop_open:
		return
	var shop_hash := FileAccess.get_sha256(separate_save)
	var shop_record: Button = game.modal.get_node("BlackAnchorRecord")
	_expect(shop_record.disabled and _hud_has_text(game.modal, "조사 0/2"), "the workshop starts with both clues unexamined")
	_press(game.modal, "프리즘 상자")
	_press(game.modal, "프리즘 상자")
	_expect(shop_record.disabled and _hud_has_text(game.modal, "조사 1/2") and _hud_has_text(game.modal, "동쪽 작업 부두")
		and FileAccess.get_sha256(separate_save) == shop_hash, "the crate does not count twice")
	game.modal.get_node("BlackAnchorBench").pressed.emit()
	_expect(not shop_record.disabled and _hud_has_text(game.modal, "조사 2/2") and _hud_has_text(game.modal, "기름"),
		"the oil and crate complete the inquiry in either order")
	await _capture("sequel-black-anchor-ready-1.397")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	shop_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "발송표를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == shop_hash,
		"a failed workshop record preserves the relay tag")
	_press(game.modal, "돌아가기")
	shop_record = game.modal.get_node("BlackAnchorRecord")
	_expect(not shop_record.disabled and _hud_has_text(game.modal, "조사 2/2"), "both clues stay examined after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	shop_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "동쪽 작업 부두") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "black_anchor_dispatch_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the workshop record preserves the route and part one")
	await _capture("sequel-black-anchor-result-1.397")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "검은 닻 정비소 기록", "continue offers the workshop dispatch record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "동쪽 작업 부두") and not game.modal.has_node("BlackAnchorRecord"), "the workshop record opens without searching again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var east_pier_open := is_instance_valid(game.modal) and game.modal.has_node("EastWorkPierCrane")
	_expect(east_pier_open, "the dispatch tag leads to the east work pier")
	if not east_pier_open:
		return
	var east_pier_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "덮개 들어 올리기")
	_expect(_hud_has_text(game.modal, "먼저 고정줄") and FileAccess.get_sha256(separate_save) == east_pier_hash,
		"the crane cannot lift the cover while tied")
	game.modal.get_node("EastWorkPierRope").pressed.emit()
	_expect(_hud_has_text(game.modal, "고정줄을 풀었습니다") and FileAccess.get_sha256(separate_save) == east_pier_hash,
		"untying the rope readies the crane without saving")
	await _capture("sequel-east-work-pier-ready-1.398")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("EastWorkPierCrane").pressed.emit()
	_expect(_hud_has_text(game.modal, "송신기를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == east_pier_hash,
		"a failed pier write preserves the dispatch tag")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "고정줄을 풀었습니다"), "the rope stays untied after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("EastWorkPierCrane").pressed.emit()
	_expect(_hud_has_text(game.modal, "송신기") and _hud_has_text(game.modal, "프리즘") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "east_work_pier_rig_unveiled"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "revealing the rig preserves the route and part one")
	await _capture("sequel-east-work-pier-result-1.398")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "동쪽 작업 부두 기록", "continue offers the east pier record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "송신기") and not game.modal.has_node("EastWorkPierCrane"), "the uncovered rig reopens without lifting the cover again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var dispatch_opened := is_instance_valid(game.modal) and game.modal.has_node("EastRigDispatchReview")
	_expect(dispatch_opened, "the uncovered rig leads to its service hatch")
	if not dispatch_opened:
		return
	var rig_hash := FileAccess.get_sha256(separate_save)
	var rig_art: TextureRect = game.modal.get_node("EastRigDispatchArt")
	var closed_rig := rig_art.texture
	_press(game.modal, "출항표 펼치기")
	_expect(_hud_has_text(game.modal, "먼저 점검 덮개") and FileAccess.get_sha256(separate_save) == rig_hash,
		"the dispatch card cannot be read before the hatch is opened")
	game.modal.get_node("EastRigDispatchHatch").pressed.emit()
	_expect(rig_art.texture != closed_rig and _hud_has_text(game.modal, "접힌 출항표")
		and FileAccess.get_sha256(separate_save) == rig_hash, "the open hatch reveals the card without saving")
	await _capture("sequel-east-rig-dispatch-ready-1.399")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("EastRigDispatchReview").pressed.emit()
	_expect(_hud_has_text(game.modal, "출항표를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == rig_hash,
		"a failed dispatch card write preserves the work pier record")
	_press(game.modal, "돌아가기")
	rig_art = game.modal.get_node("EastRigDispatchArt")
	_expect(rig_art.texture != closed_rig and _hud_has_text(game.modal, "접힌 출항표"), "the hatch stays open after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.modal.get_node("EastRigDispatchReview").pressed.emit()
	_expect(_hud_has_text(game.modal, "쌍물길 교차점") and _hud_has_text(game.modal, "해질녘") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "east_rig_dispatch_read"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the card reveals the crossing and preserves previous progress")
	await _capture("sequel-east-rig-dispatch-result-1.399")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "선상 송신기 출항표", "continue offers the dispatch card record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "쌍물길 교차점") and not game.modal.has_node("EastRigDispatchHatch"), "the card opens without repeating the search")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var crossing_open := is_instance_valid(game.modal) and game.modal.has_node("TwinChannelSend")
	_expect(crossing_open, "the dispatch card leads to the twin channel crossing")
	if not crossing_open:
		return
	var crossing_hash := FileAccess.get_sha256(separate_save)
	var send_guide: Button = game.modal.get_node("TwinChannelSend")
	var supply_ship: Button = game.modal.get_node("TwinChannelSupply")
	var mail_ship: Button = game.modal.get_node("TwinChannelMail")
	_expect(send_guide.disabled, "the two ships start without assigned routes")
	supply_ship.pressed.emit()
	supply_ship.pressed.emit()
	mail_ship.pressed.emit()
	_expect(send_guide.disabled and _hud_has_text(game.modal, "보급선은 깊은 물길")
		and FileAccess.get_sha256(separate_save) == crossing_hash, "the shallow route cannot be assigned to the supply ship")
	supply_ship.pressed.emit()
	_expect(send_guide.disabled and _hud_has_text(game.modal, "같은 물길"), "both ships cannot use the same route")
	mail_ship.pressed.emit()
	_expect(not send_guide.disabled and _hud_has_text(game.modal, "서로 다른 물길"), "each ship can be guided down its own waterway")
	await _capture("sequel-twin-channel-ready-1.400")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	send_guide.pressed.emit()
	_expect(_hud_has_text(game.modal, "안내를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == crossing_hash,
		"a failed channel write preserves the dispatch card")
	_press(game.modal, "돌아가기")
	send_guide = game.modal.get_node("TwinChannelSend")
	_expect(not send_guide.disabled and _hud_has_text(game.modal, "서로 다른 물길"), "both assignments are restored after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	send_guide.pressed.emit()
	_expect(_hud_has_text(game.modal, "무사히") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "twin_channel_guided"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "both ships pass while the existing route and part one are preserved")
	await _capture("sequel-twin-channel-result-1.400")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "쌍물길 안내 기록", "continue offers the twin channel record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "무사히") and not game.modal.has_node("TwinChannelSend"), "the safe crossing reopens without assigning again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var tail_open := is_instance_valid(game.modal) and game.modal.has_node("WorkboatTailFollow")
	_expect(tail_open, "the safe crossing leads to the workboat lookout")
	if not tail_open:
		return
	var tail_hash := FileAccess.get_sha256(separate_save)
	var follow: Button = game.modal.get_node("WorkboatTailFollow")
	_expect(follow.disabled, "no boat can be followed without identification")
	_press(game.modal, "그물 실은 배")
	_expect(follow.disabled and _hud_has_text(game.modal, "어선") and FileAccess.get_sha256(separate_save) == tail_hash, "fishing nets identify the wrong boat")
	game.modal.get_node("WorkboatTailTarget").pressed.emit()
	_expect(not follow.disabled and _hud_has_text(game.modal, "빈 프리즘"), "the empty prism mount identifies the workboat")
	await _capture("sequel-workboat-tail-ready-1.401")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	follow.pressed.emit()
	_expect(_hud_has_text(game.modal, "항적을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == tail_hash, "a failed trail write keeps the crossing")
	_press(game.modal, "돌아가기")
	follow = game.modal.get_node("WorkboatTailFollow")
	_expect(not follow.disabled and _hud_has_text(game.modal, "빈 프리즘"), "the workboat remains selected after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	follow.pressed.emit()
	_expect(_hud_has_text(game.modal, "폐선 조선소") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "workboat_tail_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the trail record preserves the route and part one")
	await _capture("sequel-workboat-tail-result-1.401")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "작업선 추적 기록", "continue offers the workboat trail")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "폐선 조선소") and not game.modal.has_node("WorkboatTailFollow"), "the trail opens without identifying the boat again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var shipyard_open := is_instance_valid(game.modal) and game.modal.has_node("ShipyardWatch")
	_expect(shipyard_open, "the trail leads to the shipyard approach")
	if not shipyard_open:
		return
	var shipyard_hash := FileAccess.get_sha256(separate_save)
	var watch: Button = game.modal.get_node("ShipyardWatch")
	_expect(watch.disabled, "the lookout must be selected before watching")
	game.modal.get_node("ShipyardPier").pressed.emit()
	_expect(watch.disabled and _hud_has_text(game.modal, "감시") and FileAccess.get_sha256(separate_save) == shipyard_hash,
		"the exposed pier does not commit the approach")
	game.modal.get_node("ShipyardStairs").pressed.emit()
	_expect(not watch.disabled and _hud_has_text(game.modal, "눈에 띄지"), "the stone stairs overlook the dock")
	await _capture("sequel-shipyard-lookout-ready-1.402")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	watch.pressed.emit()
	_expect(_hud_has_text(game.modal, "관찰 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == shipyard_hash,
		"a failed observation write preserves the workboat trail")
	_press(game.modal, "돌아가기")
	watch = game.modal.get_node("ShipyardWatch")
	_expect(not watch.disabled, "the stairs remain selected after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	watch.pressed.emit()
	_expect(_hud_has_text(game.modal, "등불을 세 번") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "shipyard_signal_seen"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "watching preserves the route and part one")
	await _capture("sequel-shipyard-lookout-result-1.402")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "폐선 조선소 관찰 기록", "continue offers the shipyard observation")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "등불을 세 번") and not game.modal.has_node("ShipyardWatch"),
		"the observed signal is available without choosing the approach again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var drydock_open := is_instance_valid(game.modal) and game.modal.has_node("DrydockSend")
	_expect(drydock_open, "observing the signal leads inside the covered drydock")
	if not drydock_open:
		return
	var drydock_hash := FileAccess.get_sha256(separate_save)
	var send_dock_signal: Button = game.modal.get_node("DrydockSend")
	var dock_lantern: Button = game.modal.get_node("DrydockLantern")
	_expect(send_dock_signal.disabled and _hud_has_text(game.modal, "0 / 3"), "the drydock signal starts empty")
	dock_lantern.pressed.emit()
	_press(game.modal, "등불 깜빡이기")
	_expect(send_dock_signal.disabled and _hud_has_text(game.modal, "2 / 3") and FileAccess.get_sha256(separate_save) == drydock_hash,
		"both input methods count toward the observed signal without saving it early")
	dock_lantern.pressed.emit()
	_expect(not send_dock_signal.disabled and _hud_has_text(game.modal, "3 / 3") and dock_lantern.disabled, "the signal is ready after exactly three flashes")
	await _capture("sequel-drydock-lantern-ready-1.403")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	send_dock_signal.pressed.emit()
	_expect(_hud_has_text(game.modal, "신호를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == drydock_hash,
		"a failed signal write preserves the shipyard observation")
	_press(game.modal, "돌아가기")
	send_dock_signal = game.modal.get_node("DrydockSend")
	_expect(not send_dock_signal.disabled and _hud_has_text(game.modal, "3 / 3"), "the three flashes are kept after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	send_dock_signal.pressed.emit()
	_expect(_hud_has_text(game.modal, "이중 수로") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "drydock_prism_traced"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the prism clue preserves the route and part one")
	await _capture("sequel-drydock-lantern-result-1.403")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "선거 프리즘 기록", "continue offers the prism record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "이중 수로") and not game.modal.has_node("DrydockSend"),
		"the clue can be read again without repeating the lantern signal")
	_expect(game.story_next.text == "전투 시작", "the drydock clue labels the next action as combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var drydock_skirmish := game.arena
	var skirmish_open := game.stage == "sequel_drydock_escape" and is_instance_valid(drydock_skirmish)
	_expect(skirmish_open, "reading the prism clue leads to a playable drydock fight before the tidal arches")
	if not skirmish_open:
		return
	drydock_skirmish.set_process(false)
	var skirmish_hash := FileAccess.get_sha256(separate_save)
	_expect(drydock_skirmish.is_lookout and drydock_skirmish.foes.size() == 5
		and is_instance_valid(game.lookout_flank) and drydock_skirmish.lookout_protects(drydock_skirmish.foes[1],
			drydock_skirmish.heroes[drydock_skirmish.focus].at), "a shield covers the inner gunner and the flank shortcut is available")
	await _capture("sequel-drydock-escape-1.609")
	var gunner_target := game.hud.get_node_or_null("DrydockGunnerTarget") as Button
	_expect(gunner_target != null and not gunner_target.visible and game.lookout_flank.visible,
		"covered drydock gunner offers a flank instead of a target")
	if gunner_target != null:
		game.lookout_flank.pressed.emit()
		var drydock_leader := drydock_skirmish.heroes[drydock_skirmish.focus]
		var original_position := drydock_leader.at
		drydock_leader.at = drydock_skirmish.goal
		drydock_skirmish.goal_active = false
		game._refresh_battle()
		_expect(gunner_target.visible and not game.lookout_flank.visible and game.objective.text.contains("안쪽 사수 공격"),
			"the flank destination exposes the gunner and offers a one-tap target")
		await _capture("sequel-drydock-gunner-target-1.629")
		var drydock_tap := InputEventMouseButton.new()
		drydock_tap.button_index = MOUSE_BUTTON_LEFT
		drydock_tap.position = gunner_target.get_global_rect().get_center()
		drydock_tap.pressed = true
		root.push_input(drydock_tap, true)
		var flank_position := drydock_leader.at
		drydock_leader.at = original_position
		game._refresh_battle()
		drydock_tap.pressed = false
		root.push_input(drydock_tap, true)
		_expect(drydock_skirmish.order_target == null and not gunner_target.visible,
			"regaining cover cancels the target press")
		drydock_leader.at = flank_position
		game._refresh_battle()
		drydock_tap.pressed = true
		root.push_input(drydock_tap, true)
		drydock_tap.pressed = false
		root.push_input(drydock_tap, true)
		game._refresh_battle()
		_expect(drydock_skirmish.order_target == drydock_skirmish.foes[1] and not gunner_target.visible,
			"a fresh tap targets the exposed inner gunner")
	for hero in drydock_skirmish.heroes:
		hero.hp = 0
	drydock_skirmish.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "철수로를 확보하지 못했습니다") and FileAccess.get_sha256(separate_save) == skirmish_hash,
		"defeat leaves the drydock clue intact")
	_expect(game.modal.has_node("BattleHelpButton"), "the drydock defeat offers the flank and dodge guide")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	drydock_skirmish = game.arena
	drydock_skirmish.set_process(false)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for frame in 4500:
		if drydock_skirmish.resolved:
			break
		if frame % 15 == 0 and not drydock_skirmish.evade_lookout_water_shot():
			drydock_skirmish.seek_lookout_flank()
			for slot in 3:
				drydock_skirmish.quick_cast(slot)
		drydock_skirmish.step(1.0 / 60.0)
	_expect(drydock_skirmish.won, "dodging, flanking and skills win the fight")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "철수 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == skirmish_hash,
		"a victory save error leaves the clue intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "drydock_escape_cleared",
		"retrying the victory save records the escape without another battle")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "이중 수로로", "a saved escape resumes directly at the tidal channel")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var tidal_open := is_instance_valid(game.modal) and game.modal.has_node("TidalChannelWake")
	_expect(tidal_open, "the saved escape leads to the two tidal arches")
	if not tidal_open:
		return
	var tidal_hash := FileAccess.get_sha256(separate_save)
	game.modal.get_node("TidalChannelReef").pressed.emit()
	_expect(_hud_has_text(game.modal, "드러난 암초") and FileAccess.get_sha256(separate_save) == tidal_hash,
		"checking the reef gives an explanation and leaves progress untouched")
	await _capture("sequel-tidal-channel-reef-1.404")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("TidalChannelWake").pressed.emit()
	_expect(_hud_has_text(game.modal, "항로를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == tidal_hash,
		"a failed tidal route write preserves the drydock clue")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "젖은 수위선"), "returning from a write failure keeps the observed clue visible")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "물결이 남은 아치")
	_expect(_hud_has_text(game.modal, "견인로") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "tidal_channel_crossed"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "either input reaches the towpath without changing the existing route or part one")
	await _capture("sequel-tidal-channel-result-1.404")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "이중 수로 통과 기록", "continue offers the tidal route record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "견인로") and not game.modal.has_node("TidalChannelWake"),
		"the towpath clue reopens without choosing a channel")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var cart_open := is_instance_valid(game.modal) and game.modal.has_node("TowpathCartTracks")
	_expect(cart_open, "the channel record leads to the freight cart")
	if not cart_open:
		return
	var cart_hash := FileAccess.get_sha256(separate_save)
	var cart_tracks: Button = game.modal.get_node("TowpathCartTracks")
	cart_tracks.pressed.emit()
	cart_tracks.pressed.emit()
	_expect(_hud_has_text(game.modal, "1 / 2") and _hud_has_text(game.modal, "진흙")
		and FileAccess.get_sha256(separate_save) == cart_hash, "repeating the wheel tracks does not count as a second clue")
	await _capture("sequel-towpath-cart-tracks-1.405")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("TowpathCartBed").pressed.emit()
	_expect(_hud_has_text(game.modal, "흔적을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == cart_hash,
		"a failed cart clue write preserves the tidal crossing")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "2 / 2"), "both clues remain available after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "흔적 기록")
	_expect(_hud_has_text(game.modal, "세 종 문") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "towpath_cart_traced"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the combined clue preserves the existing route and part one")
	await _capture("sequel-towpath-cart-result-1.405")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "견인로 수레 기록", "continue offers the freight cart record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "세 종 문") and not game.modal.has_node("TowpathCartTracks"),
		"the gate clue reopens without rechecking the cart")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var gate_open := is_instance_valid(game.modal) and game.modal.has_node("ThreeBellNotice")
	_expect(gate_open, "the cart clue leads to the three-bell gate")
	if not gate_open:
		return
	var gate_hash := FileAccess.get_sha256(separate_save)
	var gate_high: Button = game.modal.get_node("ThreeBellHigh")
	var gate_low: Button = game.modal.get_node("ThreeBellLow")
	var gate_mid: Button = game.modal.get_node("ThreeBellMid")
	gate_high.pressed.emit()
	_expect(gate_high.disabled and FileAccess.get_sha256(separate_save) == gate_hash, "the notice is needed to start ringing")
	game.modal.get_node("ThreeBellNotice").pressed.emit()
	gate_high.pressed.emit()
	gate_mid.pressed.emit()
	_expect(_hud_has_text(game.modal, "0 / 3") and _hud_has_text(game.modal, "순서가 달라")
		and FileAccess.get_sha256(separate_save) == gate_hash, "a wrong bell clears the sequence without saving")
	_press(game.modal, "높은 종")
	gate_low.pressed.emit()
	_expect(_hud_has_text(game.modal, "2 / 3"), "both artwork and buttons ring the bells in order")
	await _capture("sequel-three-bell-gate-ready-1.406")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	gate_mid.pressed.emit()
	_expect(_hud_has_text(game.modal, "하역 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == gate_hash,
		"a failed gate write preserves the cart clue")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "3 / 3"), "the completed bell sequence is kept for retry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "하역 기록")
	_expect(_hud_has_text(game.modal, "종탑 문서고") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "three_bell_gate_opened"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "opening the gate preserves the existing route and part one")
	await _capture("sequel-three-bell-gate-result-1.406")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "세 종 문 하역 기록", "continue offers the gate manifest")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "종탑 문서고") and not game.modal.has_node("ThreeBellNotice"),
		"the manifest reopens without ringing the bells")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var archive_open := is_instance_valid(game.modal) and game.modal.has_node("BellArchiveSeal")
	_expect(archive_open, "the freight manifest leads to the bell tower archive")
	if not archive_open:
		return
	var archive_hash := FileAccess.get_sha256(separate_save)
	game.modal.get_node("BellArchiveLighthouse").pressed.emit()
	_expect(_hud_has_text(game.modal, "취소된") and FileAccess.get_sha256(separate_save) == archive_hash,
		"the canceled lighthouse seal does not advance the checkpoint")
	_press(game.modal, "파도 인장")
	_expect(_hud_has_text(game.modal, "조수표") and FileAccess.get_sha256(separate_save) == archive_hash,
		"the wave seal describes tides without advancing the checkpoint")
	await _capture("sequel-bell-archive-wave-1.407")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("BellArchiveSeal").pressed.emit()
	_expect(_hud_has_text(game.modal, "운반 명령을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == archive_hash,
		"a failed archive write preserves the freight manifest")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "같은 종 인장"), "the matched seal is shown after a write failure")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "종 인장")
	_expect(_hud_has_text(game.modal, "자정") and _hud_has_text(game.modal, "중앙 종루") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "bell_archive_order_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the archive order preserves the existing route and part one")
	await _capture("sequel-bell-archive-result-1.407")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "종탑 문서고 운반 명령", "continue offers the archive order")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "자정") and not game.modal.has_node("BellArchiveSeal"),
		"the archive order reopens without matching the seals again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var central_tower_open := is_instance_valid(game.modal) and game.modal.has_node("CentralTowerCut")
	_expect(central_tower_open, "the midnight order leads to the central tower")
	if not central_tower_open:
		return
	var tower_hash := FileAccess.get_sha256(separate_save)
	var cut: Button = game.modal.get_node("CentralTowerCut")
	_expect(cut.disabled, "a circuit must be inspected before isolating the prism")
	game.modal.get_node("CentralTowerPrism").pressed.emit()
	_expect(not cut.disabled and _hud_has_text(game.modal, "프리즘에만"), "the teal circuit is independent of the navigation lights")
	game.modal.get_node("CentralTowerLamps").pressed.emit()
	_expect(cut.disabled and _hud_has_text(game.modal, "세 항로") and FileAccess.get_sha256(separate_save) == tower_hash,
		"selecting the public circuit cancels the proposed cut and preserves progress")
	_press(game.modal, "청록색 장치")
	await _capture("sequel-central-tower-ready-1.408")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	cut.pressed.emit()
	_expect(_hud_has_text(game.modal, "차단을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == tower_hash,
		"a failed isolation write preserves the midnight order")
	_press(game.modal, "돌아가기")
	cut = game.modal.get_node("CentralTowerCut")
	_expect(not cut.disabled and _hud_has_text(game.modal, "프리즘에만"), "the prism circuit stays selected after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	cut.pressed.emit()
	_expect(_hud_has_text(game.modal, "표지등은") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "central_tower_isolated"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "prism isolation preserves the existing route and part one")
	await _capture("sequel-central-tower-result-1.408")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "중앙 종루 차단 기록", "continue offers the tower isolation record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "표지등은") and not game.modal.has_node("CentralTowerCut"),
		"the safe harbor reopens without working the cutoff again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var quay_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "우편선도")
	_expect(quay_open and _hud_has_text(game.modal, "선장 세온"), "the harbor epilogue starts with the captain confirming both arrivals")
	if not quay_open:
		return
	var quay_hash := FileAccess.get_sha256(separate_save)
	await _capture("sequel-midnight-quay-arrival-1.409")
	game.story_next.pressed.emit()
	var prism_found := is_instance_valid(game.modal) and game.modal.has_node("MidnightQuayPrism")
	_expect(prism_found and FileAccess.get_sha256(separate_save) == quay_hash, "hearing the captain does not record the prism before inspection")
	if not prism_found:
		return
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("MidnightQuayPrism").pressed.emit()
	_expect(_hud_has_text(game.modal, "문양을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == quay_hash,
		"a failed prism mark write keeps the tower isolation")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "갈라진 왕관"), "the inspected mark is kept for retry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "문양 기록")
	_expect(_hud_has_text(game.modal, "갈라진 왕관") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "midnight_quay_mark_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the mark preserves the existing route and part one")
	await _capture("sequel-midnight-quay-result-1.409")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "자정 입항 기록", "continue offers the quay epilogue")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "갈라진 왕관") and not game.modal.has_node("MidnightQuayPrism"),
		"the prism mark reopens without repeating the captain's conversation")
	_expect(game.story_next.text == "전투 시작", "the quay epilogue labels the next action as combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var quay_pursuit := game.arena
	var pursuit_open := is_instance_valid(quay_pursuit) and game.stage == "sequel_midnight_quay_pursuit"
	_expect(pursuit_open, "the quay record leads into a playable pursuit before the foundry")
	if not pursuit_open:
		return
	quay_pursuit.set_process(false)
	var pursuit_hash := FileAccess.get_sha256(separate_save)
	var quay_runner := quay_pursuit.foes[0]
	quay_runner.attack_wait = 0.0
	quay_pursuit._enemy_turn(quay_runner, 1.0 / 60.0)
	game._refresh_battle()
	var pursuit_lane: Rect2 = quay_runner.warning_lane
	_expect(quay_pursuit.foes.size() == 4 and pursuit_lane.has_area() and game.dyke_evade.visible,
		"the runner and supporting foes open with a readable charge and dodge button")
	await _capture("sequel-midnight-quay-pursuit-1.612")
	game.dyke_evade.pressed.emit()
	_expect(quay_pursuit.goal_active and not pursuit_lane.has_point(quay_pursuit.goal), "the dodge button moves out of the charge lane")
	for frame in 210:
		if quay_pursuit.dyke_exposed_until > quay_pursuit.clock:
			break
		quay_pursuit.step(1.0 / 60.0)
	game._refresh_battle()
	var quay_counter := game.hud.get_node_or_null("MidnightQuayCounterTarget") as Button
	_expect(quay_counter != null and quay_counter.visible and not game.dyke_evade.visible
		and quay_counter.position == game.dyke_evade.position, "a completed charge swaps the dodge for the runner counter")
	if quay_counter != null and quay_counter.visible:
		await _capture("sequel-midnight-quay-counter-1.626")
		var quay_counter_tap := InputEventMouseButton.new()
		quay_counter_tap.button_index = MOUSE_BUTTON_LEFT
		quay_counter_tap.position = quay_counter.get_global_rect().get_center()
		quay_counter_tap.pressed = true
		root.push_input(quay_counter_tap, true)
		var original_opening := quay_pursuit.dyke_exposed_until
		quay_pursuit.dyke_exposed_until = quay_pursuit.clock
		game._refresh_battle()
		quay_counter_tap.pressed = false
		root.push_input(quay_counter_tap, true)
		_expect(quay_pursuit.order_target == null and not quay_counter.visible,
			"the runner counter cancels if the opening ends during a press")
		quay_pursuit.dyke_exposed_until = original_opening
		game._refresh_battle()
		quay_counter_tap.pressed = true
		root.push_input(quay_counter_tap, true)
		quay_counter_tap.pressed = false
		root.push_input(quay_counter_tap, true)
		game._refresh_battle()
		_expect(quay_pursuit.order_target == quay_runner and not quay_counter.visible
			and game.objective.text.contains("공격을 이어가세요"), "a fresh tap attacks the exposed runner and removes the redundant shortcut")
	for hero in quay_pursuit.heroes:
		hero.hp = 0
	quay_pursuit.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "주조소 길을 확보하지 못했습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == pursuit_hash, "defeat preserves the prism and offers help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	quay_pursuit = game.arena
	quay_pursuit.set_process(false)
	var saw_quay_opening := false
	for frame in 4500:
		if quay_pursuit.resolved:
			break
		if frame % 9 == 0 and not quay_pursuit.evade_dyke_charge():
			for slot in 3:
				quay_pursuit.quick_cast(slot)
		quay_pursuit.step(1.0 / 60.0)
		saw_quay_opening = saw_quay_opening or quay_pursuit.dyke_exposed_until > quay_pursuit.clock
	_expect(saw_quay_opening and quay_pursuit.won, "charges expose the runner and regular skills win the fight")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "주조소 길 확보를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == pursuit_hash,
		"failed victory storage keeps the recorded crest")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "midnight_quay_pursuit_cleared",
		"the saved victory advances without repeating the fight")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "주조소로", "continue takes the party to the foundry after the saved fight")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var foundry_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "주조공 하린")
	_expect(foundry_open, "the saved victory leads to the glass caster")
	if not foundry_open:
		return
	var foundry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	if not game.modal.has_node("HarborFoundryLog"):
		_expect(false, "Harin opens the foundry evidence scene")
		return
	game.modal.get_node("HarborFoundryLog").pressed.emit()
	_expect(_hud_has_text(game.modal, "주조틀부터") and FileAccess.get_sha256(separate_save) == foundry_hash,
		"the delivery log needs a matched mold before advancing")
	game.modal.get_node("HarborFoundryMold").pressed.emit()
	_expect(_hud_has_text(game.modal, "같은 왕관"), "the recovered prism matches Harin's mold")
	await _capture("sequel-harbor-foundry-ready-1.410")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("HarborFoundryLog").pressed.emit()
	_expect(_hud_has_text(game.modal, "납품 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == foundry_hash,
		"a failed mold trace preserves the quay record")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "같은 왕관"), "the mold match is restored after a write failure")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "납품 장부")
	_expect(_hud_has_text(game.modal, "방파제 아래") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "harbor_foundry_traced"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the foundry trace preserves the existing route and part one")
	await _capture("sequel-harbor-foundry-result-1.410")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "항구 주조소 납품 기록", "continue offers the foundry trace")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "방파제 아래") and not game.modal.has_node("HarborFoundryLog"),
		"the delivery record reopens without matching the mold again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var breakwater_open := is_instance_valid(game.modal) and game.modal.has_node("BreakwaterVaultDoor")
	_expect(breakwater_open, "the foundry record leads to the third breakwater vault")
	if not breakwater_open:
		return
	var breakwater_hash := FileAccess.get_sha256(separate_save)
	game.modal.get_node("BreakwaterVaultDoor").pressed.emit()
	_expect(_hud_has_text(game.modal, "배수 밸브") and FileAccess.get_sha256(separate_save) == breakwater_hash,
		"the flooded threshold blocks entry and preserves the foundry record")
	game.modal.get_node("BreakwaterVaultValve").pressed.emit()
	var breakwater_art: TextureRect = game.modal.get_node("BreakwaterVaultArt")
	_expect(_hud_has_text(game.modal, "문턱") and breakwater_art.texture.resource_path.ends_with("sequel_breakwater_drained.webp"),
		"the valve visibly drains the threshold")
	await _capture("sequel-breakwater-vault-ready-1.411")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("BreakwaterVaultDoor").pressed.emit()
	_expect(_hud_has_text(game.modal, "보관실 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == breakwater_hash,
		"a failed vault write preserves the foundry record")
	_press(game.modal, "돌아가기")
	breakwater_art = game.modal.get_node("BreakwaterVaultArt")
	_expect(breakwater_art.texture.resource_path.ends_with("sequel_breakwater_drained.webp"), "the drained view is restored after a write failure")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "세 번째 문")
	_expect(_hud_has_text(game.modal, "옛 해도") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "breakwater_vault_opened"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the recovered chart preserves the existing route and part one")
	await _capture("sequel-breakwater-vault-result-1.411")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "방파제 보관실 기록", "continue offers the discovered chart")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "옛 해도") and not game.modal.has_node("BreakwaterVaultDoor"),
		"the chart reopens without operating the valve again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var vault_chart_open := is_instance_valid(game.modal) and game.modal.has_node("VaultChartMissingVillage")
	_expect(vault_chart_open, "the breakwater chart room opens a full map comparison")
	if not vault_chart_open:
		return
	var vault_chart_hash := FileAccess.get_sha256(separate_save)
	var lost_village: Button = game.modal.get_node("VaultChartMissingVillage")
	lost_village.pressed.emit()
	_expect(_hud_has_text(game.modal, "현행 해도도") and FileAccess.get_sha256(separate_save) == vault_chart_hash,
		"a village cannot be recorded before checking the other chart")
	_press(game.modal, "현행 해도")
	_expect(not lost_village.visible and game.modal.get_node("VaultChartHarbor").visible, "only the missing village disappears in the current chart")
	await _capture("sequel-vault-chart-current-1.412")
	_press(game.modal, "옛 해도")
	_expect(lost_village.visible and _hud_has_text(game.modal, "현행 해도에서 빠진"), "returning to the old chart restores the missing marker")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	lost_village.pressed.emit()
	_expect(_hud_has_text(game.modal, "해도 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == vault_chart_hash,
		"a failed chart write leaves the vault record unchanged")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "현행 해도에서 빠진"), "comparison remains available after the failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "잔물섬")
	_expect(_hud_has_text(game.modal, "어촌 기록") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "vault_chart_village_marked"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the chart result preserves the existing route and part one")
	await _capture("sequel-vault-chart-result-1.412")
	_press(game.modal, "다리로")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "잔물섬 어촌 기록", "continue offers the recorded village")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "어촌 기록") and game.modal.get_node("VaultChartMissingVillage").visible,
		"the recorded village reopens directly on the old chart")
	_press(game.modal, "잔물섬으로")
	await SceneWait.after_preparation(game)
	var island_open := is_instance_valid(game.modal) and game.modal.has_node("RillIslandInnerPier")
	_expect(island_open, "the old chart leads to the island landing")
	if not island_open:
		return
	var island_hash := FileAccess.get_sha256(separate_save)
	game.modal.get_node("RillIslandOuterPier").pressed.emit()
	_expect(_hud_has_text(game.modal, "널빤지") and FileAccess.get_sha256(separate_save) == island_hash,
		"the broken pier offers a clue without committing the landing")
	await _capture("sequel-rill-island-outer-1.413")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.modal.get_node("RillIslandInnerPier").pressed.emit()
	_expect(_hud_has_text(game.modal, "접안 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == island_hash,
		"a failed landing write preserves the island chart")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "등불과 밧줄"), "the inner pier clue remains after a write failure")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "안쪽 선착장")
	_expect(_hud_has_text(game.modal, "우편지기 다혜") and _hud_has_text(game.modal, "편지") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "rill_island_landed"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "landing and meeting Dahae preserves the existing route and part one")
	await _capture("sequel-rill-island-result-1.413")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "잔물섬 입항 기록", "continue offers the village landing")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "우편지기 다혜") and not game.modal.has_node("RillIslandInnerPier"),
		"the caretaker reopens without docking again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var post_sort_open := is_instance_valid(game.modal) and game.modal.has_node("RillPostPineLetter")
	_expect(post_sort_open, "Dahae opens the island mail sorting desk")
	if not post_sort_open:
		return
	var post_sort_hash := FileAccess.get_sha256(separate_save)
	var rill_pine: Button = game.modal.get_node("RillPostPineLetter")
	var rill_mainland: Button = game.modal.get_node("RillPostMainland")
	_expect(rill_mainland.disabled, "a letter must be selected before it can be sorted")
	rill_pine.pressed.emit()
	rill_mainland.pressed.emit()
	_expect(_hud_has_text(game.modal, "섬 언덕") and _hud_has_text(game.modal, "0 / 2")
		and FileAccess.get_sha256(separate_save) == post_sort_hash, "placing the pine letter in the mainland tray leaves it available")
	await _capture("sequel-rill-post-wrong-1.414")
	_press(game.modal, "섬 안 배달")
	_expect(rill_pine.disabled and _hud_has_text(game.modal, "1 / 2"), "the first correctly placed letter stays sorted")
	_press(game.modal, "등대 봉투")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	rill_mainland.pressed.emit()
	_expect(_hud_has_text(game.modal, "분류를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == post_sort_hash,
		"a failed sorting write preserves the island landing")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "2 / 2"), "both sorted letters remain ready after a write failure")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "분류 기록")
	_expect(_hud_has_text(game.modal, "솔목집") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "rill_post_sorted"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the sorted mail preserves the existing route and part one")
	await _capture("sequel-rill-post-result-1.414")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "잔물섬 우편 분류 기록", "continue offers the sorting record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "솔목집") and not game.modal.has_node("RillPostPineLetter"),
		"the record reopens without sorting the letters again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var pine_road_open := is_instance_valid(game.arena) and game.stage == "sequel_rill_pine_road"
	_expect(pine_road_open, "the route to the pine cottage opens a live arena")
	if not pine_road_open:
		return
	var pine_road_hash := FileAccess.get_sha256(separate_save)
	var pine_road_battle = game.arena
	_expect(pine_road_battle.foes.size() == 4 and pine_road_battle.heroes_by_id.has("ina")
		and pine_road_battle.escort == null, "the pine road fields four enemies and the sequel party")
	await _capture("sequel-rill-pine-road-battle-1.415")
	for hero in pine_road_battle.heroes:
		hero.hp = 0
	pine_road_battle.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "솔목집 길을 돌파하지 못했습니다") and FileAccess.get_sha256(separate_save) == pine_road_hash,
		"defeat preserves the sorted letters")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	pine_road_battle = game.arena
	_expect(pine_road_battle.foes.size() == 4 and pine_road_battle.heroes[0].hp > 0, "retry starts the encounter with refreshed units")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in pine_road_battle.foes:
		foe.hp = 0
	pine_road_battle.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "배달 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == pine_road_hash,
		"a failed victory write preserves the sorting checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "솔목집 우편함") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "rill_pine_letter_delivered"
		and FileAccess.get_sha256(game.save_path) == post_hash, "winning delivers only the island letter and preserves part one")
	await _capture("sequel-rill-pine-road-delivery-1.415")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "솔목집 배달 기록" and not is_instance_valid(game.arena), "continue offers the delivered letter without replaying the battle")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "솔목집 우편함"), "the delivery result remains available")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var rill_dispatch_open := is_instance_valid(game.arena) and game.stage == "sequel_rill_dispatch"
	_expect(rill_dispatch_open, "the local delivery leads to a live postal wagon escort")
	if not rill_dispatch_open:
		return
	var rill_dispatch_hash := FileAccess.get_sha256(separate_save)
	var rill_dispatch_arena: Arena = game.arena
	_expect(rill_dispatch_arena.escort != null and rill_dispatch_arena.foes.size() == 3
		and game.escort_button.text == "호위 시작", "the wagon starts with a clear manual escort action")
	await _capture("sequel-rill-dispatch-battle-1.416")
	game.escort_button.pressed.emit()
	_expect(rill_dispatch_arena.escort_follow and rill_dispatch_arena.outer_escort_started, "the wagon starts following the escort order")
	rill_dispatch_arena.escort.hp = 0
	rill_dispatch_arena.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "우편 수레가 멈췄습니다") and FileAccess.get_sha256(separate_save) == rill_dispatch_hash,
		"a broken wagon keeps the local delivery checkpoint")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	rill_dispatch_arena = game.arena
	rill_dispatch_arena.follow_wagon()
	for foe in rill_dispatch_arena.foes:
		foe.hp = 0
	rill_dispatch_arena.escort.at = Arena.EscortWagon.ROUTE[1]
	rill_dispatch_arena.step(0.016)
	_expect(rill_dispatch_arena.escort.leg == 1 and rill_dispatch_arena.foes.size() == 3
		and rill_dispatch_arena.foes[0].info.id == Arena.SEQUEL_MAP.OUTER_WATCHER
		and FileAccess.get_sha256(separate_save) == rill_dispatch_hash, "the midpoint spawns a second group before any dispatch is recorded")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in rill_dispatch_arena.foes:
		foe.hp = 0
	rill_dispatch_arena.escort.at = Arena.EscortWagon.ROUTE[2]
	rill_dispatch_arena.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "발송 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == rill_dispatch_hash,
		"a failed departure write can be retried without another battle")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "북등대") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "rill_mainland_mail_sent"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the wagon arrival sends the mainland letter and preserves part one")
	await _capture("sequel-rill-dispatch-result-1.416")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북등대 편지 발송 기록", "continue offers the departure record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "북등대") and not is_instance_valid(game.arena), "the departure record reopens without escort replay")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var north_lighthouse_open := is_instance_valid(game.arena) and game.stage == "sequel_north_lighthouse_battle"
	_expect(north_lighthouse_open, "the postal departure leads to the north lighthouse battle")
	if not north_lighthouse_open:
		return
	var lighthouse_save_hash := FileAccess.get_sha256(separate_save)
	var north_arena: Arena = game.arena
	_expect(north_arena.bell != null and north_arena.foes.size() == 3 and north_arena.heroes_by_id.has("ina"),
		"the lighthouse uses the pulse mechanic and the sequel party")
	north_arena.bell.wait = 0
	north_arena.step(0.016)
	game._refresh_battle()
	_expect(north_arena.bell.charge_left > 0.0 and game.bell_refuge_button.visible
		and north_arena.bell_attack_name() == "등대 파동", "the lighthouse gives a named warning and refuge control")
	await _capture("sequel-north-lighthouse-battle-1.417")
	for hero in north_arena.heroes:
		hero.hp = 0
	north_arena.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "북등대 길을 돌파하지 못했습니다") and FileAccess.get_sha256(separate_save) == lighthouse_save_hash,
		"defeat leaves the mainland dispatch checkpoint")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	north_arena = game.arena
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in north_arena.foes:
		foe.hp = 0
	north_arena.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "북등대 배달을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == lighthouse_save_hash,
		"the victory can be saved again without replaying the lighthouse battle")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "등대지기 소라") and _hud_has_text(game.modal, "다혜")
		and progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "north_lighthouse_letter_delivered"
		and FileAccess.get_sha256(game.save_path) == post_hash, "victory delivers the mainland letter without writing part one")
	await _capture("sequel-north-lighthouse-result-1.417")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북등대 편지 배달 기록", "continue offers the completed lighthouse delivery")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "등대지기 소라") and not is_instance_valid(game.arena), "the delivery scene reopens without replaying the battle")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var beacon_reply_open := is_instance_valid(game.modal) and game.modal.has_node("NorthReplySend")
	_expect(beacon_reply_open, "the lighthouse delivery leads to the reply signal")
	if not beacon_reply_open:
		return
	var beacon_reply_hash := FileAccess.get_sha256(separate_save)
	var beacon_reply_send: Button = game.modal.get_node("NorthReplySend")
	_expect(beacon_reply_send.disabled, "a destination is needed before sending the reply")
	game.modal.get_node("NorthReplyIsland").pressed.emit()
	_expect(not beacon_reply_send.disabled and _hud_has_text(game.modal, "반달 모양"), "the crescent bay identifies the island")
	game.modal.get_node("NorthReplyShoal").pressed.emit()
	_expect(beacon_reply_send.disabled and _hud_has_text(game.modal, "암초") and FileAccess.get_sha256(separate_save) == beacon_reply_hash,
		"turning toward the shoal cancels the ready signal without saving")
	_press(game.modal, "잔물섬")
	await _capture("sequel-north-reply-ready-1.418")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	beacon_reply_send.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장 발송을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == beacon_reply_hash,
		"a failed reply write preserves the delivered letter")
	_press(game.modal, "돌아가기")
	beacon_reply_send = game.modal.get_node("NorthReplySend")
	_expect(not beacon_reply_send.disabled and _hud_has_text(game.modal, "반달 모양"), "the island bearing is restored on retry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	beacon_reply_send.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장을 실은 우편선") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "north_lighthouse_reply_sent"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the reply departs without changing part one or the existing route")
	await _capture("sequel-north-reply-result-1.418")
	game.story_next.pressed.emit()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "잔물섬 답장 발송 기록", "continue offers the return reply")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "답장을 실은 우편선") and not game.modal.has_node("NorthReplySend"),
		"the reply reopens without aiming the lens again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var return_battle_open := is_instance_valid(game.arena) and game.stage == "sequel_rill_return"
	_expect(return_battle_open, "the previous release's reply checkpoint leads directly to the harbor battle")
	if not return_battle_open:
		return
	var reply_departure_hash := FileAccess.get_sha256(separate_save)
	_expect(game.arena.foes.size() == 5 and game.arena.escort == null and game.arena.heroes_by_id.has("ina"),
		"five enemies block the return to Dahae without a wagon constraint")
	await _capture("sequel-rill-return-battle-1.419")
	for hero in game.arena.heroes:
		hero.hp = 0
	game.arena.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "부두를 확보하지 못했습니다") and FileAccess.get_sha256(separate_save) == reply_departure_hash,
		"defeat preserves the reply at sea")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	_expect(game.arena.foes.size() == 5 and game.arena.heroes[0].hp > 0, "retry restores both sides at the quay")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in game.arena.foes:
		foe.hp = 0
	game.arena.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "수령 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == reply_departure_hash,
		"blocked receipt write leaves the earlier checkpoint intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "북쪽 포구") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "rill_lighthouse_reply_received"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "Dahae receives the reply without modifying the route or part one")
	await _capture("sequel-rill-return-receipt-1.419")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "잔물섬 답장 수령 기록" and not is_instance_valid(game.arena),
		"continue prioritizes the newer receipt over departure")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "북쪽 포구") and not is_instance_valid(game.arena),
		"the reply and harbor clue can be reread without combat")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var north_quay_open := is_instance_valid(game.arena) and game.stage == "sequel_north_quay"
	_expect(north_quay_open, "the previous receipt leads directly to the northern harbor")
	if not north_quay_open:
		return
	var quay: Arena = game.arena
	var north_quay_entry_hash := FileAccess.get_sha256(separate_save)
	_expect(quay.foes.size() == 4 and quay.seal_count() == 2 and quay.heroes_by_id.has("ina"),
		"the quay has a guarded landing and two intact seals")
	await _capture("sequel-north-quay-battle-1.420")
	var guard := quay.foes[0]
	var guard_hp := guard.hp
	quay._deal(guard, 100)
	_expect(guard_hp - guard.hp == 20, "two intact seals reduce damage to the quay guardian")
	for foe in quay.foes:
		foe.hp = 0
	quay.step(0.016)
	_expect(not quay.resolved and FileAccess.get_sha256(separate_save) == north_quay_entry_hash,
		"enemy defeat alone cannot open the customs house")
	game.canal_seal_button.pressed.emit()
	_expect(quay.seal_order >= 0, "the one-touch shortcut orders movement to a seal")
	for attempt in 2:
		quay.heroes[quay.focus].at = quay.goal
		quay.step(0.016)
		if attempt == 0:
			_expect(quay.seal_count() == 1 and not quay.resolved, "the first seal leaves the second one accessible")
			game.canal_seal_button.pressed.emit()
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	quay.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "항해 일지를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == north_quay_entry_hash,
		"a failed logbook write preserves the reply receipt")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "항해 일지") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "north_quay_log_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the logbook is found without changing the existing route or part one")
	await _capture("sequel-north-quay-log-1.420")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 포구 항해 일지", "continue prioritizes the logbook")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "항해 일지") and not is_instance_valid(game.arena), "rereading the logbook does not replay the fight")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var north_route_open := is_instance_valid(game.modal) and game.modal.has_node("NorthRouteRecord")
	_expect(north_route_open, "the previous logbook save opens the route chart")
	if not north_route_open:
		return
	var north_route_log_hash := FileAccess.get_sha256(separate_save)
	var north_route_record: Button = game.modal.get_node("NorthRouteRecord")
	_expect(north_route_record.disabled, "an empty chart cannot advance")
	game.modal.get_node("NorthRouteArch").pressed.emit()
	_expect(north_route_record.disabled and _hud_has_text(game.modal, "순서를 다시"),
		"the arch cannot be the first landmark")
	game.modal.get_node("NorthRouteRocks").pressed.emit()
	_press(game.modal, "여울")
	_expect(north_route_record.disabled and _hud_has_text(game.modal, "1 / 2")
		and FileAccess.get_sha256(separate_save) == north_route_log_hash, "a wrong second landmark keeps the confirmed first one")
	game.modal.get_node("NorthRouteArch").pressed.emit()
	_expect(not north_route_record.disabled and _hud_has_text(game.modal, "쌍바위 → 등불문"), "both landmarks are required in order")
	await _capture("sequel-north-route-ready-1.421")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	north_route_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "항로를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == north_route_log_hash,
		"a failed route write preserves the logbook")
	_press(game.modal, "돌아가기")
	north_route_record = game.modal.get_node("NorthRouteRecord")
	_expect(not north_route_record.disabled and _hud_has_text(game.modal, "쌍바위 → 등불문"), "returning after a failed write restores both landmarks")
	DirAccess.remove_absolute(separate_save + ".tmp")
	north_route_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "등불문") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "north_quay_route_traced"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the route is recorded without changing the prior supply route or part one")
	await _capture("sequel-north-route-result-1.421")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "등불문 항로 기록", "continue prioritizes the restored route")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "등불문") and not game.modal.has_node("NorthRouteRecord"),
		"the restored route reopens without tracing the map again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var lantern_gate_open := is_instance_valid(game.arena) and game.stage == "sequel_lantern_gate"
	_expect(lantern_gate_open, "the restored route sails directly into the Lantern Gate encounter")
	if not lantern_gate_open:
		return
	var gate: Arena = game.arena
	var gate_route_hash := FileAccess.get_sha256(separate_save)
	_expect(gate.foes.size() == 4 and gate.heroes_by_id.has("ina")
		and gate.lookout_protects(gate.foes[1], gate.heroes[gate.focus].at), "the shield bearer covers the inner gunner at entry")
	await _capture("sequel-lantern-gate-battle-1.422")
	var gunner := gate.foes[1]
	var gunner_hp := gunner.hp
	gate._deal(gunner, 100, "", gate.heroes[gate.focus].at)
	_expect(gunner_hp - gunner.hp == 35, "a frontal attack deals reduced damage to the protected gunner")
	game.lookout_flank.pressed.emit()
	_expect(gate.goal_active and not gate.lookout_protects(gunner, gate.goal), "the shortcut routes the active hero behind the shield")
	var covered_guard := gate.foes[0]
	covered_guard.frozen = 1.0
	_expect(not gate.lookout_protects(gunner, gate.heroes[gate.focus].at), "freezing the shield bearer opens the gunner to frontal attacks")
	for hero in gate.heroes:
		hero.hp = 0
	gate.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "등불문을 돌파하지 못했습니다") and FileAccess.get_sha256(separate_save) == gate_route_hash,
		"a failed assault keeps the restored route")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	gate = game.arena
	_expect(gate.foes.size() == 4 and gate.heroes[gate.focus].hp > 0, "retry restores the full gate encounter")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in gate.foes:
		foe.hp = 0
	gate.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "계류장 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == gate_route_hash,
		"a failed mooring write preserves the restored route")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "등불 깃발") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "lantern_gate_moorings_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "victory reveals the three boats while preserving part one and the route")
	await _capture("sequel-lantern-gate-moorings-1.422")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "등불문 계류장 기록", "continue prioritizes the mooring record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "등불 깃발") and not is_instance_valid(game.arena), "the story record reopens without battle")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var mooring_clues_open := is_instance_valid(game.modal) and game.modal.has_node("MooringAsk")
	_expect(mooring_clues_open, "the old mooring record opens the two-clue investigation")
	if not mooring_clues_open:
		return
	var mooring_prior_hash := FileAccess.get_sha256(separate_save)
	var ask: Button = game.modal.get_node("MooringAsk")
	_expect(ask.disabled, "both clues are needed before the carpenter conversation")
	game.modal.get_node("MooringTracks").pressed.emit()
	_expect(ask.disabled and _hud_has_text(game.modal, "1 / 2") and _hud_has_text(game.modal, "발자국"),
		"tracks can be found before the buckets")
	game.modal.get_node("MooringTracks").pressed.emit()
	_expect(ask.disabled and _hud_has_text(game.modal, "1 / 2"), "a second tap on the same clue does not count twice")
	_press(game.modal, "빈 물통")
	_expect(not ask.disabled and FileAccess.get_sha256(separate_save) == mooring_prior_hash, "investigation unlocks the witness without writing progress")
	await _capture("sequel-mooring-clues-ready-1.423")
	ask.pressed.emit()
	_expect(_hud_has_text(game.modal, "피난선 목수 은서") and _hud_has_text(game.modal, "조개턱 피난처"),
		"the carpenter links the tracks to the shell ledge shelter")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "피난처를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == mooring_prior_hash,
		"a failed write leaves the previous mooring checkpoint in place")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "피난선 목수 은서"), "the conversation reopens with the clues already found")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "mooring_shelter_lead_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the witness lead saves without touching part one or the earlier route")
	await _capture("sequel-mooring-clues-result-1.423")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "조개턱 피난처 기록", "continue prioritizes the shelter lead")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "조개턱 피난처") and not game.modal.has_node("MooringAsk"),
		"continue reopens the lead without repeating the clue search")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var shelter_escort_open := is_instance_valid(game.arena) and game.stage == "sequel_shelter_escort"
	_expect(shelter_escort_open, "the old shelter lead opens the water wagon escort")
	if not shelter_escort_open:
		return
	var shelter_battle: Arena = game.arena
	var shelter_lead_hash := FileAccess.get_sha256(separate_save)
	_expect(shelter_battle.escort != null and shelter_battle.wagon_name() == "물 수레" and shelter_battle.foes.size() == 3
		and game.escort_button.text == "호위 시작", "the water wagon presents its own route and a manual escort action")
	var wagon_start := shelter_battle.escort.at
	shelter_battle.step(0.05)
	_expect(shelter_battle.escort.at == wagon_start, "the wagon waits for the initial escort order")
	await _capture("sequel-shelter-escort-battle-1.424")
	game.escort_button.pressed.emit()
	_expect(shelter_battle.escort_follow and shelter_battle.outer_escort_started, "the escort button orders the water wagon to follow")
	shelter_battle.escort.hp = 0
	shelter_battle.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "물 수레가 멈췄습니다") and FileAccess.get_sha256(separate_save) == shelter_lead_hash,
		"losing the water wagon preserves Eunseo's lead")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	shelter_battle = game.arena
	_expect(shelter_battle.escort.hp == Arena.EscortWagon.MAX_HP and not shelter_battle.outer_escort_started,
		"retry restores both the cargo and the manual start")
	shelter_battle.follow_wagon()
	for foe in shelter_battle.foes:
		foe.hp = 0
	shelter_battle.escort.at = Arena.EscortWagon.ROUTE[1]
	shelter_battle.step(0.016)
	_expect(shelter_battle.escort.leg == 1 and shelter_battle.foes.size() == 3
		and shelter_battle.foes[0].info.id == Arena.SEQUEL_MAP.OUTER_WATCHER
		and FileAccess.get_sha256(separate_save) == shelter_lead_hash, "the midpoint deploys a second wave without recording delivery")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in shelter_battle.foes:
		foe.hp = 0
	shelter_battle.escort.at = Arena.EscortWagon.ROUTE[2]
	shelter_battle.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "물 배달을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == shelter_lead_hash,
		"failed delivery storage preserves the previous checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "물을 나눠") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "shell_ledge_water_delivered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "delivery saves the story without touching the existing route or part one")
	await _capture("sequel-shelter-escort-result-1.424")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "조개턱 물 배달 기록", "continue prioritizes the water delivery")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "물을 나눠") and not is_instance_valid(game.arena), "delivery can be reread without escorting the wagon")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var shelter_testimony_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "신호지기 문겸")
	_expect(shelter_testimony_open, "the previous water delivery opens the signal keeper's testimony")
	if not shelter_testimony_open:
		return
	var shelter_delivery_hash := FileAccess.get_sha256(separate_save)
	_expect(game.story_previous.disabled and game.story_photo.texture != null
		and FileAccess.get_sha256(separate_save) == shelter_delivery_hash, "Moon-gyeom appears with his own portrait before saving")
	await _capture("sequel-shelter-testimony-opening-1.425")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "수로항법사 이나") and game.story_counter.text == "2 / 3", "Ina asks the follow-up question")
	game.story_previous.pressed.emit()
	_expect(_hud_has_text(game.modal, "신호지기 문겸") and game.story_counter.text == "1 / 3"
		and FileAccess.get_sha256(separate_save) == shelter_delivery_hash, "rereading the testimony keeps the delivery checkpoint")
	game.story_next.pressed.emit()
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "돌등 계단") and game.story_next.text == "증언 기록", "the last line reveals where the passenger list is hidden")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "증언을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == shelter_delivery_hash,
		"failed storage does not replace the water delivery checkpoint")
	_press(game.modal, "돌아가기")
	_expect(game.story_counter.text == "3 / 3" and _hud_has_text(game.modal, "돌등 계단"),
		"returning after save failure keeps the last line ready")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "돌등 계단") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "shelter_signal_testimony_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "testimony is recorded without modifying the earlier route or part one")
	await _capture("sequel-shelter-testimony-result-1.425")
	game.story_next.pressed.emit()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "문겸의 증언 기록", "continue prioritizes the testimony")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "돌등 계단") and not is_instance_valid(game.arena), "continue opens the saved destination directly")
	var testimony_saved_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "증언 다시 보기")
	for page_index in 3:
		game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "돌등 계단") and FileAccess.get_sha256(separate_save) == testimony_saved_hash,
		"replaying the saved testimony returns to the summary without saving again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var signal_stairs_open := is_instance_valid(game.arena) and game.stage == "sequel_signal_stairs"
	_expect(signal_stairs_open, "the saved testimony leads directly to Signal Stairs")
	if not signal_stairs_open:
		return
	var stairs_battle: Arena = game.arena
	var stairs_entry_hash := FileAccess.get_sha256(separate_save)
	var stairs_guard := stairs_battle.foes[0]
	_expect(stairs_battle.foes.size() == 4 and stairs_battle.heroes_by_id.has("ina")
		and stairs_guard.info.name == "돌등 수호기", "the stairs has its own guardian and three supporting foes")
	var stairs_leader := stairs_battle.heroes[stairs_battle.focus]
	stairs_leader.at = Vector2(619, 418)
	stairs_guard.attack_wait = 0.0
	stairs_battle._enemy_turn(stairs_guard, 0.016)
	game._refresh_battle()
	var stairs_lane := stairs_battle.active_war_lane()
	_expect(stairs_lane.has_area() and game.war_dodge.visible, "the guardian warns before sweeping one side of the stairs")
	await _capture("sequel-signal-stairs-warning-1.426")
	game.war_dodge.pressed.emit()
	_expect(stairs_battle.goal_active and not stairs_battle.in_war_lane(stairs_battle.goal, stairs_lane),
		"one touch leads to the other side of the sweep")
	stairs_leader.at = stairs_battle.goal
	var safe_hp := stairs_leader.hp
	stairs_guard.warning = 0.005
	stairs_battle._enemy_turn(stairs_guard, 0.016)
	_expect(stairs_leader.hp == safe_hp and stairs_battle.war_exposed_left > 0.0,
		"the safe side avoids damage and the guardian becomes exposed")
	var stairs_guard_hp := stairs_guard.hp
	stairs_battle._deal(stairs_guard, 100)
	_expect(stairs_guard_hp - stairs_guard.hp == 135, "attacking during the opening deals extra damage")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in stairs_battle.foes:
		foe.hp = 0
	stairs_battle.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "명부를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == stairs_entry_hash,
		"failed storage preserves the testimony")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "첫 배") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "signal_stairs_passenger_list_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the passenger list is found without modifying the earlier route or part one")
	await _capture("sequel-signal-stairs-roster-1.426")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "돌등 계단 피난선 명부", "continue prioritizes the passenger list")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "첫 배") and not is_instance_valid(game.arena), "the list reopens without replaying the guardian")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var roster_light_open := is_instance_valid(game.modal) and game.modal.has_node("FirstBoatRecord")
	_expect(roster_light_open, "the prior passenger list opens the lighting comparison")
	if not roster_light_open:
		return
	var roster_entry_hash := FileAccess.get_sha256(separate_save)
	var stamp_record: Button = game.modal.get_node("FirstBoatRecord")
	var roster_art: TextureRect = game.modal.get_node("FirstBoatLedger")
	var normal_art := roster_art.texture
	_expect(stamp_record.disabled and _hud_has_text(game.modal, "자국이 흐려"), "the impression is not recordable in normal light")
	game.modal.get_node("FirstBoatLamp").pressed.emit()
	_expect(not stamp_record.disabled and roster_art.texture != normal_art
		and _hud_has_text(game.modal, "갈대") and FileAccess.get_sha256(separate_save) == roster_entry_hash,
		"touching the lamp reveals a new art state without saving")
	await _capture("sequel-first-boat-mark-lit-1.427")
	_press(game.modal, "원래 빛으로")
	_expect(stamp_record.disabled and roster_art.texture == normal_art, "normal light hides the mark again")
	_press(game.modal, "옆에서 비추기")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	stamp_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "문양을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == roster_entry_hash,
		"a failed write preserves the ledger checkpoint")
	_press(game.modal, "돌아가기")
	stamp_record = game.modal.get_node("FirstBoatRecord")
	_expect(not stamp_record.disabled and _hud_has_text(game.modal, "갈대"), "returning after a failed write keeps the side light on")
	DirAccess.remove_absolute(separate_save + ".tmp")
	stamp_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "갈대 수문") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "first_boat_sluice_mark_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the sluice mark preserves part one and the supply route")
	await _capture("sequel-first-boat-mark-result-1.427")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "첫 배의 갈대 수문 기록", "continue prioritizes the first boat's destination")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "갈대 수문") and not game.modal.has_node("FirstBoatRecord"),
		"the saved destination reopens without changing the light again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var reed_sluice_open := is_instance_valid(game.arena) and game.stage == "sequel_reed_sluice"
	_expect(reed_sluice_open, "the marked destination opens the reed sluice battle")
	if not reed_sluice_open:
		return
	var reed_battle: Arena = game.arena
	var reed_route_hash := FileAccess.get_sha256(separate_save)
	_expect(reed_battle.foes.size() == 3 and reed_battle.seal_count() == 2 and reed_battle.heroes_by_id.has("ina")
		and reed_battle.tide_watcher_protected(reed_battle.foes[0]) and reed_battle.tide_watcher_protected(reed_battle.foes[1]),
		"both reed watchers start protected by their own beacon")
	await _capture("sequel-reed-sluice-battle-1.428")
	game.canal_seal_button.pressed.emit()
	var reed_first := reed_battle.seal_order
	_expect(reed_first in [0, 1], "the beacon shortcut chooses a reachable unlit beacon")
	if reed_first not in [0, 1]:
		return
	reed_battle.heroes[reed_battle.focus].at = reed_battle.goal
	reed_battle.step(0.016)
	_expect(reed_battle.seal_count() == 1 and reed_battle.foes.size() == 4
		and not reed_battle.tide_watcher_protected(reed_battle.foes[reed_first])
		and reed_battle.tide_watcher_protected(reed_battle.foes[1 - reed_first])
		and reed_battle.foes[3].info.name == "갈대 수문 방패병", "one beacon exposes only its watcher and calls the shield guard")
	for foe in reed_battle.foes:
		foe.hp = 0
	reed_battle.step(0.016)
	_expect(not reed_battle.resolved and FileAccess.get_sha256(separate_save) == reed_route_hash,
		"the second beacon is still required after all enemies fall")
	game.canal_seal_button.pressed.emit()
	reed_battle.heroes[reed_battle.focus].at = reed_battle.goal
	reed_battle.step(0.016)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	reed_battle.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "승선패를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == reed_route_hash,
		"failed victory storage preserves the route record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "왕관 문양") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "reed_sluice_boarding_token_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the boarding token is found without modifying part one or the supply route")
	await _capture("sequel-reed-sluice-token-1.428")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "갈대 수문 승선패 기록", "continue prioritizes the boarding token")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "왕관 문양") and not is_instance_valid(game.arena), "the saved token reopens without another battle")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var crown_compare_open := is_instance_valid(game.modal) and game.modal.has_node("CrownCompareRecord")
	_expect(crown_compare_open, "the prior boarding token opens the archive comparison")
	if not crown_compare_open:
		return
	var crown_token_hash := FileAccess.get_sha256(separate_save)
	var crown_record: Button = game.modal.get_node("CrownCompareRecord")
	_expect(crown_record.disabled, "the blank comparison cannot be recorded")
	game.modal.get_node("CrownCracked").pressed.emit()
	_expect(crown_record.disabled and _hud_has_text(game.modal, "갈라진") and FileAccess.get_sha256(separate_save) == crown_token_hash,
		"the earlier prism mark does not match the boarding token")
	game.modal.get_node("CrownWaves").pressed.emit()
	_expect(not crown_record.disabled and _hud_has_text(game.modal, "물결 세 줄"), "the three wave lines identify the correct seal")
	await _capture("sequel-crown-comparison-ready-1.429")
	_press(game.modal, "꽃잎 인장")
	_expect(crown_record.disabled, "switching to a different seal cancels the previous match")
	_press(game.modal, "물결 왕관")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	crown_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "대조를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == crown_token_hash,
		"failed storage preserves the boarding token checkpoint")
	_press(game.modal, "돌아가기")
	crown_record = game.modal.get_node("CrownCompareRecord")
	_expect(not crown_record.disabled and _hud_has_text(game.modal, "물결 세 줄"), "the correct crest is restored after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	crown_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "왕실 수로") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "royal_waterway_identified"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the royal waterway is recorded without changing part one or the supply route")
	await _capture("sequel-crown-comparison-result-1.429")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "왕실 수로 기록", "continue prioritizes the new destination")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "왕실 수로") and not game.modal.has_node("CrownCompareRecord"),
		"the saved destination reopens without another comparison")
	var waterway_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var waterway_open := is_instance_valid(game.arena) and game.stage == "sequel_royal_waterway"
	_expect(waterway_open, "the saved waterway record opens the royal waterway battle")
	if not waterway_open:
		return
	var waterway: Arena = game.arena
	waterway.set_process(false)
	var keeper = waterway.foes[0]
	var leader = waterway.heroes[waterway.focus]
	leader.at = Vector2(654, 423)
	keeper.attack_wait = 0.0
	waterway._enemy_turn(keeper, 0.016)
	game._refresh_battle()
	var flood: Rect2 = waterway.active_war_lane()
	_expect(flood.size.x > 800 and game.war_dodge.visible and waterway.in_war_lane(leader.at, flood),
		"the flood warns across the far or near half of the terrace")
	await _capture("sequel-royal-waterway-warning-1.430")
	game.war_dodge.pressed.emit()
	_expect(waterway.goal_active and is_equal_approx(waterway.goal.x, leader.at.x)
		and not waterway.in_war_lane(waterway.goal, flood), "one touch moves across the canal lane without crossing the enemy line")
	leader.at = waterway.goal
	var waterway_safe_hp: int = leader.hp
	keeper.warning = 0.005
	waterway._enemy_turn(keeper, 0.016)
	_expect(leader.hp == waterway_safe_hp and waterway.war_exposed_left > 0.0, "evading the flood leaves the keeper open to attack")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in waterway.foes:
		foe.hp = 0
	waterway.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "수로 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == waterway_hash,
		"failed storage preserves the arrival checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "승선 대장") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "royal_waterway_ledger_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "victory records the ledger without changing the earlier route or part one")
	await _capture("sequel-royal-waterway-ledger-1.430")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "왕실 수로 승선 대장", "continue offers the ledger")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "승선 대장") and not is_instance_valid(game.arena), "the ledger opens without replaying the battle")
	var ledger_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var order_open := is_instance_valid(game.modal) and game.modal.has_node("DepartureRecord")
	_expect(order_open, "the recovered ledger opens the royal departure order investigation")
	if not order_open:
		return
	var order_record: Button = game.modal.get_node("DepartureRecord")
	_expect(order_record.disabled, "the departure order cannot be recorded before inspection")
	game.modal.get_node("DepartureChart").pressed.emit()
	_press(game.modal, "접안 지시서")
	_expect(order_record.disabled and FileAccess.get_sha256(separate_save) == ledger_hash,
		"inspecting the same clue twice does not complete or save the investigation")
	_press(game.modal, "출항 인장")
	_expect(not order_record.disabled and game.modal.get_node("DepartureSeal").button_pressed
		and game.modal.get_node("DepartureChart").button_pressed, "both direct artwork and labeled controls can confirm the evidence")
	await _capture("sequel-departure-order-ready-1.431")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	order_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "출항 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == ledger_hash,
		"a failed write leaves the recovered ledger intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	order_record = game.modal.get_node("DepartureRecord")
	_expect(not order_record.disabled, "the two clues are restored after a failed write")
	order_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "쌍정자 나루") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "royal_departure_order_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the new departure order preserves part one and the supply route")
	await _capture("sequel-departure-order-result-1.431")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "첫 배의 출항 기록", "continue offers the recorded departure order")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "쌍정자 나루") and not game.modal.has_node("DepartureRecord"),
		"the saved departure order reopens without repeating both inspections")
	var departure_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var twin_pier_open := game.stage == "sequel_twin_pavilion_pier" and is_instance_valid(game.village)
	_expect(twin_pier_open, "the departure order opens a walkable twin pavilion pier")
	if not twin_pier_open:
		return
	var twin_pier: Village = game.village
	var pier_start := twin_pier.hero.at
	twin_pier.order(Vector2(640, 180))
	_expect(twin_pier.goal == pier_start, "water taps leave the walking destination on the dry quay")
	twin_pier.order(twin_pier.resident_plates[1].get_center())
	twin_pier.hero.at = twin_pier.goal
	twin_pier._process(0.016)
	_expect(_hud_has_text(game.modal, "물때 번호") and FileAccess.get_sha256(separate_save) == departure_hash,
		"checking the arrival box early explains the missing tide entry without writing a checkpoint")
	game.story_next.pressed.emit()
	game.village_next.pressed.emit()
	_expect(twin_pier.resident == 0 and game.village_next.text.contains("멈추기"), "one touch approaches the bell pavilion and can cancel")
	game.village_next.pressed.emit()
	_expect(twin_pier.resident == -1 and twin_pier.goal == twin_pier.hero.at, "cancel stops the current approach")
	game.village_next.pressed.emit()
	twin_pier.hero.at = twin_pier.goal
	twin_pier._process(0.016)
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "twin_pavilion_tide_logged",
		"the tide number persists separately before the arrival confirmation")
	await _capture("sequel-twin-pavilion-pier-walk-1.432")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	twin_pier = game.village
	_expect(twin_pier.objective_resident == 1 and game.village_next.text == "기록 정자로",
		"continue returns to the pier with the first step complete")
	game.village_next.pressed.emit()
	twin_pier.hero.at = twin_pier.goal
	twin_pier._process(0.016)
	var tide_hash := FileAccess.get_sha256(separate_save)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "도착 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == tide_hash,
		"an arrival save failure keeps the tide entry and offers a retry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "종지기") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "twin_pavilion_arrival_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash,
		"the arrival names a witness without changing the earlier route or part one")
	await _capture("sequel-twin-pavilion-pier-arrival-1.432")
	game.story_next.pressed.emit()
	var serin_ready := game.village_next.text == "서린에게 가기" and twin_pier.people.size() == 3
	_expect(serin_ready, "after checking the arrival record, the pier opens an approach to Serin")
	if not serin_ready:
		return
	_expect(twin_pier.resident_art[2] != null, "Serin has an on-map sprite")
	var arrival_hash := FileAccess.get_sha256(separate_save)
	twin_pier.order(twin_pier.resident_plates[2].get_center())
	_expect(twin_pier.resident == 2 and game.village_next.text.contains("멈추기"), "touching Serin's name moves Leon to her")
	twin_pier.hero.at = twin_pier.goal
	twin_pier._process(0.016)
	_expect(_hud_has_text(game.modal, "종지기 서린") and game.story_photo.texture != null
		and game.story_photo.texture.resource_path.ends_with("/serin.webp"),
		"the conversation opens with Serin's portrait")
	await _capture("sequel-serin-testimony-opening-1.433")
	game.story_next.pressed.emit()
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "검은돌 제방") and FileAccess.get_sha256(separate_save) == arrival_hash,
		"reading the testimony does not write progress until it is recorded")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "서린의 증언을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == arrival_hash,
		"a failed testimony write preserves the completed arrival record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "검은돌 제방") and game.story_next.text == "증언 기록",
		"returning from a failed write restores the final testimony line")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "검은돌 제방") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "serin_testimony_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the witness names the next destination without changing the earlier route or part one")
	await _capture("sequel-serin-testimony-record-1.433")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "서린의 증언 기록" and game.village.visited[2], "continue offers the saved witness record")
	game.village_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "검은돌 제방") and game.story_lines.size() == 1, "the summary opens without repeating the conversation")
	var serin_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var blackstone_open := is_instance_valid(game.arena) and game.stage == "sequel_blackstone_dyke"
	_expect(blackstone_open, "Serin's saved testimony opens the Blackstone Dike battle")
	if not blackstone_open:
		return
	var blackstone: Arena = game.arena
	blackstone.set_process(false)
	var dyke_charger = blackstone.foes[0]
	var dyke_leader = blackstone.heroes[blackstone.focus]
	_expect(blackstone.foes.size() == 3 and blackstone.heroes_by_id.has("ina"),
		"the dike has a charger and two independent support foes")
	dyke_charger.attack_wait = 0.0
	blackstone._enemy_turn(dyke_charger, 0.016)
	game._refresh_battle()
	var dyke_lane: Rect2 = dyke_charger.warning_lane
	_expect(dyke_lane.has_point(dyke_leader.at) and game.dyke_evade.visible, "the charge telegraph offers a one-touch escape")
	await _capture("sequel-blackstone-dyke-warning-1.434")
	game.dyke_evade.pressed.emit()
	_expect(blackstone.goal_active and not dyke_lane.has_point(blackstone.goal), "the escape leaves the charge lane")
	dyke_leader.at = blackstone.goal
	var dyke_safe_hp: int = dyke_leader.hp
	dyke_charger.warning = 0.005
	blackstone._enemy_turn(dyke_charger, 0.016)
	blackstone._enemy_turn(dyke_charger, Arena.DYKE_DASH_TIME + 0.01)
	_expect(dyke_leader.hp == dyke_safe_hp and blackstone.dyke_exposed_until > blackstone.clock,
		"the dash misses the player and exposes the charger")
	blackstone.dyke_exposed_until = blackstone.clock
	var support_hp: int = blackstone.foes[1].hp
	blackstone._deal(blackstone.foes[1], 40)
	_expect(support_hp - blackstone.foes[1].hp == 40, "support troops do not inherit the charger's armor")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in blackstone.foes:
		foe.hp = 0
	blackstone.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "통과대장을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == serin_hash,
		"failed victory storage preserves Serin's testimony")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "옛 역참") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "blackstone_passage_ledger_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the passage ledger saves independently of earlier progress")
	await _capture("sequel-blackstone-dyke-ledger-1.434")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "제방 통과대장", "continuing offers the newest ledger straight from the bridge")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "옛 역참") and not is_instance_valid(game.arena), "the passage ledger reopens without another battle")
	var passage_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var waystation_open := is_instance_valid(game.modal) and game.story_next.text == "이송표 조사"
	_expect(waystation_open, "the recovered passage ledger opens the old waystation")
	if not waystation_open:
		return
	await _capture("sequel-old-waystation-arrival-1.435")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var route_slip: Button = game.modal.get_node_or_null("WaystationRecord")
	_expect(route_slip != null and route_slip.disabled, "the station route cannot be saved before choosing a tally")
	if route_slip == null:
		return
	game.modal.get_node("WaystationFreight").pressed.emit()
	_expect(route_slip.disabled and _hud_has_text(game.modal, "짐 수레") and FileAccess.get_sha256(separate_save) == passage_hash,
		"the freight tally explains the mismatch without changing the passage ledger")
	game.modal.get_node("WaystationPassengers").pressed.emit()
	_expect(not route_slip.disabled, "the black-knot passenger tally matches")
	_press(game.modal, "말굽 표식")
	_expect(route_slip.disabled and _hud_has_text(game.modal, "말을 바꾼"), "another selection clears the previous match")
	_press(game.modal, "검은 매듭")
	await _capture("sequel-old-waystation-ready-1.435")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	route_slip.pressed.emit()
	_expect(_hud_has_text(game.modal, "이송표를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == passage_hash,
		"failed storage preserves the passage ledger")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	route_slip = game.modal.get_node("WaystationRecord")
	_expect(not route_slip.disabled and game.modal.get_node("WaystationPassengers").button_pressed,
		"the matched passenger tally is restored after a failed write")
	route_slip.pressed.emit()
	_expect(_hud_has_text(game.modal, "마른샘 관문") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "old_waystation_transfer_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the new destination preserves earlier saves")
	await _capture("sequel-old-waystation-result-1.435")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "옛 역참 이송 기록", "continue prioritizes the waystation transfer")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "마른샘 관문") and not game.modal.has_node("WaystationRecord"),
		"the saved transfer reopens without comparing the tallies again")
	var transfer_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var drywell_open := is_instance_valid(game.arena) and game.stage == "sequel_drywell_gate"
	_expect(drywell_open, "the old waystation transfer opens the Drywell Gate battle")
	if not drywell_open:
		return
	var drywell: Arena = game.arena
	drywell.set_process(false)
	var drywell_keeper = drywell.foes[0]
	var drywell_leader = drywell.heroes[drywell.focus]
	_expect(drywell.foes.size() == 4 and drywell.heroes_by_id.has("ina"), "the gate has a keeper and three supporting foes")
	drywell_leader.at = Vector2(594, 442)
	drywell.bell.wait = 0.0
	drywell._step_bell(0.016)
	game._refresh_battle()
	var near_light: Vector2 = drywell.bell.lights[0]
	_expect(game.bell_refuge_button.visible and _hud_has_text(game.hud, "마른샘 관문"),
		"the gate wave offers a dedicated one-touch refuge")
	await _capture("sequel-drywell-gate-warning-1.436")
	game.bell_refuge_button.pressed.emit()
	_expect(drywell.goal_active and drywell.bell.in_light(drywell.goal), "the refuge shortcut targets the currently lit ground")
	drywell_leader.at = drywell.goal
	var gate_safe_hp: int = drywell_leader.hp
	drywell.bell.charge_left = 0.005
	drywell._step_bell(0.016)
	_expect(drywell_leader.hp == gate_safe_hp, "standing in the refuge prevents wave damage")
	drywell.bell.wait = 0.0
	drywell._step_bell(0.016)
	_expect(drywell.bell.lights[0].y < near_light.y and not drywell.bell.in_light(near_light),
		"the next wave moves the safe ground off the previous lane")
	game._refresh_battle()
	drywell.queue_redraw()
	await _capture("sequel-drywell-gate-far-refuge-1.436")
	drywell._deal(drywell_keeper, drywell.bell.pressure_left)
	_expect(drywell.bell.charge_left == 0.0, "concentrated damage interrupts the next wave")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in drywell.foes:
		foe.hp = 0
	drywell.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "관문 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == transfer_hash,
		"failed victory storage preserves the waystation transfer")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "벼랑 봉화대") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "drywell_passage_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "victory records the next lead without touching the earlier saves")
	await _capture("sequel-drywell-gate-ledger-1.436")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "마른샘 관문 기록", "continue offers the gate record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "벼랑 봉화대") and not is_instance_valid(game.arena), "the ward's ledger is available without replaying the battle")
	var drywell_record_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var beacon_panel := is_instance_valid(game.modal) and game.modal.has_node("CliffBeaconSend")
	_expect(beacon_panel, "the gate record opens the cliff beacon signal controls")
	if not beacon_panel:
		return
	var beacon_send: Button = game.modal.get_node("CliffBeaconSend")
	_expect(beacon_send.disabled, "sending waits for three selected flashes")
	_press(game.modal, "긴 빛")
	_press(game.modal, "짧은 빛")
	_expect(beacon_send.disabled, "a partial code cannot be sent")
	_press(game.modal, "긴 빛")
	beacon_send.pressed.emit()
	_expect(_hud_has_text(game.modal, "순서가 달라요") and FileAccess.get_sha256(separate_save) == drywell_record_hash,
		"a mismatched code gives feedback and preserves the gate record")
	_press(game.modal, "한 칸 지우기")
	_expect(beacon_send.disabled, "undo removes only the last flash")
	_press(game.modal, "짧은 빛")
	await _capture("sequel-cliff-beacon-ready-1.437")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	beacon_send.pressed.emit()
	_expect(_hud_has_text(game.modal, "신호를 기록하지 못했습니다") and FileAccess.get_sha256(separate_save) == drywell_record_hash,
		"a failed write keeps the previously recorded gate passage")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	beacon_send = game.modal.get_node("CliffBeaconSend")
	_expect(not beacon_send.disabled and _hud_has_text(game.modal, "긴 빛  ›  짧은 빛  ›  짧은 빛"),
		"the entered signal is restored after a failed write")
	beacon_send.pressed.emit()
	_expect(_hud_has_text(game.modal, "바위문 대피소") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "cliff_beacon_reply_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the signal reply is recorded independently of earlier progress")
	await _capture("sequel-cliff-beacon-reply-1.437")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "벼랑 봉화대 응답 기록", "continue offers the saved reply")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "바위문 대피소") and not game.modal.has_node("CliffBeaconSend"),
		"the reply reopens without composing the signal again")
	var rockgate_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var rockgate_open := game.stage == "sequel_rockgate_shelter" and is_instance_valid(game.village)
	_expect(rockgate_open, "the beacon reply opens a walkable Rockgate Shelter")
	if not rockgate_open:
		return
	var rockgate: Village = game.village
	var shelter_start := rockgate.hero.at
	rockgate.order(Vector2(650, 190))
	_expect(rockgate.goal == shelter_start, "touching the cliffs does not move Leon off the terrace")
	_expect(rockgate.resident_art[0] != null and game.village_next.text == "온재에게 가기", "the shelter guide has an on-map sprite and an approach shortcut")
	await _capture("sequel-rockgate-shelter-walk-1.438")
	rockgate.order(rockgate.resident_plates[0].get_center())
	_expect(rockgate.resident == 0 and game.village_next.text.contains("멈추기"), "touching the guide's nameplate approaches him")
	rockgate.hero.at = rockgate.goal
	rockgate._process(0.016)
	_expect(_hud_has_text(game.modal, "온재") and game.story_photo.texture != null
		and game.story_photo.texture.resource_path.ends_with("/onjae.webp"), "the testimony opens with Onjae's portrait")
	await _capture("sequel-rockgate-shelter-witness-1.438")
	game.story_next.pressed.emit()
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "이름을") and FileAccess.get_sha256(separate_save) == rockgate_entry_hash,
		"the final line explains the separate names record while the old checkpoint remains")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "온재의 증언을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == rockgate_entry_hash,
		"a failed testimony write preserves the earlier beacon reply")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "증언 기록", "cancelling the retry restores the last line")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "이름 기록") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "rockgate_witness_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the witness record advances without changing the earlier save")
	await _capture("sequel-rockgate-shelter-record-1.438")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "온재의 증언 기록", "continue surfaces the witness record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_rockgate_shelter" and _hud_has_text(game.modal, "이름 기록") and game.story_lines.size() == 1,
		"the summary opens in the shelter without another approach or dialogue")
	var witness_evidence_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var cloth_record: Button = game.modal.get_node_or_null("RockgateClothRecord") if is_instance_valid(game.modal) else null
	_expect(cloth_record != null and cloth_record.disabled, "Onjae's testimony opens the folded cloth investigation")
	if cloth_record == null:
		return
	var name_cloth: TextureRect = game.modal.get_node("RockgateNameCloth")
	var folded_art := name_cloth.texture
	game.modal.get_node("RockgateClothFold").pressed.emit()
	_expect(name_cloth.texture != folded_art and _hud_has_text(game.modal, "연희") and cloth_record.disabled,
		"unfolding the cloth reveals Onjae and his mother's names before the knot is inspected")
	game.modal.get_node("RockgateClothKnot").pressed.emit()
	_expect(not cloth_record.disabled and _hud_has_text(game.modal, "반달 매듭"), "inspecting the hem unlocks the record")
	_press(game.modal, "천 접기")
	_expect(name_cloth.texture == folded_art and cloth_record.disabled and FileAccess.get_sha256(separate_save) == witness_evidence_hash,
		"folding is reversible and clears the unrecorded inspection")
	_press(game.modal, "천 펼치기")
	_press(game.modal, "매듭 살피기")
	await _capture("sequel-rockgate-name-cloth-open-1.439")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	cloth_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "이름 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == witness_evidence_hash,
		"failed storage preserves the witness checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	cloth_record = game.modal.get_node("RockgateClothRecord")
	_expect(not cloth_record.disabled and game.modal.get_node("RockgateClothKnot").button_pressed,
		"returning from a failed write restores the open cloth and matched knot")
	cloth_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "돌그늘 우편함") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "rockgate_name_cloth_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the cloth keeps the earlier saves")
	await _capture("sequel-rockgate-name-cloth-result-1.439")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "첫 배 이름 기록", "continue offers the cloth report")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "돌그늘 우편함") and not game.modal.has_node("RockgateClothRecord"),
		"the completed report opens without folding and inspecting the cloth again")
	var mail_cloth_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var shade_escort_open := is_instance_valid(game.arena) and game.stage == "sequel_stoneshade_mail"
	_expect(shade_escort_open, "the cloth record opens the Stoneshade mail escort")
	if not shade_escort_open:
		return
	var shade_escort: Arena = game.arena
	shade_escort.set_process(false)
	var mail_cart_start := shade_escort.escort.at
	shade_escort._step_escort(0.5)
	_expect(shade_escort.escort.at == mail_cart_start and game.escort_button.text == "호위 시작",
		"the mail cart waits for the player's order")
	_expect(shade_escort.foes.size() == 3 and shade_escort.heroes_by_id.has("ina"), "the route opens with three foes and Ina in the party")
	game.escort_button.pressed.emit()
	_expect(shade_escort.outer_escort_started and shade_escort.escort_follow, "one touch begins the escort")
	for foe in shade_escort.foes:
		foe.hp = 0
	shade_escort.escort.at = Arena.EscortWagon.ROUTE[1]
	shade_escort._step_escort(0.016)
	_expect(shade_escort.wave == 2 and shade_escort.foes.size() == 3
		and shade_escort.foes[0].info.id == "bronze_route_watcher"
		and shade_escort.foes[2].at.x < shade_escort.escort.at.x, "the second attack comes from both sides of the cart")
	game._refresh_battle()
	shade_escort.queue_redraw()
	await _capture("sequel-stoneshade-mail-ambush-1.440")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in shade_escort.foes:
		foe.hp = 0
	shade_escort.escort.at = Arena.EscortWagon.ROUTE[2]
	shade_escort._step_escort(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "편지를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == mail_cloth_hash,
		"a failed victory write keeps the cloth record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "연희") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "stoneshade_letter_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the recovered letter preserves the supply route and part one")
	await _capture("sequel-stoneshade-mail-letter-1.440")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "돌그늘 우편함 편지", "continue offers the letter from the bridge")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "연희") and not is_instance_valid(game.arena), "the letter reopens without escorting twice")
	var delivery_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var delivery_open := game.stage == "sequel_rockgate_shelter" and is_instance_valid(game.village)
	_expect(delivery_open, "the recovered letter opens the shelter for delivery to Onjae")
	if not delivery_open:
		return
	var delivery_pier: Village = game.village
	_expect(delivery_pier.objective_resident == 0 and game.village_next.text == "온재에게 전하기",
		"the shelter prioritizes the pending delivery over the previous testimony")
	game.village_next.pressed.emit()
	_expect(delivery_pier.resident == 0 and delivery_pier.goal != delivery_pier.hero.at, "one touch walks Leon to the recipient")
	delivery_pier.hero.at = delivery_pier.goal
	delivery_pier._process(0.016)
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "돌그늘 우편함") and FileAccess.get_sha256(separate_save) == delivery_entry_hash,
		"Leon hands over the letter without saving progress mid-dialogue")
	game.story_next.pressed.emit()
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "전달 기록" and _hud_has_text(game.modal, "주소"),
		"Onjae's last line offers to write back under his own name and address")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "전달을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == delivery_entry_hash,
		"a failed delivery write preserves the recovered letter")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "전달 기록" and _hud_has_text(game.modal, "주소"), "return restores the final delivery line")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "stoneshade_letter_delivered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "delivering Yeonhui's letter preserves the earlier saves")
	await _capture("sequel-onjae-delivery-1.441")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "온재의 편지 전달 기록", "continue prioritizes the completed delivery")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "답장") and game.story_lines.size() == 1, "continue opens the outcome without walking or delivering twice")
	var onjae_delivery_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var reply_seal: Button = game.modal.get_node_or_null("OnjaeReplySeal") if is_instance_valid(game.modal) else null
	_expect(reply_seal != null and reply_seal.disabled, "Onjae's delivery record opens the reply draft")
	if reply_seal == null:
		return
	game.modal.get_node("OnjaeReplyAddress").pressed.emit()
	_expect(reply_seal.disabled and _hud_has_text(game.modal, "돌아올 주소   바위문 대피소")
		and FileAccess.get_sha256(separate_save) == onjae_delivery_hash, "the address can be written first without saving")
	game.modal.get_node("OnjaeReplyAddress").pressed.emit()
	_expect(reply_seal.disabled, "writing the same field twice does not replace the name")
	_press(game.modal, "이름 적기")
	_expect(not reply_seal.disabled and _hud_has_text(game.modal, "보낸 사람   온재"), "both reply fields unlock the seal")
	await _capture("sequel-onjae-reply-ready-1.442")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	reply_seal.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == onjae_delivery_hash,
		"failed storage leaves the delivered letter intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	reply_seal = game.modal.get_node("OnjaeReplySeal")
	_expect(not reply_seal.disabled and _hud_has_text(game.modal, "보낸 사람   온재")
		and _hud_has_text(game.modal, "돌아올 주소   바위문 대피소"), "both fields are restored after a failed seal")
	reply_seal.pressed.emit()
	_expect(_hud_has_text(game.modal, "연희") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "onjae_reply_sealed"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the sealed reply preserves the earlier saves")
	await _capture("sequel-onjae-reply-sealed-1.442")
	game.modal.get_meta(&"system_back").call()
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "온재의 답장 기록", "continue prioritizes Onjae's sealed reply")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "연희") and not game.modal.has_node("OnjaeReplySeal"),
		"the sealed reply reopens without writing the fields again")
	var sealed_reply_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var dawn_reply_open := is_instance_valid(game.arena) and game.stage == "sequel_dawn_reply_post"
	_expect(dawn_reply_open, "the sealed reply opens the Dawn Post lantern defense")
	if not dawn_reply_open:
		return
	var dawn_defense: Arena = game.arena
	dawn_defense.set_process(false)
	var dawn_threat = dawn_defense.foes[0]
	game._refresh_battle()
	var dawn_target: Button = game.hud.get_node("DawnLampTarget")
	_expect(dawn_defense.foes.size() == 3 and dawn_defense.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH
		and dawn_target.visible, "the encounter shows lamp strength and a one-touch target")
	dawn_target.button_down.emit()
	dawn_target.pressed.emit()
	_expect(dawn_defense.order_target == dawn_threat, "the shortcut targets the lantern attacker")
	for foe in dawn_defense.foes:
		foe.hp = 0
	dawn_defense.step(0.016)
	_expect(dawn_defense.wave == 2 and dawn_defense.foes.size() == 4 and not dawn_defense.resolved,
		"clearing wave one brings in the second attackers without completing delivery")
	game._refresh_battle()
	dawn_defense.queue_redraw()
	await _capture("sequel-dawn-reply-defense-1.443")
	dawn_defense.sequel_lamp_hits = 0
	dawn_defense.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "등불이 꺼졌습니다") and FileAccess.get_sha256(separate_save) == sealed_reply_hash,
		"losing the lamp fails the defense without losing the reply")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	dawn_defense = game.arena
	dawn_defense.set_process(false)
	_expect(dawn_defense.wave == 1 and dawn_defense.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH,
		"retry restores the first wave and full lantern strength")
	for foe in dawn_defense.foes:
		foe.hp = 0
	dawn_defense.step(0.016)
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in dawn_defense.foes:
		foe.hp = 0
	dawn_defense.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "발송 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sealed_reply_hash,
		"failed victory storage leaves the sealed reply checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "발송함") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "dawn_reply_dispatched"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "posting the reply preserves earlier saves")
	await _capture("sequel-dawn-reply-dispatch-1.443")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "새벽 우편소 발송 기록", "continue prioritizes the dispatch report")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "발송함") and not is_instance_valid(game.arena), "the dispatch report opens without defending again")
	var dispatched_hash := FileAccess.get_sha256(separate_save)
	var follows_reply: bool = game.story_next.text == "배달 따라가기"
	_expect(follows_reply, "the dispatch report offers to follow the reply")
	if not follows_reply:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "물결나루") and _hud_has_text(game.modal, "바위문 대피소"),
		"the ferry checkpoint shows the return address before handoff")
	_press(game.modal, "갈대 수문")
	_expect(_hud_has_text(game.modal, "주소가 달라요") and FileAccess.get_sha256(separate_save) == dispatched_hash,
		"a mismatched address offers immediate correction without saving")
	_press(game.modal, "바위문 대피소")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "온재") and FileAccess.get_sha256(separate_save) == dispatched_hash,
		"Yeonhui receives the reply before the receipt is saved")
	await _capture("sequel-yeonhui-receipt-handoff-1.444")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "이름표"), "Yeonhui shares a clue from the first boat")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "수령 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == dispatched_hash, "a failed receipt write preserves the dispatch record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "yeonhui_reply_received"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording Yeonhui's receipt preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "연희의 수령 기록", "continue prioritizes Yeonhui's receipt")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "이름표") and not is_instance_valid(game.arena),
		"continuing reopens the clue without the address check")
	await _capture("sequel-yeonhui-receipt-resume-1.444")
	var received_hash := FileAccess.get_sha256(separate_save)
	var opens_departure_log: bool = game.story_next.text == "출항일지 조사"
	_expect(opens_departure_log, "Yeonhui's receipt opens the ferry departure log")
	if not opens_departure_log:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var save_signature: Button = game.modal.get_node("RecordFerrySignature")
	_expect(save_signature.disabled, "the signature cannot be recorded before a page is selected")
	_press(game.modal, "왕실 출항 허가")
	_expect(save_signature.disabled and _hud_has_text(game.modal, "승선만 허가")
		and FileAccess.get_sha256(separate_save) == received_hash, "the royal stamp authorizes departure without identifying the order")
	var order_page: Control = game.modal.get_node("FerryDepartureNameOrder")
	var page_tap := InputEventMouseButton.new()
	page_tap.button_index = MOUSE_BUTTON_LEFT
	order_page.gui_input.emit(page_tap)
	_expect(not save_signature.disabled and _hud_has_text(game.modal, "수로감 서하"),
		"touching the signed order identifies the signer and enables recording")
	await _capture("sequel-ferry-signature-order-1.445")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	save_signature.pressed.emit()
	_expect(_hud_has_text(game.modal, "서명 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == received_hash, "a failed signature write preserves the receipt")
	_press(game.modal, "돌아가기")
	_expect(not game.modal.get_node("RecordFerrySignature").disabled and _hud_has_text(game.modal, "수로감 서하"),
		"returning from a failed write keeps the selected order")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "서명 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "ferry_signature_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the signer preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "물결나루 서명 기록", "continue prioritizes the ferry signature")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "봉인창") and not game.modal.has_node("RecordFerrySignature"),
		"the recorded signature opens the next clue without inspecting the log again")
	await _capture("sequel-ferry-signature-resume-1.445")
	var signature_hash := FileAccess.get_sha256(separate_save)
	var opens_name_vault: bool = game.story_next.text == "봉인창고로"
	_expect(opens_name_vault, "the ferry signature opens the sealed name vault")
	if not opens_name_vault:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var vault: Arena = game.arena
	_expect(vault != null and vault.foes.size() == 3 and vault.seal_count() == 2
		and game.canal_seal_button.visible, "the name vault opens with three enemies and two visible seals")
	if vault == null:
		return
	await _capture("sequel-name-vault-battle-1.446")
	game.canal_seal_button.pressed.emit()
	_expect(vault.seal_order == 0, "the nearest seal is reachable with one press")
	var vault_keeper: Arena.Unit = vault.foes[0]
	var keeper_hp: int = vault_keeper.hp
	vault._deal(vault_keeper, 100)
	_expect(keeper_hp - vault_keeper.hp == 20, "two seals reduce damage to the keeper")
	vault._open_seal()
	keeper_hp = vault_keeper.hp
	vault._deal(vault_keeper, 100)
	_expect(keeper_hp - vault_keeper.hp == 60 and vault.foes.size() == 4 and vault.foes[3].info.id == "canal_archer",
		"the first seal weakens the keeper and calls the archer")
	for foe in vault.foes:
		foe.hp = 0
	vault.step(0.016)
	_expect(not vault.resolved, "emptying the vault is insufficient while its second seal is active")
	vault._approach_seal(1)
	vault._open_seal()
	_expect(vault.seal_count() == 0 and vault.foes.size() == 5 and vault.foes[4].info.id == "lantern_cricket",
		"the other seal calls its own reinforcement")
	for hero in vault.heroes:
		hero.hp = 0
	vault.step(0.016)
	await create_timer(0.9).timeout
	_expect(FileAccess.get_sha256(separate_save) == signature_hash and _hud_has_text(game.modal, "봉인창고를 확보하지 못했습니다"),
		"defeat keeps the ferry signature")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	vault = game.arena
	_expect(vault.seal_count() == 2 and vault.foes.size() == 3, "retry resets both seals and the opening group")
	for index in [1, 0]:
		vault._approach_seal(index)
		vault._open_seal()
	for foe in vault.foes:
		foe.hp = 0
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	vault.step(0.016)
	await create_timer(0.9).timeout
	_expect(vault.foes.size() == 5 and _hud_has_text(game.modal, "회수 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == signature_hash, "reverse order works and failed victory storage preserves the signature")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "ferry_name_tags_recovered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recalling the name tags preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "이름표 회수 기록", "continue prioritizes the name tags")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "두 묶음") and not is_instance_valid(game.arena),
		"continuing reveals both bundles without another battle")
	await _capture("sequel-name-vault-tags-1.446")
	var recovered_tags_hash := FileAccess.get_sha256(separate_save)
	var opens_manifest: bool = game.story_next.text == "표찰 대조"
	_expect(opens_manifest, "the recovered tags open the shipment comparison")
	if not opens_manifest:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var record_route: Button = game.modal.get_node("RecordNameTagRoute")
	_expect(record_route.disabled, "the shipment route is locked before inspecting the evidence")
	_press(game.modal, "운송표")
	_press(game.modal, "운송표")
	_expect(record_route.disabled and _hud_has_text(game.modal, "1 / 2")
		and FileAccess.get_sha256(separate_save) == recovered_tags_hash, "one source does not unlock the route even if inspected twice")
	var tag_reverse: Control = game.modal.get_node("NameTagReverse")
	tag_reverse.gui_input.emit(page_tap)
	_expect(not record_route.disabled and _hud_has_text(game.modal, "갈매기 회항장")
		and FileAccess.get_sha256(separate_save) == recovered_tags_hash, "touching the matching tag identifies the route without recording it")
	await _capture("sequel-name-tag-route-compare-1.447")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	record_route.pressed.emit()
	_expect(_hud_has_text(game.modal, "회항장 단서를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == recovered_tags_hash, "a failed route write preserves the recovered tags")
	_press(game.modal, "돌아가기")
	_expect(not game.modal.get_node("RecordNameTagRoute").disabled and _hud_has_text(game.modal, "갈매기 회항장"),
		"returning from a failed write keeps both sources matched")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "목적지 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "ferry_name_tag_route_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the route preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "갈매기 회항장 기록", "continue prioritizes the name tag route")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "갈매기 회항장") and not game.modal.has_node("RecordNameTagRoute"),
		"continuing opens the route without repeating the evidence comparison")
	await _capture("sequel-name-tag-route-resume-1.447")
	var ferry_route_hash := FileAccess.get_sha256(separate_save)
	var opens_gull_yard: bool = game.story_next.text == "회항장으로"
	_expect(opens_gull_yard, "the name-tag route opens the Gull Turnaround battle")
	if not opens_gull_yard:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var yard: Arena = game.arena
	_expect(yard != null and yard.foes.size() == 4 and yard.lookout_protects(yard.foes[1]),
		"the quay guard covers the inner watcher while two others can attack freely")
	if yard == null:
		return
	await _capture("sequel-gull-yard-battle-1.448")
	var flank: Button = game.hud.get_node("LookoutFlank")
	flank.pressed.emit()
	_expect(yard.goal_active and not yard.lookout_protects(yard.foes[1], yard.goal),
		"the shortcut takes the focus hero to a position outside the shield")
	for hero in yard.heroes:
		hero.hp = 0
	yard.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "갈매기 회항장을 확보하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == ferry_route_hash, "defeat keeps the ferry route")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	yard = game.arena
	_expect(yard.foes.size() == 4 and yard.lookout_protects(yard.foes[1]), "retry restores the guard and its cover")
	for foe in yard.foes:
		foe.hp = 0
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	yard.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "회항 대장을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == ferry_route_hash, "a failed victory write preserves the route")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "gull_return_ledger_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the ledger preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "갈매기 회항 대장", "continue prioritizes the return ledger")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "회항 보류") and not is_instance_valid(game.arena), "the held return is visible without fighting again")
	await _capture("sequel-gull-yard-ledger-1.448")
	var gull_ledger_hash := FileAccess.get_sha256(separate_save)
	var opens_ledger_back: bool = game.story_next.text == "뒷장 펼치기"
	_expect(opens_ledger_back, "the recovered ledger opens its back page")
	if not opens_ledger_back:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var record_approval: Button = game.modal.get_node("RecordGullHoldOrder")
	_expect(record_approval.disabled and _hud_has_text(game.modal, "결재란"), "the back page asks to inspect the approval before recording")
	_press(game.modal, "앞장으로")
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "뒷장 펼치기" and FileAccess.get_sha256(separate_save) == gull_ledger_hash,
		"turning back preserves the discovered ledger")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var approval_seal: Control = game.modal.get_node("GullHoldSeal")
	approval_seal.gui_input.emit(page_tap)
	_expect(not game.modal.get_node("RecordGullHoldOrder").disabled and _hud_has_text(game.modal, "서하")
		and _hud_has_text(game.modal, "물안개 수문"), "touching the seal reveals Seoha's approval and the next location")
	await _capture("sequel-gull-hold-order-inspect-1.449")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "보류 기록")
	_expect(_hud_has_text(game.modal, "보류 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == gull_ledger_hash, "a blocked save preserves the previous ledger checkpoint")
	_press(game.modal, "돌아가기")
	_expect(not game.modal.get_node("RecordGullHoldOrder").disabled and _hud_has_text(game.modal, "물안개 수문"),
		"the back page stays read when returning from a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "보류 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "gull_hold_order_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the hold order preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "회항 보류 기록", "continue prioritizes the hold order")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "물안개 수문") and not game.modal.has_node("RecordGullHoldOrder"),
		"continuing opens the next clue without looking at the seal again")
	await _capture("sequel-gull-hold-order-resume-1.449")
	var hold_order_hash := FileAccess.get_sha256(separate_save)
	var opens_mist_archive: bool = game.story_next.text == "수문 기록실로"
	_expect(opens_mist_archive, "the hold order leads to the Watermist archive")
	if not opens_mist_archive:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var mist_archive: Arena = game.arena
	_expect(mist_archive != null and mist_archive.seal_count() == 2 and mist_archive.foes.size() == 3,
		"the archive starts with two lamps and three foes")
	if mist_archive == null:
		return
	await _capture("sequel-mist-archive-battle-1.450")
	game.canal_seal_button.pressed.emit()
	_expect(mist_archive.seal_order == 0 and mist_archive.tide_watcher_protected(mist_archive.foes[0])
		and mist_archive.tide_watcher_protected(mist_archive.foes[1]), "the lamp shortcut approaches the nearest side")
	mist_archive._open_seal()
	_expect(not mist_archive.tide_watcher_protected(mist_archive.foes[0])
		and mist_archive.tide_watcher_protected(mist_archive.foes[1]) and mist_archive.foes.size() == 4,
		"the first lamp exposes its watcher and deploys the shield guard")
	mist_archive._approach_seal(1)
	mist_archive._open_seal()
	_expect(mist_archive.seal_count() == 0 and mist_archive.foes.size() == 4,
		"the other lamp does not deploy another guard")
	for hero in mist_archive.heroes:
		hero.hp = 0
	mist_archive.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "수문 기록실을 확보하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == hold_order_hash, "defeat preserves the hold order")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	mist_archive = game.arena
	for index in [1, 0]:
		mist_archive._approach_seal(index)
		mist_archive._open_seal()
	for foe in mist_archive.foes:
		foe.hp = 0
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	mist_archive.step(0.016)
	await create_timer(0.9).timeout
	_expect(mist_archive.foes.size() == 4 and _hud_has_text(game.modal, "항로도를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == hold_order_hash, "reverse order works and failed storage keeps the prior save")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "mist_archive_chart_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recovering the chart preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "물안개 임시 항로도", "continue prioritizes the recovered chart")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "돌버들 선착장") and not is_instance_valid(game.arena), "the chart next location opens without replay")
	await _capture("sequel-mist-archive-chart-1.450")
	var mist_chart_hash := FileAccess.get_sha256(separate_save)
	var opens_stone_willow: bool = game.story_next.text == "선착장으로"
	_expect(opens_stone_willow, "the recovered chart opens Stone Willow Landing")
	if not opens_stone_willow:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var record_tide: Button = game.modal.get_node("RecordStoneWillowTide")
	_expect(record_tide.disabled and _hud_has_text(game.modal, "만조"), "the landing starts at high water")
	var willow_marker: Control = game.modal.get_node("StoneWillowTideMarker")
	willow_marker.gui_input.emit(page_tap)
	_expect(record_tide.disabled and _hud_has_text(game.modal, "물에 잠겨")
		and FileAccess.get_sha256(separate_save) == mist_chart_hash, "checking the submerged marker keeps the route locked")
	await _capture("sequel-stone-willow-high-1.451")
	_press(game.modal, "물때 넘기기")
	_expect(game.modal.get_node("RecordStoneWillowTide").disabled and _hud_has_text(game.modal, "간조"), "low water exposes the marker without saving")
	willow_marker = game.modal.get_node("StoneWillowTideMarker")
	willow_marker.gui_input.emit(page_tap)
	_expect(not game.modal.get_node("RecordStoneWillowTide").disabled and _hud_has_text(game.modal, "통항 표식"),
		"touching the exposed marker unlocks the tide record")
	await _capture("sequel-stone-willow-low-1.451")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "물때 기록")
	_expect(_hud_has_text(game.modal, "물때 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == mist_chart_hash, "blocked tide storage preserves the chart")
	_press(game.modal, "돌아가기")
	_expect(not game.modal.get_node("RecordStoneWillowTide").disabled and _hud_has_text(game.modal, "간조"),
		"returning from a failed write restores low tide and the read marker")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "물때 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "stone_willow_tide_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the tide preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "돌버들 물때 기록", "continue prioritizes the low-water record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "간조") and not game.modal.has_node("RecordStoneWillowTide"),
		"continuing opens the landing result without changing the tide again")
	await _capture("sequel-stone-willow-resume-1.451")
	var willow_tide_hash := FileAccess.get_sha256(separate_save)
	var launches_willow: bool = game.story_next.text == "배 띄우기"
	_expect(launches_willow, "the recorded low-water window launches the skiff")
	if not launches_willow:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_press(game.modal, "급류 쪽")
	_expect(_hud_has_text(game.modal, "급류에선") and FileAccess.get_sha256(separate_save) == willow_tide_hash,
		"the rapids keep the skiff at the first fork without saving")
	await _capture("sequel-willow-voyage-first-1.452")
	game.modal.get_node("WillowPassageMarker").gui_input.emit(page_tap)
	_expect(_hud_has_text(game.modal, "흰 부표"), "touching the willow marker advances to the fog bend")
	_press(game.modal, "떠내려온 나무 쪽")
	_expect(_hud_has_text(game.modal, "통나무가") and FileAccess.get_sha256(separate_save) == willow_tide_hash,
		"driftwood blocks the second wrong choice without losing the first crossing")
	await _capture("sequel-willow-voyage-second-1.452")
	game.modal.get_node("WillowPassageBuoy").gui_input.emit(page_tap)
	_expect(game.story_next.text == "도착 기록" and FileAccess.get_sha256(separate_save) == willow_tide_hash,
		"touching the white buoy lands before recording")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "계류장 도착을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == willow_tide_hash, "a failed landing write keeps the willow tide record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "도착 기록" and _hud_has_text(game.modal, "계류장"),
		"returning from a failed write keeps the landing ready to record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_passage_landed"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the landing preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "숨은 계류장 기록", "continue prioritizes the hidden mooring")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "빈 홈") and not game.modal.has_node("WillowPassageMarker"),
		"continuing opens the landing clue without sailing again")
	await _capture("sequel-willow-voyage-resume-1.452")
	var willow_landed_hash := FileAccess.get_sha256(separate_save)
	var opens_signal_board: bool = game.story_next.text == "표지판 조사"
	_expect(opens_signal_board, "the mooring report opens the signal board")
	if not opens_signal_board:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var fit_tag: Button = game.modal.get_node("FitWillowBoardTag")
	_expect(fit_tag.disabled, "a tag must be selected before trying the notch")
	_press(game.modal, "반달 이름표")
	fit_tag.pressed.emit()
	_expect(_hud_has_text(game.modal, "홈에 맞지") and FileAccess.get_sha256(separate_save) == willow_landed_hash,
		"the crescent tag offers a retry without saving")
	game.modal.get_node("WillowBoardBoatTag").gui_input.emit(page_tap)
	game.modal.get_node("WillowBoardNotch").gui_input.emit(page_tap)
	_expect(game.story_next.text == "귀환 신호 기록" and _hud_has_text(game.modal, "종 세 번"),
		"touching the boat tag and notch reveals the return signal")
	await _capture("sequel-willow-board-match-1.453")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "귀환 신호를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == willow_landed_hash, "a failed signal save preserves the landing")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "귀환 신호 기록", "returning from a failed save leaves the board matched")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_return_signal_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the signal preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "돌버들 귀환 신호", "continue prioritizes the return signal")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "종 세 번") and not game.modal.has_node("FitWillowBoardTag"),
		"continuing opens the signal without matching the tag again")
	await _capture("sequel-willow-board-resume-1.453")
	var willow_signal_hash := FileAccess.get_sha256(separate_save)
	var opens_return_bell: bool = game.story_next.text == "종 울리기"
	_expect(opens_return_bell, "the return signal leads to the mooring bell")
	if not opens_return_bell:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var ring_bell: Button = game.modal.get_node("WillowReturnRing")
	var check_answer: Button = game.modal.get_node("WillowReturnAnswer")
	_expect(check_answer.disabled and _hud_has_text(game.modal, "0 / 3"), "the answer is locked before ringing")
	game.modal.get_node("WillowReturnBell").gui_input.emit(page_tap)
	ring_bell.pressed.emit()
	_expect(check_answer.disabled and _hud_has_text(game.modal, "2 / 3")
		and FileAccess.get_sha256(separate_save) == willow_signal_hash, "two strikes count across the image and button without saving")
	ring_bell.pressed.emit()
	ring_bell.pressed.emit()
	_expect(ring_bell.disabled and _hud_has_text(game.modal, "3 / 3"), "the third strike prevents a fourth")
	await create_timer(0.8).timeout
	_expect(not check_answer.disabled and _hud_has_text(game.modal, "건너편에서 종이 한 번"), "the reply unlocks the witness")
	await _capture("sequel-willow-answer-bell-1.454")
	check_answer.pressed.emit()
	_expect(_hud_has_text(game.modal, "나룻지기 아라") and game.story_next.text == "응답 기록"
		and FileAccess.get_sha256(separate_save) == willow_signal_hash, "following the reply opens Ara's account before recording")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "응답을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == willow_signal_hash, "failed answer storage preserves the signal")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "응답 기록" and _hud_has_text(game.modal, "나룻지기 아라"), "returning from a failed write keeps Ara's account")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_bell_answered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording Ara preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "아라의 응답 기록", "continue prioritizes Ara's reply")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "나룻지기 아라") and not game.modal.has_node("WillowReturnRing"),
		"continuing opens Ara's reply without another signal")
	await _capture("sequel-willow-answer-resume-1.454")
	var willow_answer_hash := FileAccess.get_sha256(separate_save)
	var opens_ara_handoff: bool = game.story_next.text == "이름표 보여 주기"
	_expect(opens_ara_handoff, "Ara's answer opens the name-tag handoff")
	if not opens_ara_handoff:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "두 묶음") and FileAccess.get_sha256(separate_save) == willow_answer_hash,
		"opening the handoff leaves the tags unrecorded")
	game.modal.get_node("AraNameTagBundles").gui_input.emit(page_tap)
	_expect(_hud_has_text(game.modal, "반달 묶음"), "touching the bundles starts Ara's explanation")
	await _capture("sequel-ara-handoff-show-1.455")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "전달 기록" and _hud_has_text(game.modal, "빈 홈")
		and FileAccess.get_sha256(separate_save) == willow_answer_hash, "Ara explains the slots before delivery is saved")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "이름표 전달을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == willow_answer_hash, "failed handoff storage keeps Ara's reply")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "전달 기록" and _hud_has_text(game.modal, "빈 홈"), "a failed write keeps the final line")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "ara_name_tags_delivered"
		and progress.get_value("sequel", "supply_route", "") == "cliff"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the handoff preserves earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "아라의 이름표 기록", "continue prioritizes the name-tag explanation")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "빈 홈") and not game.modal.has_node("AraNameTagBundles"),
		"continuing restores Ara's explanation without another handoff")
	await _capture("sequel-ara-handoff-resume-1.455")
	var ara_tags_hash := FileAccess.get_sha256(separate_save)
	var opens_return_vault: bool = game.story_next.text == "보관실로"
	_expect(opens_return_vault, "Ara's name-tag record opens the return registry vault")
	if not opens_return_vault:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var return_vault: Arena = game.arena
	_expect(return_vault != null and return_vault.foes.size() == 4 and return_vault.heroes_by_id.has("ina"),
		"the vault starts with its guardian and three supporting foes")
	if return_vault == null:
		return
	var vault_guard := return_vault.foes[0]
	var vault_leader := return_vault.heroes[return_vault.focus]
	vault_leader.at = Vector2(680, 415)
	vault_guard.attack_wait = 0.0
	return_vault._enemy_turn(vault_guard, 0.016)
	game._refresh_battle()
	var archive_lane := return_vault.active_war_lane()
	_expect(archive_lane.has_area() and game.war_dodge.visible, "the vault opens with a visible sweep warning")
	await _capture("sequel-return-registry-battle-1.456")
	game.war_dodge.pressed.emit()
	_expect(return_vault.goal_active and not return_vault.in_war_lane(return_vault.goal, archive_lane), "the dodge exits the threatened side")
	vault_leader.at = return_vault.goal
	var vault_leader_hp: int = vault_leader.hp
	vault_guard.warning = 0.005
	return_vault._enemy_turn(vault_guard, 0.016)
	var vault_guard_hp: int = vault_guard.hp
	return_vault._deal(vault_guard, 100)
	_expect(vault_leader.hp == vault_leader_hp and vault_guard_hp - vault_guard.hp == 135,
		"a safe dodge allows stronger counterattacks")
	for hero in return_vault.heroes:
		hero.hp = 0
	return_vault.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "명부 보관실을 확보하지 못했습니다") and FileAccess.get_sha256(separate_save) == ara_tags_hash,
		"defeat preserves Ara's handoff")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	return_vault = game.arena
	for foe in return_vault.foes:
		foe.hp = 0
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	return_vault.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "귀환 명부를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == ara_tags_hash,
		"failed victory storage preserves the previous record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "return_registry_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recovering the registry preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "서하의 귀환 명부", "continue prioritizes the recovered registry")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "귀환 칸") and not is_instance_valid(game.arena), "continuing opens the registry without another battle")
	await _capture("sequel-return-registry-resume-1.456")
	var return_registry_hash := FileAccess.get_sha256(separate_save)
	var opens_candidate := game.story_next.text == "명부 대조"
	_expect(opens_candidate, "the registry opens the passenger comparison")
	if not opens_candidate:
		return
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var record_candidate: Button = game.modal.get_node("RecordReturnCandidate")
	_press(game.modal, "온재")
	_expect(record_candidate.disabled and _hud_has_text(game.modal, "봉투"),
		"the passenger cannot be recorded until the envelope is read")
	game.modal.get_node("ReturnCandidateEnvelope").gui_input.emit(page_tap)
	_expect(record_candidate.disabled and _hud_has_text(game.modal, "바위문 대피소"), "the envelope reveals Onjae's address")
	_press(game.modal, "연희")
	_expect(record_candidate.disabled and _hud_has_text(game.modal, "받는 사람")
		and FileAccess.get_sha256(separate_save) == return_registry_hash, "the recipient does not match the return address")
	_press(game.modal, "온재")
	_expect(not record_candidate.disabled and _hud_has_text(game.modal, "바위문 대피소"), "Onjae matches the registry and the sender's address")
	await _capture("sequel-return-candidate-compare-1.457")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	record_candidate.pressed.emit()
	_expect(_hud_has_text(game.modal, "귀환 후보를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == return_registry_hash, "a failed write preserves the registry")
	_press(game.modal, "돌아가기")
	_expect(not game.modal.get_node("RecordReturnCandidate").disabled, "an unsuccessful write keeps the documents matched")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "후보 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "return_candidate_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the candidate preserves the earlier saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "온재의 귀환 후보 기록", "continue prioritizes Onjae's candidate record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "온재") and not game.modal.has_node("RecordReturnCandidate"),
		"the candidate record opens without comparing the evidence again")
	await _capture("sequel-return-candidate-resume-1.457")
	var can_visit_onjae := game.story_next.text == "대피소로"
	_expect(can_visit_onjae, "the candidate record offers direct travel to the shelter")
	if not can_visit_onjae:
		return
	var candidate_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_rockgate_shelter" and game.village_next.text == "온재에게 가기",
		"the shelter prioritizes Onjae's return meeting")
	var shelter: Village = game.village
	shelter.order(shelter.resident_plates[0].get_center())
	shelter.hero.at = shelter.goal
	shelter._process(0.016)
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "이름표 건네기" and FileAccess.get_sha256(separate_save) == candidate_hash,
		"Onjae awaits the tag and the candidate save is intact")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "제 이름표") and FileAccess.get_sha256(separate_save) == candidate_hash,
		"handing over the name tag opens the conversation without writing a save")
	await _capture("sequel-onjae-return-handoff-1.458")
	game.story_next.pressed.emit()
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "응답 기록" and FileAccess.get_sha256(separate_save) == candidate_hash,
		"only the final reply offers recording")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "귀환 의사를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == candidate_hash,
		"a blocked write preserves the candidate save")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "응답 기록", "retry returns to the final reply without another handoff")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "onjae_return_accepted"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording Onjae's reply keeps the supply route and part one save")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "온재의 귀환 응답", "continue prioritizes the saved answer")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "제가 직접"),
		"the answer reopens without repeating the handoff")
	await _capture("sequel-onjae-return-resume-1.458")
	var opens_mooring := game.story_next.text == "계류장으로"
	_expect(opens_mooring, "Onjae's reply leads directly to his arrival at the mooring")
	if not opens_mooring:
		return
	var accepted_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var return_ring: Button = game.modal.get_node("WillowReturnRing")
	var greet: Button = game.modal.get_node("WillowReturnAnswer")
	var bell_target: Control = game.modal.get_node("WillowReturnBell")
	_expect(greet.disabled and _hud_has_text(game.modal, "첫 배가 닿았어요"), "the arriving ferry still needs the three-bell signal")
	bell_target.gui_input.emit(page_tap)
	return_ring.pressed.emit()
	_expect(greet.disabled and _hud_has_text(game.modal, "2 / 3"), "the bell picture and button count toward one signal")
	bell_target.gui_input.emit(page_tap)
	bell_target.gui_input.emit(page_tap)
	await game.get_tree().create_timer(0.72).timeout
	_expect(return_ring.disabled and not greet.disabled and _hud_has_text(game.modal, "3 / 3")
		and FileAccess.get_sha256(separate_save) == accepted_hash, "only three rings unlock the welcome without saving")
	await _capture("sequel-onjae-mooring-signal-1.459")
	greet.pressed.emit()
	_expect(_hud_has_text(game.modal, "제 손으로") and game.story_next.text == "귀환 기록",
		"Onjae hangs his own tag before the record is written")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "귀환을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == accepted_hash,
		"a blocked arrival write leaves Onjae's decision intact")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "귀환 기록", "the record can be retried without ringing again")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "onjae_return_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the first return is saved alongside the earlier route and part one save")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "첫 귀환 기록", "continue highlights the first recorded return")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "온재의 이름"),
		"continuing opens Ara's record without ringing again")
	await _capture("sequel-onjae-mooring-resume-1.459")
	var can_escort := game.story_next.text == "연희 호위"
	_expect(can_escort, "the first return opens Yeonhui's escort directly")
	if not can_escort:
		return
	var first_return_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var escort: Arena = game.arena
	_expect(game.stage == "sequel_yeonhui_escort" and escort.escort != null and escort.wagon_name() == "연희의 수레"
		and escort.foes.size() == 3 and game.escort_button.text == "호위 시작", "Yeonhui's escort starts with three foes and a deliberate departure")
	await _capture("sequel-yeonhui-escort-battle-1.460")
	game.escort_button.pressed.emit()
	_expect(escort.escort_follow and escort.outer_escort_started, "the escort starts and the selected hero follows the wagon")
	escort.escort.hp = 0
	escort.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "연희의 수레가 멈췄습니다") and FileAccess.get_sha256(separate_save) == first_return_hash,
		"defeat preserves the first return")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	escort = game.arena
	_expect(escort.escort.hp == Arena.EscortWagon.MAX_HP and not escort.outer_escort_started, "retry restores the wagon and entry rules")
	escort.follow_wagon()
	for foe in escort.foes:
		foe.hp = 0
	escort.escort.at = Arena.EscortWagon.ROUTE[1]
	escort.step(0.016)
	_expect(escort.escort.leg == 1 and escort.foes.size() == 3 and escort.foes[0].info.id == Arena.SEQUEL_MAP.OUTER_WATCHER
		and escort.foes[2].at.x < escort.escort.at.x, "the second group pressures the route from front and rear")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for foe in escort.foes:
		foe.hp = 0
	escort.escort.at = Arena.EscortWagon.ROUTE[2]
	escort.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "도착을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == first_return_hash,
		"a failed victory write preserves the first return")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "yeonhui_escort_complete"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"retrying the victory write saves the arrival and preserves the earlier route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "연희의 도착 기록", "continue prioritizes Yeonhui's arrival")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "온재의 목소리"), "the ending reopens without replaying the escort")
	await _capture("sequel-yeonhui-escort-resume-1.460")
	var can_reunite := game.story_next.text == "재회로"
	_expect(can_reunite, "Yeonhui's arrival leads directly to the reunion")
	if not can_reunite:
		return
	var yeonhui_arrival_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_lines.size() == 3 and _hud_has_text(game.modal, "네 이름을 부를게"),
		"the reunion recalls the letter and opens with the new scene")
	await _capture("sequel-willow-reunion-meeting-1.461")
	game.story_next.pressed.emit()
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "기록 펼치기" and FileAccess.get_sha256(separate_save) == yeonhui_arrival_hash,
		"the reunion conversation does not write the save")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "연희와 온재") and game.story_next.text == "재회 기록"
		and FileAccess.get_sha256(separate_save) == yeonhui_arrival_hash, "opening the joint record still requires explicit confirmation")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "재회를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == yeonhui_arrival_hash,
		"a blocked reunion write preserves the escort")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "재회 기록", "the joint record stays open after the unsuccessful write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_reunion_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"saving the reunion preserves the earlier route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "연희와 온재의 재회 기록", "continue highlights the saved reunion")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "연희와 온재"),
		"resuming the reunion opens the joint record without repeating dialogue")
	await _capture("sequel-willow-reunion-resume-1.461")
	var can_post_invitation := game.story_next.text == "초대장 보내기"
	_expect(can_post_invitation, "the reunion record opens the return invitation")
	if not can_post_invitation:
		return
	var reunion_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var invite: Button = game.modal.get_node("PostReturnInvitation")
	_expect(invite.disabled, "the invitation is held until the mailbox is checked")
	_press(game.modal, "왕실 회수함")
	_expect(invite.disabled and _hud_has_text(game.modal, "왕관") and FileAccess.get_sha256(separate_save) == reunion_hash,
		"the royal collection box does not take the invitation")
	game.modal.get_node("CrescentInvitationBox").gui_input.emit(page_tap)
	_expect(not invite.disabled and _hud_has_text(game.modal, "반달 표식"), "the mailbox in the artwork unlocks posting")
	await _capture("sequel-return-invitation-box-1.462")
	invite.pressed.emit()
	_expect(game.story_next.text == "발송 기록" and FileAccess.get_sha256(separate_save) == reunion_hash,
		"placing the invitation leaves the save untouched until confirmation")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "발송을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == reunion_hash,
		"a blocked write preserves the shared reunion record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "발송 기록", "an unsuccessful write restores the final posting step")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "return_invitation_posted"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"saving the invitation preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "귀환 초대장 발송 기록", "continue offers the sent invitation")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "답장을 기다릴게요"),
		"resuming opens the saved invitation without checking the mailbox again")
	await _capture("sequel-return-invitation-resume-1.462")
	var can_read_sodam := game.story_next.text == "답장 확인"
	_expect(can_read_sodam, "the sent invitation opens Sodam's reply")
	if not can_read_sodam:
		return
	var invitation_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var reply_record: Button = game.modal.get_node("RecordSodamReply")
	_expect(reply_record.disabled, "the reply begins with both details unchecked")
	var sodam_tag: Control = game.modal.get_node("SodamReplyToken")
	sodam_tag.gui_input.emit(page_tap)
	sodam_tag.gui_input.emit(page_tap)
	_expect(reply_record.disabled and _hud_has_text(game.modal, "1 / 2") and _hud_has_text(game.modal, "돌버들 선착장"),
		"touching the token first reveals the landing and cannot count twice")
	_press(game.modal, "편지 읽기")
	_expect(not reply_record.disabled and _hud_has_text(game.modal, "썰물") and FileAccess.get_sha256(separate_save) == invitation_hash,
		"reading the letter second unlocks recording without writing")
	await _capture("sequel-sodam-reply-read-1.463")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	reply_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == invitation_hash,
		"a blocked write preserves the sent invitation")
	_press(game.modal, "돌아가기")
	_expect(not game.modal.get_node("RecordSodamReply").disabled and _hud_has_text(game.modal, "2 / 2"),
		"the reviewed details remain available after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "답장 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "sodam_reply_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording Sodam's reply preserves the earlier route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "소담의 답장 기록", "continue offers the reply record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "보급배"),
		"continuing opens the reply without another inspection")
	await _capture("sequel-sodam-reply-resume-1.463")
	var opens_salt_gate := game.story_next.text == "수문으로"
	_expect(opens_salt_gate, "Sodam's reply opens the supply tide gate")
	if not opens_salt_gate:
		return
	var sodam_reply_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var salt_gate: Arena = game.arena
	_expect(game.stage == "sequel_sodam_supply_gate" and salt_gate.seal_count() == 2 and salt_gate.foes.size() == 4,
		"the supply gate starts with two lamps and four enemies")
	await _capture("sequel-sodam-supply-gate-battle-1.464")
	game.canal_seal_button.pressed.emit()
	_expect(salt_gate.seal_order == 0, "one press approaches the nearest lamp")
	salt_gate._open_seal()
	_expect(not salt_gate.tide_watcher_protected(salt_gate.foes[0]) and salt_gate.tide_watcher_protected(salt_gate.foes[1])
		and salt_gate.foes.size() == 5, "the first light releases only its watcher and draws one reinforcement")
	for hero in salt_gate.heroes:
		hero.hp = 0
	salt_gate.step(0.016)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "보급 수문을 열지 못했습니다") and FileAccess.get_sha256(separate_save) == sodam_reply_hash,
		"defeat preserves Sodam's reply")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	salt_gate = game.arena
	salt_gate._approach_seal(1)
	salt_gate._open_seal()
	_expect(salt_gate.tide_watcher_protected(salt_gate.foes[0]) and not salt_gate.tide_watcher_protected(salt_gate.foes[1]),
		"starting with the other lamp releases the other watcher")
	for foe in salt_gate.foes:
		foe.hp = 0
	salt_gate.step(0.016)
	_expect(not salt_gate.resolved and salt_gate.seal_count() == 1, "winning still requires lighting the remaining lamp")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	salt_gate._approach_seal(0)
	salt_gate._open_seal()
	salt_gate.step(0.016)
	await create_timer(0.9).timeout
	_expect(salt_gate.foes.size() == 5 and _hud_has_text(game.modal, "통과를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == sodam_reply_hash, "blocked victory storage leaves the previous reply intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "sodam_supply_passed"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"retry saves the supply passage and preserves the earlier route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "달염전 보급배 통과 기록", "continue offers the saved passage")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "보급배가 지났어요") and not is_instance_valid(game.arena),
		"opening the supply passage record does not replay combat")
	await _capture("sequel-sodam-supply-gate-resume-1.464")
	var opens_sodam_landing := game.story_next.text == "선착장으로"
	_expect(opens_sodam_landing, "the supply passage leads directly to the low-tide landing")
	if not opens_sodam_landing:
		return
	var sodam_supply_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var meet_sodam: Button = game.modal.get_node("MeetSodamAtLanding")
	_expect(meet_sodam.disabled and _hud_has_text(game.modal, "썰물"), "the low-tide landing waits for the marker check")
	game.modal.get_node("SodamLandingMarker").gui_input.emit(page_tap)
	_expect(not meet_sodam.disabled and _hud_has_text(game.modal, "같은 표식")
		and FileAccess.get_sha256(separate_save) == sodam_supply_hash, "touching the stone matches the willow token without writing")
	await _capture("sequel-sodam-landing-marker-1.465")
	meet_sodam.pressed.emit()
	_expect(game.story_lines.size() == 3 and _hud_has_text(game.modal, "보급배"), "checking the marker opens Sodam's arrival dialogue")
	game.story_next.pressed.emit()
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "도착 기록" and FileAccess.get_sha256(separate_save) == sodam_supply_hash,
		"only the final line offers saving")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "소담의 도착을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sodam_supply_hash,
		"a blocked arrival write preserves the supply passage")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "도착 기록", "retry restores the last line without another marker check")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "sodam_landing_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"saving Sodam's landing preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "소담의 선착장 도착 기록", "continue highlights Sodam's landing")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "소금과 물"),
		"continuing opens Sodam's promise without another inspection")
	await _capture("sequel-sodam-landing-resume-1.465")
	var opens_sodam_shelf := game.story_next.text == "물품 놓기"
	_expect(opens_sodam_shelf, "Sodam's landing leads to the supplies shelf")
	if not opens_sodam_shelf:
		return
	var sodam_landing_checkpoint_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var record_shelf: Button = game.modal.get_node("RecordSodamShelf")
	var shelf_art: TextureRect = game.modal.get_node("SodamShelfArt")
	_expect(record_shelf.disabled and _hud_has_text(game.modal, "0 / 2")
		and shelf_art.texture.resource_path.ends_with("sequel_sodam_shelf.webp"), "the supplies shelf opens empty and recording is locked")
	var water_place: Control = game.modal.get_node("SodamShelfWater")
	water_place.gui_input.emit(page_tap)
	water_place.gui_input.emit(page_tap)
	_expect(record_shelf.disabled and _hud_has_text(game.modal, "1 / 2")
		and _hud_has_text(game.modal, "물병을 놓았어요"), "water can be placed first and counts only once")
	var partial_shelf := game.modal.get_node_or_null("SodamShelfPlacedArt") as TextureRect
	_expect(partial_shelf != null and partial_shelf.visible and partial_shelf.texture is AtlasTexture
		and partial_shelf.position.x == 640.0, "the water jar appears immediately on the right tray")
	await _capture("sequel-sodam-shelf-one-1.466")
	_press(game.modal, "소금 놓기")
	_expect(not record_shelf.disabled and _hud_has_text(game.modal, "2 / 2")
		and shelf_art.texture.resource_path.ends_with("sequel_sodam_shelf_stocked.webp")
		and FileAccess.get_sha256(separate_save) == sodam_landing_checkpoint_hash, "the stocked art appears after both placements without writing")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	record_shelf.pressed.emit()
	_expect(_hud_has_text(game.modal, "준비를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == sodam_landing_checkpoint_hash, "blocked storage does not erase Sodam's landing")
	_press(game.modal, "돌아가기")
	_expect(not game.modal.get_node("RecordSodamShelf").disabled and _hud_has_text(game.modal, "2 / 2"),
		"the stocked shelf remains ready to record after a failed write")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "준비 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "sodam_shelf_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the shelf preserves the old route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "귀환자 물품 준비 기록", "continue highlights the supplies record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "소금과 물"),
		"resuming opens the stocked shelf without placing the supplies again")
	await _capture("sequel-sodam-shelf-resume-1.466")
	var opens_shelter_sign := game.story_next.text == "표지 세우기"
	_expect(opens_shelter_sign, "the stocked shelf leads to the shelter sign")
	if not opens_shelter_sign:
		return
	var shelf_checkpoint_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var fix_sign: Button = game.modal.get_node("FixWillowShelterSign")
	_expect(fix_sign.disabled, "the sign starts without a selected route")
	game.modal.get_node("WillowSignSluiceRoute").gui_input.emit(page_tap)
	_expect(fix_sign.disabled and _hud_has_text(game.modal, "물에 잠겨"), "the flooded steps cannot be used as the shelter route")
	_press(game.modal, "쉼터 쪽")
	_expect(not fix_sign.disabled and _hud_has_text(game.modal, "마른 돌길"), "the shelter route enables fixing the sign")
	_press(game.modal, "수문 쪽")
	_expect(fix_sign.disabled, "switching to the flooded path clears the valid selection")
	game.modal.get_node("WillowSignShelterRoute").gui_input.emit(page_tap)
	await _capture("sequel-willow-shelter-sign-route-1.467")
	fix_sign.pressed.emit()
	_expect(game.story_next.text == "설치 기록" and FileAccess.get_sha256(separate_save) == shelf_checkpoint_hash,
		"the mounted sign does not change the save before recording")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "안내 표지를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == shelf_checkpoint_hash,
		"blocked storage preserves the supplies record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "설치 기록", "retry resumes at the mounted sign")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_shelter_sign_recorded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the sign retains the earlier route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "쉼터 안내 표지 기록", "continue highlights the sign record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "화살표") and game.story_next.text == "다음 배 맞이", "the saved sign leads to the next arriving ferry")
	await _capture("sequel-willow-shelter-sign-resume-1.467")
	if game.story_next.text != "다음 배 맞이":
		return
	var sign_checkpoint_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "해솔") and _hud_has_text(game.modal, "화살표")
		and game.story_next.text == "물 건네기", "Hasol arrives by following the shelter sign")
	await _capture("sequel-willow-guest-arrival-1.468")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "소금") and FileAccess.get_sha256(separate_save) == sign_checkpoint_hash,
		"the handoff uses Sodam's supplies without committing arrival early")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "맞이 기록" and _hud_has_text(game.modal, "해솔"), "Hasol chooses how to leave a name")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "귀환자 맞이를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sign_checkpoint_hash,
		"blocked storage preserves the sign record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "맞이 기록", "storage recovery returns to the final line")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_guest_welcomed"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"welcoming the traveler preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "귀환자 맞이 기록", "continue highlights the traveler record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "해솔") and game.story_next.text == "다음 배 준비", "continue restores the arrival result and offers to prepare the next ferry")
	await _capture("sequel-willow-guest-resume-1.468")
	if game.story_next.text != "다음 배 준비":
		return
	var guest_checkpoint_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "보급품") and game.story_next.text == "짐칸에 싣기",
		"the arrival record leads directly to clearing a place on the ferry")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "한 자리") and game.story_next.text == "승선 기록"
		and FileAccess.get_sha256(separate_save) == guest_checkpoint_hash, "stowing cargo frees a seat before saving")
	await _capture("sequel-willow-ferry-seat-ready-1.469")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "승선 장부를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == guest_checkpoint_hash,
		"blocked storage preserves the guest record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "승선 기록", "storage recovery keeps the cargo stowed")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_ferry_seat_reserved"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"reserving a seat preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "다음 배 승선 기록", "continue highlights the boarding record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "다음 귀환자") and game.story_next.text == "신호 보내기", "the boarding record leads to the opposite landing signal")
	await _capture("sequel-willow-ferry-seat-resume-1.469")
	if game.story_next.text != "신호 보내기":
		return
	var ferry_seat_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var seat_bell := game.modal.get_node_or_null("WillowSeatSignalBell") as Control
	_expect(seat_bell != null and game.story_next.text == "종 울리기", "the bell and labelled action both offer the signal")
	if seat_bell == null:
		return
	var bell_touch := InputEventMouseButton.new()
	bell_touch.button_index = MOUSE_BUTTON_LEFT
	seat_bell.gui_input.emit(bell_touch)
	_expect(game.story_next.text == "응답 기록" and _hud_has_text(game.modal, "두 등불")
		and FileAccess.get_sha256(separate_save) == ferry_seat_hash, "the opposite landing replies before any write")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "등불 응답을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == ferry_seat_hash,
		"blocked storage preserves the ferry reservation")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "응답 기록", "storage recovery keeps the opposite landing answer visible")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_seat_signal_answered"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the signal reply keeps the supply route and part one intact")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "건너편 등불 응답", "continue highlights the opposite landing reply")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "수문") and game.story_next.text == "수문길로", "the saved signal leads directly into the sluice path")
	await _capture("sequel-willow-seat-signal-resume-1.470")
	if game.story_next.text != "수문길로":
		return
	var seat_signal_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var willow_path: Arena = game.arena
	var path_open := is_instance_valid(willow_path) and game.stage == "sequel_willow_sluice_path"
	_expect(path_open, "the willow path loads its own battlefield")
	if not path_open:
		return
	willow_path.set_process(false)
	_expect(willow_path.foes.size() == 5 and willow_path.heroes_by_id.has("ina")
		and willow_path.lookout_protects(willow_path.foes[1], willow_path.heroes[willow_path.focus].at)
		and not willow_path.lookout_protects(willow_path.foes[2]), "five enemies cover the route, with only the inner gunner shielded")
	await _capture("sequel-willow-sluice-path-battle-1.471")
	game.lookout_flank.pressed.emit()
	_expect(willow_path.goal_active and not willow_path.lookout_protects(willow_path.foes[1], willow_path.goal),
		"the flank button reaches behind the shield")
	for hero in willow_path.heroes:
		hero.hp = 0
	willow_path.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "수문길을 열지 못했습니다") and FileAccess.get_sha256(separate_save) == seat_signal_hash,
		"defeat preserves the signal record")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	willow_path = game.arena
	willow_path.set_process(false)
	_expect(willow_path.foes.size() == 5 and willow_path.heroes[willow_path.focus].hp > 0, "retry restores both sides")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for frame in 4500:
		if willow_path.resolved:
			break
		if frame % 15 == 0 and not willow_path.evade_lookout_water_shot():
			willow_path.seek_lookout_flank()
			for slot in 3:
				willow_path.quick_cast(slot)
		willow_path.step(1.0 / 60.0)
	_expect(willow_path.won, "normal combat actions can win the full encounter")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "수문길 개방을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == seat_signal_hash,
		"blocked victory storage preserves the signal without invalidating the win")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sluice_path_cleared"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"retry commits the cleared path and preserves the other saves")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "수문길 개방 기록", "continue highlights the cleared path")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "선착장") and not is_instance_valid(game.arena)
		and game.story_next.text == "승객 맞이", "the saved path leads to the passenger without replaying combat")
	await _capture("sequel-willow-sluice-path-resume-1.471")
	if game.story_next.text != "승객 맞이":
		return
	var open_sluice_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "미루") and _hud_has_text(game.modal, "등불") and game.story_next.text == "승선 기록"
		and FileAccess.get_sha256(separate_save) == open_sluice_hash, "Miru brings a lantern and boards before the save")
	await _capture("sequel-willow-miru-boarding-1.472")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "미루의 승선을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == open_sluice_hash,
		"blocked boarding storage preserves the cleared path")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "승선 기록" and _hud_has_text(game.modal, "미루"), "storage recovery returns to the boarded passenger")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_miru_boarded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"boarding preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "미루의 승선 기록", "continue offers Miru's record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "미루") and game.story_next.text == "고향집으로", "Miru's saved boarding leads to her family home")
	if game.story_next.text != "고향집으로":
		return
	var miru_boarding_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var miru_hook := game.modal.get_node_or_null("WillowMiruHomeHook") as Control
	_expect(miru_hook != null and game.story_next.text == "등불 걸기" and _hud_has_text(game.modal, "처마"),
		"the eave hook and labelled action offer to hang the lantern")
	if miru_hook == null:
		return
	await _capture("sequel-willow-miru-home-hook-1.473")
	miru_hook.gui_input.emit(page_tap)
	_expect(game.story_next.text == "귀향 기록" and _hud_has_text(game.modal, "불빛")
		and FileAccess.get_sha256(separate_save) == miru_boarding_hash, "hanging the lit lantern changes the scene before saving")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "미루의 귀향을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == miru_boarding_hash,
		"blocked storage preserves Miru's boarding")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "귀향 기록", "storage recovery keeps the lantern lit")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_miru_home_lit"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the homecoming preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "미루의 귀향 기록", "continue offers Miru's homecoming")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "등불") and game.story_next.text == "강 위에서 보기", "the lit home leads to the view from a boat")
	await _capture("sequel-willow-miru-home-resume-1.473")
	if game.story_next.text != "강 위에서 보기":
		return
	var lit_home_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var eave_light := game.modal.get_node_or_null("WillowNightEaveLight") as Control
	var eave_action := game.modal.get_node_or_null("WillowNightEaveButton") as Button
	_expect(eave_light != null and eave_action != null and eave_action.text == "처마등 살피기", "the eave light has both an artwork target and a button")
	if eave_light == null:
		return
	await _capture("sequel-willow-night-guide-lights-1.474")
	_press(game.modal, "쌍등 살피기")
	_expect(_hud_has_text(game.modal, "선착장 표식") and FileAccess.get_sha256(separate_save) == lit_home_hash,
		"inspecting the twin lights identifies the pier without advancing the save")
	eave_light.gui_input.emit(page_tap)
	_expect(game.story_next.text == "항로 기록" and _hud_has_text(game.modal, "처마등")
		and FileAccess.get_sha256(separate_save) == lit_home_hash, "the house light is verified before saving")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "밤 항로를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == lit_home_hash,
		"blocked storage preserves the lit home checkpoint")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "항로 기록", "storage recovery keeps the verified route visible")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_night_guide_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the night guide keeps the supply route and part one intact")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "밤 항로 기록", "continue offers the night route record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "쌍등") and game.story_next.text == "밤 배 맞이", "the recorded landmarks lead to the approaching night ferry")
	await _capture("sequel-willow-night-guide-resume-1.474")
	if game.story_next.text != "밤 배 맞이":
		return
	var night_guide_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var night_dock := game.modal.get_node_or_null("WillowNightDockAction") as Button
	var night_pier := game.modal.get_node_or_null("WillowNightDockPier") as Control
	_expect(night_dock != null and night_dock.disabled and night_pier != null, "the pier requires slowing the boat before docking")
	if night_dock == null or night_pier == null:
		return
	night_pier.gui_input.emit(page_tap)
	_expect(night_dock.disabled and _hud_has_text(game.modal, "먼저 감속") and FileAccess.get_sha256(separate_save) == night_guide_hash,
		"touching the pier early explains the order and preserves the route")
	_press(game.modal, "감속하기")
	_expect(not night_dock.disabled and _hud_has_text(game.modal, "쌍등 아래"), "slowing makes the marked pier available")
	await _capture("sequel-willow-night-dock-approach-1.475")
	night_pier.gui_input.emit(page_tap)
	_expect(game.story_next.text == "입항 기록" and FileAccess.get_sha256(separate_save) == night_guide_hash,
		"docking reveals the passenger before committing arrival")
	await _capture("sequel-willow-night-dock-arrival-1.475")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "밤 배의 입항을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == night_guide_hash,
		"blocked arrival storage preserves the navigation record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "입항 기록", "storage recovery returns to the docked ferry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_night_dock_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the ferry arrival preserves part one and the route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "밤 배 입항 기록", "continue highlights the night ferry arrival")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "쌍등") and game.story_next.text == "마을길로", "the night ferry result leads to the village path")
	if game.story_next.text != "마을길로":
		return
	var night_dock_hash := FileAccess.get_sha256(separate_save)
	var village_steps := game.modal.get_node_or_null("WillowNightVillageSteps") as Control
	_expect(village_steps != null, "the stone steps are also a route to the village")
	if village_steps == null:
		return
	village_steps.gui_input.emit(page_tap)
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "귀가 기록" and _hud_has_text(game.modal, "유담") and _hud_has_text(game.modal, "쉼터 표지")
		and FileAccess.get_sha256(separate_save) == night_dock_hash, "Yudam follows the shelter sign home before any write")
	await _capture("sequel-willow-yudam-home-arrival-1.476")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "유담의 귀가를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == night_dock_hash,
		"blocked storage preserves the night ferry arrival")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "귀가 기록", "storage recovery keeps the doorstep scene")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_yudam_home_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the walk home preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "유담의 귀가 기록", "continue offers Yudam's return")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "유담") and game.story_next.text == "장부 펼치기", "the saved return leads directly to the homecoming ledger")
	if game.story_next.text != "장부 펼치기":
		return
	var yudam_home_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "쉼터") and _hud_has_text(game.modal, "해솔") and _hud_has_text(game.modal, "유담")
		and FileAccess.get_sha256(separate_save) == yudam_home_hash, "all three entries can be read together without writing")
	await _capture("sequel-willow-homecoming-ledger-1.477")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	_press(game.modal, "장부에 남기기")
	_expect(_hud_has_text(game.modal, "귀환 장부를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == yudam_home_hash,
		"blocked storage preserves Yudam's return")
	_press(game.modal, "돌아가기")
	_expect(_hud_has_text(game.modal, "해솔") and _hud_has_text(game.modal, "유담"), "storage recovery restores the full summary")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "장부에 남기기")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_homecoming_ledger_closed"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"closing the ledger preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "돌버들 귀환 장부", "continue offers the completed ledger")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "밤 항로") and _hud_has_text(game.modal, "유담"), "continue restores the completed summary")
	var returned_mail: Button
	for child in game.modal.get_children():
		if child is Button and child.text == "반송 우편":
			returned_mail = child
			break
	_expect(returned_mail != null, "the completed ledger offers the mail brought by the night ferry")
	if returned_mail == null:
		return
	var willow_ledger_hash := FileAccess.get_sha256(separate_save)
	returned_mail.pressed.emit()
	await SceneWait.after_preparation(game)
	var shell_tag := game.modal.get_node_or_null("WillowSandLetterTag") as Control
	_expect(shell_tag != null and game.story_next.text == "표찰 확인", "the shell tag and labeled action both identify the letter")
	if shell_tag == null:
		return
	shell_tag.gui_input.emit(page_tap)
	_expect(game.story_next.text == "단서 기록" and _hud_has_text(game.modal, "은모래")
		and FileAccess.get_sha256(separate_save) == willow_ledger_hash, "the shell identifies the new village before saving")
	await _capture("sequel-willow-sand-letter-1.478")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "은모래 단서를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == willow_ledger_hash,
		"blocked storage preserves the completed ledger")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "단서 기록", "storage recovery restores the identified address")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_letter_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the letter clue preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 반송 편지", "continue highlights the letter's clue")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "은모래") and game.story_next.text == "해도 펼치기", "the recorded letter gives direct access to the chart")
	if game.story_next.text != "해도 펼치기":
		return
	var sand_letter_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var sand_channel := game.modal.get_node_or_null("WillowSandChartChannel") as Control
	_expect(sand_channel != null and _hud_has_text(game.modal, "조개 표식"), "the chart presents the letter's landmark")
	if sand_channel == null:
		return
	await _capture("sequel-willow-sand-chart-survey-1.479")
	_press(game.modal, "바위곶")
	_expect(_hud_has_text(game.modal, "암초") and FileAccess.get_sha256(separate_save) == sand_letter_hash,
		"the rocky route explains its hazard without saving")
	sand_channel.gui_input.emit(page_tap)
	_expect(game.story_next.text == "물길 기록" and _hud_has_text(game.modal, "썰물")
		and FileAccess.get_sha256(separate_save) == sand_letter_hash, "the shell marks a tidal channel before writing")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "은모래 물길을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sand_letter_hash,
		"blocked storage preserves the letter")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "물길 기록", "storage recovery resumes the selected channel")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_chart_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the chart preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 물길 기록", "continue highlights the tidal channel")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "썰물") and game.story_next.text == "모래톱으로", "the recorded channel leads to the coast")
	if game.story_next.text != "모래톱으로":
		return
	var sand_chart_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "썰물 기다리기" and not game.modal.has_node("WillowSandTideMarker"),
		"high tide covers the entrance marker")
	await _capture("sequel-willow-sand-tide-high-1.480")
	game.story_next.pressed.emit()
	var tide_marker := game.modal.get_node_or_null("WillowSandTideMarker") as Control
	_expect(tide_marker != null and game.story_next.text == "표석 확인" and FileAccess.get_sha256(separate_save) == sand_chart_hash,
		"low tide reveals the marker without advancing the save")
	if tide_marker == null:
		return
	await _capture("sequel-willow-sand-tide-low-1.480")
	tide_marker.gui_input.emit(page_tap)
	_expect(game.story_next.text == "입구 기록" and _hud_has_text(game.modal, "물길"), "matching the carved shell identifies the entrance")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "은모래 입구를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sand_chart_hash,
		"blocked storage preserves the old chart")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "입구 기록", "storage recovery restores the confirmed entrance")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_tide_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the entrance preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 입구 기록", "continue highlights the tidal entrance")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "조개 표석") and game.story_next.text == "물길로", "the low-tide result leads to the crossing")
	if game.story_next.text != "물길로":
		return
	var sand_tide_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var crossing := game.modal.get_node_or_null("WillowSandCrossingAction") as Button
	var depth_target := game.modal.get_node_or_null("WillowSandCrossingChannel") as Control
	_expect(crossing != null and crossing.disabled and depth_target != null, "the crossing requires measuring the depth")
	if crossing == null or depth_target == null:
		return
	depth_target.gui_input.emit(page_tap)
	_expect(not crossing.disabled and _hud_has_text(game.modal, "작은 배")
		and FileAccess.get_sha256(separate_save) == sand_tide_hash, "checking the channel unlocks the crossing before saving")
	crossing.pressed.emit()
	_expect(game.story_next.text == "통과 기록" and _hud_has_text(game.modal, "안쪽"), "the ferry reaches the inner inlet")
	await _capture("sequel-willow-sand-crossing-1.481")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "모래톱 통과를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sand_tide_hash,
		"blocked storage preserves the recorded entrance")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "통과 기록", "storage recovery restores the completed crossing")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_crossing_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"crossing the sandbar preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 모래톱 통과 기록", "continue highlights the crossing record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "은모래") and game.story_next.text == "선착장으로", "the saved crossing offers direct landing")
	if game.story_next.text != "선착장으로":
		return
	var sand_crossing_hash := FileAccess.get_sha256(separate_save)
	var sand_pier := game.modal.get_node_or_null("WillowSandLandingPier") as Control
	_expect(sand_pier != null, "the wooden pier offers a direct artwork action")
	if sand_pier == null:
		return
	sand_pier.gui_input.emit(page_tap)
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "도착 기록" and _hud_has_text(game.modal, "나경") and _hud_has_text(game.modal, "표지")
		and FileAccess.get_sha256(separate_save) == sand_crossing_hash, "the postkeeper explains the missing route sign before saving")
	await _capture("sequel-willow-sand-landing-1.482")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "은모래 도착을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sand_crossing_hash,
		"blocked storage preserves the crossing record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "도착 기록", "storage recovery returns to Nagyeong on the dock")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_landing_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"logging the landing preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 도착 기록", "continue offers the landing record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "우편함") and game.story_next.text == "우편함으로", "the recorded landing opens Nagyeong's mailbox")
	if game.story_next.text != "우편함으로":
		return
	var sand_landing_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var sand_request := game.modal.get_node_or_null("WillowSandMailboxRequest") as Control
	_expect(sand_request != null and _hud_has_text(game.modal, "어느 편지"), "the mailbox offers distinct bundles")
	if sand_request == null:
		return
	await _capture("sequel-willow-sand-mailbox-1.483")
	_press(game.modal, "안부 편지")
	_expect(_hud_has_text(game.modal, "가족") and FileAccess.get_sha256(separate_save) == sand_landing_hash,
		"checking the family mail explains the bundle without advancing")
	sand_request.gui_input.emit(page_tap)
	_expect(game.story_next.text == "발송 준비 기록" and _hud_has_text(game.modal, "복구 요청")
		and FileAccess.get_sha256(separate_save) == sand_landing_hash, "the community request is ready before saving")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "발송 준비를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sand_landing_hash,
		"blocked storage preserves the previous landing")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "발송 준비 기록", "storage recovery returns to the restoration request")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_mailbox_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the prepared mail preserves the initial route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 발송 준비 기록", "continue offers the prepared mail")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "복구 요청") and game.story_next.text == "잔물섬으로", "the prepared request leads to Rill Island")
	if game.story_next.text != "잔물섬으로":
		return
	var sand_mailbox_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "요청서 건네기" and _hud_has_text(game.modal, "다혜"), "Dahae is ready to receive the request")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "전달 기록" and _hud_has_text(game.modal, "부표")
		and FileAccess.get_sha256(separate_save) == sand_mailbox_hash, "handing over the shell-tagged mail reveals the buoy plan before saving")
	await _capture("sequel-willow-sand-dispatch-1.484")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "복구 요청 전달을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sand_mailbox_hash,
		"blocked storage preserves the prepared mail")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "전달 기록", "storage recovery keeps the request in Dahae's hands")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_dispatch_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"delivering the request preserves the old route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 복구 요청 전달", "continue highlights the delivered request")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "부표") and game.story_next.text == "부표 준비", "Dahae's commitment opens buoy preparation")
	if game.story_next.text != "부표 준비":
		return
	var sand_dispatch_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var buoy_record := game.modal.get_node_or_null("WillowSandBuoyRecord") as Button
	var buoy_rope := game.modal.get_node_or_null("WillowSandBuoyRope") as Control
	_expect(buoy_record != null and buoy_record.disabled and buoy_rope != null, "buoy preparation starts with both checks pending")
	if buoy_record == null or buoy_rope == null:
		return
	buoy_rope.gui_input.emit(page_tap)
	buoy_rope.gui_input.emit(page_tap)
	_expect(buoy_record.disabled and _hud_has_text(game.modal, "1 / 2"), "checking the same rope twice counts once")
	_press(game.modal, "표찰 확인")
	_expect(not buoy_record.disabled and _hud_has_text(game.modal, "2 / 2")
		and FileAccess.get_sha256(separate_save) == sand_dispatch_hash, "the second check opens recording without writing")
	await _capture("sequel-willow-sand-buoy-ready-1.485")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	buoy_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "부표 준비를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == sand_dispatch_hash,
		"blocked storage preserves the delivered request")
	_press(game.modal, "돌아가기")
	buoy_record = game.modal.get_node_or_null("WillowSandBuoyRecord") as Button
	_expect(buoy_record != null and not buoy_record.disabled and _hud_has_text(game.modal, "2 / 2"), "storage recovery keeps both checks")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "출항 준비 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_buoy_prepared"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the buoy preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 부표 준비 기록", "continue highlights the prepared buoy")
	_expect(not game.hud.has_node("WillowPracticeShortcut"), "the bridge does not offer practice before the first victory")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "닻줄") and game.story_next.text == "부표선 호위", "the prepared buoy leads to the escort")
	if game.story_next.text != "부표선 호위":
		return
	var prepared_buoy_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var buoy_battle: Arena = game.arena
	var buoy_battle_open := is_instance_valid(buoy_battle) and game.stage == "sequel_willow_sand_buoy_escort" and buoy_battle.escort != null
	_expect(buoy_battle_open, "the prepared buoy opens the new moving boat encounter")
	if not buoy_battle_open:
		return
	buoy_battle.set_process(false)
	_expect(buoy_battle.wagon_name() == "부표선" and buoy_battle.foes.size() == 3 and game.escort_button.text == "호위 시작",
		"the boat and first group wait for the escort order")
	var buoy_help := game.hud.get_node_or_null("BattleHelpShortcut") as Button
	_expect(buoy_help != null, "the buoy escort offers direct tactical help")
	if buoy_help != null:
		buoy_help.pressed.emit()
		var buoy_guide := game.modal.get_node("BattleHelp")
		_expect((buoy_guide.get_node("Tactics") as Label).text.contains("호위 시작"), "the escort guide names the launch control")
		_press(buoy_guide, "전투로")
		_expect(not is_instance_valid(game.modal) and buoy_help.has_focus(), "closing the direct guide restores battle focus")
	await _capture("sequel-willow-sand-buoy-escort-1.486")
	game.escort_button.pressed.emit()
	_expect(buoy_battle.outer_escort_started and buoy_battle.escort_follow, "the common escort control starts the boat")
	for hero in buoy_battle.heroes:
		hero.at.x += 400.0
	buoy_battle.escort_follow = false
	buoy_battle._step_escort(0.0)
	game._refresh_battle()
	_expect(game.escort_motion.text == "정지 · 동료가 멀리 있음" and game.escort_button.text == "배 곁으로"
		and game.objective.text.contains("‘배 곁으로’를 누르세요"), "the unattended boat names its stop reason and the matching action")
	await _capture("sequel-willow-buoy-guard-1.518")
	game.escort_button.pressed.emit()
	game._refresh_battle()
	_expect(buoy_battle.escort_follow and game.objective.text == "동료가 배 곁으로 이동 중입니다.",
		"after the follow command the boat cue confirms the ally is approaching")
	var buoy_blocker := buoy_battle.foes[0]
	var buoy_blocker_start := buoy_blocker.at
	buoy_blocker.at = buoy_battle.escort.at + Vector2(36, 0)
	buoy_battle._step_escort(0.0)
	game._refresh_battle()
	_expect(game.escort_motion.text == "정지 · 적이 길을 막음" and game.objective.text.contains("! 표시"),
		"an enemy blocking the boat takes priority over the distant ally cue")
	buoy_blocker.at = buoy_blocker_start
	for hero in buoy_battle.heroes:
		hero.at.x -= 400.0
	buoy_battle.escort.hp = 0
	buoy_battle.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "부표선이 멈췄습니다") and FileAccess.get_sha256(separate_save) == prepared_buoy_hash,
		"losing the boat keeps the preparation checkpoint")
	_expect(game.modal.has_node("BattleHelpButton"), "the buoy escort defeat offers battle help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	buoy_battle = game.arena
	buoy_battle.set_process(false)
	_expect(buoy_battle.escort.hp == Arena.EscortWagon.MAX_HP and not buoy_battle.outer_escort_started, "the retry restores the boat")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	buoy_battle.follow_wagon()
	var buoy_reinforcements := false
	for frame in 4800:
		if buoy_battle.resolved:
			break
		if frame % 15 == 0:
			for slot in 3:
				buoy_battle.quick_cast(slot)
			if not buoy_battle.escort_follow:
				buoy_battle.follow_wagon()
		buoy_battle.step(1.0 / 60.0)
		if not buoy_reinforcements and buoy_battle.wave == 2 and buoy_battle.foes.size() == 3:
			buoy_reinforcements = true
			await _capture("sequel-willow-sand-buoy-escort-wave-2-1.486")
	_expect(buoy_reinforcements and buoy_battle.won and buoy_battle.escort.hp > 0, "normal skills and escort movement win both legs")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "부표선 도착을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == prepared_buoy_hash,
		"blocked victory storage preserves the preparation")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_buoy_escorted"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"retry saves the delivery while preserving the old route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 부표선 도착 기록", "continue offers the delivered boat")
	var first_practice_shortcut := game.hud.get_node_or_null("WillowPracticeShortcut") as Button
	_expect(first_practice_shortcut != null, "saving the first battle unlocks practice immediately")
	if first_practice_shortcut != null:
		first_practice_shortcut.pressed.emit()
		_expect(game.modal.has_node("sequel_willow_sand_buoy_escort") and not game.modal.has_node("sequel_willow_sand_west_quay")
			and not game.modal.has_node("sequel_willow_sand_crew_rescue"), "only the cleared escort is listed")
		game._start_willow_practice("sequel_willow_sand_crew_rescue")
		_expect(game.modal.name == "WillowPracticeMenu" and not is_instance_valid(game.arena), "an uncleared battle cannot be started from practice")
		await _capture("sequel-willow-practice-first-unlock-1.511")
		_press(game.modal, "다리로")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "조개 표석") and not is_instance_valid(game.arena)
		and game.story_next.text == "부표 설치", "the delivery offers placement without replaying combat")
	if game.story_next.text != "부표 설치":
		return
	var buoy_escort_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var buoy_place := game.modal.get_node_or_null("WillowSandPlaceBuoy") as Button
	var sheltered_water := game.modal.get_node_or_null("WillowSandShelteredWater") as Control
	_expect(buoy_place != null and buoy_place.disabled and sheltered_water != null, "placement requires surveying a suitable site")
	if buoy_place == null or sheltered_water == null:
		return
	sheltered_water.gui_input.emit(page_tap)
	_expect(not buoy_place.disabled, "touching the sheltered water enables placement")
	_press(game.modal, "바깥 물살")
	_expect(buoy_place.disabled and _hud_has_text(game.modal, "물살이 세서"), "selecting the exposed current cancels placement")
	sheltered_water.gui_input.emit(page_tap)
	await _capture("sequel-willow-sand-marker-site-1.487")
	buoy_place.pressed.emit()
	_expect(game.story_next.text == "설치 기록" and FileAccess.get_sha256(separate_save) == buoy_escort_hash,
		"the installed buoy is shown before storage")
	await _capture("sequel-willow-sand-marker-installed-1.487")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "부표 설치를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == buoy_escort_hash,
		"blocked storage preserves the delivery")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "설치 기록", "storage recovery returns to the installed buoy")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_buoy_installed"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"installing the buoy preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 부표 설치 기록", "continue offers the installed buoy")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "부표") and game.story_next.text == "첫 우편배 맞이", "the saved marker leads to the first mail ferry")
	if game.story_next.text != "첫 우편배 맞이":
		return
	var installed_buoy_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var floating_marker := game.modal.get_node_or_null("WillowSandMailFerryBuoy") as Control
	_expect(floating_marker != null and _hud_has_text(game.modal, "밀물"), "the ferry approaches at high tide")
	if floating_marker == null:
		return
	await _capture("sequel-willow-sand-mail-ferry-high-1.488")
	_press(game.modal, "옛 표석")
	_expect(_hud_has_text(game.modal, "잠겨") and FileAccess.get_sha256(separate_save) == installed_buoy_hash,
		"the submerged stone cannot guide the ferry")
	floating_marker.gui_input.emit(page_tap)
	_expect(game.story_next.text == "첫 입항 기록" and _hud_has_text(game.modal, "나경")
		and FileAccess.get_sha256(separate_save) == installed_buoy_hash, "the buoy guides the ferry to Nagyeong before saving")
	await _capture("sequel-willow-sand-mail-ferry-dock-1.488")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "우편배 입항을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == installed_buoy_hash,
		"blocked storage preserves the installed buoy")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "첫 입항 기록", "storage recovery restores the ferry's arrival")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_mail_ferry_arrived"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the ferry preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 첫 우편배 기록", "continue offers the ferry's arrival record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "우편배") and game.story_next.text == "편지 싣기", "continue opens the saved first arrival")
	if game.story_next.text != "편지 싣기":
		return
	var arrived_ferry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var family_mail := game.modal.get_node_or_null("WillowSandFamilyMailLetters") as Control
	_expect(family_mail != null, "the ferry leads back to the waiting letters")
	if family_mail == null:
		return
	await _capture("sequel-willow-sand-family-mail-choice-1.489")
	_press(game.modal, "복구 요청")
	_expect(_hud_has_text(game.modal, "이미 다혜에게") and FileAccess.get_sha256(separate_save) == arrived_ferry_hash,
		"the already delivered request does not overwrite the arrival record")
	_press(game.modal, "안부 편지")
	_expect(game.story_next.text == "적재 기록" and FileAccess.get_sha256(separate_save) == arrived_ferry_hash,
		"the accessible button loads the family mail before saving")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	family_mail = game.modal.get_node("WillowSandFamilyMailLetters") as Control
	family_mail.gui_input.emit(page_tap)
	_expect(game.story_next.text == "적재 기록" and _hud_has_text(game.modal, "모두 배에 올랐어요"),
		"tapping the letters shows the loaded mail")
	await _capture("sequel-willow-sand-family-mail-loaded-1.489")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "편지 적재를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == arrived_ferry_hash,
		"blocked storage preserves the first arrival")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "적재 기록", "storage recovery restores the loaded mail scene")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_family_mail_loaded"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the loaded mail preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 안부 편지 기록", "continue offers the saved family mail record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "출항") and game.story_next.text == "출항 준비", "continue opens the saved loaded mail")
	if game.story_next.text != "출항 준비":
		return
	var loaded_mail_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "출항 신호" and _hud_has_text(game.modal, "물길을 비웠어요"),
		"the player can signal the loaded ferry from the dock")
	if game.story_next.text != "출항 신호":
		return
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "출항 기록" and _hud_has_text(game.modal, "부표를 지났어요")
		and FileAccess.get_sha256(separate_save) == loaded_mail_hash, "the signal sends the ferry past the buoy before recording")
	await _capture("sequel-willow-sand-mail-departure-1.490")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "출항을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == loaded_mail_hash,
		"blocked storage preserves the loaded mail")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "출항 기록", "storage recovery restores the outgoing ferry")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_mail_ferry_departed"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording departure preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 우편배 출항 기록", "continue offers the departure record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "답장") and game.story_next.text == "며칠 뒤", "continue opens the saved departure")
	if game.story_next.text != "며칠 뒤":
		return
	var departed_ferry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var reply := game.modal.get_node_or_null("WillowSandReturnEnvelope") as Control
	_expect(reply != null and game.story_next.text == "답장 읽기" and _hud_has_text(game.modal, "같은 꽃"),
		"the returning ferry has a reply with a familiar seal")
	if reply == null:
		return
	await _capture("sequel-willow-sand-mail-reply-arrival-1.491")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "답장 기록" and FileAccess.get_sha256(separate_save) == departed_ferry_hash,
		"the button reads the reply before saving")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	reply = game.modal.get_node("WillowSandReturnEnvelope") as Control
	reply.gui_input.emit(page_tap)
	_expect(game.story_next.text == "답장 기록" and _hud_has_text(game.modal, "다음 배로"),
		"tapping the envelope reads the son's reply")
	await _capture("sequel-willow-sand-mail-reply-read-1.491")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == departed_ferry_hash,
		"blocked storage preserves the ferry departure")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "답장 기록", "storage recovery restores the open reply")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_mail_reply_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the reply preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 첫 답장 기록", "continue offers the saved reply")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "어머니께") and game.story_next.text == "답장 전하기", "continue opens the saved reply")
	if game.story_next.text != "답장 전하기":
		return
	var reply_logged_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var handoff := game.modal.get_node_or_null("WillowSandReplyHandoffEnvelope") as Control
	_expect(game.story_next.text == "답장 건네기" and handoff != null and _hud_has_text(game.modal, "돌담"),
		"the saved reply leads to the mother by her stone wall")
	if handoff == null:
		return
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "전달 기록" and FileAccess.get_sha256(separate_save) == reply_logged_hash,
		"the handoff button delivers the reply before recording")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	handoff = game.modal.get_node("WillowSandReplyHandoffEnvelope") as Control
	handoff.gui_input.emit(page_tap)
	_expect(game.story_next.text == "전달 기록" and _hud_has_text(game.modal, "따뜻한 밥"),
		"the envelope starts the mother's response")
	await _capture("sequel-willow-sand-reply-handoff-1.492")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "답장 전달을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == reply_logged_hash,
		"blocked storage preserves the reply record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "전달 기록", "storage recovery restores the mother's response")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_reply_delivered"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the handoff preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 답장 전달 기록", "continue offers the saved handoff")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "다음 배") and game.story_next.text == "마중 가기", "continue opens the saved handoff")
	if game.story_next.text != "마중 가기":
		return
	var delivered_reply_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "재회 기록" and _hud_has_text(game.modal, "집에 왔어요")
		and FileAccess.get_sha256(separate_save) == delivered_reply_hash, "the handoff leads to the reunion before saving")
	if game.story_next.text != "재회 기록":
		return
	await _capture("sequel-willow-sand-family-reunion-1.493")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "재회를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == delivered_reply_hash,
		"blocked storage preserves the reply delivery")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "재회 기록", "storage recovery restores the reunion")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_family_reunited"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the reunion preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 가족 재회 기록", "continue offers the saved reunion")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "밥 식겠다") and game.story_next.text == "서쪽 나루", "the saved reunion leads directly to the west quay")
	if game.story_next.text != "서쪽 나루":
		return
	var west_quay_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var west_quay_battle := game.arena
	var west_quay_open := is_instance_valid(west_quay_battle) and game.stage == "sequel_willow_sand_west_quay"
	_expect(west_quay_open, "the west quay loads as a battle")
	if not west_quay_open:
		return
	west_quay_battle.set_process(false)
	_expect(west_quay_battle.foes.size() == 5 and west_quay_battle.foes[4].info.id == "canal_archer" and west_quay_battle.heroes_by_id.has("ina")
		and west_quay_battle.lookout_protects(west_quay_battle.foes[1], west_quay_battle.heroes[west_quay_battle.focus].at) and not west_quay_battle.lookout_protects(west_quay_battle.foes[2]),
		"the quay fields five foes including a protected gunner and a separate archer")
	var west_quay_help := game.hud.get_node_or_null("BattleHelpShortcut") as Button
	_expect(west_quay_help != null, "the quay offers tactical help")
	if west_quay_help != null:
		west_quay_help.pressed.emit()
		var west_quay_guide := game.modal.get_node("BattleHelp")
		_expect((west_quay_guide.get_node("Tactics") as Label).text.contains("방패 뒤로"), "the quay guide explains flanking")
		_press(west_quay_guide, "전투로")
	await _capture("sequel-willow-sand-west-quay-1.494")
	_expect(game.lookout_flank.visible and game.objective.text.contains("‘방패 뒤로’를 누르세요"),
		"the west quay cue names the available flanking action")
	var quay_gunner := west_quay_battle.foes[1]
	quay_gunner.warning = 1.4
	quay_gunner.warning_at = west_quay_battle.heroes[west_quay_battle.focus].at
	quay_gunner.warning_radius = 72.0
	game._refresh_battle()
	_expect(game.lookout_evade.visible and not game.lookout_flank.visible and game.objective.text.contains("‘수압탄 피하기’를 누르세요"),
		"an incoming water shot replaces the flank cue with the matching evade action")
	await _capture("sequel-willow-quay-water-shot-1.519")
	quay_gunner.warning = 0.0
	west_quay_battle.foes[0].frozen = 1.0
	game._refresh_battle()
	_expect(game.objective.text.contains("안쪽 사수가 노출됐습니다"), "a frozen guard opens a window to attack the inner gunner")
	west_quay_battle.foes[0].frozen = 0.0
	game._refresh_battle()
	game.lookout_flank.pressed.emit()
	_expect(west_quay_battle.goal_active and not west_quay_battle.lookout_protects(west_quay_battle.foes[1], west_quay_battle.goal), "the flank shortcut bypasses the shield")
	for hero in west_quay_battle.heroes:
		hero.hp = 0
	west_quay_battle.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "서쪽 나루를 되찾지 못했습니다") and FileAccess.get_sha256(separate_save) == west_quay_entry_hash,
		"defeat keeps the reunion save")
	_expect(game.modal.has_node("BattleHelpButton"), "the west quay defeat offers battle help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	west_quay_battle = game.arena
	west_quay_battle.set_process(false)
	_expect(west_quay_battle.foes.size() == 5 and west_quay_battle.heroes[west_quay_battle.focus].hp > 0, "retry restores both sides of the battle")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for frame in 4500:
		if west_quay_battle.resolved:
			break
		if frame % 15 == 0 and not west_quay_battle.evade_lookout_water_shot():
			west_quay_battle.seek_lookout_flank()
			for slot in 3:
				west_quay_battle.quick_cast(slot)
		west_quay_battle.step(1.0 / 60.0)
	_expect(west_quay_battle.won, "normal skills and movement win the quay battle")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "나루 탈환을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == west_quay_entry_hash,
		"blocked storage keeps the reunion and allows victory to be saved again")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_west_quay_cleared"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"retry saves the captured quay and preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 서쪽 나루 기록", "continue offers the quay result")
	var quay_practice_shortcut := game.hud.get_node_or_null("WillowPracticeShortcut") as Button
	if quay_practice_shortcut != null:
		quay_practice_shortcut.pressed.emit()
		_expect(game.modal.has_node("sequel_willow_sand_buoy_escort") and game.modal.has_node("sequel_willow_sand_west_quay")
			and not game.modal.has_node("sequel_willow_sand_crew_rescue"), "clearing the quay unlocks the second practice battle")
		_press(game.modal, "다리로")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "서쪽 나루를 되찾았어요") and game.story_next.text == "입항 신호",
		"continue opens the result without restarting the battle")
	if game.story_next.text != "입항 신호":
		return
	var west_quay_cleared_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var west_quay_lantern := game.modal.get_node_or_null("WestQuaySignalLantern") as Control
	_expect(west_quay_lantern != null and game.story_next.text == "등불 켜기" and _hud_has_text(game.modal, "바깥 물길"),
		"the cleared quay leads to the dark signal lantern")
	if west_quay_lantern == null:
		return
	await _capture("sequel-willow-sand-west-quay-signal-dark-1.495")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "신호 기록" and FileAccess.get_sha256(separate_save) == west_quay_cleared_hash,
		"the signal button lights the lantern before saving")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	west_quay_lantern = game.modal.get_node("WestQuaySignalLantern") as Control
	west_quay_lantern.gui_input.emit(page_tap)
	_expect(game.story_next.text == "신호 기록" and _hud_has_text(game.modal, "두 배가"),
		"tapping the lantern guides both boats toward the quay")
	await _capture("sequel-willow-sand-west-quay-signal-lit-1.495")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "입항 신호를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == west_quay_cleared_hash,
		"blocked storage preserves the quay victory")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "신호 기록", "storage recovery restores the lit lantern")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_west_quay_signal_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the signal preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 입항 신호 기록", "continue offers the saved signal")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "안쪽 부두") and game.story_next.text == "첫 배 맞이", "continue opens the saved signal")
	if game.story_next.text != "첫 배 맞이":
		return
	var quay_signal_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var origin_plaque := game.modal.get_node_or_null("WestQuayOriginPlaque") as Control
	_expect(origin_plaque != null and game.story_next.text == "표찰 보기" and _hud_has_text(game.modal, "안쪽 부두"),
		"the first boat docks and offers its origin plaque")
	if origin_plaque == null:
		return
	await _capture("sequel-willow-sand-inner-berth-1.496")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "접안 기록" and FileAccess.get_sha256(separate_save) == quay_signal_hash,
		"the plaque button reveals the route before saving")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	origin_plaque = game.modal.get_node("WestQuayOriginPlaque") as Control
	origin_plaque.gui_input.emit(page_tap)
	_expect(game.story_next.text == "접안 기록" and _hud_has_text(game.modal, "등불문") and _hud_has_text(game.modal, "불이 꺼져"),
		"the plaque leads to the ferryman's report about the dark lamp")
	await _capture("sequel-willow-sand-inner-berth-report-1.496")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "접안을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == quay_signal_hash,
		"blocked storage preserves the quay signal")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "접안 기록", "storage recovery restores the ferryman's report")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_inner_berth_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the berth preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 안쪽 부두 기록", "continue offers the saved berth")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "북쪽 항로") and game.story_next.text == "등불문 조사", "continue opens the saved berth")
	if game.story_next.text != "등불문 조사":
		return
	var inner_berth_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var dark_gate_lantern := game.modal.get_node_or_null("WillowDarkGateLantern") as Control
	_expect(dark_gate_lantern != null and _hud_has_text(game.modal, "꺼진 쪽을 살펴보세요"),
		"the berth leads to an inspection of the paired lamps")
	if dark_gate_lantern == null:
		return
	await _capture("sequel-willow-sand-dark-gate-search-1.497")
	_press(game.modal, "켜진 등불")
	_expect(_hud_has_text(game.modal, "평소처럼 타고") and FileAccess.get_sha256(separate_save) == inner_berth_entry_hash,
		"the lit lamp gives a clue without writing progress")
	_press(game.modal, "꺼진 등불")
	_expect(game.story_next.text == "흔적 기록" and FileAccess.get_sha256(separate_save) == inner_berth_entry_hash,
		"the dark lamp button reveals the rope before recording")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	dark_gate_lantern = game.modal.get_node("WillowDarkGateLantern") as Control
	dark_gate_lantern.gui_input.emit(page_tap)
	_expect(game.story_next.text == "흔적 기록" and _hud_has_text(game.modal, "닻줄"),
		"tapping the dark lamp over the ledge reveals the frayed rope")
	await _capture("sequel-willow-sand-dark-gate-trace-1.497")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "흔적을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == inner_berth_entry_hash,
		"blocked storage preserves the berth save")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "흔적 기록", "storage recovery restores the rope discovery")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_dark_gate_trace_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the trace preserves the earlier route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 등불문 조사 기록", "continue offers the dark gate trace")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "돌턱") and game.story_next.text == "배 수색", "the saved trace leads to the search")
	if game.story_next.text != "배 수색":
		return
	var dark_gate_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var rescue_inlet := game.modal.get_node_or_null("WillowMissingBoatInlet") as Control
	_expect(rescue_inlet != null and _hud_has_text(game.modal, "나뭇조각"), "the search opens at the fork with a current clue")
	if rescue_inlet == null:
		return
	await _capture("sequel-willow-sand-missing-boat-fork-1.498")
	_press(game.modal, "바깥 암초")
	_expect(_hud_has_text(game.modal, "파도만 부딪혀") and FileAccess.get_sha256(separate_save) == dark_gate_entry_hash,
		"the breakers give feedback without changing progress")
	_press(game.modal, "안쪽 물길")
	_expect(game.story_next.text == "발견 기록" and FileAccess.get_sha256(separate_save) == dark_gate_entry_hash,
		"the inlet button finds the stranded boat before saving")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	rescue_inlet = game.modal.get_node("WillowMissingBoatInlet") as Control
	rescue_inlet.gui_input.emit(page_tap)
	_expect(game.story_next.text == "발견 기록" and _hud_has_text(game.modal, "선원 두 사람"),
		"tapping the inlet finds the boat and two crew")
	await _capture("sequel-willow-sand-missing-boat-found-1.498")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "배의 위치를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == dark_gate_entry_hash,
		"blocked storage keeps the dark gate clue")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "발견 기록", "storage recovery restores the discovery")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_missing_boat_found"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the boat discovery preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 좌초선 발견 기록", "continue offers the boat discovery")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "바위턱") and game.story_next.text == "선원 구조", "the saved boat discovery leads to the rescue")
	if game.story_next.text != "선원 구조":
		return
	var crew_rescue_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var crew_defense := game.arena
	var crew_rescue_open := is_instance_valid(crew_defense) and crew_defense.is_crew_rescue
	_expect(crew_rescue_open, "the found boat opens the rock shelf rescue battle")
	if not crew_rescue_open:
		return
	crew_defense.set_process(false)
	game._pause()
	_expect(_hud_has_text(game.modal, "2편 이어하기 · 북쪽 좌초선 발견 기록"), "the sequel battle pause identifies its saved story point")
	var rescue_pause := game.modal
	var rescue_help := rescue_pause.get_node_or_null("BattleHelpButton") as Button
	_expect(rescue_help != null, "rescue help is available from pause")
	if rescue_help != null:
		rescue_help.pressed.emit()
		var rescue_guide := game.modal.get_node("BattleHelp")
		_expect((rescue_guide.get_node("Tactics") as Label).text.contains("등불 위협 지정"), "the rescue guide names the lantern targeting control")
		await _capture("sequel-willow-practice-battle-guide-1.515")
		_press(rescue_guide, "뒤로")
		_expect(game.modal == rescue_pause and rescue_help.has_focus() and not crew_defense.resolved,
			"the guide returns to the same pause and restores focus")
	await _capture("sequel-pause-checkpoint-1.514")
	_press(game.modal, "타이틀로")
	_expect(_hud_has_text(game.modal, "‘2편 이어하기’에서 북쪽 좌초선 발견 기록"), "the exit confirmation identifies the sequel continue button")
	_press(game.modal, "돌아가기")
	_press(game.modal, "계속하기")
	game._refresh_battle()
	var crew_threat := crew_defense.dawn_post_lamp_threat()
	var crew_target_button := game.hud.get_node("DawnLampTarget") as Button
	_expect(crew_defense.foes.size() == 3 and crew_target_button.visible and crew_threat != null
		and crew_defense.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH and crew_defense.heroes_by_id.has("ina"),
		"the rescue opens with three foes, a full lamp and a threat shortcut")
	await _capture("sequel-willow-sand-crew-rescue-battle-1.499")
	_expect(game.objective.text.contains("‘등불 위협 지정’을 눌러"), "the rescue objective names the available threat shortcut")
	await _capture("sequel-willow-crew-objective-1.517")
	crew_target_button.button_down.emit()
	crew_target_button.pressed.emit()
	_expect(crew_defense.order_target == crew_threat, "the shortcut selects the creature threatening the rescue lantern")
	game._refresh_battle()
	_expect(game.objective.text.contains("이나의 ‘썰물 매듭’"), "the rescue objective names the skill that interrupts the selected cricket")
	var cricket_hp := crew_threat.hp
	crew_threat.hp = 0
	game._refresh_battle()
	_expect(not crew_target_button.visible and game.objective.text.contains("남은 적을 물리치세요"),
		"the rescue objective stops mentioning the shortcut once no crickets remain")
	crew_threat.hp = cricket_hp
	crew_defense.sequel_lamp_hits = 0
	crew_defense.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "구조 등불이 꺼졌습니다") and FileAccess.get_sha256(separate_save) == crew_rescue_entry_hash,
		"losing the lamp keeps the boat discovery")
	await _capture("sequel-willow-defeat-help-1.516")
	var rescue_defeat := game.modal
	var defeat_help := rescue_defeat.get_node_or_null("BattleHelpButton") as Button
	_expect(defeat_help != null, "the rescue defeat offers battle help")
	if defeat_help != null:
		defeat_help.pressed.emit()
		var defeat_guide := game.modal.get_node("BattleHelp")
		_expect((defeat_guide.get_node("Tactics") as Label).text.contains("등불 위협 지정"), "the defeat guide explains how to target the lantern threat")
		_press(defeat_guide, "뒤로")
		_expect(game.modal == rescue_defeat and defeat_help.has_focus() and crew_defense.resolved
			and FileAccess.get_sha256(separate_save) == crew_rescue_entry_hash,
			"closing the guide returns to the same resolved battle and keeps the story save")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	crew_defense = game.arena
	crew_defense.set_process(false)
	_expect(crew_defense.wave == 1 and crew_defense.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH,
		"retry restores the first wave and all marks of the lantern")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	var crew_second_wave := false
	for frame in 4200:
		if crew_defense.resolved:
			break
		if frame % 12 == 0:
			crew_threat = crew_defense.dawn_post_lamp_threat()
			if crew_threat != null and crew_defense.order_target != crew_threat:
				crew_defense.order_attack(crew_threat)
			for slot in 3:
				crew_defense.quick_cast(slot)
		crew_defense.step(1.0 / 60.0)
		crew_second_wave = crew_second_wave or (crew_defense.wave == 2 and crew_defense.foes.size() == 4)
	_expect(crew_second_wave and crew_defense.won and crew_defense.sequel_lamp_hits > 0,
		"normal targeting and skills overcome both rescue waves")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "구조 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == crew_rescue_entry_hash,
		"blocked victory storage leaves the discovery and allows saving again")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_crew_rescued"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"retry saves the rescued crew and preserves the previous route and part one")
	await _capture("sequel-willow-sand-crew-rescue-safe-1.499")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 선원 구조 기록", "continue offers the rescued crew")
	var rescue_practice_shortcut := game.hud.get_node_or_null("WillowPracticeShortcut") as Button
	if rescue_practice_shortcut != null:
		rescue_practice_shortcut.pressed.emit()
		_expect(game.modal.has_node("sequel_willow_sand_crew_rescue"), "the rescue becomes available after its first victory")
		_press(game.modal, "다리로")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "두 선원 모두 구조선") and game.story_next.text == "은모래 귀환",
		"continue opens the rescue result without restarting the defense")
	if game.story_next.text != "은모래 귀환":
		return
	var crew_rescued_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var crew_handoff_ledger := game.modal.get_node_or_null("WillowCrewHandoffLedger") as Control
	_expect(crew_handoff_ledger != null and game.story_next.text == "인계 확인" and _hud_has_text(game.modal, "두 분"),
		"the rescued crew return to Nagyeong in the inner harbor")
	if crew_handoff_ledger == null:
		return
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "인계 기록" and FileAccess.get_sha256(separate_save) == crew_rescued_hash,
		"the handoff button confirms the crew before storing the record")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	crew_handoff_ledger = game.modal.get_node("WillowCrewHandoffLedger") as Control
	crew_handoff_ledger.gui_input.emit(page_tap)
	_expect(game.story_next.text == "인계 기록" and _hud_has_text(game.modal, "예비 유리"),
		"the ledger reveals what the stranded ship carried")
	await _capture("sequel-willow-sand-crew-handoff-1.500")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "인계를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == crew_rescued_hash,
		"blocked storage preserves the rescue")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "인계 기록", "storage recovery restores the handoff")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_crew_handoff_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the handoff preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 선원 인계 기록", "continue offers the saved handoff")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "썰물") and game.story_next.text == "짐칸 수색", "continue opens the saved crew handoff")
	if game.story_next.text != "짐칸 수색":
		return
	var crew_handoff_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var cargo_glass := game.modal.get_node_or_null("WillowCargoGlass") as Control
	var cargo_record := game.modal.get_node_or_null("WillowCargoRecord") as Button
	_expect(cargo_glass != null and cargo_record != null and cargo_record.disabled and _hud_has_text(game.modal, "0 / 2"),
		"the cargo search shows both required objects")
	if cargo_glass == null or cargo_record == null:
		return
	await _capture("sequel-willow-sand-repair-cargo-search-1.501")
	_press(game.modal, "등기름")
	_press(game.modal, "등기름 확인됨")
	cargo_record.pressed.emit()
	_expect(cargo_record.disabled and _hud_has_text(game.modal, "1 / 2") and FileAccess.get_sha256(separate_save) == crew_handoff_entry_hash,
		"repeated taps and an early save cannot replace the missing glass")
	cargo_glass.gui_input.emit(page_tap)
	_expect(not cargo_record.disabled and _hud_has_text(game.modal, "2 / 2"), "the glass in the illustration completes the two-item check")
	await _capture("sequel-willow-sand-repair-cargo-checked-1.501")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	cargo_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "수리 물자를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == crew_handoff_entry_hash,
		"blocked storage preserves the crew handoff")
	_press(game.modal, "돌아가기")
	cargo_record = game.modal.get_node("WillowCargoRecord") as Button
	_expect(not cargo_record.disabled and _hud_has_text(game.modal, "2 / 2"), "storage recovery keeps both supplies checked")
	DirAccess.remove_absolute(separate_save + ".tmp")
	cargo_record.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_repair_cargo_recovered"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording supplies preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 등불문 수리 물자 기록", "continue offers the cargo record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "수리 물자") and game.story_next.text == "등불 수리", "the saved cargo leads to repairing the lamp")
	if game.story_next.text != "등불 수리":
		return
	var repair_cargo_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var gate_repair_target := game.modal.get_node_or_null("WillowGateRepairLantern") as Control
	var gate_repair_cover := game.modal.get_node_or_null("WillowGateRepairGlass") as Button
	_expect(gate_repair_target != null and gate_repair_cover != null and gate_repair_cover.disabled and _hud_has_text(game.modal, "먼저 등기름"),
		"the repair starts with oil and keeps the cover locked")
	if gate_repair_target == null or gate_repair_cover == null:
		return
	await _capture("sequel-willow-sand-gate-repair-start-1.502")
	gate_repair_cover.pressed.emit()
	_expect(gate_repair_cover.disabled and FileAccess.get_sha256(separate_save) == repair_cargo_entry_hash, "the lid cannot skip the oil step")
	gate_repair_target.gui_input.emit(page_tap)
	_expect(not gate_repair_cover.disabled and _hud_has_text(game.modal, "등기름을 채웠어요"), "tapping the lamp fills the oil")
	gate_repair_cover.pressed.emit()
	_expect(game.story_next.text == "복구 기록" and _hud_has_text(game.modal, "양쪽 등불") and FileAccess.get_sha256(separate_save) == repair_cargo_entry_hash,
		"installing the cover relights the gate before saving")
	await _capture("sequel-willow-sand-gate-repair-lit-1.502")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "등불 복구를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == repair_cargo_entry_hash,
		"blocked storage keeps the recovered cargo")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "복구 기록", "storage recovery restores the lit gate")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_gate_lamp_repaired"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the repair preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 등불문 복구 기록", "continue offers the lit gate")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "양쪽 불빛") and game.story_next.text == "시험 항해", "the saved repair leads to a trial crossing")
	if game.story_next.text != "시험 항해":
		return
	var repaired_gate_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var trial_gate_channel := game.modal.get_node_or_null("WillowTrialGateChannel") as Control
	_expect(trial_gate_channel != null and _hud_has_text(game.modal, "배 위에서도"), "the trial crossing begins offshore")
	if trial_gate_channel == null:
		return
	await _capture("sequel-willow-sand-gate-trial-view-1.503")
	_press(game.modal, "암초 쪽")
	_expect(_hud_has_text(game.modal, "하얀 거품") and FileAccess.get_sha256(separate_save) == repaired_gate_hash,
		"the reef warns the player without moving or writing progress")
	_press(game.modal, "등불 사이")
	_expect(game.story_next.text == "통과 기록" and FileAccess.get_sha256(separate_save) == repaired_gate_hash,
		"the safe channel button passes the gate before storing the record")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	trial_gate_channel = game.modal.get_node("WillowTrialGateChannel") as Control
	trial_gate_channel.gui_input.emit(page_tap)
	_expect(game.story_next.text == "통과 기록" and _hud_has_text(game.modal, "무사히 지났어요"), "the paired lights in the artwork guide the crossing")
	await _capture("sequel-willow-sand-gate-trial-pass-1.503")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "통과를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == repaired_gate_hash,
		"blocked storage keeps the repair record")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "통과 기록", "storage recovery restores the successful crossing")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_gate_trial_passed"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the crossing preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 등불문 통과 기록", "continue offers the saved passage")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "시험 항해") and game.story_next.text == "은모래 귀환", "the saved crossing leads to reporting at the harbor")
	if game.story_next.text != "은모래 귀환":
		return
	var trial_passed_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "항로 알리기" and _hud_has_text(game.modal, "뱃사공 우석"),
		"the report brings the result directly to the ferryman")
	if game.story_next.text != "항로 알리기":
		return
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "재개 기록" and _hud_has_text(game.modal, "두 등불")
		and FileAccess.get_sha256(separate_save) == trial_passed_entry_hash, "the ferryman accepts the verified route before recording")
	await _capture("sequel-willow-sand-route-reopened-1.504")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "항로 재개를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == trial_passed_entry_hash,
		"blocked storage preserves the trial crossing")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "재개 기록", "storage recovery restores the accepted route")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_north_route_reopened"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the reopened route preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북쪽 항로 재개 기록", "continue offers the reopened route")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "정기 우편배") and game.story_next.text == "첫 정기편", "continue opens the saved reopening")
	await _capture("sequel-willow-sand-route-reopened-saved-1.504")
	if game.story_next.text != "첫 정기편":
		return
	var north_route_reopened_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var regular_post_boat := game.modal.get_node_or_null("WillowRegularPostBoat") as Control
	_expect(regular_post_boat != null and game.story_next.text == "북등대행 출항" and _hud_has_text(game.modal, "북등대"),
		"the reopened route offers a regular mail boat bound for the north lighthouse")
	if regular_post_boat == null:
		return
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "출항 기록" and FileAccess.get_sha256(separate_save) == north_route_reopened_hash,
		"the departure button sends the boat before recording")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	regular_post_boat = game.modal.get_node("WillowRegularPostBoat") as Control
	regular_post_boat.gui_input.emit(page_tap)
	_expect(game.story_next.text == "출항 기록" and _hud_has_text(game.modal, "북등대로 떠났어요"),
		"tapping the mail boat sends the first regular sailing")
	await _capture("sequel-willow-sand-regular-post-1.505")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "정기편 출항을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == north_route_reopened_hash,
		"blocked storage preserves the reopened route")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "출항 기록", "storage recovery restores the regular boat departure")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_regular_post_departed"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"the regular sailing record preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북등대행 정기편 출항 기록", "continue offers the regular sailing")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "정기 우편배") and game.story_next.text == "북등대 도착", "continue opens the saved regular sailing")
	if game.story_next.text != "북등대 도착":
		return
	var regular_post_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var lighthouse_post_envelope := game.modal.get_node_or_null("WillowLighthouseMailEnvelope") as Control
	_expect(lighthouse_post_envelope != null and game.story_next.text == "편지 확인" and _hud_has_text(game.modal, "등대지기 소라"),
		"the regular sailing reaches Sora at the north lighthouse")
	if lighthouse_post_envelope == null:
		return
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "수령 기록" and FileAccess.get_sha256(separate_save) == regular_post_entry_hash,
		"the button confirms the letter before recording")
	game.modal.get_meta(&"system_back").call()
	await SceneWait.after_preparation(game)
	lighthouse_post_envelope = game.modal.get_node("WillowLighthouseMailEnvelope") as Control
	lighthouse_post_envelope.gui_input.emit(page_tap)
	_expect(game.story_next.text == "수령 기록" and _hud_has_text(game.modal, "두 불빛"),
		"tapping the envelope confirms the repaired route with Sora")
	await _capture("sequel-willow-sand-north-post-delivery-1.506")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "수령을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == regular_post_entry_hash,
		"blocked storage preserves the saved departure")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "수령 기록", "storage recovery restores Sora's confirmation")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_regular_post_received"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording delivery preserves the supply route and part one")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "북등대 정기편 수령 기록", "continue offers Sora's receipt")
	_expect(game.hud.has_node("WillowPracticeShortcut"), "practice remains available during the regular mail story")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "다음 배편") and game.story_next.text == "답장 띄우기", "continue opens the saved receipt")
	if game.story_next.text != "답장 띄우기":
		return
	var regular_receipt_entry_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "귀항 확인" and _hud_has_text(game.modal, "은모래행 우편배")
		and FileAccess.get_sha256(separate_save) == regular_receipt_entry_hash, "Sora sends the reply on the returning boat")
	if game.story_next.text != "귀항 확인":
		return
	await _capture("sequel-willow-sand-post-roundtrip-departure-1.507")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "왕복 기록" and _hud_has_text(game.modal, "무사히 돌아왔어요")
		and FileAccess.get_sha256(separate_save) == regular_receipt_entry_hash, "Nagyeong receives the reply before saving")
	await _capture("sequel-willow-sand-post-roundtrip-arrival-1.507")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "왕복 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == regular_receipt_entry_hash,
		"blocked storage preserves the lighthouse receipt")
	_press(game.modal, "돌아가기")
	_expect(game.story_next.text == "왕복 기록", "storage recovery restores the arrival at Eunsorae")
	DirAccess.remove_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_sand_regular_post_roundtrip_logged"
		and progress.get_value("sequel", "supply_route", "") == "cliff" and FileAccess.get_sha256(game.save_path) == post_hash,
		"recording the round trip preserves part one and the supply route")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "은모래 정기편 왕복 기록", "continue offers the regular round trip")
	var willow_practice_shortcut := game.hud.get_node_or_null("WillowPracticeShortcut") as Button
	_expect(willow_practice_shortcut != null and willow_practice_shortcut.visible
		and willow_practice_shortcut.text == "연습 전투", "the bridge offers a direct practice shortcut after the first round trip")
	if willow_practice_shortcut != null:
		_expect(not willow_practice_shortcut.get_rect().intersects(game.village_next.get_rect())
			and not willow_practice_shortcut.get_rect().intersects(game.objective.get_rect()),
			"the practice shortcut leaves room for the objective and round-trip record")
		await _capture("sequel-willow-sand-practice-shortcut-1.510")
		willow_practice_shortcut.pressed.emit()
		_expect(game.modal.name == "WillowPracticeMenu", "the bridge opens the battle list in one step")
		_press(game.modal, "다리로")
		_expect(not is_instance_valid(game.modal) and willow_practice_shortcut.has_focus(), "closing the list returns focus to the shortcut")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "첫 왕복") and game.story_next.text == "전투 다시하기", "the saved round trip offers battle practice")
	if game.story_next.text != "전투 다시하기":
		return
	var regular_roundtrip_hash := FileAccess.get_sha256(separate_save)
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "은모래 전투 다시하기") and _hud_has_text(game.modal, "등불을 지키"),
		"the practice menu presents the three completed battles")
	await _capture("sequel-willow-sand-practice-list-1.508")
	var rescue_row := game.modal.get_node("sequel_willow_sand_crew_rescue") as Button
	_expect(rescue_row.accessibility_description.contains("등불을 지키"), "the whole row describes its objective to accessible navigation")
	var rescue_row_tap := InputEventMouseButton.new()
	rescue_row_tap.position = rescue_row.get_global_rect().position + Vector2(rescue_row.size.x * 0.64, rescue_row.size.y * 0.5)
	rescue_row_tap.button_index = MOUSE_BUTTON_LEFT
	rescue_row_tap.pressed = true
	root.push_input(rescue_row_tap, true)
	rescue_row_tap.pressed = false
	root.push_input(rescue_row_tap, true)
	await SceneWait.after_preparation(game)
	var rescue_practice := game.arena
	var rescue_practice_open := is_instance_valid(rescue_practice) and rescue_practice.is_crew_rescue and game.replay_mode
	_expect(rescue_practice_open, "the menu launches the rescue in replay mode")
	if not rescue_practice_open:
		return
	rescue_practice.set_process(false)
	rescue_practice.clock = 6.0
	rescue_practice.sequel_lamp_hits = 0
	rescue_practice.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "구조 등불이 꺼졌습니다") and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash,
		"a practice defeat gives the cause and preserves the sequel save")
	_expect(_hud_has_text(game.modal, "패배까지 6.0초") and not game.replay_best_times.has("sequel_willow_sand_crew_rescue"),
		"defeat shows the attempt time without creating a best")
	var practice_defeat := game.modal
	var practice_defeat_help := practice_defeat.get_node_or_null("BattleHelpButton") as Button
	_expect(practice_defeat_help != null, "the practice defeat offers battle help")
	if practice_defeat_help != null:
		practice_defeat_help.pressed.emit()
		_press(game.modal.get_node("BattleHelp"), "뒤로")
		_expect(game.modal == practice_defeat and practice_defeat_help.has_focus() and _hud_has_text(game.modal, "패배까지 6.0초"),
			"closing practice defeat help preserves the attempt time and restores focus")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	var retried_rescue := game.arena
	retried_rescue.set_process(false)
	_expect(retried_rescue.is_crew_rescue and game.replay_mode and retried_rescue.sequel_lamp_hits == Arena.SEQUEL_LAMP_STRENGTH,
		"retry restores the practice battle without leaving replay mode")
	retried_rescue.sequel_lamp_hits = 0
	retried_rescue.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_press(game.modal, "전투 선택")
	await SceneWait.after_preparation(game)
	_expect(not game.replay_mode and _hud_has_text(game.modal, "은모래 전투 다시하기"), "defeat returns directly to battle selection")
	_expect(root.gui_get_focus_owner() == game.modal.get_node_or_null("sequel_willow_sand_crew_rescue"),
		"the bridge list reselects the battle after defeat")
	_press(game.modal, "은모래 서쪽 나루")
	await SceneWait.after_preparation(game)
	var quay_practice := game.arena
	var quay_practice_open := is_instance_valid(quay_practice) and quay_practice.is_lookout and game.replay_mode
	_expect(quay_practice_open, "the menu can switch directly to the quay battle")
	if not quay_practice_open:
		return
	quay_practice.set_process(false)
	quay_practice.clock = 15.0
	for foe in quay_practice.foes:
		foe.hp = 0
	quay_practice.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "전투 완료") and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash
		and FileAccess.get_sha256(game.save_path) == post_hash, "practice victory preserves both games")
	_expect(_hud_has_text(game.modal, "이번 기록 15.0초") and _hud_has_text(game.modal, "첫 기록"),
		"the first victory presents the elapsed time and first record")
	if not _hud_has_text(game.modal, "첫 기록"):
		return
	for elapsed in [12.0, 18.0]:
		_press(game.modal, "다시 도전")
		await SceneWait.after_preparation(game)
		quay_practice = game.arena
		quay_practice.set_process(false)
		quay_practice.clock = elapsed
		for foe in quay_practice.foes:
			foe.hp = 0
		quay_practice.step(1.0 / 60.0)
		await create_timer(0.9).timeout
		if elapsed < 15.0:
			_expect(_hud_has_text(game.modal, "신기록 · 3.0초 단축"), "a faster victory compares with the old best")
		else:
			_expect(_hud_has_text(game.modal, "이번 기록 18.0초") and _hud_has_text(game.modal, "최고 기록 12.0초"),
				"a slower victory preserves the best and compares both times")
	await _capture("sequel-willow-sand-practice-times-result-1.509")
	var willow_practice_settings := ConfigFile.new()
	_expect(willow_practice_settings.load(game.settings_path) == OK
		and willow_practice_settings.get_value("battle_replay_times", "sequel_willow_sand_west_quay", 0) == 120
		and not willow_practice_settings.has_section_key("battle_replay_times", "sequel_willow_sand_crew_rescue"),
		"only a winning best is stored in settings")
	game.replay_best_times.erase("sequel_willow_sand_west_quay")
	game._load_settings()
	_press(game.modal, "전투 선택")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "최고 12.0초"), "the menu shows the best after loading settings")
	var recorded_quay_row := game.modal.get_node("sequel_willow_sand_west_quay") as Button
	_expect(recorded_quay_row.accessibility_description.contains("최고 12.0초"), "the row also exposes the saved best time")
	_expect(recorded_quay_row.has_focus(), "the bridge list reselects the battle after victory")
	await _capture("sequel-willow-practice-return-focus-1.521")
	await _capture("sequel-willow-practice-rows-1.520")
	await _capture("sequel-willow-sand-practice-times-list-1.509")
	_press(game.modal, "은모래 부표선 호위")
	await SceneWait.after_preparation(game)
	var buoy_practice := game.arena
	_expect(is_instance_valid(buoy_practice) and buoy_practice.is_buoy_escort and game.replay_mode,
		"the menu also opens the buoy escort")
	game._pause()
	_expect(_hud_has_text(game.modal, "2편 이야기 저장 유지"), "practice pause identifies the untouched sequel save")
	_press(game.modal, "전투 선택")
	_expect(_hud_has_text(game.modal, "연습 전투를 끝낼까요?"), "leaving practice mid-battle asks for confirmation")
	_press(game.modal, "전투 선택")
	await SceneWait.after_preparation(game)
	_press(game.modal, "왕복 기록")
	await SceneWait.after_preparation(game)
	_expect(not game.replay_mode and game.story_next.text == "전투 다시하기" and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash,
		"leaving practice restores the playable round-trip record")
	game.story_next.pressed.emit()
	game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
	await SceneWait.after_preparation(game)
	_expect(game.story_next.text == "전투 다시하기" and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash,
		"system back from practice opened inside the record returns to the record")
	game.go("title", false)
	var title_practice := game.hud.get_node_or_null("TitleWillowPractice") as Button
	_expect(title_practice != null and title_practice.text == "2편 전투 연습", "the title offers both added and Eunsorae battles")
	if title_practice == null:
		return
	await _capture("sequel-willow-title-practice-1.512")
	title_practice.pressed.emit()
	_expect(game.stage == "title" and game.modal.name == "WillowPracticeMenu", "the title opens the battle list without resuming the story")
	_expect(root.gui_get_focus_owner() == game.modal.get_node_or_null("sequel_willow_sand_buoy_escort"),
		"a fresh list opens with the first available battle focused")
	_press(game.modal, "타이틀로")
	_expect(not is_instance_valid(game.modal) and title_practice.has_focus(), "closing the list restores title focus")
	title_practice.pressed.emit()
	_press(game.modal, "바위턱 구조 작전")
	await SceneWait.after_preparation(game)
	var title_rescue := game.arena
	_expect(is_instance_valid(title_rescue) and title_rescue.is_crew_rescue and game.replay_mode, "the title can start practice")
	if not is_instance_valid(title_rescue):
		return
	title_rescue.set_process(false)
	title_rescue.sequel_lamp_hits = 0
	title_rescue.step(1.0 / 60.0)
	_expect(game.next_scene_to_prepare == "title", "title practice prepares the title as soon as battle ends")
	await create_timer(0.9).timeout
	_press(game.modal, "전투 선택")
	await SceneWait.after_preparation(game)
	_expect(game.stage == "title" and game.modal.name == "WillowPracticeMenu"
		and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash and FileAccess.get_sha256(game.save_path) == post_hash,
		"practice returns to its title list and preserves both saves")
	_expect(root.gui_get_focus_owner() == game.modal.get_node_or_null("sequel_willow_sand_crew_rescue"),
		"the title list reselects the battle that was played")
	_press(game.modal, "타이틀로")
	var title_sequel_resume := game.hud.get_node_or_null("TitleSequelContinue") as Button
	_expect(title_sequel_resume != null and title_sequel_resume.text == "2편 이어하기", "the title offers a distinct sequel continue action")
	await _capture("sequel-title-continue-1.513")
	if title_sequel_resume == null:
		game._resume_sequel_checkpoint()
	else:
		title_sequel_resume.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "sequel_blue_bridge_recall" and game.village_next.text == "은모래 정기편 왕복 기록"
		and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash and FileAccess.get_sha256(game.save_path) == post_hash,
		"the title resumes the latest sequel checkpoint without changing either save")
	game._pause()
	_expect(_hud_has_text(game.modal, "2편 이어하기 · 은모래 정기편 왕복 기록"), "the bridge pause shows the current sequel record")
	_press(game.modal, "계속하기")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_press(game.modal, "새 신호 확인")
	var third_light_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "세 번째 불빛")
	_expect(third_light_open and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash,
		"the new scene opens after the round trip without saving early")
	if not third_light_open:
		return
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "신호 기록" and _hud_has_text(game.modal, "소라의 답장"),
		"Ina uses the reply to locate the signal")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "신호를 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == regular_roundtrip_hash, "a failed signal write preserves the previous record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "지도에서 지워진 옛 접안장")
		and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_sand_third_light_logged"
		and FileAccess.get_sha256(game.save_path) == post_hash, "retry records the clue in the sequel save only")
	await _capture("sequel-willow-third-light-1.522")
	var third_light_hash := FileAccess.get_sha256(separate_save)
	game.go("title", false)
	(game.hud.get_node("TitleSequelContinue") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "세 번째 등불 기록" and game.hud.has_node("WillowPracticeShortcut"),
		"continuing the sequel offers the new story record and the practice shortcut")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "옛 접안장") and FileAccess.get_sha256(separate_save) == third_light_hash,
		"rereading the signal story keeps the new save byte for byte")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var old_landing_target := game.modal.get_node_or_null("OldLandingLantern") as Control if is_instance_valid(game.modal) else null
	var old_landing_open := (old_landing_target != null and game.story_next.text == "등불 살피기"
		and FileAccess.get_sha256(separate_save) == third_light_hash)
	_expect(old_landing_open, "the signal leads to a new place and an inspectable lantern without saving early")
	if not old_landing_open:
		return
	await _capture("sequel-willow-old-landing-1.523")
	for down in [true, false]:
		var lantern_tap := InputEventMouseButton.new()
		lantern_tap.button_index = MOUSE_BUTTON_LEFT
		lantern_tap.position = old_landing_target.get_global_rect().get_center()
		lantern_tap.pressed = down
		root.push_input(lantern_tap, true)
	_expect(game.story_next.text == "표식 기록" and _hud_has_text(game.modal, "내일 새벽"),
		"tapping the painted lantern opens the posted departure clue")
	if game.story_next.text != "표식 기록":
		return
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "표식을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == third_light_hash,
		"a blocked landing write preserves the signal record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_old_landing_logged"
		and FileAccess.get_sha256(game.save_path) == post_hash, "retry writes the landing record without changing part one")
	var old_landing_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "다리로")
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "옛 접안장 기록", "the bridge provides direct access to the latest record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "옛 접안장 · 다음 출항") and FileAccess.get_sha256(separate_save) == old_landing_hash,
		"reopening the landing record skips inspection and preserves the save")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var haeon_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "새벽의 옛 접안장")
	_expect(haeon_open, "the departure note opens a new dawn scene")
	if not haeon_open:
		return
	await _capture("sequel-willow-haeon-dawn-1.524")
	_press(game.modal, "이름을 묻기")
	_expect(_hud_has_text(game.modal, "정말 본 건지 확인할게요") and FileAccess.get_sha256(separate_save) == old_landing_hash,
		"asking for a name gives a clue without changing the save")
	_press(game.modal, "출항 쪽지 보여 주기")
	_expect(_hud_has_text(game.modal, "내가 해율이에요") and _hud_has_text(game.modal, "새벽 배달꾼 해율"), "the note earns Haeon's trust")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "증언 기록" and _hud_has_text(game.modal, "회수국 배가 오고 있어요"), "Haeon gives the party a reason to defend the mail")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "증언을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == old_landing_hash,
		"a blocked testimony save preserves the old landing record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_haeon_met"
		and FileAccess.get_sha256(game.save_path) == post_hash, "Haeon's record persists without touching part one")
	var haeon_hash := FileAccess.get_sha256(separate_save)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "해율의 증언", "continuing part two offers Haeon's record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "편지 주인까지 사라진 건 아니에요") and FileAccess.get_sha256(separate_save) == haeon_hash,
		"the saved testimony opens without repeating the choice or writing again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var haeon_battle := game.arena
	var haeon_battle_open := is_instance_valid(haeon_battle) and haeon_battle.is_haeon_defense
	_expect(haeon_battle_open, "the testimony launches the landing defense")
	if not haeon_battle_open:
		return
	haeon_battle.set_process(false)
	_expect(haeon_battle.foes.size() == 4 and haeon_battle.heroes_by_id.has("ina")
		and haeon_battle.sequel_lamp_hits == 3 and game.dawn_lamp_target.visible,
		"the defense starts with four foes, Ina and the lamp threat shortcut")
	await _capture("sequel-willow-haeon-defense-1.525")
	for foe in haeon_battle.foes:
		foe.hp = 0
	haeon_battle.step(1.0 / 60.0)
	var west_cricket := haeon_battle.foes[0]
	var east_cricket := haeon_battle.foes[1]
	west_cricket.warning_at = Arena.SEQUEL_LAMP
	west_cricket.warning = 1.0
	west_cricket.warning_total = 1.0
	west_cricket.warning_radius = 56.0
	east_cricket.warning_at = Arena.SEQUEL_LAMP
	east_cricket.warning = 0.5
	east_cricket.warning_total = 1.0
	east_cricket.warning_radius = 56.0
	game._refresh_battle()
	_expect(game.dawn_lamp_target.text.begins_with("오른쪽 귀뚜라미")
		and game.dawn_lamp_target.text.contains("등불 도약 0.5초") and haeon_battle.dawn_post_lamp_threat() == east_cricket,
		"the lantern shortcut names the raider with the earliest lamp leap")
	_expect(game.objective.text.contains("이나 사거리 밖") and game.objective.text.contains("귀뚜라미 지정"),
		"the landing cue explains the out-of-range shortcut and offers a target order")
	var haeon_ina := haeon_battle.heroes_by_id["ina"]
	haeon_ina.at = east_cricket.at
	haeon_battle.select(0)
	haeon_battle.order_attack(west_cricket)
	var haeon_order_focus := haeon_battle.focus
	game._refresh_battle()
	_expect(haeon_battle.heroes[haeon_order_focus] != haeon_ina
		and game.dawn_lamp_target.text == "이나 · 도약 끊기\n오른쪽 · 0.5초",
		"the lamp shortcut offers Ina's interrupt when the earlier leap is within reach")
	var haeon_cancelled_tap := InputEventMouseButton.new()
	haeon_cancelled_tap.button_index = MOUSE_BUTTON_LEFT
	haeon_cancelled_tap.position = game.dawn_lamp_target.get_global_rect().get_center()
	haeon_cancelled_tap.pressed = true
	root.push_input(haeon_cancelled_tap, true)
	haeon_ina.mute_left = 1.0
	haeon_cancelled_tap.pressed = false
	root.push_input(haeon_cancelled_tap, true)
	_expect(east_cricket.warning == 0.5 and haeon_ina.cooldowns[0] == 0.0
		and haeon_battle.order_target == west_cricket, "interruption becoming unavailable during a tap never retargets")
	game._refresh_battle()
	_expect(game.dawn_lamp_target.text.begins_with("오른쪽 귀뚜라미"), "silenced Ina leaves the lamp targeting shortcut available")
	var haeon_target_tap := InputEventMouseButton.new()
	haeon_target_tap.button_index = MOUSE_BUTTON_LEFT
	haeon_target_tap.position = game.dawn_lamp_target.get_global_rect().get_center()
	haeon_target_tap.pressed = true
	root.push_input(haeon_target_tap, true)
	haeon_ina.mute_left = 0.0
	haeon_target_tap.pressed = false
	root.push_input(haeon_target_tap, true)
	_expect(east_cricket.warning == 0.5 and haeon_battle.order_target == west_cricket
		and haeon_ina.cooldowns[0] == 0.0, "a targeting tap cannot become a cast when Ina recovers mid-press")
	game._refresh_battle()
	var haeon_interrupt_tap := InputEventMouseButton.new()
	haeon_interrupt_tap.button_index = MOUSE_BUTTON_LEFT
	haeon_interrupt_tap.position = game.dawn_lamp_target.get_global_rect().get_center()
	haeon_interrupt_tap.pressed = true
	root.push_input(haeon_interrupt_tap, true)
	east_cricket.warning = 1.2
	haeon_interrupt_tap.pressed = false
	root.push_input(haeon_interrupt_tap, true)
	_expect(west_cricket.warning == 1.0 and east_cricket.warning == 1.2 and haeon_ina.cooldowns[0] == 0.0,
		"an interrupted tap does not spend the skill when the priority raider changes")
	east_cricket.warning = 0.5
	haeon_interrupt_tap.pressed = true
	root.push_input(haeon_interrupt_tap, true)
	haeon_interrupt_tap.pressed = false
	root.push_input(haeon_interrupt_tap, true)
	_expect(east_cricket.warning == 0.0 and east_cricket.frozen > 0.0 and haeon_ina.cooldowns[0] > 0.0
		and west_cricket.warning == 1.0 and haeon_battle.focus == haeon_order_focus
		and haeon_battle.order_target == west_cricket, "one tap interrupts the displayed leap and preserves the active hero's order")
	game._refresh_battle()
	_expect(game.dawn_lamp_target.text.begins_with("왼쪽 귀뚜라미 지정됨")
		and game.dawn_lamp_target.accessibility_name.ends_with("지정됨")
		and game.dawn_lamp_target.text.contains("등불 도약 1.0초") and haeon_battle.dawn_post_lamp_threat() == west_cricket,
		"during Ina's cooldown the shortcut confirms the next lamp raider is already targeted")
	_expect(game.objective.text.contains("썰물 매듭 재사용 6.0초") and game.objective.text.contains("공격 유지"),
		"a second leap shows Ina's cooldown and the existing attack order before the previous success cue")
	haeon_battle.move_on_ground(Arena.SEQUEL_LAMP)
	game._refresh_battle()
	_expect(game.dawn_lamp_target.text.begins_with("왼쪽 귀뚜라미 지정\n")
		and game.objective.text.contains("귀뚜라미 지정"),
		"issuing a ground move restores the lamp raider targeting action")
	haeon_target_tap.pressed = true
	root.push_input(haeon_target_tap, true)
	haeon_target_tap.pressed = false
	root.push_input(haeon_target_tap, true)
	game._refresh_battle()
	_expect(haeon_battle.order_target == west_cricket and game.dawn_lamp_target.text.begins_with("왼쪽 귀뚜라미 지정됨"),
		"the targeting action confirms the raider immediately after a new order")
	haeon_battle.preview(0)
	game._refresh_battle()
	_expect(game.dawn_lamp_target.text.begins_with("기술 사용\n"),
		"the lamp shortcut still offers an aimed skill against an already targeted raider")
	haeon_battle.range_slot = -1
	west_cricket.warning = 0.0
	game._refresh_battle()
	_expect(game.objective.text == "등불 도약 중단 · 이나의 썰물 매듭",
		"the interrupt confirmation remains available once neither cricket has a pending leap")
	haeon_battle.sequel_lamp_hits = 0
	haeon_battle.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "접안장 등불이 꺼졌습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == haeon_hash, "losing the lamp offers help and keeps Haeon's testimony")
	_expect(game.objective.text == "방어 실패 · 불씨 0/3" and _hud_has_text(game.modal, "이나 · 도약 끊기"),
		"lamp defeat replaces stale combat advice and names the actual interrupt action")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	haeon_battle = game.arena
	haeon_battle.set_process(false)
	_expect(haeon_battle.wave == 1 and haeon_battle.sequel_lamp_hits == 3, "retry restores the lamp and the opening wave")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	var haeon_second_wave := false
	for frame in 4800:
		if haeon_battle.resolved:
			break
		if frame % 12 == 0:
			var threat := haeon_battle.dawn_post_lamp_threat()
			if threat != null and haeon_battle.order_target != threat:
				haeon_battle.order_attack(threat)
			for slot in 3:
				haeon_battle.quick_cast(slot)
		haeon_battle.step(1.0 / 60.0)
		haeon_second_wave = haeon_second_wave or (haeon_battle.wave == 2 and haeon_battle.foes.size() == 4)
	_expect(haeon_second_wave and haeon_battle.won and haeon_battle.sequel_lamp_hits > 0,
		"the player can win both four-enemy groups by targeting and using skills")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "방어 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == haeon_hash, "a blocked victory save keeps the pre-battle record")
	_expect(game.objective.text == "방어 완료 · 불씨 %d/3" % haeon_battle.sequel_lamp_hits,
		"the finished defense reports remaining embers while a victory save is pending")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "파란 다리의 난간 문양")
		and progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_haeon_defended"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the victory records the delivery and the next clue in part two")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "접안장 방어 기록", "continuing after the victory offers the defense record")
	var defended_hash := FileAccess.get_sha256(separate_save)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var emblem_record := game.modal.get_node_or_null("WillowBridgeEmblemRecord") as Button if is_instance_valid(game.modal) else null
	_expect(emblem_record != null and emblem_record.disabled, "the bridge comparison is available after the defense and starts unconfirmed")
	if emblem_record == null:
		return
	_press(game.modal, "산봉우리")
	_expect(emblem_record.disabled and _hud_has_text(game.modal, "산봉우리는 다른 문양")
		and FileAccess.get_sha256(separate_save) == defended_hash, "the wrong emblem gives a hint and keeps the latest save")
	var carved_swallow := game.modal.get_node("WillowBridgeSwallow") as Control
	for down in [true, false]:
		var emblem_tap := InputEventMouseButton.new()
		emblem_tap.button_index = MOUSE_BUTTON_LEFT
		emblem_tap.position = carved_swallow.get_global_rect().get_center()
		emblem_tap.pressed = down
		root.push_input(emblem_tap, true)
	_expect(not emblem_record.disabled and _hud_has_text(game.modal, "봉투 인장과 같아요"), "the painted swallow matches the seal and enables recording")
	await _capture("sequel-willow-bridge-emblem-1.526")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	emblem_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "대조를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == defended_hash,
		"blocked comparison storage keeps the defense checkpoint")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	var restored_emblem := game.modal.get_node_or_null("WillowBridgeEmblemRecord") as Button
	_expect(restored_emblem != null and not restored_emblem.disabled and restored_emblem.has_focus(),
		"canceling a save error keeps the selected emblem and focuses recording")
	_press(game.modal, "대조 기록")
	_expect(_hud_has_text(game.modal, "작은 우편함") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_bridge_emblem_matched"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the new clue is stored in the sequel only")
	var emblem_hash := FileAccess.get_sha256(separate_save)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "제비 난간 기록", "continuing part two offers the emblem record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "작은 우편함") and FileAccess.get_sha256(separate_save) == emblem_hash,
		"reopening the emblem record does not require another comparison or write")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var postbox_record := game.modal.get_node_or_null("WillowPostboxRecord") as Button if is_instance_valid(game.modal) else null
	_expect(postbox_record != null and postbox_record.disabled, "the emblem record opens an uninspected postbox")
	if postbox_record == null:
		return
	var tally := game.modal.get_node("WillowPostboxTally") as Control
	for down in [true, false]:
		var tally_tap := InputEventMouseButton.new()
		tally_tap.button_index = MOUSE_BUTTON_LEFT
		tally_tap.position = tally.get_global_rect().get_center()
		tally_tap.pressed = down
		root.push_input(tally_tap, true)
	_expect(postbox_record.disabled and _hud_has_text(game.modal, "마지막 물레방앗간")
		and FileAccess.get_sha256(separate_save) == emblem_hash, "tapping the tally first reveals a clue without allowing an incomplete record")
	_press(game.modal, "편지 읽기")
	_expect(not postbox_record.disabled and _hud_has_text(game.modal, "이름이 사라져도"),
		"reading the letter after the tally enables recording")
	await _capture("sequel-willow-bridge-postbox-1.527")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	postbox_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "행선지를 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == emblem_hash,
		"a failed destination write keeps the railing record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	var restored_postbox := game.modal.get_node_or_null("WillowPostboxRecord") as Button
	_expect(restored_postbox != null and not restored_postbox.disabled and restored_postbox.has_focus(),
		"returning from a save failure retains both clues and focuses recording")
	_press(game.modal, "행선지 기록")
	_expect(_hud_has_text(game.modal, "동쪽 물레방앗간") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_bridge_postbox_logged"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the destination writes only part two")
	var postbox_hash := FileAccess.get_sha256(separate_save)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "제비 우편함 기록", "continuing part two shows the destination record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "동쪽 물레방앗간") and FileAccess.get_sha256(separate_save) == postbox_hash,
		"the destination can be reread without inspecting both objects again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var mill_lever := game.modal.get_node_or_null("WillowMillLever") as Control if is_instance_valid(game.modal) else null
	_expect(mill_lever != null and _hud_has_text(game.modal, "물이 디딤돌을 덮고"), "the postbox leads to the flooded mill")
	if mill_lever == null:
		return
	await _capture("sequel-willow-east-mill-flooded-1.528")
	_press(game.modal, "문 두드리기")
	_expect(_hud_has_text(game.modal, "물이 너무 높아") and FileAccess.get_sha256(separate_save) == postbox_hash,
		"attempting to cross the flooded stones gives a hint and makes no progress")
	for down in [true, false]:
		var lever_tap := InputEventMouseButton.new()
		lever_tap.button_index = MOUSE_BUTTON_LEFT
		lever_tap.position = mill_lever.get_global_rect().get_center()
		lever_tap.pressed = down
		root.push_input(lever_tap, true)
	_expect(_hud_has_text(game.modal, "물이 빠져 디딤돌이") and not game.modal.has_node("WillowMillLever"),
		"tapping the lever lowers the water and enables the crossing")
	await _capture("sequel-willow-east-mill-drained-1.528")
	_press(game.modal, "문 두드리기")
	_expect(_hud_has_text(game.modal, "방앗간지기 선재") and _hud_has_text(game.modal, "제비 인장"),
		"the exposed crossing leads to Seonjae and the letter")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "편지 전달" and FileAccess.get_sha256(separate_save) == postbox_hash,
		"the mill keeper waits for an explicit handoff before saving")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "배달을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == postbox_hash,
		"a failed delivery write keeps the previous clue")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "동생이 상류 수문에서") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_mill_letter_delivered"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the delivery records the new lead in part two only")
	var mill_hash := FileAccess.get_sha256(separate_save)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "물레방앗간 배달 기록", "continuing shows the mill delivery record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "동생이 상류 수문에서") and FileAccess.get_sha256(separate_save) == mill_hash,
		"rereading the delivery keeps the saved result")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var upstream := game.arena
	var upstream_open := is_instance_valid(upstream) and upstream.is_upstream_gate
	_expect(upstream_open, "the mill delivery launches the upstream gate battle")
	if not upstream_open:
		return
	upstream.set_process(false)
	_expect(upstream.foes.size() == 5 and upstream.seal_count() == 2 and game.canal_seal_button.visible
		and upstream.tide_watcher_protected(upstream.foes[0]) and upstream.tide_watcher_protected(upstream.foes[1]),
		"the upstream gate starts with five foes and two protected watchers")
	_expect(game.canal_seal_button.text == "위쪽 표지등으로" and game.canal_seal_button.accessibility_description.contains("위쪽 감시병"),
		"the upstream shortcut previews the lamp and the watcher it exposes")
	var upstream_tap := InputEventMouseButton.new()
	upstream_tap.position = game.canal_seal_button.get_global_rect().get_center()
	upstream_tap.button_index = MOUSE_BUTTON_LEFT
	upstream_tap.pressed = true
	root.push_input(upstream_tap, true)
	var upper_watcher := upstream.foes[0]
	var upstream_leader := upstream.heroes[upstream.focus]
	upper_watcher.warning_at = upstream._seal_approach(0)
	upper_watcher.warning_radius = 24.0
	upper_watcher.warning = upstream_leader.at.distance_to(upper_watcher.warning_at) / float(upstream_leader.info.speed) + 0.2
	upstream_tap.pressed = false
	root.push_input(upstream_tap, true)
	game._refresh_battle()
	_expect(upstream.seal_order < 0 and game.canal_seal_button.text == "아래쪽 표지등으로",
		"a route change during a press does not silently send the hero to the other lamp")
	upper_watcher.warning = 0.0
	game._refresh_battle()
	await _capture("sequel-willow-upstream-gate-1.529")
	game.canal_seal_button.pressed.emit()
	_expect(upstream.seal_order == 0, "the nearest-lamp shortcut leads to the upper lamp")
	upstream._open_seal()
	game.cue_timeout = 0.0
	game._refresh_battle()
	_expect(game.canal_seal_button.text == "아래쪽 표지등으로" and game.objective.text.contains("위쪽 감시병 방어 해제"),
		"lighting the upper lamp keeps the exposed watcher visible and names the remaining lamp")
	_expect(upstream.foes.size() == 6 and upstream.foes[5].at.x < upstream.heroes[upstream.focus].at.x
		and not upstream.tide_watcher_protected(upstream.foes[0]) and upstream.tide_watcher_protected(upstream.foes[1]),
		"the first lamp opens only its shield and summons one reinforcement behind the party")
	var watcher_badge := upstream._displayed_seal_badge(0)
	var watcher_position := upper_watcher.at
	upper_watcher.at = Vector2(1040, 500)
	_expect(upstream.order(watcher_badge.get_center()) == Arena.FieldOrder.ATTACK and upstream.order_target == upper_watcher
		and game.canal_seal_button.text == "아래쪽 표지등으로",
		"the lit lamp label targets its exposed watcher while the remaining lamp shortcut stays available")
	_expect(upstream.health_plates().all(func(plate: Dictionary) -> bool: return not watcher_badge.intersects(plate.rect)),
		"enemy health plates leave the lamp attack target unobstructed")
	upper_watcher.at = watcher_position
	for hero in upstream.heroes:
		hero.hp = 0
	upstream.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "상류 수문을 돌파하지 못했습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == mill_hash, "defeat keeps the mill record and offers tactical help")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	upstream = game.arena
	upstream.set_process(false)
	_expect(upstream.foes.size() == 5 and upstream.seal_count() == 2, "retry restores the two lamps and opening group")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	for frame in 6000:
		if upstream.resolved:
			break
		if frame % 10 == 0 and not upstream.evade_tide_attack():
			if upstream.seal_count() > 0 and upstream.seal_order < 0:
				upstream.seek_nearest_seal()
			for slot in 3:
				upstream.quick_cast(slot)
		upstream.step(1.0 / 60.0)
	_expect(upstream.won and upstream.seal_count() == 0 and upstream.foes.size() == 6,
		"the player can win by lighting both lamps, evading and using skills")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "돌파 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == mill_hash,
		"a blocked victory write keeps the mill delivery")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "물때표에 오늘 새벽") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_upstream_gate_cleared"
		and FileAccess.get_sha256(game.save_path) == post_hash, "the victory records the new clue and leaves part one intact")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "상류 수문 돌파 기록", "continuing after victory opens the upstream gate record")
	var upstream_hash := FileAccess.get_sha256(separate_save)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var low_tide := game.modal.get_node_or_null("WillowLowTide") as Button if is_instance_valid(game.modal) else null
	_expect(low_tide != null and low_tide.disabled and _hud_has_text(game.modal, "상류 수문의 물때표"),
		"the upstream record opens the tide chart with choices locked until reading")
	if low_tide == null:
		return
	_press(game.modal, "물때표 읽기")
	_expect(not low_tide.disabled and _hud_has_text(game.modal, "마지막 돌까지 드러납니다"),
		"reading the chart unlocks choices and explains the safe crossing")
	await _capture("sequel-willow-hajin-chart-1.530")
	_press(game.modal, "밀물")
	_expect(_hud_has_text(game.modal, "밀물에는 디딤돌이 잠깁니다") and FileAccess.get_sha256(separate_save) == upstream_hash,
		"high tide is unsafe and does not advance the save")
	_press(game.modal, "물돌이")
	_expect(_hud_has_text(game.modal, "소용돌이가 생깁니다") and FileAccess.get_sha256(separate_save) == upstream_hash,
		"turning tide is unsafe at the gate")
	low_tide.pressed.emit()
	_expect(_hud_has_text(game.modal, "견습 수문지기 하진"), "low tide reaches Hajin across the stones")
	await _capture("sequel-willow-hajin-crossing-1.530")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "선재 씨가 편지를 받았어요"), "Hajin learns her letter reached her brother")
	game.story_next.pressed.emit()
	_expect(game.story_next.text == "목격 기록" and _hud_has_text(game.modal, "옛 배수로로 들어갔어요"),
		"her final line opens the next lead")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "목격담을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == upstream_hash,
		"failed testimony storage preserves the gate record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_hajin_reached"
		and FileAccess.get_sha256(game.save_path) == post_hash, "retry commits only the sequel testimony")
	var hajin_hash := FileAccess.get_sha256(separate_save)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "하진의 목격 기록", "continuing opens the next record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "옛 배수로로 사라졌어요") and FileAccess.get_sha256(separate_save) == hajin_hash,
		"the saved record can be reread without crossing again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var drain := game.arena
	var drain_open := is_instance_valid(drain) and drain.is_old_drain
	_expect(drain_open, "Hajin's testimony opens the old drainage pursuit")
	if not drain_open:
		return
	drain.set_process(false)
	_expect(drain.foes.size() == 5 and drain.foes[0].info.name == "배수로 수호기",
		"the drainage guardian enters with four supporting enemies")
	for frame in 540:
		drain.step(1.0 / 60.0)
		if drain.active_war_lane().has_area() or drain.resolved:
			break
	var first_sweep := drain.active_war_lane()
	if is_instance_valid(game.modal) and game.modal.has_node("BackgroundPauseNotice"):
		_press(game.modal, "계속하기")
		drain.set_process(false)
	game._refresh_battle()
	drain.queue_redraw()
	var drain_damage_label := game.boss_target_button.get_node_or_null("OldDrainDamageTaken") as Label
	_expect(drain_damage_label != null and drain_damage_label.text == "받는 피해 65%"
		and game.boss_target_button.accessibility_description == "받는 피해 65%",
		"the drainage guardian shows the armor's damage reduction before the opening")
	_expect(first_sweep.has_area() and first_sweep.size.x == Arena.OLD_DRAIN_FIELD.size.x and game.war_dodge.visible,
		"the first warning covers the upper or lower side and offers a dodge")
	var first_sweep_leader := drain.heroes[drain.focus]
	var drain_start := first_sweep_leader.at
	first_sweep_leader.at = drain._war_safe_point(first_sweep_leader.at, first_sweep)
	var safe_drain_point := first_sweep_leader.at
	drain.move_on_ground(Vector2(safe_drain_point.x, first_sweep.get_center().y))
	game._refresh_battle()
	_expect(game.war_dodge.visible and game.war_dodge.text == "이동 멈추기"
		and game.impact_warning.visible and game.impact_warning_text.text.contains("경로 위험")
		and game.objective.text.contains("안전 구역에 머무르세요"),
		"the drainage wave warns when a move would leave the safe half at impact")
	game.war_dodge.pressed.emit()
	_expect(not drain.goal_active and first_sweep_leader.at == safe_drain_point,
		"stopping before entering the drainage wave holds the safe position")
	first_sweep_leader.at = drain_start
	game._refresh_battle()
	game.war_dodge.pressed.emit()
	_expect(drain.goal_active and not drain.in_war_lane(drain.goal, first_sweep), "the safety shortcut moves beyond the warning")
	await _capture("sequel-willow-old-drain-1.531")
	game._refresh_battle()
	_expect(not game.war_dodge.visible, "the drainage dodge stays hidden while the current route already clears the wave")
	var first_sweep_guard := drain.foes[0]
	var split_y := Arena.OLD_DRAIN_FIELD.get_center().y
	var danger_side := -1.0 if first_sweep.position.y < split_y else 1.0
	first_sweep_leader.at.y = split_y + danger_side * 28.0
	drain.move_on_ground(first_sweep_leader.at)
	first_sweep_guard.warning = 0.10
	game._refresh_battle()
	_expect(not game.war_dodge.visible and not drain.evade_war_lane(),
		"the drainage dodge is unavailable when the wave lands before the hero can leave")
	first_sweep_leader.at.y = split_y + danger_side * 12.0
	drain.move_on_ground(first_sweep_leader.at)
	first_sweep_guard.warning = 0.23
	game._refresh_battle()
	game.war_dodge.pressed.emit()
	_expect(drain.goal_active and not drain.in_war_lane(drain.goal, first_sweep) and absf(drain.goal.y - split_y) <= 5.0,
		"a late but feasible drainage dodge chooses the closer edge of the safe half")
	first_sweep_leader.at = drain.goal
	first_sweep_guard.warning = 0.0
	drain._release_war_sweep(first_sweep_guard)
	game._refresh_battle()
	_expect(drain_damage_label != null and drain_damage_label.text == "받는 피해 135%",
		"the guardian damage display increases while the opening is active")
	var drain_counter := game.hud.get_node_or_null("OldDrainCounterTarget") as Button
	_expect(drain_counter != null and drain_counter.visible and game.opening_panel.visible,
		"the drainage opening offers a guardian attack button in the encounter action slot")
	if drain_counter != null:
		var counter_tap := InputEventMouseButton.new()
		counter_tap.position = drain_counter.get_global_rect().get_center()
		counter_tap.button_index = MOUSE_BUTTON_LEFT
		counter_tap.pressed = true
		root.push_input(counter_tap, true)
		drain.war_exposed_left = 0.0
		counter_tap.pressed = false
		root.push_input(counter_tap, true)
		_expect(drain.order_target == null, "a counterattack press cannot queue an attack after the opening expires")
		game._refresh_battle()
		_expect(drain_damage_label != null and drain_damage_label.text == "받는 피해 65%",
			"the guardian damage display returns to armor strength when the opening closes")
		drain.war_exposed_left = 1.0
		game._refresh_battle()
		counter_tap.pressed = true
		root.push_input(counter_tap, true)
		counter_tap.pressed = false
		root.push_input(counter_tap, true)
		game._refresh_battle()
		_expect(drain.order_target == first_sweep_guard and not drain_counter.visible,
			"one counterattack press targets the guardian and hides the redundant shortcut")
	for hero in drain.heroes:
		hero.hp = 0
	drain.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "옛 배수로에서 물러났습니다") and game.modal.has_node("BattleHelpButton")
		and FileAccess.get_sha256(separate_save) == hajin_hash, "defeat offers help and keeps Hajin's record")
	_expect(_hud_has_text(game.modal, "파동 안전 구역 1회 · 피격 0회"),
		"story defeat includes the same controlled companion wave recap as practice")
	var drain_defeat_modal := game.modal
	(game.modal.get_node("BattleHelpButton") as Button).pressed.emit()
	var drain_help := game.modal.get_node("BattleHelp") as Control
	var drain_tactics := drain_help.get_node("Tactics") as Label
	_expect(drain_tactics.text.contains("이동 멈추기") and drain_tactics.text.contains("수호기 공격")
		and drain_tactics.text.contains("135%"),
		"drainage defeat help explains the visible shortcuts and the opening damage")
	_press(drain_help, "뒤로")
	_expect(game.modal == drain_defeat_modal and _hud_has_text(game.modal, "파동 안전 구역 1회"),
		"closing drainage help restores the same result and wave recap")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	drain = game.arena
	drain.set_process(false)
	_expect(drain.foes.size() == 5 and drain.foes[0].hp == drain.foes[0].max_hp, "retry restores the guardian and its support")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	var drain_side_wave := false
	var drain_opening := false
	for frame in 6000:
		if drain.resolved:
			break
		# Let the guard show both directions before using skills that can shorten the encounter.
		if frame % 10 == 0 and not drain.counterattack_pending() and not drain.evade_war_lane() \
				and not drain.goal_active and drain_side_wave:
			if drain.war_exposed_left > 0.0 and drain.foes[0].hp > 0 and drain.order_target != drain.foes[0]:
				drain.order_attack(drain.foes[0])
			for slot in 3:
				drain.quick_cast(slot)
		drain.step(1.0 / 60.0)
		var warning := drain.active_war_lane()
		drain_side_wave = drain_side_wave or (warning.has_area() and warning.size.x < Arena.OLD_DRAIN_FIELD.size.x)
		drain_opening = drain_opening or drain.war_exposed_left > 0.0
	_expect(drain.won and drain_side_wave and drain_opening, "active dodging and targeting win after seeing the alternating axes and opening")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "추격 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == hajin_hash,
		"a failed victory save preserves Hajin's record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "화물표가 떨어져") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_old_drain_cleared"
		and FileAccess.get_sha256(game.save_path) == post_hash, "restoring the save records the cargo clue only in part two")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "옛 배수로 추격 기록", "continuing after victory offers the pursuit record")
	var drain_hash := FileAccess.get_sha256(separate_save)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var cargo_chest := game.modal.get_node_or_null("WillowCargoChest") as Control if is_instance_valid(game.modal) else null
	_expect(cargo_chest != null and _hud_has_text(game.modal, "화물표의 물결 무늬"), "the drain record opens the closed cargo hold")
	if cargo_chest == null:
		return
	_press(game.modal, "운송 전표 읽기")
	var manifest_record := game.modal.get_node("WillowCargoRecord") as Button
	_expect(manifest_record.disabled and _hud_has_text(game.modal, "상자와 화물표부터 대조")
		and FileAccess.get_sha256(separate_save) == drain_hash, "the manifest cannot be recorded without identifying the shipment")
	await _capture("sequel-willow-cargo-hold-1.532")
	for down in [true, false]:
		var cargo_tap := InputEventMouseButton.new()
		cargo_tap.button_index = MOUSE_BUTTON_LEFT
		cargo_tap.position = cargo_chest.get_global_rect().get_center()
		cargo_tap.pressed = down
		root.push_input(cargo_tap, true)
	_expect(not game.modal.has_node("WillowCargoChest") and _hud_has_text(game.modal, "물결 무늬가 일치합니다"),
		"tapping the chest reveals the shipment before recording the manifest")
	_press(game.modal, "운송 전표 읽기")
	manifest_record = game.modal.get_node("WillowCargoRecord") as Button
	_expect(not manifest_record.disabled and _hud_has_text(game.modal, "새벽 첫 종에 원본 폐기")
		and FileAccess.get_sha256(separate_save) == drain_hash, "the manifest identifies the archive and deadline without saving yet")
	await _capture("sequel-willow-cargo-open-1.532")
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	manifest_record.pressed.emit()
	_expect(_hud_has_text(game.modal, "운송 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == drain_hash,
		"failed storage leaves the chase record intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "돌아가기")
	manifest_record = game.modal.get_node("WillowCargoRecord") as Button
	_expect(not manifest_record.disabled and manifest_record.has_focus() and _hud_has_text(game.modal, "원본 폐기"),
		"returning from a save failure restores the opened crate and manifest")
	_press(game.modal, "운송 기록")
	_expect(progress.load(separate_save) == OK and progress.get_value("sequel", "checkpoint", "") == "willow_cargo_manifest_logged"
		and FileAccess.get_sha256(game.save_path) == post_hash, "recording the manifest advances only the sequel")
	var cargo_hash := FileAccess.get_sha256(separate_save)
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "회수국 화물 기록", "continuing opens the saved cargo record")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "무명 서고") and FileAccess.get_sha256(separate_save) == cargo_hash,
		"rereading the manifest does not require opening the chest again")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var archive := game.arena
	var nameless_archive_open := is_instance_valid(archive) and archive.is_nameless_archive
	_expect(nameless_archive_open, "the waybill launches the nameless archive rescue")
	if not nameless_archive_open:
		return
	archive.set_process(false)
	_expect(archive.foes.size() == 5 and archive.seal_count() == 2 and game.seal_stat.text.contains("첫 종"),
		"the rescue opens with five foes, two seals and the bell countdown")
	_expect(game.canal_seal_button.text == "위쪽 봉인으로", "the archive shortcut names the upper seal from the starting position")
	var archive_leader := archive.heroes[archive.focus]
	var archive_start := archive_leader.at
	archive_leader.at = Arena.ARCHIVE_SEALS[1]
	game._refresh_battle()
	_expect(game.canal_seal_button.text == "아래쪽 봉인으로", "the archive shortcut updates its preview when the lower seal is closer")
	archive_leader.at = archive_start
	game._refresh_battle()
	await _capture("sequel-willow-nameless-archive-1.533")
	for frame in 1900:
		if archive.resolved:
			break
		archive.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(archive.archive_bell_missed() and _hud_has_text(game.modal, "첫 종이 울렸습니다")
		and game.modal.has_node("BattleHelpButton") and FileAccess.get_sha256(separate_save) == cargo_hash,
		"no input misses the bell and keeps the manifest")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	archive = game.arena
	archive.set_process(false)
	_expect(archive.seal_count() == 2 and archive.clock < 1.0, "retry resets the seals and countdown")
	game.canal_seal_button.pressed.emit()
	game._refresh_battle()
	_expect(archive.seal_order == 0 and game.canal_seal_button.text == "위쪽 봉인 이동 중",
		"the archive shortcut moves to the named seal and keeps its destination visible")
	archive._approach_seal(1)
	var archive_guard := archive.foes[0]
	var moving_hero := archive.heroes[archive.focus]
	archive_guard.warning = 0.8
	archive_guard.warning_total = 0.8
	archive_guard.warning_radius = 32.0
	archive_guard.warning_at = moving_hero.at.move_toward(archive.goal, float(moving_hero.info.speed) * 0.8)
	game._refresh_battle()
	_expect(archive.incoming_attack(moving_hero) == null and archive.movement_route_threat() == archive_guard
		and game.impact_warning.visible and game.impact_warning_text.text.contains("경로 위험"),
		"an archive attack is announced when the moving hero would enter its range at impact")
	var stop_archive_move := game.hud.get_node_or_null("ArchiveMoveStop") as Button
	_expect(stop_archive_move != null and stop_archive_move.visible and not game.canal_seal_button.visible,
		"a safe place to stop replaces the archive seal shortcut with a stop action")
	if stop_archive_move != null:
		var previous_position := moving_hero.at
		stop_archive_move.pressed.emit()
		_expect(not archive.goal_active and archive.seal_order < 0 and moving_hero.at == previous_position
			and not game.impact_warning.visible and game.canal_seal_button.visible and game.canal_seal_button.disabled
			and game.canal_seal_button.text == "아래쪽 봉인 대기",
			"stopping holds the selected lower seal while its route remains unsafe")
		game.canal_seal_button.pressed.emit()
		_expect(not archive.goal_active, "a blocked resume does not send the hero back into the warning")
		archive_guard.warning = 0.0
		game._refresh_battle()
		_expect(not archive.goal_active and not game.canal_seal_button.disabled
			and game.canal_seal_button.text == "아래쪽 봉인 재개",
			"after danger clears the original seal can be resumed without moving automatically")
		game.canal_seal_button.pressed.emit()
		_expect(archive.seal_order == 1, "resuming keeps the selected lower seal even when the upper one is closer")
		archive_guard.warning = 0.8
		archive_guard.warning_at = moving_hero.at
		game._refresh_battle()
		_expect(not stop_archive_move.visible and archive.incoming_attack(moving_hero) == archive_guard,
			"the archive stop action is hidden when standing still would be unsafe")
		archive.move_on_ground(moving_hero.at)
		game._refresh_battle()
		var archive_evade := game.hud.get_node_or_null("ArchiveEvade") as Button
		_expect(archive_evade != null and archive_evade.visible and not game.canal_seal_button.visible,
			"the archive offers a dodge from inside the warning when a safe route is reachable")
		archive_guard.warning = 0.03
		game._refresh_battle()
		_expect(archive_evade != null and not archive_evade.visible,
			"the archive hides the dodge shortcut when it is too late to get out")
		archive_guard.warning = 0.8
		game._refresh_battle()
		if archive_evade != null:
			archive_evade.pressed.emit()
			_expect(archive.goal_active and archive.seal_order < 0 and archive.movement_route_threat() == null,
				"the archive dodge replaces the seal order with a safe route")
		archive.seek_nearest_seal()
		archive_guard.warning_at = moving_hero.at.move_toward(archive.goal, float(moving_hero.info.speed) * 0.8)
	archive.move_on_ground(moving_hero.at)
	game._refresh_battle()
	_expect(not game.impact_warning.visible and archive_guard.warning > 0.0,
		"changing the archive route clears the warning while the enemy is still preparing the attack")
	archive_guard.warning = 0.0
	game.canal_seal_button.pressed.emit()
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	var archive_secured_at := INF
	for frame in 3600:
		if archive.resolved:
			break
		if frame % 10 == 0:
			if archive.seal_count() > 0 and archive.seal_order < 0:
				archive.seek_nearest_seal()
			for slot in 3:
				archive.quick_cast(slot)
		archive.step(1.0 / 60.0)
		if is_inf(archive_secured_at) and archive.seal_count() == 0:
			archive_secured_at = archive.clock
			game._refresh_battle()
			_expect(game.seal_stat.text == "원본 확보 · 폐기 중단", "opening both seals removes the countdown from the HUD")
	_expect(archive.won and archive.foes.size() == 7 and archive_secured_at < Arena.ARCHIVE_BELL_LIMIT,
		"normal commands secure the letters and clear seven enemies")
	archive.clock = Arena.ARCHIVE_BELL_LIMIT
	_expect(not archive.archive_bell_missed(), "the bell cannot fail the rescue once both seals are open")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "구출 기록을 저장하지 못했습니다") and FileAccess.get_sha256(separate_save) == cargo_hash,
		"a blocked victory write keeps the cargo record")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "발신인과 받는 이의 이름") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_archive_rescued"
		and FileAccess.get_sha256(game.save_path) == post_hash, "victory rescues the original letters and saves only part two")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "무명 서고 구출 기록", "continuing offers the archive rescue")
	var archive_clear_hash := FileAccess.get_sha256(separate_save)
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	var return_letters_open := is_instance_valid(game.modal) and _hud_has_text(game.modal, "새벽 배달꾼 해율")
	_expect(return_letters_open and game.story_next.text == "편지 돌려주기"
		and FileAccess.get_sha256(separate_save) == archive_clear_hash, "the rescued letters reach Haeyul without writing early")
	if not return_letters_open:
		return
	DirAccess.make_dir_absolute(separate_save + ".tmp")
	game.story_next.pressed.emit()
	_expect(_hud_has_text(game.modal, "배달 기록을 저장하지 못했습니다")
		and FileAccess.get_sha256(separate_save) == archive_clear_hash, "a failed handoff save leaves the rescue intact")
	DirAccess.remove_absolute(separate_save + ".tmp")
	_press(game.modal, "다시 저장")
	_expect(_hud_has_text(game.modal, "두 사람에게 편지를 돌려줬어요") and progress.load(separate_save) == OK
		and progress.get_value("sequel", "checkpoint", "") == "willow_archive_letters_returned"
		and FileAccess.get_sha256(game.save_path) == post_hash, "retry brings back both replies and records only the sequel")
	await _capture("sequel-willow-letters-returned-1.534")
	var return_letters_hash := FileAccess.get_sha256(separate_save)
	_press(game.modal, "하진의 답장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "내 이름이 적힌 편지") and game.story_next.text == "답장 목록",
		"Hajin can be read first and return to the list")
	game.story_next.pressed.emit()
	_press(game.modal, "선재의 답장")
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "저녁을 해 놓고 기다릴게") and FileAccess.get_sha256(separate_save) == return_letters_hash,
		"reading a reply does not write to the save")
	game._resume_sequel_checkpoint()
	await SceneWait.after_preparation(game)
	_expect(game.village_next.text == "돌아온 편지 기록", "continuing offers the returned letters")
	game.village_next.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(_hud_has_text(game.modal, "두 사람에게 편지를 돌려줬어요") and FileAccess.get_sha256(separate_save) == return_letters_hash,
		"the returned letters reopen without repeating the handoff")
	game.story_next.pressed.emit()
	await SceneWait.after_preparation(game)
	(game.hud.get_node("WillowPracticeShortcut") as Button).pressed.emit()
	_expect(_hud_has_text(game.modal, "2편 전투 다시하기") and game.modal.has_node("sequel_willow_sand_crew_rescue")
		and not game.modal.has_node("sequel_willow_nameless_archive"), "the expanded list opens on the Eunsorae tab")
	var prior_art_target := game.next_scene_to_prepare
	_press(game.modal, "후반 전투")
	var late_areas := ["sequel_willow_haeon_defense", "sequel_willow_upstream_gate", "sequel_willow_old_drain", "sequel_willow_nameless_archive"]
	_expect(late_areas.all(func(area: String) -> bool: return game.modal.has_node(area))
		and not game.modal.has_node("sequel_willow_sand_crew_rescue"), "the late tab offers four additional completed fights")
	var original_safe := Vector4(game.safe_l, game.safe_t, game.safe_r, game.safe_b)
	game.safe_l = 150.0
	game.safe_t = 105.0
	game.safe_r = 130.0
	game.safe_b = 112.0
	game._open_willow_practice(true)
	var safe_region := Rect2(150, 105, 1000, 503)
	var hit_areas: Array[Rect2] = []
	var separate_hits := true
	for child in game.modal.get_children():
		if child is Button:
			var bounds: Rect2 = child.get_global_rect()
			separate_hits = separate_hits and safe_region.encloses(bounds) and bounds.size.y >= 48.0
			for other in hit_areas:
				separate_hits = separate_hits and not bounds.intersects(other)
			hit_areas.append(bounds)
	_expect(hit_areas.size() == 9 and separate_hits, "all late practice touch targets stay separate inside the mobile safe area")
	game.safe_l = original_safe.x
	game.safe_t = original_safe.y
	game.safe_r = original_safe.z
	game.safe_b = original_safe.w
	game._open_willow_practice(true)
	var shared_late_art := game._scene_art_paths(Game.WILLOW_LATE_PRACTICE_ART)
	_expect(game.next_scene_to_prepare == Game.WILLOW_LATE_PRACTICE_ART and not shared_late_art.is_empty()
		and shared_late_art.all(func(path: String) -> bool: return not path.begins_with("res://assets/backdrops/")),
		"late practice preloads shared art without retaining four full backdrops")
	_press(game.modal, "은모래")
	_expect(game.next_scene_to_prepare == prior_art_target, "leaving the late tab restores the previous preparation target")
	_press(game.modal, "후반 전투")
	await _capture("sequel-willow-late-practice-1.535")
	var pending_archive_entry := game.modal.get_node("sequel_willow_nameless_archive") as Button
	pending_archive_entry.pressed.emit()
	var preparing_archive := is_instance_valid(game.modal) and game.modal.name == Game.BATTLE_PREPARATION_MODAL
	_expect(preparing_archive, "cold archive selection opens a cancelable preparation screen")
	if not preparing_archive:
		return
	var archive_preparation := game.modal
	var preparation_back := root.gui_get_focus_owner() as Button
	var back_tap := InputEventMouseButton.new()
	back_tap.position = preparation_back.get_global_rect().get_center()
	back_tap.button_index = MOUSE_BUTTON_LEFT
	back_tap.pressed = true
	root.push_input(back_tap, true)
	var archive_area := Game.SequelPrologue.WILLOW_NAMELESS_ARCHIVE
	var archive_art_paths := game._scene_art_paths(archive_area)
	var archive_art_ready := false
	var archive_art_deadline := Time.get_ticks_msec() + 5000
	while is_instance_valid(archive_preparation) and game.modal == archive_preparation and Time.get_ticks_msec() < archive_art_deadline:
		archive_art_ready = game.prepared_scene == archive_area and game.scene_art_queue.is_empty() and not game.scene_art_requests.any(
			func(path: String) -> bool: return path in archive_art_paths)
		if archive_art_ready:
			break
		await process_frame
	# Give the preparation screen a frame to act on ready art while the button is still down.
	await process_frame
	var held_preparation := is_instance_valid(archive_preparation) and game.modal == archive_preparation
	_expect(archive_art_ready and held_preparation and preparation_back.button_pressed
		and game.stage == Game.SequelPrologue.BRIDGE_RECALL,
		"holding the preparation back button takes priority over ready battle art")
	back_tap.pressed = false
	root.push_input(back_tap, true)
	if not held_preparation:
		return
	pending_archive_entry = game.modal.get_node_or_null("sequel_willow_nameless_archive") as Button
	_expect(pending_archive_entry != null and pending_archive_entry.has_focus()
		and FileAccess.get_sha256(separate_save) == return_letters_hash,
		"canceling preparation restores the archive selection and story save")
	game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
	var bridge_shortcut := game.hud.get_node("WillowPracticeShortcut") as Button
	_expect(not is_instance_valid(game.modal) and bridge_shortcut.has_focus(),
		"system back after canceling preparation returns to the bridge shortcut")
	bridge_shortcut.pressed.emit()
	_expect(game.modal.has_node("sequel_willow_nameless_archive")
		and game.next_scene_to_prepare == Game.WILLOW_LATE_PRACTICE_ART,
		"reopening practice from the bridge remembers the late tab after canceling")
	for late_area: String in late_areas.slice(0, 3):
		var late_entry := game.modal.get_node(late_area) as Button
		late_entry.pressed.emit()
		await SceneWait.after_preparation(game)
		var late_battle := game.arena
		var late_practice_open := is_instance_valid(late_battle) and game.stage == late_area and game.replay_mode
		_expect(late_practice_open, "launching late practice enters " + late_area)
		if not late_practice_open:
			return
		late_battle.set_process(false)
		if late_battle.is_haeon_defense:
			late_battle.wave = 2
			late_battle.sequel_lamp_hits = 0
		elif late_battle.is_upstream_gate:
			late_battle._approach_seal(0)
			late_battle._open_seal()
			for hero in late_battle.heroes:
				hero.hp = 0
		else:
			var drain_guard := late_battle.foes[0]
			var top_half := Arena.OLD_DRAIN_FIELD
			top_half.size.y *= 0.5
			var drain_leader := late_battle.heroes[late_battle.focus]
			drain_guard.attacks = 2
			drain_guard.warning_power = 2
			drain_guard.warning_lane = top_half
			drain_leader.at = top_half.get_center()
			late_battle._release_war_sweep(drain_guard)
			drain_guard.warning_lane = top_half
			drain_leader.at.y = Arena.OLD_DRAIN_FIELD.end.y - 5.0
			late_battle._release_war_sweep(drain_guard)
			late_battle.clock = 12.0
			for foe in late_battle.foes:
				foe.hp = 0
		late_battle.step(1.0 / 60.0)
		await create_timer(0.9).timeout
		if late_battle.is_haeon_defense:
			_expect(_hud_has_text(game.modal, "접안장 등불이 꺼졌습니다") and _hud_has_text(game.modal, "남은 불씨 0/3 · 습격 2/2"),
				"the defense recap reports when the last flame was lost")
		elif late_battle.is_upstream_gate:
			_expect(_hud_has_text(game.modal, "표지등 1/2 점등"), "the gate recap identifies incomplete lighting")
		else:
			_expect(_hud_has_text(game.modal, "파동 안전 구역 1회 · 피격 1회") and _hud_has_text(game.modal, "이번 기록 12.0초"),
				"the drainage recap separates attacks avoided or taken from the clear time")
			await _capture("sequel-willow-drain-tactics-result-1.537")
		_press(game.modal, "전투 선택")
		await SceneWait.after_preparation(game)
	var archive_entry := game.modal.get_node("sequel_willow_nameless_archive") as Button
	archive_entry.pressed.emit()
	await SceneWait.after_preparation(game)
	var practice_archive := game.arena
	_expect(is_instance_valid(practice_archive) and practice_archive.is_nameless_archive and game.replay_mode,
		"the archive opens as a practice battle")
	if not is_instance_valid(practice_archive):
		return
	practice_archive.set_process(false)
	practice_archive._approach_seal(0)
	practice_archive._open_seal()
	practice_archive.clock = Arena.ARCHIVE_BELL_LIMIT
	practice_archive.step(1.0 / 60.0)
	_expect(game.next_scene_to_prepare == Game.SequelPrologue.BRIDGE_RECALL,
		"bridge practice prepares the bridge as soon as battle ends")
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "첫 종이 울렸습니다") and game.modal.has_node("BattleHelpButton"),
		"the practice defeat retains the archive's time limit and help")
	_expect(_hud_has_text(game.modal, "봉인 해제 1/2") and not game.replay_best_times.has("sequel_willow_nameless_archive"),
		"an incomplete attempt shows its progress without setting a record")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	practice_archive = game.arena
	practice_archive.set_process(false)
	_expect(practice_archive.archive_letters_secured_at < 0.0, "retry clears the previous rescue time")
	practice_archive.clock = 8.5
	practice_archive._approach_seal(1)
	practice_archive._open_seal()
	_expect(practice_archive.archive_letters_secured_at < 0.0, "the first seal does not count as securing the letters")
	practice_archive.clock = 12.0
	practice_archive._approach_seal(0)
	practice_archive._open_seal()
	for hero in practice_archive.heroes:
		hero.hp = 0
	practice_archive.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "원본 확보 후 남은 적에게 밀렸습니다")
		and _hud_has_text(game.modal, "원본 확보 12.0초 · 첫 종까지 18.0초 남음"),
		"defeat after both seals reports the timed objective as completed")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	practice_archive = game.arena
	practice_archive.set_process(false)
	practice_archive.clock = 12.0
	for index in 2:
		practice_archive._approach_seal(index)
		practice_archive._open_seal()
	practice_archive.clock = 18.0
	for foe in practice_archive.foes:
		foe.hp = 0
	var record_settings_before := FileAccess.get_file_as_bytes(game.settings_path)
	var blocked_record_temp := game.settings_path + ".tmp"
	_expect(DirAccess.make_dir_absolute(blocked_record_temp) == OK, "the archive record save can be blocked in isolation")
	practice_archive.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "원본 확보 12.0초 · 첫 종까지 18.0초 남음")
		and _hud_has_text(game.modal, "이번 기록 18.0초") and _hud_has_text(game.modal, "첫 기록"),
		"victory separates the objective split from the total and first clear record")
	var record_save := game.modal.get_node_or_null("ReplayRecordSave") as Button
	_expect(record_save != null and record_save.has_focus() and game.settings_dirty,
		"a failed best time save offers a focused retry from the same result")
	if record_save != null:
		record_save.pressed.emit()
	_expect(game.settings_dirty and FileAccess.get_file_as_bytes(game.settings_path) == record_settings_before,
		"retrying while storage is blocked preserves the prior settings")
	await _capture("sequel-willow-archive-rescue-time-1.536")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	practice_archive = game.arena
	practice_archive.set_process(false)
	practice_archive.clock = Arena.ARCHIVE_BELL_LIMIT
	practice_archive.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "전투 실패") and game.modal.has_node("ReplayRecordSave")
		and game.modal.has_node("BattleHelpButton"),
		"a later defeat still offers to save the earlier best alongside battle help")
	_press(game.modal, "전투 선택")
	await SceneWait.after_preparation(game)
	var returned_archive_entry := game.modal.get_node_or_null("sequel_willow_nameless_archive") as Button
	var list_save := game.modal.get_node_or_null("ReplayRecordSave") as Button
	_expect(list_save != null and _hud_has_text(game.modal, "최고 18.0초 · 저장 대기")
		and returned_archive_entry.accessibility_description.contains("저장 대기"),
		"the list distinguishes the unsaved best and offers a retry")
	DirAccess.remove_absolute(blocked_record_temp)
	if list_save != null:
		list_save.grab_focus()
		list_save.pressed.emit()
	var saved_archive_record := ConfigFile.new()
	_expect(list_save != null and list_save.disabled and list_save.text == "최고 기록 저장됨"
		and not game.settings_dirty and not _hud_has_text(game.modal, "저장 대기")
		and not returned_archive_entry.accessibility_description.contains("저장 대기")
		and saved_archive_record.load(game.settings_path) == OK
		and saved_archive_record.get_value("battle_replay_times", Game.SequelPrologue.WILLOW_NAMELESS_ARCHIVE, 0) == 180,
		"the list saves the earlier best and refreshes the record in place")
	_expect(returned_archive_entry != null and returned_archive_entry.has_focus()
		and FileAccess.get_sha256(separate_save) == return_letters_hash and FileAccess.get_sha256(game.save_path) == post_hash,
		"leaving late practice restores the correct tab and preserves both saves")
	game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
	var returned_shortcut := game.hud.get_node("WillowPracticeShortcut") as Button
	_expect(not is_instance_valid(game.modal) and returned_shortcut.has_focus(),
		"system back after the result returns to the bridge shortcut")
	game.go("title", false)
	var expanded_practice := game.hud.get_node("TitleWillowPractice") as Button
	_expect(expanded_practice.text == "2편 전투 연습", "the title shortcut reflects the expanded list")
	expanded_practice.pressed.emit()
	_expect(game.stage == "title" and game.modal.has_node("sequel_willow_nameless_archive"),
		"reopening practice from title remembers the late tab in the same session")
	_press(game.modal, "타이틀로")
	_expect(game.next_scene_to_prepare != Game.WILLOW_LATE_PRACTICE_ART and expanded_practice.has_focus(),
		"closing late practice from title releases the preload target and returns focus")
	expanded_practice.pressed.emit()
	_press(game.modal, "은모래")
	_press(game.modal, "타이틀로")
	expanded_practice.pressed.emit()
	_expect(game.modal.has_node("sequel_willow_sand_crew_rescue")
		and not game.modal.has_node("sequel_willow_nameless_archive")
		and FileAccess.get_sha256(separate_save) == return_letters_hash and FileAccess.get_sha256(game.save_path) == post_hash,
		"switching to Eunsorae remembers that tab without writing either story save")
	_press(game.modal, "추가 전투")
	var has_added := game.modal.has_node("sequel_observatory_defense")
	_expect(has_added and game.modal.has_node("sequel_return_post_guard") and not game.modal.has_node("sequel_salt_cargo_escort"),
		"the added tab opens the first four battles in story order")
	if not has_added:
		return
	_expect(_hud_has_text(game.modal, "‘이나 · 도약 끊기’로 등불 지키기") and _hud_has_text(game.modal, "안전 구역으로 → 수호기 공격")
		and _hud_has_text(game.modal, "‘뒤쪽 사수 지정’") and _hud_has_text(game.modal, "표지등 점등 → 같은 쪽 ‘공격’"),
		"the first added practice page names the four controls players can rehearse")
	await _capture("sequel-added-practice-1.617")
	await _capture("sequel-practice-controls-1.632")
	var page_control_position: Vector2 = game.modal.get_node("AddedPracticeNext").position
	game.modal.get_node("AddedPracticeNext").pressed.emit()
	_expect(game.modal.has_node("sequel_salt_cargo_escort") and game.modal.has_node("sequel_drydock_escape")
		and not game.modal.has_node("sequel_observatory_defense"), "the next page exposes four different encounters")
	_expect(_hud_has_text(game.modal, "수레 공격자 지정") and _hud_has_text(game.modal, "‘이나 · 파문 끊기’")
		and _hud_has_text(game.modal, "파동 끊기 또는 안전 지대로") and _hud_has_text(game.modal, "방패 뒤로 → 안쪽 사수 공격"),
		"the second practice page names escort, interrupt and flank controls")
	game.modal.get_node("AddedPracticeNext").pressed.emit()
	var added_last := game.modal.get_node_or_null("sequel_midnight_quay_pursuit") as Button
	_expect(added_last != null and game.modal.get_node("AddedPracticeNext").disabled
		and game.modal.get_node("AddedPracticeNext").position == page_control_position,
		"the final page offers the ninth added encounter with stable page controls")
	if added_last == null:
		return
	_expect(added_last.accessibility_description.contains("돌진 피하기 → 달음꾼 공격")
		and _hud_has_text(game.modal, "돌진 피하기 → 달음꾼 공격"), "the final practice hint matches its accessible description")
	added_last.pressed.emit()
	await SceneWait.after_preparation(game)
	var new_replay := game.arena
	_expect(is_instance_valid(new_replay) and new_replay.is_midnight_quay_pursuit and game.replay_mode,
		"a new battle launches through the existing practice route")
	if not is_instance_valid(new_replay):
		return
	new_replay.set_process(false)
	game._pause()
	_expect(not game.modal.has_node("SequelPauseReturnToSave") and game.modal.get_node("SecondaryAction").text == "전투 선택",
		"practice pause keeps the shortcut to battle selection")
	_press(game.modal, "계속하기")
	new_replay.set_process(false)
	for hero in new_replay.heroes:
		new_replay._deal(hero, hero.hp + 10000, "달음꾼의 돌진")
	new_replay.step(1.0 / 60.0)
	await create_timer(0.9).timeout
	_expect(_hud_has_text(game.modal, "달음꾼의 돌진") and _hud_has_text(game.modal, "제동하는 동안 반격하세요"),
		"the added practice defeat displays the fatal attack and its retry tactic")
	_expect(game.modal.has_node("ReplayTime") and game.modal.has_node("BattleHelpButton"),
		"the practice recap keeps its time and guide beside the tactic")
	await _capture("sequel-added-practice-defeat-1.619")
	_press(game.modal, "다시 도전")
	await SceneWait.after_preparation(game)
	new_replay = game.arena
	new_replay.set_process(false)
	new_replay.clock = 28.7
	for foe in new_replay.foes:
		foe.hp = 0
	new_replay.step(1.0 / 60.0)
	_expect(not game.page.has_node("SequelVictoryBanner"), "the practice victory omits the story route banner")
	await create_timer(0.9).timeout
	_press(game.modal, "전투 선택")
	await SceneWait.after_preparation(game)
	_expect(game.modal.has_node("Record_sequel_midnight_quay_pursuit")
		and root.gui_get_focus_owner() == game.modal.get_node_or_null("sequel_midnight_quay_pursuit")
		and FileAccess.get_sha256(separate_save) == return_letters_hash and FileAccess.get_sha256(game.save_path) == post_hash,
		"returning from the ninth battle restores its page and focus, records the time and preserves both stories")
	game.modal.get_node("AddedPracticePrevious").pressed.emit()
	var drydock_id := "sequel_drydock_escape"
	var drydock_row := game.modal.get_node_or_null(drydock_id) as Button
	_expect(drydock_row != null, "paging back keeps the four encounters on page two")
	if drydock_row == null:
		return
	drydock_row.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.stage == drydock_id and game.replay_mode, "the remembered row is established by entering its battle")
	if game.stage != drydock_id or not game.replay_mode:
		return
	game._pause()
	_press(game.modal, "전투 선택")
	_press(game.modal, "전투 선택")
	await SceneWait.after_preparation(game)
	_press(game.modal, "타이틀로")
	(game.hud.get_node("TitleWillowPractice") as Button).pressed.emit()
	var recalled := game.modal.get_node_or_null(drydock_id) as Button
	_expect(recalled != null and recalled.has_focus() and game.last_added_practice_page == 1,
		"reopening added practice focuses the last played non-first row on its page")
	await _capture("sequel-practice-last-row-1.633")
	game.modal.get_node("AddedPracticePrevious").pressed.emit()
	_expect(game.modal.has_node("sequel_observatory_defense") and not game.modal.has_node(drydock_id)
		and game.last_added_practice_page == 0, "explicit paging does not jump back to the remembered battle")

func _press(modal: Control, caption: String) -> void:
	for child in modal.get_children():
		if child is Button and child.text == caption:
			child.pressed.emit()
			break

func _hud_has_text(hud: Control, phrase: String) -> bool:
	for child in hud.get_children():
		if child is Label and child.text.contains(phrase):
			return true
	return false

func _capture(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" not in args and not ("--capture-briefing" in args and name.begins_with("live-briefing-")) \
			and not ("--capture-post-stop" in args and name == "post-approach-stop-1.296") \
			and not ("--capture-sequel" in args and name.begins_with("sequel-")) \
			and not ("--capture-observatory-interrupt" in args and name == "sequel-observatory-lamp-interrupt-1.630") \
			and not ("--capture-drydock-gunner" in args and name == "sequel-drydock-gunner-target-1.629") \
			and not ("--capture-post-lamp-attack" in args and name == "sequel-return-post-lamp-attack-1.628") \
			and not ("--capture-salt-escort-target" in args and name == "sequel-salt-escort-target-1.627") \
			and not ("--capture-quay-counter" in args and name == "sequel-midnight-quay-counter-1.626") \
			and not ("--capture-gallery-counter" in args and name == "sequel-gallery-counter-1.625") \
			and not ("--capture-tower-interrupt" in args and name == "sequel-tower-wave-interrupt-1.624") \
			and not ("--capture-buoy-interrupt" in args and name == "sequel-buoy-wave-interrupt-1.623") \
			and not ("--capture-mooring-target" in args and name == "sequel-mooring-archer-target-1.622") \
			and not ("--capture-pause-return" in args and name == "sequel-pause-return-to-save-1.621") \
			and not ("--capture-sequel-victory" in args and name == "sequel-victory-observatory-1.620") \
			and not ("--capture-added-defeat" in args and name in ["sequel-mooring-defeat-1.619", "sequel-added-practice-defeat-1.619"]) \
			and not ("--capture-battle-entry" in args and name.begins_with("sequel-battle-entry-")) \
			and not ("--capture-mooring-patrol" in args and name == "sequel-mooring-patrol-1.608") \
			and not ("--capture-sequel-willow-sand-family-mail" in args and name.begins_with("sequel-willow-sand-family-mail-")) \
			and not ("--capture-sequel-willow-sand-mail-departure" in args and name.begins_with("sequel-willow-sand-mail-departure-")) \
			and not ("--capture-sequel-willow-sand-mail-reply" in args and name.begins_with("sequel-willow-sand-mail-reply-")) \
			and not ("--capture-sequel-willow-sand-reply-handoff" in args and name.begins_with("sequel-willow-sand-reply-handoff-")) \
			and not ("--capture-sequel-willow-sand-family-reunion" in args and name.begins_with("sequel-willow-sand-family-reunion-")) \
			and not ("--capture-sequel-willow-sand-west-quay" in args and name.begins_with("sequel-willow-sand-west-quay-")) \
			and not ("--capture-sequel-willow-sand-west-quay-signal" in args and name.begins_with("sequel-willow-sand-west-quay-signal-")) \
			and not ("--capture-sequel-willow-sand-inner-berth" in args and name.begins_with("sequel-willow-sand-inner-berth-")) \
			and not ("--capture-sequel-willow-sand-dark-gate" in args and name.begins_with("sequel-willow-sand-dark-gate-")) \
			and not ("--capture-sequel-willow-sand-missing-boat" in args and name.begins_with("sequel-willow-sand-missing-boat-")) \
			and not ("--capture-sequel-willow-sand-crew-rescue" in args and name.begins_with("sequel-willow-sand-crew-rescue-")) \
			and not ("--capture-sequel-willow-sand-crew-handoff" in args and name.begins_with("sequel-willow-sand-crew-handoff-")) \
			and not ("--capture-sequel-willow-sand-repair-cargo" in args and name.begins_with("sequel-willow-sand-repair-cargo-")) \
			and not ("--capture-sequel-willow-sand-gate-repair" in args and name.begins_with("sequel-willow-sand-gate-repair-")) \
			and not ("--capture-sequel-willow-sand-gate-trial" in args and name.begins_with("sequel-willow-sand-gate-trial-")) \
			and not ("--capture-sequel-willow-sand-route-reopened" in args and name.begins_with("sequel-willow-sand-route-reopened-")) \
			and not ("--capture-sequel-willow-sand-regular-post" in args and name.begins_with("sequel-willow-sand-regular-post-")) \
			and not ("--capture-sequel-willow-sand-north-post" in args and name.begins_with("sequel-willow-sand-north-post-")) \
			and not ("--capture-sequel-willow-sand-post-roundtrip" in args and name.begins_with("sequel-willow-sand-post-roundtrip-")) \
			and not ("--capture-sequel-willow-sand-practice" in args and name.begins_with("sequel-willow-sand-practice-")) \
			and not ("--capture-sequel-willow-sand-practice-times" in args and name.begins_with("sequel-willow-sand-practice-times-")) \
			and not ("--capture-sequel-willow-sand-practice-shortcut" in args and name == "sequel-willow-sand-practice-shortcut-1.510") \
			and not ("--capture-sequel-willow-practice-first-unlock" in args and name == "sequel-willow-practice-first-unlock-1.511") \
			and not ("--capture-sequel-willow-title-practice" in args and name == "sequel-willow-title-practice-1.512") \
			and not ("--capture-sequel-title-continue" in args and name == "sequel-title-continue-1.513") \
			and not ("--capture-sequel-pause-checkpoint" in args and name == "sequel-pause-checkpoint-1.514") \
			and not ("--capture-sequel-willow-battle-guide" in args and name == "sequel-willow-practice-battle-guide-1.515") \
			and not ("--capture-sequel-willow-defeat-help" in args and name == "sequel-willow-defeat-help-1.516") \
			and not ("--capture-sequel-willow-crew-objective" in args and name == "sequel-willow-crew-objective-1.517") \
			and not ("--capture-sequel-willow-buoy-guard" in args and name == "sequel-willow-buoy-guard-1.518") \
			and not ("--capture-sequel-willow-quay-water-shot" in args and name == "sequel-willow-quay-water-shot-1.519") \
			and not ("--capture-sequel-willow-practice-rows" in args and name == "sequel-willow-practice-rows-1.520") \
			and not ("--capture-sequel-willow-practice-return-focus" in args and name == "sequel-willow-practice-return-focus-1.521") \
			and not ("--capture-sequel-willow-third-light" in args and name == "sequel-willow-third-light-1.522") \
			and not ("--capture-sequel-willow-old-landing" in args and name == "sequel-willow-old-landing-1.523") \
			and not ("--capture-sequel-willow-haeon-dawn" in args and name == "sequel-willow-haeon-dawn-1.524") \
			and not ("--capture-sequel-willow-haeon-defense" in args and name == "sequel-willow-haeon-defense-1.525") \
			and not ("--capture-sequel-willow-bridge-emblem" in args and name == "sequel-willow-bridge-emblem-1.526") \
			and not ("--capture-sequel-willow-bridge-postbox" in args and name == "sequel-willow-bridge-postbox-1.527") \
			and not ("--capture-sequel-willow-east-mill" in args and name.begins_with("sequel-willow-east-mill-")) \
			and not ("--capture-sequel-willow-upstream-gate" in args and name == "sequel-willow-upstream-gate-1.529") \
			and not ("--capture-sequel-willow-hajin-crossing" in args and name.begins_with("sequel-willow-hajin-")) \
			and not ("--capture-sequel-willow-old-drain" in args and name == "sequel-willow-old-drain-1.531") \
			and not ("--capture-sequel-willow-cargo" in args and name.begins_with("sequel-willow-cargo-") and name.ends_with("-1.532")) \
			and not ("--capture-sequel-willow-nameless-archive" in args and name == "sequel-willow-nameless-archive-1.533") \
			and not ("--capture-sequel-willow-letters-returned" in args and name == "sequel-willow-letters-returned-1.534") \
			and not ("--capture-sequel-willow-late-practice" in args and name == "sequel-willow-late-practice-1.535") \
			and not ("--capture-sequel-willow-archive-rescue-time" in args and name == "sequel-willow-archive-rescue-time-1.536") \
			and not ("--capture-sequel-willow-drain-tactics-result" in args and name == "sequel-willow-drain-tactics-result-1.537") \
			and not ("--capture-sequel-gate" in args and name.begins_with("sequel-gate-")) \
			and not ("--capture-sequel-homecoming" in args and name.begins_with("sequel-homecoming-")) \
			and not ("--capture-sequel-harbor" in args and name.begins_with("sequel-harbor-")) \
			and not ("--capture-sequel-chart" in args and name.begins_with("sequel-chart-")) \
			and not ("--capture-sequel-voyage" in args and name.begins_with("sequel-voyage-")) \
			and not ("--capture-sequel-bell" in args and name.begins_with("sequel-bell-")) \
			and not ("--capture-sequel-erased-house" in args and name.begins_with("sequel-erased-house-")) \
			and not ("--capture-sequel-waterway-archive" in args and name.begins_with("sequel-waterway-archive-")) \
			and not ("--capture-sequel-inspection-walkway" in args and name.begins_with("sequel-inspection-walkway-")) \
			and not ("--capture-sequel-observatory" in args and name.begins_with("sequel-observatory-")) \
			and not ("--capture-observatory-defense" in args and name == "sequel-observatory-defense-1.613") \
			and not ("--capture-sequel-rescue" in args and name.begins_with("sequel-rescue-")) \
			and not ("--capture-sequel-first-reply" in args and name.begins_with("sequel-first-reply-")) \
			and not ("--capture-sequel-blue-bridge" in args and name.begins_with("sequel-blue-bridge-")) \
			and not ("--capture-sequel-pillar-mailbox" in args and name.begins_with("sequel-pillar-mailbox-")) \
			and not ("--capture-sequel-customs-proof" in args and name.begins_with("sequel-customs-")) \
			and not ("--capture-customs-gallery-guard" in args and name == "sequel-customs-gallery-guard-1.616") \
			and not ("--capture-practice-last-row" in args and name == "sequel-practice-last-row-1.633") \
			and not ("--capture-practice-controls" in args and name == "sequel-practice-controls-1.632") \
			and not ("--capture-added-practice" in args and name == "sequel-added-practice-1.617") \
			and not ("--capture-sequel-old-beacon" in args and name.begins_with("sequel-old-beacon-")) \
			and not ("--capture-sequel-outer-mail" in args and name.begins_with("sequel-outer-mail-")) \
			and not ("--capture-sequel-outer-reply" in args and name.begins_with("sequel-outer-reply-")) \
			and not ("--capture-sequel-outer-search" in args and name.begins_with("sequel-outer-search-")) \
			and not ("--capture-sequel-lost-bell" in args and name.begins_with("sequel-lost-bell-")) \
			and not ("--capture-sequel-south-cave" in args and name.begins_with("sequel-south-cave-")) \
			and not ("--capture-sequel-refuge-lock" in args and name.begins_with("sequel-refuge-lock-")) \
			and not ("--capture-sequel-refuge-dawn" in args and name.begins_with("sequel-refuge-dawn-")) \
			and not ("--capture-sequel-north-sluice" in args and name.begins_with("sequel-north-sluice-")) \
			and not ("--capture-sequel-fourth-wharf" in args and name.begins_with("sequel-fourth-wharf-")) \
			and not ("--capture-sequel-sealed-warehouse" in args and name.begins_with("sequel-sealed-warehouse-")) \
			and not ("--capture-sequel-bureau" in args and name.begins_with("sequel-bureau-")) \
			and not ("--capture-sequel-bureau-press" in args and name.begins_with("sequel-bureau-press-")) \
			and not ("--capture-sequel-central-tide" in args and name.begins_with("sequel-central-tide-")) \
			and not ("--capture-sequel-blue-bridge-recall" in args and name.begins_with("sequel-blue-bridge-recall-")) \
			and not ("--capture-sequel-incoming-ledger" in args and name.begins_with("sequel-incoming-ledger-")) \
			and not ("--capture-sequel-transport-mooring" in args and name.begins_with("sequel-transport-mooring-")) \
			and not ("--capture-sequel-north-buoy" in args and name.begins_with("sequel-north-buoy-")) \
			and not ("--capture-sequel-sunken-post" in args and name.begins_with("sequel-sunken-post-")) \
			and not ("--capture-sequel-return-post-route" in args and name.begins_with("sequel-return-post-route-")) \
			and not ("--capture-return-post-guard" in args and name == "sequel-return-post-guard-1.614") \
			and not ("--capture-sequel-coastal-dispatch" in args and name.begins_with("sequel-coastal-dispatch-")) \
			and not ("--capture-sequel-east-warehouse" in args and name.begins_with("sequel-east-warehouse-")) \
			and not ("--capture-sequel-repair-workshop" in args and name.begins_with("sequel-repair-workshop-")) \
			and not ("--capture-sequel-alley-drain" in args and name.begins_with("sequel-alley-drain-")) \
			and not ("--capture-sequel-coastal-register" in args and name.begins_with("sequel-coastal-register-")) \
			and not ("--capture-sequel-coastal-replies" in args and name.begins_with("sequel-coastal-replies-")) \
			and not ("--capture-sequel-north-salt-road" in args and name.begins_with("sequel-north-salt-road-")) \
			and not ("--capture-sequel-salt-village" in args and name.begins_with("sequel-salt-village-")) \
			and not ("--capture-sequel-salt-ledger" in args and name.begins_with("sequel-salt-ledger-")) \
			and not ("--capture-sequel-windbreak-pier" in args and name.begins_with("sequel-windbreak-pier-")) \
			and not ("--capture-sequel-white-gate" in args and name.begins_with("sequel-white-gate-")) \
			and not ("--capture-sequel-white-control" in args and name.begins_with("sequel-white-control-")) \
			and not ("--capture-sequel-salt-supply" in args and name.begins_with("sequel-salt-supply-")) \
			and not ("--capture-sequel-salt-cargo" in args and name.begins_with("sequel-salt-cargo-")) \
			and not ("--capture-sequel-salt-map" in args and name.begins_with("sequel-salt-map-")) \
			and not ("--capture-sequel-salt-post" in args and name.begins_with("sequel-salt-post-")) \
			and not ("--capture-sequel-coastal-receipt" in args and name.begins_with("sequel-coastal-receipt-")) \
			and not ("--capture-sequel-west-chart" in args and name.begins_with("sequel-west-chart-")) \
			and not ("--capture-sequel-chart-plate" in args and name.begins_with("sequel-chart-plate-")) \
			and not ("--capture-sequel-chart-dispatch" in args and name.begins_with("sequel-chart-dispatch-")) \
			and not ("--capture-sequel-west-reef" in args and name.begins_with("sequel-west-reef-")) \
			and not ("--capture-sequel-west-cave" in args and name.begins_with("sequel-west-cave-")) \
			and not ("--capture-sequel-west-buoy" in args and name.begins_with("sequel-west-buoy-")) \
			and not ("--capture-west-buoy-guard" in args and name == "sequel-west-buoy-guard-1.615") \
			and not ("--capture-sequel-west-seal" in args and name.begins_with("sequel-west-seal-")) \
			and not ("--capture-sequel-west-observatory" in args and name.begins_with("sequel-west-observatory-")) \
			and not ("--capture-sequel-west-signal" in args and name.begins_with("sequel-west-signal-")) \
			and not ("--capture-sequel-west-keeper" in args and name.begins_with("sequel-west-keeper-")) \
			and not ("--capture-sequel-west-cylinder" in args and name.begins_with("sequel-west-cylinder-")) \
			and not ("--capture-sequel-west-sandbar" in args and name.begins_with("sequel-west-sandbar-")) \
			and not ("--capture-sequel-west-warden" in args and name.begins_with("sequel-west-warden-")) \
			and not ("--capture-sequel-west-transmitter" in args and name.begins_with("sequel-west-transmitter-")) \
			and not ("--capture-west-warning-guard" in args and name == "sequel-west-warning-guard-1.611") \
			and not ("--capture-sequel-west-ship-warning" in args and name.begins_with("sequel-west-ship-warning-")) \
			and not ("--capture-sequel-west-captain" in args and name.begins_with("sequel-west-captain-")) \
			and not ("--capture-sequel-west-voyage-log" in args and name.begins_with("sequel-west-voyage-log-")) \
			and not ("--capture-sequel-west-relay" in args and name.begins_with("sequel-west-relay-")) \
			and not ("--capture-sequel-black-anchor" in args and name.begins_with("sequel-black-anchor-")) \
			and not ("--capture-sequel-east-work-pier" in args and name.begins_with("sequel-east-work-pier-")) \
			and not ("--capture-sequel-east-rig-dispatch" in args and name.begins_with("sequel-east-rig-dispatch-")) \
			and not ("--capture-sequel-twin-channel" in args and name.begins_with("sequel-twin-channel-")) \
			and not ("--capture-sequel-workboat-tail" in args and name.begins_with("sequel-workboat-tail-")) \
			and not ("--capture-sequel-shipyard-lookout" in args and name.begins_with("sequel-shipyard-lookout-")) \
			and not ("--capture-sequel-drydock-lantern" in args and name.begins_with("sequel-drydock-lantern-")) \
			and not ("--capture-drydock-escape" in args and name == "sequel-drydock-escape-1.609") \
			and not ("--capture-salt-cargo-escort" in args and name == "sequel-salt-cargo-escort-1.610") \
			and not ("--capture-sequel-tidal-channel" in args and name.begins_with("sequel-tidal-channel-")) \
			and not ("--capture-sequel-towpath-cart" in args and name.begins_with("sequel-towpath-cart-")) \
			and not ("--capture-sequel-three-bell-gate" in args and name.begins_with("sequel-three-bell-gate-")) \
			and not ("--capture-sequel-bell-archive" in args and name.begins_with("sequel-bell-archive-")) \
			and not ("--capture-sequel-central-tower" in args and name.begins_with("sequel-central-tower-")) \
			and not ("--capture-sequel-midnight-quay" in args and name.begins_with("sequel-midnight-quay-")) \
			and not ("--capture-midnight-quay-pursuit" in args and name == "sequel-midnight-quay-pursuit-1.612") \
			and not ("--capture-sequel-harbor-foundry" in args and name.begins_with("sequel-harbor-foundry-")) \
			and not ("--capture-sequel-breakwater-vault" in args and name.begins_with("sequel-breakwater-vault-")) \
			and not ("--capture-sequel-vault-chart" in args and name.begins_with("sequel-vault-chart-")) \
			and not ("--capture-sequel-rill-island" in args and name.begins_with("sequel-rill-island-")) \
			and not ("--capture-sequel-rill-post" in args and name.begins_with("sequel-rill-post-")) \
			and not ("--capture-sequel-rill-pine-road" in args and name.begins_with("sequel-rill-pine-road-")) \
			and not ("--capture-sequel-rill-dispatch" in args and name.begins_with("sequel-rill-dispatch-")) \
			and not ("--capture-sequel-north-lighthouse" in args and name.begins_with("sequel-north-lighthouse-")) \
			and not ("--capture-sequel-north-reply" in args and name.begins_with("sequel-north-reply-")) \
			and not ("--capture-sequel-rill-return" in args and name.begins_with("sequel-rill-return-")) \
			and not ("--capture-sequel-north-quay" in args and name.begins_with("sequel-north-quay-")) \
			and not ("--capture-sequel-north-route" in args and name.begins_with("sequel-north-route-")) \
			and not ("--capture-sequel-lantern-gate" in args and name.begins_with("sequel-lantern-gate-")) \
			and not ("--capture-sequel-mooring-clues" in args and name.begins_with("sequel-mooring-clues-")) \
			and not ("--capture-sequel-shelter-escort" in args and name.begins_with("sequel-shelter-escort-")) \
			and not ("--capture-sequel-shelter-testimony" in args and name.begins_with("sequel-shelter-testimony-")) \
			and not ("--capture-sequel-signal-stairs" in args and name.begins_with("sequel-signal-stairs-")) \
			and not ("--capture-sequel-first-boat-mark" in args and name.begins_with("sequel-first-boat-mark-")) \
			and not ("--capture-sequel-reed-sluice" in args and name.begins_with("sequel-reed-sluice-")) \
			and not ("--capture-sequel-crown-comparison" in args and name.begins_with("sequel-crown-comparison-")) \
			and not ("--capture-sequel-royal-waterway" in args and name.begins_with("sequel-royal-waterway-")) \
			and not ("--capture-sequel-departure-order" in args and name.begins_with("sequel-departure-order-")) \
			and not ("--capture-sequel-twin-pavilion-pier" in args and name.begins_with("sequel-twin-pavilion-pier-")) \
			and not ("--capture-sequel-serin" in args and name.begins_with("sequel-serin-testimony-")) \
			and not ("--capture-sequel-blackstone-dyke" in args and name.begins_with("sequel-blackstone-dyke-")) \
			and not ("--capture-sequel-old-waystation" in args and name.begins_with("sequel-old-waystation-")) \
			and not ("--capture-sequel-drywell-gate" in args and name.begins_with("sequel-drywell-gate-")) \
			and not ("--capture-sequel-cliff-beacon" in args and name.begins_with("sequel-cliff-beacon-")) \
			and not ("--capture-sequel-rockgate-shelter" in args and name.begins_with("sequel-rockgate-shelter-")) \
			and not ("--capture-sequel-rockgate-name-cloth" in args and name.begins_with("sequel-rockgate-name-cloth-")) \
			and not ("--capture-sequel-stoneshade-mail" in args and name.begins_with("sequel-stoneshade-mail-")) \
			and not ("--capture-sequel-onjae-delivery" in args and name.begins_with("sequel-onjae-delivery-")) \
			and not ("--capture-sequel-onjae-reply" in args and name.begins_with("sequel-onjae-reply-")) \
			and not ("--capture-sequel-dawn-reply" in args and name.begins_with("sequel-dawn-reply-")) \
			and not ("--capture-sequel-yeonhui-receipt" in args and name.begins_with("sequel-yeonhui-receipt-")) \
			and not ("--capture-sequel-ferry-signature" in args and name.begins_with("sequel-ferry-signature-")) \
			and not ("--capture-sequel-name-vault" in args and name.begins_with("sequel-name-vault-")) \
			and not ("--capture-sequel-name-tag-route" in args and name.begins_with("sequel-name-tag-route-")) \
			and not ("--capture-sequel-gull-yard" in args and name.begins_with("sequel-gull-yard-")) \
			and not ("--capture-sequel-gull-hold-order" in args and name.begins_with("sequel-gull-hold-order-")) \
			and not ("--capture-sequel-mist-archive" in args and name.begins_with("sequel-mist-archive-")) \
			and not ("--capture-sequel-stone-willow" in args and name.begins_with("sequel-stone-willow-")) \
			and not ("--capture-sequel-willow-voyage" in args and name.begins_with("sequel-willow-voyage-")) \
			and not ("--capture-sequel-willow-board" in args and name.begins_with("sequel-willow-board-")) \
			and not ("--capture-sequel-willow-answer" in args and name.begins_with("sequel-willow-answer-")) \
			and not ("--capture-sequel-ara-handoff" in args and name.begins_with("sequel-ara-handoff-")) \
			and not ("--capture-sequel-return-registry" in args and name.begins_with("sequel-return-registry-")) \
			and not ("--capture-sequel-return-candidate" in args and name.begins_with("sequel-return-candidate-")) \
			and not ("--capture-sequel-onjae-return" in args and name.begins_with("sequel-onjae-return-")) \
			and not ("--capture-sequel-onjae-mooring" in args and name.begins_with("sequel-onjae-mooring-")) \
			and not ("--capture-sequel-yeonhui-escort" in args and name.begins_with("sequel-yeonhui-escort-")) \
			and not ("--capture-sequel-willow-reunion" in args and name.begins_with("sequel-willow-reunion-")) \
			and not ("--capture-sequel-return-invitation" in args and name.begins_with("sequel-return-invitation-")) \
			and not ("--capture-sequel-sodam-reply" in args and name.begins_with("sequel-sodam-reply-")) \
			and not ("--capture-sequel-sodam-supply-gate" in args and name.begins_with("sequel-sodam-supply-gate-")) \
			and not ("--capture-sequel-sodam-landing" in args and name.begins_with("sequel-sodam-landing-")) \
			and not ("--capture-sequel-sodam-shelf" in args and name.begins_with("sequel-sodam-shelf-")) \
			and not ("--capture-sequel-willow-shelter-sign" in args and name.begins_with("sequel-willow-shelter-sign-")) \
			and not ("--capture-sequel-willow-guest" in args and name.begins_with("sequel-willow-guest-")) \
			and not ("--capture-sequel-willow-ferry-seat" in args and name.begins_with("sequel-willow-ferry-seat-")) \
			and not ("--capture-sequel-willow-seat-signal" in args and name.begins_with("sequel-willow-seat-signal-")) \
			and not ("--capture-sequel-willow-sluice-path" in args and name.begins_with("sequel-willow-sluice-path-")) \
			and not ("--capture-sequel-willow-miru" in args and name.begins_with("sequel-willow-miru-")) \
			and not ("--capture-sequel-willow-night-guide" in args and name.begins_with("sequel-willow-night-guide-")) \
			and not ("--capture-sequel-willow-night-dock" in args and name.begins_with("sequel-willow-night-dock-")) \
			and not ("--capture-sequel-willow-yudam-home" in args and name.begins_with("sequel-willow-yudam-home-")) \
			and not ("--capture-sequel-willow-homecoming-ledger" in args and name.begins_with("sequel-willow-homecoming-ledger-")) \
			and not ("--capture-sequel-willow-sand-letter" in args and name.begins_with("sequel-willow-sand-letter-")) \
			and not ("--capture-sequel-willow-sand-chart" in args and name.begins_with("sequel-willow-sand-chart-")) \
			and not ("--capture-sequel-willow-sand-tide" in args and name.begins_with("sequel-willow-sand-tide-")) \
			and not ("--capture-sequel-willow-sand-crossing" in args and name.begins_with("sequel-willow-sand-crossing-")) \
			and not ("--capture-sequel-willow-sand-landing" in args and name.begins_with("sequel-willow-sand-landing-")) \
			and not ("--capture-sequel-willow-sand-mailbox" in args and name.begins_with("sequel-willow-sand-mailbox-")) \
			and not ("--capture-sequel-willow-sand-dispatch" in args and name.begins_with("sequel-willow-sand-dispatch-")) \
			and not ("--capture-sequel-willow-sand-buoy" in args and name.begins_with("sequel-willow-sand-buoy-")) \
			and not ("--capture-sequel-willow-sand-buoy-escort" in args and name.begins_with("sequel-willow-sand-buoy-escort-")) \
			and not ("--capture-sequel-willow-sand-marker" in args and name.begins_with("sequel-willow-sand-marker-")) \
			and not ("--capture-sequel-willow-sand-mail-ferry" in args and name.begins_with("sequel-willow-sand-mail-ferry-")) \
			and not ("--capture-sequel-landing" in args and name.begins_with("sequel-landing-")):
		return
	await create_timer(0.65).timeout
	RenderingServer.call_deferred("force_draw", false)
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_expect(frame.save_png(OUTPUT + "%s-%d.png" % [name, frame.get_width()]) == OK, "captured " + name)

func _expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
