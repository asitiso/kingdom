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
	if Checkpoint.describe("last_ferry").is_empty():
		push_error("The final ferry checkpoint is missing.")
		quit(1)
		return
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://last-ferry-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + "-settings.cfg"
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	var state := {}
	game.stage = "epilogue"
	for id: String in Equipment.REWARD_ORDER.slice(0, 3):
		state = Equipment.grant_reward(state, id)
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return state, "coastal_harbor")
	game.go("coastal_harbor", false, 0, false)
	_expect(not game.hud.has_node("FerryDeparture"), "the ferry is locked before the lookout clears")
	game._commit_equipment(func(current: Dictionary) -> Dictionary: return Equipment.grant_reward(current, "sluice_lookout_clear"))
	game.go("coastal_harbor", false, 0, false)
	game.hud.get_node("FerryDeparture").pressed.emit()
	await SceneWait.after_preparation(game)
	var arena := game.arena
	arena.set_process(false)
	_expect(not game.hud.has_node("CoastalContractProgress"), "the first ferry visit keeps its story caption")
	_expect(Checkpoint.read(game.save_path) == "last_ferry" and arena.seal_count() == 2, "departure commits the final encounter")
	var boss := arena.foes[0]
	var lead := arena.heroes[0]
	boss.warning_lane = Rect2(Arena.FERRY_FIELD.position.x, lead.at.y - 26.0, Arena.FERRY_FIELD.size.x, 52.0)
	boss.warning = 0.10
	game._refresh_battle()
	_expect(game.canal_seal_button.disabled and game.canal_seal_button.text == "공격을 피한 뒤 점등"
		and not arena.seek_nearest_seal() and not arena.goal_active,
		"the shortcut stops when both paths still cross the tidal lane at impact")
	arena.queue_redraw()
	await _capture("live-ferry-lamp-route-blocked")
	boss.warning_lane = Rect2(Arena.FERRY_FIELD.position.x, lead.at.y - 21.0, Arena.FERRY_FIELD.size.x, 48.0)
	boss.warning = 0.21
	game._refresh_battle()
	var evade := game.hud.get_node_or_null("FerryEvade") as Button
	_expect(evade != null and evade.visible and evade.text == "밀물 파동 피하기" and not game.canal_seal_button.visible,
		"the blocked lamp shortcut gives way to a reachable tidal escape")
	if evade != null:
		var starting_point := lead.at
		var starting_hp := lead.hp
		var lane := boss.warning_lane
		boss.warning_power = 40
		arena.queue_redraw()
		await _capture("live-ferry-evade-shortcut")
		var point := evade.get_global_rect().get_center()
		_touch(point, true)
		_touch(point, false)
		for frame in 20:
			var dt := 1.0 / 60.0
			arena._hero_turn(lead, 0, dt)
			if boss.warning > 0.0:
				arena._enemy_turn(boss, dt)
		_expect(lead.hp == starting_hp and not lane.has_point(lead.at) and arena.seal_count() == 2,
			"one press leaves the wave and does not automatically light a lamp")
		lead.at = starting_point
		boss.swing = 0.0
	boss.warning_at = lead.at + Vector2(42, 0)
	boss.warning_radius = 48.0
	boss.warning = 0.19
	game._refresh_battle()
	_expect(evade != null and evade.visible and evade.text == "수문 강타 피하기"
		and arena.ferry_escape_destination().x < lead.at.x,
		"the circular strike offers an escape on the side away from the lamps")
	if evade != null:
		var point := evade.get_global_rect().get_center()
		_touch(point, true)
		boss.warning = 0.0
		game._refresh_battle()
		_touch(point, false)
		_expect(not arena.goal_active and arena.seal_order == -1 and arena.seal_count() == 2,
			"ending a held evade touch on the replacement lamp button cannot light a lamp")
	boss.warning_lane = Rect2(Arena.FERRY_FIELD.position.x, lead.at.y - 26.0, Arena.FERRY_FIELD.size.x, 52.0)
	boss.warning = 1.5
	game._refresh_battle()
	_expect(not game.canal_seal_button.disabled, "the same wave allows travel when the hero can cross its boundary in time")
	boss.warning_lane = Rect2()
	var near := arena._seal_approach(0)
	boss.warning_at = lead.at.lerp(near, 0.5)
	boss.warning_radius = 17.0
	boss.warning = lead.at.distance_to(near) * 0.5 / float(lead.info.speed)
	game._refresh_battle()
	_expect(game.canal_seal_button.text == "예고 없는 쪽으로" and arena.seek_nearest_seal() and arena.seal_order == 1,
		"a circular attack that lands along the near path selects the other lamp")
	boss.warning = 0.0
	arena.order_attack(boss)
	_expect(_armor_text(game) == "받는 피해 25%", "the boss banner shows the starting damage multiplier")
	var hp := boss.hp
	arena._deal(boss, 20)
	_expect(boss.hp == hp - 5, "two unlit lamps keep the boss protected")
	boss.at = Vector2(900, 429)
	boss.attacks = 1
	boss.attack_wait = 0
	arena.heroes[0].at = Vector2(710, 429)
	arena.step(0.016)
	_expect(boss.warning_lane.has_area() and arena.incoming_attack(arena.heroes[0]) == boss,
		"the tidal wave locks a visible lane and reports the incoming hit")
	game._refresh_battle()
	_expect(game.skill_tags[0].text == "파동 중단", "the ready dash advertises a nearby wave interrupt")
	_expect(_card_skill(game, 0) == "1!" and _card_skill(game, 1) == "1",
		"only a ready in-range skill is marked on the party cards")
	arena.heroes[0].cooldowns[0] = 1.0
	game._refresh_battle()
	_expect(game.skill_tags[0].text == "1초 남음", "cooldown still takes precedence over wave interruption")
	arena.heroes[0].cooldowns[0] = 0.0
	arena.heroes[0].at = Vector2(410, 429)
	game._refresh_battle()
	_expect(game.skill_tags[0].text != "파동 중단", "the cue stays hidden when the boss is out of range")
	arena.heroes[0].at = Vector2(710, 429)
	var saved_lane := boss.warning_lane
	boss.warning_lane = Rect2()
	game._refresh_battle()
	_expect(game.skill_tags[0].text != "파동 중단", "an ordinary circular warning is not labeled as a tidal wave")
	boss.warning_lane = saved_lane
	arena.range_slot = 0
	game._refresh_battle()
	_expect(game.skill_tags[0].text == "조준 중", "active aiming keeps its own cue")
	arena.range_slot = -1
	var edda_start := arena.heroes[2].at
	arena.heroes[2].at = Vector2(710, 429)
	arena.select(2)
	game._refresh_battle()
	_expect(game.skill_tags[0].text == "파동 중단", "Edda's ready frost can also interrupt the nearby surge")
	_expect(_card_skill(game, 0) == "1!" and _card_skill(game, 2) == "1!",
		"the off-focus hero and selected hero are both marked when their skills can stop the wave")
	await _capture("live-ferry-party-interrupt")
	arena.heroes[2].at = edda_start
	arena.select(3)
	var doran_start := arena.heroes[3].at
	arena.heroes[3].at = Vector2(780, 429)
	game._refresh_battle()
	_expect(game.skill_tags[0].text == "파동 중단", "Doran gets the same cue when Shield Bash is in reach")
	arena.heroes[3].at = doran_start
	arena.select(0)
	game._refresh_battle()
	await _capture("live-ferry-interrupt-skill")
	await _capture("live-ferry-surge")
	_expect(arena.cast(0, boss.at) and boss.warning == 0.0 and not boss.warning_lane.has_area(),
		"Leon's actual dash interrupts the tidal wave")
	game._refresh_battle()
	_expect(game.skill_tags[0].text.ends_with("초 남음"), "successful interruption returns the dash to its cooldown cue")
	_expect(_card_skill(game, 0) == "–" and _card_skill(game, 2) == "1",
		"ending the wave clears the party markers and restores the normal readiness indicators")
	var second: Vector2 = arena._seal_point(1)
	arena.order(second - Vector2(0, 42))
	for frame in 300:
		if arena.seal_count() == 1:
			break
		arena.step(1.0 / 60.0)
	_expect(arena.seal_count() == 1, "the player can light either lamp first")
	_expect(arena.foes.size() == 1, "the first lamp leaves the keeper as the only enemy")
	game._refresh_battle()
	_expect(_armor_text(game) == "받는 피해 55%", "the first lamp updates the visible damage multiplier")
	await _capture("live-ferry-damage-first")
	hp = boss.hp
	arena._deal(boss, 20)
	_expect(boss.hp == hp - 11, "the first lamp raises the same hit to eleven damage")
	arena.seek_nearest_seal()
	for frame in 300:
		if arena.seal_count() == 0:
			break
		arena.step(1.0 / 60.0)
	_expect(arena.seal_count() == 0, "the second lamp opens the boss guard")
	game._refresh_battle()
	var reinforcement := arena.foes[-1]
	_expect(arena.foes.size() == 2 and reinforcement.info.id == "tide_watcher"
		and reinforcement.attack_wait >= 2.5, "the second lamp deploys one delayed ranged watcher")
	var watcher_plate := arena.health_plates().filter(func(plate: Dictionary) -> bool: return plate.unit == reinforcement)
	_expect(not watcher_plate.is_empty() and arena._hit_enemy(watcher_plate[0].rect.get_center()) == reinforcement,
		"the watcher nameplate is visible and selects the reinforcement")
	_expect(_armor_text(game) == "방어 해제 · 100%", "the second lamp explicitly marks full damage")
	await _capture("live-ferry-damage-open")
	hp = boss.hp
	arena._deal(boss, 20)
	_expect(boss.hp == hp - 20, "damage returns to full after both lamps light")
	for frame in 2400:
		if arena.resolved:
			break
		if frame % 18 == 0:
			arena.order_attack(boss)
			arena.quick_cast(0)
		arena.step(1.0 / 60.0)
	_expect(arena.won, "normal attacks and skills finish the boss")
	var delivery_art := game._scene_art_paths(game.next_scene_to_prepare)
	_expect(Checkpoint.read(game.save_path) == "coastal_delivery"
		and "res://assets/backdrops/coastal_delivery.webp" in delivery_art
		and "res://assets/backdrops/far_shore_post.webp" in delivery_art,
		"the saved ferry victory prepares the reply and the far shore post before opening the story")
	await create_timer(0.85).timeout
	_expect(game.stage == "coastal_delivery" and game.equipment_state.owned.has("sluice_seal")
		and Checkpoint.read(game.save_path) == "coastal_delivery", "the relic and the delivery checkpoint commit together")
	await _capture("live-ferry-delivery")
	game.go("title", false)
	game._continue_play()
	_expect(game.stage == "coastal_delivery", "continue restores the final delivery")
	var obstruction := game.save_path + ".tmp"
	DirAccess.make_dir_absolute(obstruction)
	for index in 3:
		game._advance_story()
	await SceneWait.after_preparation(game)
	_expect(game.stage == "coastal_delivery" and Checkpoint.read(game.save_path) == "coastal_delivery"
		and game.equipment_state.owned.has("sluice_seal"), "a failed delivery save keeps the story and its earned relic")
	DirAccess.remove_absolute(obstruction)
	for child in game.modal.get_children():
		if child is Button and child.text == "다시 저장":
			child.pressed.emit()
			break
	_expect(game.stage == "coastal_harbor" and game.modal.has_node("EquipmentScreen"), "delivery returns to port with the relic ready to equip")
	var screen := game.modal.get_node("EquipmentScreen")
	_expect(game.equipment_state.get("gold") == 150 and (screen.get_node("EquipmentListHeading") as Label).text == "금화 +40",
		"the delivered reply shows the final gold reward and its saved total")
	screen.find_child("sluice_seal", true, false).pressed.emit()
	screen.find_child("Equip", true, false).pressed.emit()
	await _capture("live-ferry-relic")
	screen.find_child("Return", true, false).pressed.emit()
	var harbor_hint := game.hud.get_node_or_null("ContractHint_last_ferry") as Label
	_expect(harbor_hint != null and "+25" in harbor_hint.text, "the harbor shows the unclaimed contract before departure")
	(game.hud.get_node("CoastalRecords") as Button).pressed.emit()
	var briefing := game.modal.get_node_or_null("RecordContract_last_ferry") as Label
	_expect(briefing != null and "수호기의 밀물 파동 중단" in briefing.text,
		"the records identify the exact boss attack and completion condition")
	(game.modal.get_meta(&"system_back") as Callable).call()
	game.hud.get_node("FerryDeparture").pressed.emit()
	await SceneWait.after_preparation(game)
	arena = game.arena
	arena.set_process(false)
	boss = arena.foes[0]
	var leon := arena.heroes[0]
	var edda := arena.heroes[2]
	var progress := game.hud.get_node_or_null("CoastalContractProgress") as Label
	_expect(progress != null and "밀물 파동 중단" in progress.text, "an unclaimed ferry rematch names the required attack")
	boss.warning = 0.8
	_expect(arena._interrupt_warning(boss, null, true) and not arena.coastal_contract_met,
		"interrupting an ordinary circular attack does not qualify")
	boss.warning = 0.8
	boss.warning_lane = Rect2(500, 398, 536, 52)
	_expect(arena._interrupt_warning(boss) and not arena.coastal_contract_met,
		"a wave stopped outside the skill path does not qualify")
	_expect(progress != null and "조건 달성" not in progress.text, "other interruptions leave the contract pending")
	var charge_label := game.party_buttons[0].get_node_or_null("SluiceRelicBadge/Charges") as Label
	_expect(charge_label != null and charge_label.text == "2/2" and not game.party_buttons[2].has_node("SluiceRelicBadge"),
		"only the equipped wearer starts with a full relic counter")
	edda.hp = 35
	for interruption in 4:
		edda.shield = [8, 3, 0, 0][interruption]
		leon.cooldowns[0] = 0.0
		leon.at = Vector2(700, 429)
		boss.at = Vector2(900, 429)
		boss.attacks = 1
		boss.attack_wait = 0.0
		arena.step(0.016)
		_expect(arena.cast(0, boss.at) and edda.shield == (8 if interruption < 3 else 0)
			and leon.interrupt_shields_used == mini(interruption, 2),
			"the relic only spends a use when the shield actually rises")
		if interruption == 0:
			_expect(progress != null and "조건 달성" in progress.text and "+25금화" in progress.text
				and game.equipment_state.gold == 150,
				"a real skill updates the caption immediately, before gold is paid")
			await _capture("ferry-contract-live-1.273")
		game._refresh_battle()
		var remaining := 2 - mini(interruption, 2)
		_expect(charge_label != null and charge_label.text == "%d/2" % remaining,
			"the persistent badge counts only actual relic uses")
		var expected: String = ["공격 준비 중단 · 1명", "수문 인장 · 에다 보호막 +5 · 1회 남음",
			"수문 인장 · 에다 보호막 +8 · 발동 소진", "공격 준비 중단 · 1명"][interruption]
		_expect(game.objective.text == expected, "the battle cue distinguishes relic gains from an ordinary interruption")
		if interruption == 1:
			await _capture("live-ferry-relic-trigger")
		elif interruption == 2:
			await _capture("live-ferry-relic-spent")
	arena.select(3)
	game._refresh_battle()
	_expect(charge_label != null and charge_label.is_visible_in_tree() and charge_label.text == "0/2",
		"the spent relic stays visible on the wearer when selecting another hero")
	leon.hp = 0
	game._refresh_battle()
	_expect(charge_label != null and not charge_label.is_visible_in_tree(), "the relic badge hides when its wearer falls")
	leon.hp = leon.max_hp
	var settings := ConfigFile.new()
	settings.set_value("coastal_rematch_records", "last_ferry", {"time": 224, "survivors": 3, "triggers": {
		"수호 방패": 2, "분산 수호 방패": 1, "새벽 매듭": 1, "잘못된 장비": 10,
	}, "gear": {
		"leon": {"weapon": "배달 검", "charm": "부적 없음"},
		"doran": {"weapon": "수호 방패", "charm": "부적 없음"},
	}})
	settings.set_value("coastal_rematch_records", "windbreak_dyke", {"time": 95, "survivors": 4})
	settings.save(game.settings_path)
	game._load_settings()
	_expect(arena.get("coastal_contract_met") == true, "a real tidal lane interruption meets the ferry contract")
	arena.select(2, false)
	boss.hp = 0
	arena.clock = 18.4
	arena.seals.fill(false)
	var before_contract := FileAccess.get_sha256(game.save_path)
	DirAccess.make_dir_absolute(obstruction)
	arena.step(0.016)
	arena.clock += 0.6
	await create_timer(0.85).timeout
	var retry_save := _button(game.modal, "다시 저장")
	_expect(retry_save != null and FileAccess.get_sha256(game.save_path) == before_contract
		and game.equipment_state.gold == 150 and game.equipment_state.contracts.is_empty(),
		"a blocked victory save keeps the original stage, gold and contract eligibility")
	DirAccess.remove_absolute(obstruction)
	if retry_save != null:
		retry_save.pressed.emit()
	var retry := _button(game.modal, "같은 전투 다시") if is_instance_valid(game.modal) else null
	_expect(game.stage == "last_ferry" and Checkpoint.read(game.save_path) == "coastal_harbor"
		and game.equipment_state.owned.count("sluice_seal") == 1 and game.equipment_state.gold == 175 and retry != null,
		"the completed rematch displays a result after saving the harbor without duplicate rewards")
	if retry != null:
		_expect("도란 조작으로 시작" in (game.modal.get_node("DialogBody") as Label).text,
			"victory explains which manually selected companion will control the next run")
		var contract := game.modal.get_node_or_null("CoastalContractResult") as Label
		_expect(contract != null and "+25" in contract.text, "the rematch result shows the one-time contract payout")
		var saved_contract: Dictionary = Checkpoint.progress(game.save_path).equipment
		_expect(saved_contract.gold == 175 and saved_contract.contracts == ["last_ferry"]
			and Equipment.complete_contract(saved_contract, "last_ferry").is_empty(),
			"the successful retry commits one receipt and a later win cannot earn it again")
		await _capture("ferry-contract-victory-1.267")
		var time := game.modal.get_node("CoastalClearTime") as Label
		_expect(time.text.contains("18.4초") and _button(game.modal, "작업대") != null,
			"the result shows the recorded combat time and offers the workshop")
		var previous := game.modal.get_node_or_null("CoastalPreviousTime") as Label
		_expect(previous != null and previous.text == "직전 22.4초 · 4.0초 단축"
			and (game.modal.get_node("DialogBody") as Label).text.contains("직전 3/4"),
			"the result compares both time and survivors with the previous victory on the same stage")
		var leon_change := game.modal.get_node_or_null("CoastalGearChange_leon") as Label
		var doran_change := game.modal.get_node_or_null("CoastalGearChange_doran") as Label
		_expect(leon_change != null and leon_change.text.contains("부적 없음 → 수문 인장")
			and doran_change != null and doran_change.text.contains("수호 방패 → 근위 방패"),
			"the comparison names only the slots that changed since the previous win")
		var effects := game.modal.get_node_or_null("CoastalGearTriggers") as Label
		_expect(effects != null and effects.text.contains("수문 인장 0→2회") and effects.text.contains("수호 방패 2→0회")
			and not effects.text.contains("잘못된 장비"),
			"the result compares real item triggers both when they appear and when they fall to zero")
		_expect(game._coastal_trigger_copy({"수문 인장": 2}, null) == "장비 발동 · 수문 인장 2회"
			and game._coastal_trigger_copy({"수문 인장": 2}, {}).contains("0→2회"),
			"a legacy record stays distinct from a prior encounter with zero triggers")
		var detail := game.modal.get_node_or_null("CoastalTriggerDetail") as Button
		_expect(detail != null and detail.size.y >= 44, "the victory exposes a touch-sized activation detail action")
		if detail != null:
			var result := game.modal
			var hash := FileAccess.get_sha256(game.save_path)
			detail.pressed.emit()
			var table := game.modal
			_expect(table.name == "CoastalActivationDetail" and table.has_node("ActivationRow_3")
				and not table.has_node("ActivationRow_4"), "all four known rows are visible and unknown entries are ignored")
			var row := table.get_node("ActivationRow_3")
			_expect(row.get_node("Effect").text == "새벽 매듭" and row.get_node("Before").text == "1회"
				and row.get_node("Current").text == "0회", "a prior-only effect remains visible with an explicit zero")
			await _capture("ferry-activation-detail-1.271")
			(table.get_meta(&"system_back") as Callable).call()
			_expect(game.modal == result and root.gui_get_focus_owner() == detail
				and FileAccess.get_sha256(game.save_path) == hash, "closing the detail restores the original result without writing")
		await _capture("live-ferry-rematch-trigger-comparison")
		await _capture("live-ferry-rematch-gear-triggers")
		await _capture("live-ferry-rematch-gear")
		settings.load(game.settings_path)
		var saved_record: Dictionary = settings.get_value("coastal_rematch_records", "last_ferry", {})
		_expect(saved_record.get("time") == 184 and saved_record.get("survivors") == 4
			and saved_record.get("gear", {}).get("leon", {}).get("charm") == "수문 인장"
			and saved_record.get("triggers", {}) == {"수문 인장": 2}
			and settings.get_value("coastal_rematch_records", "windbreak_dyke", {}) == {"time": 95, "survivors": 4},
			"a victory persists today's result for the next comparison and preserves other stages")
		await _capture("live-ferry-rematch-comparison")
		DirAccess.make_dir_absolute(obstruction)
		retry.pressed.emit()
		await SceneWait.after_preparation(game)
		_expect(Checkpoint.read(game.save_path) == "coastal_harbor", "a failed immediate rematch preserves the saved harbor")
		_button(game.modal, "돌아가기").pressed.emit()
		_expect(root.gui_get_focus_owner() == retry, "canceling the failed restart restores result focus")
		_button(game.modal, "작업대").pressed.emit()
		var workshop := game.modal.get_node("EquipmentScreen") as Control
		var launch := _button(workshop, "같은 전투 다시")
		_expect(launch != null and game.stage == "coastal_harbor",
			"the result workshop offers a direct rematch while the harbor is saved")
		_expect((workshop.get_node("doran") as Button).button_pressed
			and (workshop.get_node("guard_shield") as Button).button_pressed,
			"the victory workshop opens the last manually selected companion's gear")
		if launch != null:
			launch.pressed.emit()
			await SceneWait.after_preparation(game)
			_expect(Checkpoint.read(game.save_path) == "coastal_harbor", "a failed workshop departure preserves the saved harbor")
			_button(game.modal, "돌아가기").pressed.emit()
			_expect(workshop.is_visible_in_tree() and root.gui_get_focus_owner() == launch,
				"canceling a failed workshop departure restores workshop focus")
		DirAccess.remove_absolute(obstruction)
		workshop.get_node("dyke_sword").pressed.emit()
		workshop.get_node("Equip").pressed.emit()
		_expect(game.equipment_state.equipped.leon.weapon == "dyke_sword", "the result workshop can save a changed weapon")
		if launch != null:
			await _capture("live-ferry-rematch-workshop")
		if launch != null:
			launch.pressed.emit()
			await SceneWait.after_preparation(game)
			_expect(Checkpoint.read(game.save_path) == "last_ferry" and game.arena != arena
				and Checkpoint.progress(game.save_path).equipment.equipped.leon.weapon == "dyke_sword",
				"one workshop retry press starts a fresh battle with the changed weapon saved")
			_expect(game.arena.heroes[game.arena.focus].info.id == "doran",
				"after browsing another companion's weapon, victory workshop retry restores the original control")
		else:
			game.hud.get_node("FerryDeparture").pressed.emit()
	else:
		game.hud.get_node("FerryDeparture").pressed.emit()
	await SceneWait.after_preparation(game)
	var new_charges := game.party_buttons[0].get_node_or_null("SluiceRelicBadge/Charges") as Label
	_expect(new_charges != null and new_charges.text == "2/2", "a fresh encounter resets the relic counter")
	_expect(not game.hud.has_node("CoastalContractProgress"), "the completed contract stays out of later rematches")
	await _check_victory_direct_retry(game)
	game.arena.set_process(false)
	game.arena.select(3)
	game.arena.heroes[3].hp = 0
	game.arena.step(0.016)
	_expect(game.arena.focus != 3, "the fight replaces a fallen active companion")
	for hero in game.arena.heroes:
		hero.hp = 0
	game.arena.step(0.016)
	await create_timer(0.85).timeout
	await _capture("live-ferry-defeat")
	await _capture("live-ferry-defeat-workshop-entry")
	var port := _button(game.modal, "우편항으로")
	_expect(port != null and _button(game.modal, "다시 도전") != null and game.modal.has_node("BattleHelpButton"),
		"coastal defeat offers a direct harbor return alongside retry and help")
	var defeat_workshop := _button(game.modal, "작업대")
	_expect(defeat_workshop != null and _button(game.modal, "타이틀로") != null,
		"defeat offers direct equipment changes while retaining the title exit")
	if defeat_workshop != null:
		DirAccess.make_dir_absolute(obstruction)
		defeat_workshop.pressed.emit()
		_expect(game.stage == "last_ferry" and Checkpoint.read(game.save_path) == "last_ferry"
			and not game.modal.has_node("EquipmentScreen"), "a failed workshop entry keeps the encounter saved")
		_button(game.modal, "돌아가기").pressed.emit()
		_expect(root.gui_get_focus_owner() == defeat_workshop, "canceling workshop entry restores defeat focus")
		defeat_workshop.pressed.emit()
		DirAccess.remove_absolute(obstruction)
		_button(game.modal, "다시 시도").pressed.emit()
		var panel := game.modal.get_node("EquipmentScreen")
		_expect(game.stage == "coastal_harbor" and Checkpoint.read(game.save_path) == "coastal_harbor",
			"retrying the save opens the workshop at the saved harbor")
		_expect((panel.get_node("doran") as Button).button_pressed and (panel.get_node("guard_shield") as Button).button_pressed
			and root.gui_get_focus_owner() == panel.get_node("guard_shield"),
			"the outcome opens the last controlled companion's upgradeable weapon after save retry")
		await _capture("live-ferry-defeat-workshop-selection")
		await _capture("live-ferry-defeat-workshop")
		var stones: int = game.equipment_state.stones
		panel.get_node("dyke_sword").pressed.emit()
		panel.get_node("Enhance").pressed.emit()
		var retry_from_workshop := _button(panel, "같은 전투 다시")
		DirAccess.make_dir_absolute(obstruction)
		retry_from_workshop.pressed.emit()
		_expect(game.stage == "coastal_harbor" and Checkpoint.read(game.save_path) == "coastal_harbor",
			"a blocked retry leaves the upgraded loadout at the harbor")
		DirAccess.remove_absolute(obstruction)
		_button(game.modal, "다시 시도").pressed.emit()
		var restarted := Checkpoint.progress(game.save_path)
		_expect(game.stage == "last_ferry" and restarted.stage == game.stage and restarted.equipment.stones == stones - 1,
			"a fresh battle uses the upgrade bought after defeat")
		_expect(game.arena.heroes[game.arena.focus].info.id == "doran",
			"workshop retry restores the battle selection even after browsing another hero's weapon")
		await _capture("live-ferry-defeat-retry-focus")
		game.arena.set_process(false)
		for hero in game.arena.heroes:
			hero.hp = 0
		game.arena.step(0.016)
		await create_timer(0.85).timeout
		port = _button(game.modal, "우편항으로")
	if port != null:
		DirAccess.make_dir_absolute(obstruction)
		port.pressed.emit()
		_expect(Checkpoint.read(game.save_path) == "last_ferry" and game.stage == "last_ferry",
			"blocked harbor return keeps the defeated encounter and its checkpoint")
		_button(game.modal, "돌아가기").pressed.emit()
		_expect(root.gui_get_focus_owner() == port and port.is_visible_in_tree(),
			"canceling the write retry restores the same defeat and focused button")
		port.pressed.emit()
		DirAccess.remove_absolute(obstruction)
		_button(game.modal, "다시 시도").pressed.emit()
		var return_state := Checkpoint.progress(game.save_path)
		_expect(game.stage == "coastal_harbor" and return_state.stage == "coastal_harbor"
			and return_state.equipment.equipped.leon.charm == "sluice_seal"
			and return_state.equipment == game.equipment_state, "successful return saves the harbor and preserves the build")
		(game.hud.get_node("CoastalWorkshop") as Button).pressed.emit()
		_expect(game.modal.has_node("EquipmentScreen"), "the workshop opens immediately after leaving the defeat")
		game._resume()
	_check_normal_start(game)
	_check_frost_interrupt(game)
	_check_reinforcement_pattern(game)
	await _check_post_lamp_evade(game)
	await _check_overlapping_ferry_evade(game)
	await _check_diagonal_ferry_evade(game)
	await _check_ferry_shot_route_warning(game)
	_check_ferry_counterattack(game)
	await _check_ferry_quick_interrupt(game)
	await _check_interrupt_during_escape(game)
	await _check_companion_interrupt(game)
	await _check_contract_loss(game)
	await _check_combo_badge_clearance(game)
	for fixture in [game.save_path, game.settings_path]:
		if FileAccess.file_exists(fixture):
			DirAccess.remove_absolute(fixture)
	game.queue_free()
	await process_frame
	print("Last ferry checks: %d failure(s)" % failures)
	quit(int(failures != 0))

func _check_combo_badge_clearance(game: Game) -> void:
	game.go("last_ferry", false, 0, false)
	var battle := game.arena
	battle.set_process(false)
	for lamp in [0, 1]:
		battle.seal_order = lamp
		battle._open_seal()
	var keeper := battle.foes[0]
	keeper.at = Vector2(892, 449)
	battle.heroes[0].at = Vector2(721, 422)
	battle.heroes[1].at = Vector2(645, 438)
	battle.select(1)
	keeper.marked = 2.0
	game._refresh_battle()
	var completed_lamp := Rect2(battle._seal_point(1) + Vector2(35, -76), Vector2(114, 36))
	var badge := battle._combo_badge(keeper)
	_expect(battle.enemy_combo_preview == keeper and not completed_lamp.grow(4).intersects(badge)
		and is_equal_approx(badge.get_center().x, keeper.at.x),
		"the combo badge clears the lower lit lamp and stays centered on the keeper")
	await _capture("ferry-combo-clearance-1.305")
	keeper.at.x = 965.0
	badge = battle._combo_badge(keeper)
	_expect(is_equal_approx(badge.position.y, keeper.at.y + 6.0), "a clear combo badge keeps its normal foot position")

func _check_companion_interrupt(game: Game) -> void:
	game.go("last_ferry", false)
	var battle := game.arena
	battle.set_process(false)
	for lamp in [0, 1]:
		battle.seal_order = lamp
		battle._open_seal()
	var keeper := battle.foes[0]
	var watcher := battle.foes[-1]
	var leon := battle.heroes[0]
	var edda := battle.heroes[2]
	var doran := battle.heroes[3]
	leon.at = Vector2(690, 426)
	edda.at = Vector2(690, 482)
	doran.at = Vector2(780, 460)
	keeper.at = Vector2(900, 426)
	watcher.at = Vector2(650, 474)
	keeper.warning_lane = Rect2(205, 399, 855, 60)
	keeper.warning = 0.9
	battle.order_attack(watcher)
	game._refresh_battle()
	var support := game.hud.get_node_or_null("FerryCompanionInterrupt") as Button
	_expect(support != null and not support.visible, "the main skill remains the direct action when the active hero is ready")
	if support == null:
		return
	leon.cooldowns[0] = 3.0
	game._refresh_battle()
	_expect(support.visible and "에다" in support.text and game.ferry_evade_button.visible and support.size.y >= 52,
		"the named companion shortcut appears alongside the existing dodge")
	await _capture("ferry-companion-interrupt-ready-1.277")
	var point := support.get_global_rect().get_center()
	_touch(point, true)
	edda.cooldowns[0] = 2.0
	game._refresh_battle()
	_touch(point, false)
	_expect(keeper.warning > 0.0 and doran.cooldowns[0] == 0.0 and "도란" in support.text,
		"releasing an old touch cannot cast with a newly substituted companion")
	edda.cooldowns[0] = 0.0
	battle.preview(1)
	game._refresh_battle()
	_expect(not support.visible, "manual aim hides the timed companion action")
	battle.range_slot = -1
	leon.at = Vector2(690, 426)
	battle.order_attack(watcher)
	_expect(battle.evade_ferry_attack() and battle.counterattack_pending(), "the controlled hero starts a dodge with a queued target")
	var escape := battle.goal
	game._refresh_battle()
	_touch(point, true)
	_touch(point, false)
	_expect(keeper.warning == 0.0 and keeper.frozen > 0.0 and edda.cooldowns[0] > 0.0 and battle.focus == 0
		and battle.goal_active and battle.goal == escape and battle.counterattack_pending() and leon.cooldowns[0] == 3.0,
		"companion frost stops the wave without changing the controlled hero, dodge or prior target")
	await _capture("ferry-companion-interrupt-cast-1.277")
	keeper.frozen = 0.0
	keeper.warning = 0.9
	keeper.warning_lane = Rect2(205, 399, 855, 60)
	game._refresh_battle()
	var doran_start := doran.at
	_touch(point, true)
	_touch(point, false)
	_expect(keeper.warning == 0.0 and doran.at != doran_start and battle.focus == 0
		and battle.goal_active and battle.goal == escape and battle.counterattack_pending(),
		"a companion dash only moves Doran and preserves Leon's pending movement")

func _check_interrupt_during_escape(game: Game) -> void:
	for index in [0, 2]:
		game.go("last_ferry", false)
		var battle := game.arena
		battle.set_process(false)
		for lamp in [0, 1]:
			battle.seal_order = lamp
			battle._open_seal()
		var keeper := battle.foes[0]
		var watcher := battle.foes[-1]
		var hero := battle.heroes[index]
		battle.select(index)
		hero.at = Vector2(690, 426)
		keeper.at = Vector2(900, 426)
		watcher.at = Vector2(655, 478)
		keeper.warning_lane = Rect2(205, 399, 855, 60)
		keeper.warning = 0.9
		battle.order_attack(watcher)
		game._refresh_battle()
		var evade := game.ferry_evade_button.get_global_rect().get_center()
		_touch(evade, true)
		_touch(evade, false)
		_expect(battle.goal_active and battle.counterattack_pending() and battle.order_target == null,
			"a touch escape queues the watcher before the interrupt")
		var skill := game.skill_buttons[0].get_global_rect().get_center()
		_touch(skill, true)
		_touch(skill, false)
		_expect(keeper.warning == 0.0 and battle.counterattack_pending() and battle.order_target == null
			and battle.goal_active == (index == 2), "a quick interrupt preserves the queue while respecting skill movement")
		for frame in 40:
			if not battle.counterattack_pending():
				break
			battle._hero_turn(hero, index, 1.0 / 60.0)
		_expect(battle.order_target == watcher and not battle.counterattack_pending(),
			"the queued attack resumes automatically after the interrupt")
		if index == 2:
			game._refresh_battle()
			await _capture("ferry-escape-interrupt-1.276")

func _check_ferry_quick_interrupt(game: Game) -> void:
	game.go("last_ferry", false)
	var battle := game.arena
	battle.set_process(false)
	for index in [0, 1]:
		battle.seal_order = index
		battle._open_seal()
	var boss := battle.foes[0]
	var watcher := battle.foes[-1]
	var leon := battle.heroes[0]
	leon.at = Vector2(690, 430)
	boss.at = Vector2(900, 430)
	watcher.at = Vector2(740, 470)
	boss.attacks = 1
	boss.attack_wait = 0.0
	battle._enemy_turn(boss, 0.0)
	battle.order_attack(watcher)
	game._refresh_battle()
	_expect(game.skill_tags[0].text == "파동 중단" and battle.order_target == watcher,
		"the wave skill is highlighted while the watcher remains selected")
	var point := game.skill_buttons[0].get_global_rect().get_center()
	var watcher_hp := watcher.hp
	var boss_hp := boss.hp
	_touch(point, true)
	_touch(point, false)
	_expect(boss.warning == 0.0 and boss.hp < boss_hp and watcher.hp == watcher_hp
		and battle.coastal_contract_met, "one touch interrupts the keeper over a selected watcher")
	_expect(battle.order_target == watcher, "the interrupt preserves the player's prior attack target")
	await _capture("ferry-quick-interrupt-1.275")

	leon.at = Vector2(690, 430)
	leon.cooldowns[0] = 0.0
	boss.warning = 1.0
	boss.warning_lane = Rect2(205, 399, 855, 62)
	battle.preview(0)
	_expect(battle.cast_aimed_attack_at(watcher) and boss.warning > 0.0 and watcher.hp < watcher_hp,
		"explicit aiming can still select the watcher during the wave")

	leon.at = Vector2(610, 430)
	leon.cooldowns[0] = 0.0
	watcher_hp = watcher.hp
	_expect(battle.ferry_interrupt_slot(leon) == -1 and battle.quick_cast(0)
		and boss.warning > 0.0 and watcher.hp < watcher_hp,
		"an out-of-range keeper does not override a valid watcher target")
	battle.select(2)
	var edda := battle.heroes[2]
	edda.at = Vector2(680, 430)
	battle.order_attack(watcher)
	watcher.warning = 0.2
	_expect(battle.quick_cast(0) and boss.warning == 0.0 and watcher.warning == 0.2
		and battle.order_target == watcher, "Edda's quick frost interrupts the wave despite another scheduled shot")

func _check_contract_loss(game: Game) -> void:
	var unclaimed := game.equipment_state.duplicate(true)
	unclaimed.contracts.erase("last_ferry")
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return unclaimed, "last_ferry")
	game.go("last_ferry", false, 0, false)
	var battle := game.arena
	battle.set_process(false)
	var before := FileAccess.get_sha256(game.save_path)
	var gold: int = game.equipment_state.gold
	var boss := battle.foes[0]
	battle.heroes[0].at = Vector2(710, 429)
	boss.at = Vector2(900, 429)
	boss.attacks = 1
	boss.attack_wait = 0.0
	battle.step(0.016)
	_expect(battle.cast(0, boss.at) and battle.coastal_contract_met,
		"the defeat fixture meets the contract through an actual wave interrupt")
	for unit in battle.heroes:
		unit.hp = 0
	battle.step(0.016)
	await create_timer(0.85).timeout
	var ribbon := game.modal.get_node_or_null("CoastalContractResult") as Label
	_expect(ribbon != null and "조건 달성" in ribbon.text and "보상 미지급" in ribbon.text
		and FileAccess.get_sha256(game.save_path) == before and game.equipment_state.gold == gold,
		"a qualified loss explains the unpaid reward and leaves the checkpoint byte-identical")
	await _capture("ferry-contract-loss-1.274")
	var retry := _button(game.modal, "다시 도전")
	retry.pressed.emit()
	battle = game.arena
	battle.set_process(false)
	var progress := game.hud.get_node_or_null("CoastalContractProgress") as Label
	_expect(not battle.coastal_contract_met and progress != null and "밀물 파동 중단" in progress.text
		and game.equipment_state.gold == gold, "retry begins with the condition pending and keeps the old balance")
	for unit in battle.heroes:
		unit.hp = 0
	battle.step(0.016)
	await create_timer(0.85).timeout
	ribbon = game.modal.get_node_or_null("CoastalContractResult") as Label
	_expect(ribbon != null and "의뢰 미달성" in ribbon.text and "밀물 파동 중단" in ribbon.text,
		"a loss without the interruption identifies the pending goal")

func _check_victory_direct_retry(game: Game) -> void:
	var battle := game.arena
	battle.set_process(false)
	battle.select(2)
	battle.clock = 20.2
	for foe in battle.foes:
		foe.hp = 0
	battle.seals.fill(false)
	battle.step(0.016)
	await create_timer(0.85).timeout
	await _capture("ferry-victory-resume-control-1.270")
	var retry := _button(game.modal, "같은 전투 다시")
	retry.pressed.emit()
	await SceneWait.after_preparation(game)
	_expect(game.arena != battle and game.arena.heroes[game.arena.focus].info.id == "edda",
		"direct victory retry starts the fresh encounter with the last manually controlled hero")
	await _capture("ferry-victory-restarted-control-1.270")

func _armor_text(game: Game) -> String:
	var label := game.boss_target_button.get_node_or_null("FerryDamageTaken") as Label
	return label.text if label != null else ""

func _card_skill(game: Game, hero_index: int) -> String:
	var label := game.party_buttons[hero_index].get_node("SkillReadiness/Skill1/Text") as Label
	return label.text

func _check_frost_interrupt(game: Game) -> void:
	var arena := Arena.new()
	arena.configure(game.original_party, game.enemies, "last_ferry")
	var boss := arena.foes[0]
	boss.at = Vector2(890, 429)
	boss.warning = 1.0
	boss.warning_lane = Rect2(205, 370, 855, 102)
	arena.heroes[2].at = Vector2(715, 429)
	arena.select(2)
	var cues: Array[String] = []
	arena.cue.connect(func(message: String) -> void: cues.append(message))
	_expect(arena.cast(0, boss.at) and boss.warning == 0.0 and not boss.warning_lane.has_area()
		and cues.has("빙결로 밀물 파동을 끊었습니다."), "frost clears the surge and replaces its warning with confirmation")
	arena.free()

func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _capture(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	var capture_case := ("--capture-defeat" in args and name == "live-ferry-defeat") or (
		"--capture-relic" in args and name in ["live-ferry-relic-trigger", "live-ferry-relic-spent"]) or (
		"--capture-armor" in args and name.begins_with("live-ferry-damage-")) or (
		"--capture-interrupt" in args and name in ["live-ferry-interrupt-skill", "live-ferry-party-interrupt"]) or (
		"--capture-rematch" in args and name == "live-ferry-rematch-comparison") or (
		"--capture-workshop" in args and name == "live-ferry-rematch-workshop") or (
		"--capture-defeat-workshop" in args and name in ["live-ferry-defeat-workshop-entry", "live-ferry-defeat-workshop"])
	capture_case = capture_case or ("--capture-defeat-selection" in args and name == "live-ferry-defeat-workshop-selection")
	capture_case = capture_case or ("--capture-retry-focus" in args and name == "live-ferry-defeat-retry-focus")
	capture_case = capture_case or ("--capture-rematch-gear" in args and name == "live-ferry-rematch-gear")
	capture_case = capture_case or ("--capture-gear-triggers" in args and name == "live-ferry-rematch-gear-triggers")
	capture_case = capture_case or ("--capture-trigger-comparison" in args and name == "live-ferry-rematch-trigger-comparison")
	capture_case = capture_case or ("--capture-ferry-route" in args and name == "live-ferry-lamp-route-blocked")
	capture_case = capture_case or ("--capture-ferry-evade" in args and name == "live-ferry-evade-shortcut")
	capture_case = capture_case or ("--capture-ferry-post-lamp-evade" in args and name == "live-ferry-post-lamp-evade")
	capture_case = capture_case or ("--capture-contract" in args and name == "ferry-contract-victory-1.267")
	capture_case = capture_case or ("--capture-victory-resume" in args and name.begins_with("ferry-victory-"))
	capture_case = capture_case or ("--capture-activation-detail" in args and name == "ferry-activation-detail-1.271")
	capture_case = capture_case or ("--capture-live-contract" in args and name == "ferry-contract-live-1.273")
	capture_case = capture_case or ("--capture-contract-loss" in args and name == "ferry-contract-loss-1.274")
	capture_case = capture_case or ("--capture-quick-interrupt" in args and name == "ferry-quick-interrupt-1.275")
	capture_case = capture_case or ("--capture-escape-interrupt" in args and name == "ferry-escape-interrupt-1.276")
	capture_case = capture_case or ("--capture-companion-interrupt" in args and name.begins_with("ferry-companion-interrupt-"))
	capture_case = capture_case or ("--capture-combo-clearance" in args and name == "ferry-combo-clearance-1.305")
	capture_case = capture_case or ("--capture-ferry-overlap-escape" in args and name == "ferry-overlap-escape-1.307")
	capture_case = capture_case or ("--capture-ferry-diagonal-escape" in args and name == "ferry-diagonal-escape-1.308")
	capture_case = capture_case or ("--capture-ferry-shot-route" in args and name == "ferry-shot-route-warning-1.309")
	capture_case = capture_case or ("--capture-ferry-shot-stop" in args and name == "ferry-shot-stop-1.310")
	if "--capture" not in args and not capture_case:
		return
	await create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var suffix := ""
	var capture_index := maxi(args.find("--capture-interrupt"), maxi(args.find("--capture-armor"), maxi(args.find("--capture-defeat"), args.find("--capture-relic"))))
	if capture_index >= 0 and capture_index + 1 < args.size():
		suffix = "-" + args[capture_index + 1]
	_expect(frame.save_png(OUTPUT + "%s-%d%s.png" % [name, frame.get_width(), suffix]) == OK, "captured " + name)

func _button(panel: Control, caption: String) -> Button:
	for child in panel.get_children():
		if child is Button and child.text == caption:
			return child
	return null

func _check_normal_start(game: Game) -> void:
	var arena := Arena.new()
	arena.configure(game.original_party, game.enemies, "last_ferry")
	var boss := arena.foes[0]
	for frame in 4500:
		if arena.resolved:
			break
		if frame % 18 == 0:
			var active := arena.heroes[arena.focus]
			if arena.incoming_attack(active) == boss:
				var dash: Dictionary = active.info.skills[0]
				if (dash.kind == "dash" and boss.warning_lane.has_area() and active.skill_ready(0)
						and active.at.distance_to(boss.at) <= float(dash.reach)):
					arena.cast(0, boss.at)
				else:
					var y := Arena.FERRY_FIELD.position.y + 12.0 if active.at.y > 419.0 else Arena.FERRY_FIELD.end.y - 12.0
					arena.move_on_ground(Vector2(active.at.x, y))
			elif not arena.goal_active:
				if arena.seal_count() > 0:
					arena.seek_nearest_seal()
				else:
					arena.order_attack(boss)
					arena.quick_cast(0)
		arena.step(1.0 / 60.0)
	_expect(arena.won, "lamp, dodge and skill orders win from an untouched starter encounter")
	print("Last ferry starter sample: %.1fs." % arena.clock)
	arena.free()

func _expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func _check_reinforcement_pattern(game: Game) -> void:
	var arena := Arena.new()
	arena.configure(game.original_party, game.enemies, "last_ferry")
	for index in [0, 1]:
		arena.seal_order = index
		arena._open_seal()
	var keeper := arena.foes[0]
	var watcher := arena.foes[-1]
	var active := arena.heroes[arena.focus]
	watcher.at = active.at + Vector2(125, 0)
	watcher.attack_wait = 0.0
	watcher.attacks = 1
	arena._enemy_turn(watcher, 0.0)
	_expect(watcher.warning > 0.0 and not watcher.warning_lane.has_area() and arena.ferry_interrupt_slot(active) == -1,
		"the watcher telegraphs a local shot without taking over the keeper's tide-wave shortcut")
	arena._deal(keeper, keeper.max_hp)
	arena.step(1.0 / 60.0)
	_expect(not arena.resolved and watcher.hp > 0, "the encounter continues while the reinforcement is alive")
	arena._deal(watcher, watcher.max_hp)
	arena.step(1.0 / 60.0)
	_expect(arena.won, "defeating the reinforcement completes the encounter")
	arena.free()

func _check_overlapping_ferry_evade(game: Game) -> void:
	game.go("last_ferry", false, 0, false)
	var arena := game.arena
	arena.set_process(false)
	for index in [0, 1]:
		arena.seal_order = index
		arena._open_seal()
	var keeper := arena.foes[0]
	var watcher := arena.foes[-1]
	var hero := arena.heroes[0]
	hero.at = Vector2(530, 430)
	keeper.warning_lane = Rect2(205, 400, 855, 84)
	keeper.warning = 0.55
	keeper.warning_total = 1.5
	keeper.warning_power = 40
	watcher.at = Vector2(730, 480)
	watcher.warning_at = Vector2(530, 394)
	watcher.warning_radius = 35.0
	watcher.warning = 0.48
	watcher.warning_total = 1.5
	watcher.warning_power = 28
	watcher.attacks = 1
	arena.order_attack(watcher)
	game._refresh_battle()
	_expect(game.ferry_evade_button.visible and arena.ferry_escape_destination() == Vector2(530, 490),
		"the ferry shortcut chooses the farther exit when a pressure shot covers the nearer exit")
	var hp := hero.hp
	var point := game.ferry_evade_button.get_global_rect().get_center()
	_touch(point, true)
	_touch(point, false)
	await _capture("ferry-overlap-escape-1.307")
	for frame in 35:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
		for enemy in [keeper, watcher]:
			if enemy.warning > 0.0:
				arena._enemy_turn(enemy, 1.0 / 60.0)
	_expect(hero.hp == hp and hero.at.y >= 484.0, "one shortcut tap avoids both scheduled hits")

	# Reach shelter before the wave ends, then put a second shot on the way back to the target.
	hero.at = Vector2(530, 430)
	keeper.warning_lane = Rect2(205, 400, 855, 84)
	keeper.warning = 0.55
	watcher.warning = 0.0
	arena.order_attack(watcher)
	_expect(arena.evade_ferry_attack(), "the keeper still offers an escape with the watcher between shots")
	for frame in 17:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
	keeper.warning = 0.0
	watcher.at = hero.at + Vector2(200, 0)
	watcher.warning_at = hero.at + Vector2(105, 0)
	watcher.warning_radius = 30.0
	watcher.warning = 0.5
	arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(arena.order_target == null and arena.counterattack_pending(),
		"the queued attack waits while a pressure shot covers the route back")
	watcher.warning = 0.0
	arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(arena.order_target == watcher and not arena.counterattack_pending(),
		"the queued attack resumes after the route is clear")

func _check_diagonal_ferry_evade(game: Game) -> void:
	game.go("last_ferry", false, 0, false)
	var arena := game.arena
	arena.set_process(false)
	for index in [0, 1]:
		arena.seal_order = index
		arena._open_seal()
	var keeper := arena.foes[0]
	var watcher := arena.foes[-1]
	var hero := arena.heroes[0]
	hero.at = Vector2(530, 442)
	keeper.warning_lane = Rect2(205, 400, 855, 84)
	keeper.warning = 0.65
	keeper.warning_total = 1.6
	keeper.warning_power = 40
	watcher.warning_at = hero.at
	watcher.warning_radius = 84.0
	watcher.warning = 0.60
	watcher.warning_total = 1.5
	watcher.warning_power = 28
	watcher.attacks = 1
	game._refresh_battle()
	var route := arena.ferry_escape_destination()
	_expect(game.ferry_evade_button.visible and route != Vector2.INF and not is_equal_approx(route.x, hero.at.x)
		and not keeper.warning_lane.has_point(route) and not arena._warning_area_contains(watcher, route),
		"a diagonal escape is offered when both straight exits are covered by the shot")
	var point := game.ferry_evade_button.get_global_rect().get_center()
	var hp := hero.hp
	_touch(point, true)
	_touch(point, false)
	await _capture("ferry-diagonal-escape-1.308")
	for frame in 42:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
		for enemy in [keeper, watcher]:
			if enemy.warning > 0.0:
				arena._enemy_turn(enemy, 1.0 / 60.0)
	_expect(hero.hp == hp and hero.at.distance_to(route) <= 2.0,
		"one tap reaches the diagonal escape without damage (hp %d/%d, at %s, route %s)" % [hero.hp, hp, hero.at, route])

	hero.at = Vector2(530, 442)
	keeper.warning_lane = Rect2(205, 400, 855, 84)
	keeper.warning = 0.65
	watcher.warning_radius = 200.0
	watcher.warning = 0.60
	game._refresh_battle()
	_expect(not game.ferry_evade_button.visible and arena.ferry_escape_destination() == Vector2.INF,
		"a shot covering all reachable exits leaves the shortcut unavailable")

func _check_ferry_shot_route_warning(game: Game) -> void:
	game.go("last_ferry", false, 0, false)
	var arena := game.arena
	arena.set_process(false)
	for index in [0, 1]:
		arena.seal_order = index
		arena._open_seal()
	var keeper := arena.foes[0]
	var watcher := arena.foes[-1]
	var hero := arena.heroes[0]
	hero.at = Vector2(530, 360)
	watcher.warning_at = Vector2(633, 364)
	watcher.warning_radius = 32.0
	watcher.warning = 0.5
	watcher.warning_total = 1.5
	watcher.attacks = 1
	var destination := Vector2(770, 370)
	arena.move_on_ground(destination)
	game._refresh_battle()
	_expect(arena.incoming_attack(hero) == null and not arena._warning_area_contains(watcher, destination)
		and game.impact_warning.visible and game.impact_warning_text.text.contains("경로 위험")
		and game.impact_warning_source.text == "수로 감시병 · 수압탄",
		"the HUD warns about a shot landing mid-route despite safe endpoints")
	await _capture("ferry-shot-route-warning-1.309")
	keeper.warning_lane = Rect2(205, 363, 855, 46)
	keeper.warning = 0.7
	game._refresh_battle()
	_expect(game.impact_warning_source.text == "수로 감시병 · 수압탄",
		"the earlier shot takes priority over a later wave on the same route")
	keeper.warning = 0.37
	game._refresh_battle()
	_expect(game.impact_warning_source.text == "수문 수호기 · 밀물 파동",
		"a wave that arrives first takes priority over the shot")
	keeper.warning = 0.0
	game._refresh_battle()
	var target := game.impact_warning.get_node("TargetEnemy") as Button
	var point := target.get_global_rect().get_center()
	_touch(point, true)
	_touch(point, false)
	_expect(arena.order_target == watcher and not arena.goal_active, "the warning shortcut targets the shooter")
	arena.move_on_ground(Vector2(430, 355))
	game._refresh_battle()
	_expect(not game.impact_warning.visible, "changing to a safe route clears the projected warning")
	arena.move_on_ground(destination)
	game._refresh_battle()
	var stop := game.hud.get_node_or_null("FerryMoveStop") as Button
	_expect(stop != null and stop.visible and stop.text == "이동 멈추기",
		"a safe current position offers one tap to stop short of the shot")
	await _capture("ferry-shot-stop-1.310")
	var before := hero.at
	if stop != null:
		point = stop.get_global_rect().get_center()
		_touch(point, true)
		_touch(point, false)
		arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(stop != null and not stop.visible and not arena.goal_active and hero.at == before
		and not game.impact_warning.visible and arena.seal_count() == 0,
		"stopping keeps the hero and lamps in place and clears the route warning")
	arena.move_on_ground(destination)
	game._refresh_battle()
	if stop != null:
		_touch(point, true)
		hero.at = watcher.warning_at
		game._refresh_battle()
		_touch(point, false)
	_expect(stop != null and not stop.visible and arena.goal_active,
		"a stale stop gesture cannot stop the hero inside the shot")

func _check_ferry_counterattack(game: Game) -> void:
	game.go("last_ferry", false)
	var arena := game.arena
	arena.set_process(false)
	for index in [0, 1]:
		arena.seal_order = index
		arena._open_seal()
	var keeper := arena.foes[0]
	var watcher := arena.foes[-1]
	var hero := arena.heroes[0]
	hero.at = Vector2(610, 426)
	keeper.warning_lane = Rect2(205, 398, 855, 60)
	keeper.warning = 0.55
	keeper.warning_power = 40
	arena.order_attack(watcher)
	game._refresh_battle()
	var point := game.ferry_evade_button.get_global_rect().get_center()
	_touch(point, true)
	_touch(point, false)
	_expect(arena.goal_active and arena.order_target == null and arena.counterattack_pending(),
		"evading the keeper remembers the player's selected watcher")
	for frame in 19:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(not arena.goal_active and arena.order_target == null and arena.counterattack_pending(),
		"reaching the escape point does not resume the chase during the wave")
	var hp := hero.hp
	for frame in 39:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
		if keeper.warning > 0.0:
			arena._enemy_turn(keeper, 1.0 / 60.0)
	_expect(hero.hp == hp and arena.order_target == watcher and not arena.counterattack_pending(),
		"the original enemy is selected again only after the wave passes")

	hero.at = Vector2(530, 426)
	keeper.warning_at = hero.at + Vector2(42, 0)
	keeper.warning_radius = 48.0
	keeper.warning = 0.5
	arena.order_attack(keeper)
	_expect(arena.evade_ferry_attack() and arena.counterattack_pending(), "the circular strike also preserves the target")
	arena.move_on_ground(Vector2(488, 402))
	keeper.warning = 0.0
	for frame in 25:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(arena.order_target == null and not arena.counterattack_pending(), "a new manual move overrides the stored attack")

	hero.at = Vector2(530, 426)
	keeper.warning_at = hero.at + Vector2(42, 0)
	keeper.warning = 0.5
	arena.order_attack(keeper)
	var queued_before_hit := arena.evade_ferry_attack() and arena.counterattack_pending()
	keeper.warning = 0.01
	arena._enemy_turn(keeper, 1.0 / 60.0)
	_expect(queued_before_hit and hero.hp < hp and not arena.counterattack_pending(), "taking the keeper's hit cancels the queued attack")

func _check_post_lamp_evade(game: Game) -> void:
	game.go("last_ferry", false)
	var arena := game.arena
	arena.set_process(false)
	for index in [0, 1]:
		arena.seal_order = index
		arena._open_seal()
	var boss := arena.foes[0]
	var hero := arena.heroes[arena.focus]
	hero.at = Vector2(530, 426)
	boss.warning_lane = Rect2(205, 398, 855, 60)
	boss.warning = 0.45
	boss.warning_power = 40
	game._refresh_battle()
	var evade := game.ferry_evade_button
	_expect(evade.visible and evade.text == "밀물 파동 피하기" and not game.canal_seal_button.visible,
		"lighting both lamps keeps the wave escape available during the boss fight")
	await _capture("live-ferry-post-lamp-evade")
	var hp := hero.hp
	var lane := boss.warning_lane
	var button_at := evade.get_global_rect().get_center()
	_touch(button_at, true)
	_touch(button_at, false)
	for frame in 29:
		arena._hero_turn(hero, arena.focus, 1.0 / 60.0)
		if boss.warning > 0.0:
			arena._enemy_turn(boss, 1.0 / 60.0)
	_expect(hero.hp == hp and not lane.has_point(hero.at) and arena.seal_count() == 0,
		"one screen touch evades the post-lamp wave without affecting the completed objective")
	hero.at = Vector2(530, 380)
	boss.warning_lane = lane
	boss.warning = 0.45
	arena.move_on_ground(Vector2(550, 428))
	game._refresh_battle()
	_expect(evade.visible and arena.ferry_escape_destination() == hero.at,
		"the shortcut can stop an existing move before it crosses into the wave")
	_expect(game.impact_warning.visible and game.impact_warning_text.text.contains("경로 위험")
		and game.impact_warning_source.text == "수문 수호기 · 밀물 파동",
		"the ferry identifies the wave before the moving hero enters its lane")
	var safe_at := hero.at
	_touch(button_at, true)
	_touch(button_at, false)
	arena._hero_turn(hero, arena.focus, 1.0 / 60.0)
	_expect(hero.at == safe_at and not arena.goal_active, "touching evade stops the risky move at the safe location")
	_expect(not game.impact_warning.visible, "stopping outside the wave clears its route warning")
	arena.move_on_ground(Vector2(550, 375))
	game._refresh_battle()
	_expect(not evade.visible and arena.goal_active,
		"an existing safe movement keeps priority over the escape shortcut")
	hero.at = Vector2(530, 426)
	arena.move_on_ground(hero.at)
	boss.warning_lane = Rect2()
	boss.warning_at = hero.at + Vector2(42, 0)
	boss.warning_radius = 48.0
	boss.warning = 0.22
	game._refresh_battle()
	_expect(evade.visible and evade.text == "수문 강타 피하기",
		"the circular strike still offers a named escape after both lamps are lit")
	boss.warning = 0.0
	var watcher := arena.foes[-1]
	watcher.warning_at = hero.at
	watcher.warning_radius = 65.0
	watcher.warning = 0.8
	game._refresh_battle()
	_expect(not evade.visible, "the ranged watcher warning does not show the boss escape button")
