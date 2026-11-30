extends SceneTree

const SceneWait = preload("res://tests/scene_wait.gd")

const Game = preload("res://scripts/game.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Arena = preload("res://scripts/arena.gd")
const CAPTURES := "res://docs/screenshots/coastal-expansion/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if Checkpoint.describe("windbreak_dyke").is_empty():
		push_error("The dyke is not a playable checkpoint.")
		quit(1)
		return
	var save_fixture := "user://coastal-%d.cfg" % OS.get_process_id()
	var game := _launch(save_fixture)
	game.go("epilogue", false)
	var ending_art := game._scene_art_paths(game.next_scene_to_prepare)
	expect("res://assets/backdrops/coastal_harbor.webp" in ending_art
		and "res://assets/backdrops/windbreak_dyke.webp" in ending_art
		and "res://assets/backdrops/last_ferry.webp" not in ending_art,
		"the first ending prepares the harbor and only the first coastal encounter")
	game._epilogue_end()
	var entry := game.modal.get_node("CoastalJourney") as Button
	var entry_obstruction := game.save_path + ".tmp"
	DirAccess.make_dir_absolute(entry_obstruction)
	entry.pressed.emit()
	expect(game.stage == "epilogue" and game.equipment_state.is_empty() and Checkpoint.read(game.save_path) == "epilogue",
		"blocked first departure preserves the ending and does not grant starter rewards")
	DirAccess.remove_absolute(entry_obstruction)
	(game.modal.get_node("SecondaryAction") as Button).pressed.emit()
	expect(game.stage == "coastal_harbor" and game.equipment_state.stones == 2, "the ending opens the harbor and grants starter equipment")
	var gold_label := game.hud.get_node_or_null("CoastalGold") as Label
	expect(game.equipment_state.get("gold") == 20 and gold_label != null and gold_label.text == "금화 20",
		"arriving at the harbor saves and displays 20 gold")
	var initial_preparation := game._scene_art_paths("coastal_records")
	expect("res://assets/backdrops/windbreak_dyke.webp" in initial_preparation
		and "res://assets/backdrops/last_ferry.webp" not in initial_preparation,
		"the harbor prepares the next unlocked encounter alongside its record banners")
	expect(_loadout_text(game, "leon").contains("배달 검 / 부적 없음") and _loadout_text(game, "doran").contains("근위 방패 / 부적 없음"),
		"first arrival lists the equipped starting weapons and empty charms")
	var doran_gear := game.hud.get_node_or_null("CoastalLoadout/doran") as Button
	expect(doran_gear != null and doran_gear.size.y >= 44, "the harbor summary is a full-size equipment shortcut")
	if doran_gear != null:
		var gear_hash := FileAccess.get_sha256(game.save_path)
		await _capture("live-harbor-gear-shortcuts")
		doran_gear.grab_focus()
		doran_gear.pressed.emit()
		var panel := game.modal.get_node("EquipmentScreen")
		expect((panel.get_node("doran") as Button).button_pressed and (panel.get("_before") as Label).text.contains("근위 방패")
			and (panel.get("_after") as Label).text == "비어 있음",
			"one touch opens Doran's current weapons and charms")
		await _capture("live-harbor-gear-doran")
		(panel.get_node("Return") as Button).pressed.emit()
		expect(root.gui_get_focus_owner() == doran_gear and FileAccess.get_sha256(game.save_path) == gear_hash,
			"closing the preview restores focus without saving")
	var records_button := game.hud.get_node_or_null("CoastalRecords") as Button
	expect(records_button != null and records_button.size.y >= 44, "the harbor offers one-tap access to recent coast records")
	if records_button != null:
		var campaign_hash := FileAccess.get_sha256(game.save_path)
		game.coastal_rematch_records["windbreak_dyke"] = {"time": 195, "survivors": 3, "gear": {
			"leon": {"weapon": "맞바람 제방검 +2", "charm": "틈새 부적"},
			"doran": {"weapon": "수호 방패 +1", "charm": "수문 인장"},
		}, "triggers": {"수호 방패": 2}}
		game.coastal_rematch_records["last_ferry"] = {"time": 420, "survivors": 4}
		game.coastal_rematch_records["sluice_lookout"] = {"time": 290, "survivors": 4, "gear": game._coastal_gear_snapshot()}
		records_button.pressed.emit()
		var dyke_record := game.modal.get_node_or_null("Record_windbreak_dyke") as Label
		var ferry_record := game.modal.get_node_or_null("Record_last_ferry") as Label
		var empty_record := game.modal.get_node_or_null("Record_tide_corridor") as Label
		var current_gear := game.modal.get_node_or_null("CoastalCurrentGear") as Label
		expect(current_gear != null and current_gear.text.contains("레온 · 배달 검 / 부적 없음")
			and current_gear.text.contains("도란 · 근위 방패 / 부적 없음"),
			"the records show the current outgoing loadout independently from past equipment")
		expect(dyke_record != null and dyke_record.text.contains("장비 4부위 다름")
			and not ferry_record.text.contains("부위 다름"),
			"the difference count compares known slots and omits legacy data")
		expect((game.modal.get_node("Record_sluice_lookout") as Label).text.contains("장비 같음"),
			"an identical loadout is identified without an extra comparison step")
		await _capture("live-harbor-current-gear-records")
		expect(dyke_record != null and dyke_record.text.contains("19.5초 · 생존 3/4")
			and dyke_record.text.contains("맞바람 제방검 +2 / 틈새 부적") and dyke_record.text.get_slice_count("\n") == 3
			and not dyke_record.text.contains("수호 방패 2회"),
			"the harbor record keeps its three summary lines and leaves activations to the detail")
		var detail := game.modal.get_node_or_null("RecordTriggerDetail_windbreak_dyke") as Button
		expect(detail != null and not game.modal.has_node("RecordTriggerDetail_last_ferry"),
			"the harbor record offers full activations only for entries with activation data")
		if detail != null:
			detail.pressed.emit()
			expect(game.modal.get_node("ActivationRow_0/Current").text == "2회"
				and not game.modal.has_node("ActivationRow_0/Before"), "a saved record shows its own total without inventing prior data")
			(game.modal.get_meta(&"system_back") as Callable).call()
			expect(root.gui_get_focus_owner() == detail and FileAccess.get_sha256(game.save_path) == campaign_hash,
				"returning from record activation detail preserves focus and progress")
		expect(ferry_record != null and ferry_record.text.contains("42.0초") and not ferry_record.text.contains("발동")
			and empty_record != null and empty_record.text.contains("기록 없음"),
			"old and empty records remain distinct")
		expect(not game.modal.has_node("Retry_last_ferry") and not game.modal.has_node("Retry_windbreak_dyke"),
			"local records never bypass first-clear progression")
		var illustrated := true
		for area: String in ["windbreak_dyke", "tide_corridor", "sluice_lookout", "last_ferry"]:
			var banner := game.modal.get_node_or_null("RecordArt_" + area) as TextureRect
			var texture := banner.texture if banner != null else null
			illustrated = illustrated and texture != null and texture.get_size() == Vector2(952, 100)
			illustrated = illustrated and texture.resource_path.ends_with("battle_previews/record_" + area + ".webp")
			illustrated = illustrated and banner.mouse_filter == Control.MOUSE_FILTER_IGNORE
		expect(illustrated, "each record card uses a compact battle banner that does not intercept touch")
		var records_workshop := game.modal.get_node_or_null("RecordsWorkshop") as Button
		expect(records_workshop != null and records_workshop.size.y >= 44, "the records have a direct workshop action")
		if records_workshop != null:
			await _capture("live-harbor-record-workshop")
			records_workshop.pressed.emit()
			var workshop_panel := game.modal.get_node("EquipmentScreen")
			var return_button := workshop_panel.get_node("Return") as Button
			expect(return_button.text == "기록으로" and Checkpoint.read(game.save_path) == "coastal_harbor",
				"the workshop labels its return to the records")
			await _capture("live-harbor-record-workshop-return")
			(workshop_panel.get_node("dyke_sword") as Button).pressed.emit()
			return_button.pressed.emit()
			var restored := game.modal.get_node("Record_windbreak_dyke") as Label
			expect(restored.text.contains("19.5초") and root.gui_get_focus_owner() == game.modal.get_node("RecordsWorkshop")
				and FileAccess.get_sha256(game.save_path) == campaign_hash,
				"viewing equipment returns to the same record and focus without saving")
		await _capture("live-harbor-record-art")
		await _capture("live-harbor-recent-records")
		var close_records := game.modal.get_meta(&"system_back") as Callable
		close_records.call()
		expect(root.gui_get_focus_owner() == records_button and FileAccess.get_sha256(game.save_path) == campaign_hash,
			"closing records restores focus without writing progress")
		game.coastal_rematch_records.clear()
	var supplies := game.hud.get_node_or_null("CoastalSupplies") as Button
	expect(supplies != null and supplies.text.contains("붕대"), "the harbor offers supplies without interrupting departure")
	if supplies != null:
		var checkpoint_hash := FileAccess.get_sha256(game.save_path)
		supplies.pressed.emit()
		var supply_copy := game.modal.get_node("DialogBody") as Label
		expect("조작 중인 동료의 체력이 가득 차면" in supply_copy.text
			and "50% 이하" in supply_copy.text and "새벽 매듭" not in supply_copy.text,
			"the selector explains the low-health fallback even without an equipped charm")
		await _capture("coastal-supply-rules-base-1.320")
		await _capture("live-coastal-supply-choice")
		var oil := game.modal.get_node("CoastalOil") as Button
		var bandage := game.modal.get_node("TertiaryAction") as Button
		expect(oil.icon != null and bandage.icon != null and oil.icon != bandage.icon,
			"the selector shows distinct sprites for the two supplies")
		expect(bandage.disabled and "현재 준비" in bandage.text and not oil.disabled
			and root.gui_get_focus_owner() == game.modal.get_node("SecondaryAction"),
			"the prepared bandage is marked and only the alternative can change the setting")
		await _capture("coastal-supply-current-bandage-1.321")
		await _capture("live-coastal-supply-icons-choice")
		var settings_obstruction := game.settings_path + ".tmp"
		DirAccess.make_dir_absolute(settings_obstruction)
		oil.pressed.emit()
		expect(game.coastal_supply == "bandage" and bandage.disabled and not oil.disabled
			and "다시 선택" in supply_copy.text,
			"a failed write keeps the current marker and leaves the alternative available to retry")
		DirAccess.remove_absolute(settings_obstruction)
		DirAccess.make_dir_absolute(game.settings_path)
		oil.pressed.emit()
		var reopened := Game.new()
		reopened.settings_path = game.settings_path
		reopened._load_settings()
		expect(game.coastal_supply == "bandage" and reopened.coastal_supply == "bandage"
			and not FileAccess.file_exists(settings_obstruction),
			"a rejected file replacement cannot silently apply the failed selection after restart")
		reopened.free()
		DirAccess.remove_absolute(game.settings_path)
		oil.pressed.emit()
		var supply_settings := ConfigFile.new()
		expect(supply_settings.load(game.settings_path) == OK
			and supply_settings.get_value("gameplay", "coastal_supply") == "oil"
			and FileAccess.get_sha256(game.save_path) == checkpoint_hash,
			"the selected supply persists without writing a campaign checkpoint")
		supplies.pressed.emit()
		oil = game.modal.get_node("CoastalOil") as Button
		bandage = game.modal.get_node("TertiaryAction") as Button
		expect(oil.disabled and "현재 준비" in oil.text and not bandage.disabled
			and FileAccess.get_sha256(game.save_path) == checkpoint_hash,
			"reopening marks oil as current and leaves bandage available")
		await _capture("coastal-supply-current-oil-1.321")
		(game.modal.get_node("SecondaryAction") as Button).pressed.emit()
	var starting_equipment := game.equipment_state
	var arrival_hash := FileAccess.get_sha256(game.save_path)
	await _capture("live-harbor-first-reward")
	var expected_rewards := [
		"첫 승리 보상 · 금화 30 · 수호 방패 · 틈새 부적 · 강화석 2개",
		"첫 승리 보상 · 금화 30 · 강화석 2개",
		"첫 승리 보상 · 금화 30 · 강화석 2개",
		"첫 승리 보상 · 금화 40 · 수문 인장",
	]
	var gold_totals := [50, 80, 110, 150]
	for index in expected_rewards.size():
		var preview := game.hud.get_node_or_null("CoastalFirstReward") as Label
		expect(preview != null and preview.text == expected_rewards[index]
			and preview.get_parent() == game.hud,
			"harbor preview matches the next first-clear reward at step %d" % index)
		game.equipment_state = Equipment.grant_reward(game.equipment_state, Equipment.REWARD_ORDER[index + 1])
		expect(game.equipment_state.get("gold") == gold_totals[index], "first-clear gold matches the advertised total")
		game.go("coastal_harbor", false, 0, false)
	expect(not game.hud.has_node("CoastalFirstReward") and FileAccess.get_sha256(game.save_path) == arrival_hash,
		"the cleared harbor shows no first-clear reward and previewing the routes does not write the checkpoint")
	game.equipment_state = starting_equipment
	game.go("coastal_harbor", false, 0, false)
	await _capture("live-harbor")
	var obstruction := game.save_path + ".tmp"
	DirAccess.make_dir_absolute(obstruction)
	game.hud.get_node("DykeDeparture").pressed.emit()
	await SceneWait.after_preparation(game)
	expect(game.stage == "coastal_harbor" and Checkpoint.read(game.save_path) == "coastal_harbor",
		"a failed departure cannot leave the saved harbor")
	DirAccess.remove_absolute(obstruction)
	(game.modal.get_node("SecondaryAction") as Button).pressed.emit()
	game.arena.set_process(false)
	game.arena.select(3)
	for hero in game.arena.heroes:
		hero.hp = 0
	game.arena.step(0.016)
	await create_timer(0.85).timeout
	for child in game.modal.get_children():
		if child is Button and child.text == "다시 도전":
			child.pressed.emit()
			break
	expect(game.stage == "windbreak_dyke" and game.arena.focus == 3
		and game.arena.heroes[3].hp == game.arena.heroes[3].max_hp,
		"direct retry restores the last explicitly selected companion with full health")
	game.arena.set_process(false)
	game.arena.select(3)
	for hero in game.arena.heroes:
		hero.hp = 0
	game.arena.step(0.016)
	await create_timer(0.85).timeout
	(game.modal.get_node("TertiaryAction") as Button).pressed.emit()
	var prep := game.modal.get_node("EquipmentScreen")
	expect((prep.get_node("doran") as Button).button_pressed and not prep.has_node("guard_shield")
		and (prep.get("_before") as Label).text.contains("근위 방패") and not (prep.get_node("Enhance") as Button).visible,
		"defeat retains Doran's overview before his upgradeable shield is earned")
	(prep.get_node("Return") as Button).pressed.emit()
	var after_defeat := Checkpoint.progress(game.save_path)
	expect(game.stage == "coastal_harbor" and after_defeat.stage == "coastal_harbor"
		and after_defeat.equipment.stones == 2 and not after_defeat.equipment.reward_ids.has("dyke_clear"),
		"leaving a first-attempt defeat keeps the reward unclaimed")
	var departure := game.hud.get_node("DykeDeparture") as Button
	expect(departure.text.contains("제방으로"), "a defeat leaves the original departure available")
	departure.pressed.emit()
	await SceneWait.after_preparation(game)
	var arena := game.arena
	arena.set_process(false)
	var runner := arena.foes[0]
	var leader := arena.heroes[0]
	var supplied := game.hud.get_node_or_null("CoastalSupplyUse") as Button
	expect(supplied != null and supplied.text.contains("장막 기름"), "the equipped supply is ready in the battle HUD")
	if supplied != null:
		arena.select(1)
		game._refresh_battle()
		expect(supplied.icon != null and supplied.text.contains("리안 · 보호막 +20") and supplied.text.contains("1회"),
			"the supply button follows the selected ally and shows the possible shield gain")
		expect(supplied.get_combined_minimum_size().x <= supplied.size.x and supplied.get_combined_minimum_size().y <= supplied.size.y,
			"the supply icon and the two lines fit its touch target")
		await _capture("live-coastal-supply-icons-target")
		arena.select(0)
		game._refresh_battle()
		leader.shield = 20
		game._refresh_battle()
		supplied.pressed.emit()
		expect(leader.shield == 20 and supplied.disabled and not arena.coastal_supply_used
			and supplied.text.contains("보호막 충분") and supplied.text.contains("1회"),
			"a full shield keeps the oil and explains why the button is unavailable")
		await _capture("live-coastal-supply-gain-full")
		leader.shield = 5
		game._refresh_battle()
		expect(not supplied.disabled and supplied.text.contains("레온 · 보호막 +15")
			and supplied.get_global_rect().end.x < game.objective.get_global_rect().position.x,
			"the preview displays only the additional shield without covering the action cue")
		await _capture("live-coastal-supply-gain-ready")
		supplied.pressed.emit()
		expect(leader.shield == 20 and supplied.disabled, "oil raises the selected ally's shield to 20 and spends one use")
		await _capture("live-coastal-supply-oil")
		supplied.pressed.emit()
		expect(leader.shield == 20 and supplied.disabled, "a rapid second press cannot reuse the supply")
		leader.shield = 0
	arena.prepare_coastal_supply("bandage")
	if supplied != null:
		game._set_coastal_supply_icon(supplied, "bandage", 42)
	arena.use_coastal_supply()
	expect(leader.hp == leader.max_hp and not arena.coastal_supply_used, "a full-health ally keeps the bandage")
	game.cue_timeout = 0.0
	game._refresh_battle()
	expect(supplied != null and supplied.disabled and supplied.text.contains("체력 가득"),
		"a healthy target is shown as unable to benefit from the bandage")
	var injured := arena.heroes[2]
	var second_injured := arena.heroes[1]
	var fallen := arena.heroes[3]
	injured.hp = 17
	second_injured.hp = 40
	fallen.hp = 0
	game._refresh_battle()
	expect(supplied != null and not supplied.disabled and supplied.text.contains("에다 · 체력 +16")
		and not arena.coastal_supply_used and arena.focus == 0,
		"the unused bandage offers one-touch aid to the most injured living ally")
	if supplied != null:
		expect(supplied.get_global_rect().end.x < game.objective.get_global_rect().position.x,
			"the suggested ally fits without covering the battle cue")
	await _capture("coastal-bandage-remote-ready-1.278")
	var press := InputEventScreenTouch.new()
	press.position = root.get_final_transform() * supplied.get_global_rect().get_center()
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	injured.hp = injured.max_hp
	game._refresh_battle()
	press = press.duplicate() as InputEventScreenTouch
	press.pressed = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	expect(not arena.coastal_supply_used and second_injured.hp == 40,
		"a held touch never spends the supply on a newly suggested target")
	injured.hp = 17
	arena.move_on_ground(leader.at + Vector2(68, 32))
	var destination := arena.goal
	game._refresh_battle()
	supplied.pressed.emit()
	expect(arena.coastal_supply_used and injured.hp == 33 and second_injured.hp == 40 and arena.focus == 0
		and arena.goal_active and arena.goal == destination, "one bandage press heals Edda and preserves Leon's movement")
	await _capture("coastal-bandage-remote-used-1.278")
	injured.hp = 17
	arena.prepare_coastal_supply("bandage")
	arena.select(2)
	arena.queue_redraw()
	game._refresh_battle()
	expect(supplied != null and not supplied.disabled and supplied.text.contains("에다 · 체력 +16"),
		"switching to the suggested ally restores the normal usable recovery preview")
	await _capture("live-coastal-bandage-switch-target")
	injured.hp = injured.max_hp
	second_injured.hp = second_injured.max_hp
	fallen.hp = fallen.max_hp
	arena.select(1)
	var ally := arena.heroes[1]
	ally.hp -= 5
	game._refresh_battle()
	expect(supplied != null and not supplied.disabled and supplied.text.contains("리안 · 체력 +5"),
		"the recovery preview is limited to missing HP")
	ally.hp = ally.max_hp - 32
	var expected_heal := roundi(ally.max_hp * 0.18)
	expect(arena.use_coastal_supply() and ally.hp == ally.max_hp - 32 + expected_heal and leader.hp == leader.max_hp,
		"the bandage heals only the selected ally at 18 percent max health")
	ally.hp = ally.max_hp
	arena.select(0)
	arena.prepare_coastal_supply("oil")
	if supplied != null:
		game._set_coastal_supply_icon(supplied, "oil", 42)
	expect(not arena.coastal_supply_used, "a newly prepared encounter has a fresh supply")
	# Keep the other heroes out of the way for deterministic warning, avoidance and hit checks.
	for index in range(1, arena.heroes.size()):
		arena.heroes[index].at = Vector2(186, 337 + index * 58)
	arena.heroes[0].at = Vector2(530, 430)
	runner.at = Vector2(910, 430)
	runner.attack_wait = 0.0
	arena.step(0.016)
	game._refresh_battle()
	expect(arena.incoming_attack(leader) == runner, "the visible charge path reports the runner as the incoming threat")
	var opening := game.hud.get_node_or_null("DykeOpening") as Panel
	expect(opening != null and not opening.visible, "the opening timer stays hidden while the runner is guarding")
	expect(arena.health_plates().any(func(plate: Dictionary) -> bool: return plate.unit == runner and plate.get("title", "").ends_with("방어")),
		"the charging runner's nameplate identifies its guard")
	var runner_hp := runner.hp
	arena._deal(runner, 40)
	expect(runner_hp - runner.hp == 10, "the runner only takes a quarter of incoming damage while guarding")
	runner.hp = runner_hp
	await _capture("live-dyke-armor-brace")
	await _capture("live-dyke-warning")
	var before: int = leader.hp
	var evade := game.hud.get_node_or_null("DykeEvade") as Button
	expect(evade != null and evade.visible, "the dyke displays a dodge shortcut for the threatened ally")
	var lane := runner.warning_lane
	if evade != null:
		await _capture("live-dyke-dodge-shortcut")
		var position := leader.at
		leader.at = Vector2(Arena.DYKE_FIELD.end.x, Arena.DYKE_FIELD.position.y + 12.0)
		runner.warning_lane = Rect2(leader.at - Vector2(56, 33), Vector2(112, 66))
		var edge_escape := arena.dyke_escape_destination()
		expect(Arena.DYKE_FIELD.has_point(edge_escape) and not runner.warning_lane.has_point(edge_escape),
			"the shortcut stays inside the field when the nearest edge is blocked")
		leader.at = position
		runner.warning_lane = lane
		arena.order_attack(runner)
		evade.pressed.emit()
		expect(arena.goal_active and not lane.has_point(arena.move_destination()) and arena.counterattack_pending(),
			"one press picks a point outside the lane and keeps the target for after the dodge")
		for index in 22:
			arena.step(1.0 / 60.0)
		expect(arena.order_target == null and arena.counterattack_pending(),
			"the party leader waits outside the lane until the charge passes")
	else:
		arena.move_on_ground(Vector2(535, 520))
	for index in 120:
		arena.step(1.0 / 60.0)
	expect(leader.hp == before and runner.at.x < 910 and arena.dyke_exposed_until > arena.clock,
		"the runner moves through the lane and leaves a safe counterattack window")
	game._refresh_battle()
	expect(evade != null and not evade.visible and arena.order_target == runner and not arena.counterattack_pending(),
		"the shortcut hides and attacks the original target after the successful dodge")
	await _capture("live-dyke-dodge-resume")
	expect(opening != null and opening.visible, "an actual dodge makes the counterattack timer appear")
	if opening != null:
		var opening_text := opening.get_node("DykeOpeningText") as Label
		var gauge := opening.get_node("DykeOpeningGauge") as ColorRect
		var original_deadline := arena.dyke_exposed_until
		arena.dyke_exposed_until = arena.clock + 0.8999
		game._refresh_battle()
		expect(opening_text.text == "달음꾼 빈틈 · 0.9초" and absf(gauge.size.x - 150.0) < 0.1,
			"half the opening shows half the gauge and the actual time remaining")
		game.battle_speed_button.pressed.emit()
		expect(opening_text.text == "달음꾼 빈틈 · 1.2초" and absf(gauge.size.x - 150.0) < 0.1,
			"slower combat extends wall-clock time without changing the gauge fraction")
		await _capture("live-dyke-opening-countdown")
		arena.dyke_exposed_until = arena.clock
		game._refresh_battle()
		expect(not opening.visible, "the timer disappears as soon as the guarding damage rule returns")
		arena.dyke_exposed_until = original_deadline
		game.battle_speed_button.pressed.emit()
	expect(arena.health_plates().any(func(plate: Dictionary) -> bool: return plate.unit == runner and plate.get("title", "").ends_with("빈틈")),
		"the runner's nameplate explicitly identifies the counterattack opening")
	runner_hp = runner.hp
	arena._deal(runner, 40)
	expect(runner_hp - runner.hp == 40, "the same attack deals full damage in the counterattack opening")
	runner.hp = runner_hp
	await _capture("live-dyke-armor-opening")
	runner.at = Vector2(910, 430)
	leader.at = Vector2(530, 430)
	runner.attack_wait = 0.0
	arena.step(0.016)
	for index in 120:
		arena.step(1.0 / 60.0)
	expect(leader.hp == before - runner.info.damage, "remaining in the path takes exactly one contact hit")
	DirAccess.make_dir_absolute(obstruction)
	arena.order_attack(runner)
	for index in 1200:
		if arena.resolved:
			break
		if index % 30 == 0:
			arena.quick_cast(0)
		arena.step(1.0 / 60.0)
	expect(arena.won, "attacks and skills can win the dyke encounter at starter strength")
	await create_timer(0.85).timeout
	expect(game.stage == "windbreak_dyke" and game.save_error and game.equipment_state.stones == 2
		and Checkpoint.read(game.save_path) == "windbreak_dyke", "a blocked victory save keeps the old stage and withholds the award")
	expect(game.equipment_state.get("gold") == 20 and Checkpoint.progress(game.save_path).equipment.get("gold") == 20,
		"a blocked first clear does not pay gold in memory or in the checkpoint")
	DirAccess.remove_absolute(obstruction)
	for child in game.modal.get_children():
		if child is Button and child.text == "다시 저장":
			child.pressed.emit()
			break
	expect(game.stage == "coastal_harbor" and game.equipment_state.stones == 4,
		"first victory commits the harbor and rewards together")
	expect(game._coastal_preparation_target() == "tide_corridor",
		"the unlocked corridor takes priority over warming another dyke run")
	var screen := game.modal.get_node("EquipmentScreen")
	var balance := screen.get_node_or_null("ResourceBalance") as Label
	expect(balance != null and balance.text == "금화 50 · 강화석 4개"
		and Checkpoint.progress(game.save_path).equipment.get("gold") == 50
		and (screen.get_node("EquipmentListHeading") as Label).text == "금화 +30 · 강화석 +2개",
		"the saved gold and stones appear on the first-clear reward screen")
	(screen.find_child("guard_shield", true, false) as Button).pressed.emit()
	await _capture("live-dyke-reward")
	(screen.find_child("Equip", true, false) as Button).pressed.emit()
	expect(_loadout_text(game, "doran").contains("수호 방패"), "the harbor updates after equipping from the reward panel")
	var workshop_button := screen.get_node_or_null("RewardWorkshop") as Button
	expect(workshop_button != null and workshop_button.text == "작업대로",
		"the dyke rewards provide direct access to the workshop")
	if workshop_button != null:
		var saved_reward := FileAccess.get_sha256(game.save_path)
		await _capture("live-dyke-reward-workshop-link")
		workshop_button.pressed.emit()
		var workshop := game.modal.get_node("EquipmentScreen")
		var return_to_rewards := workshop.get_node("Return") as Button
		var workshop_depart := workshop.get_node("CoastalDeparture") as Button
		var shield := workshop.get_node("guard_shield") as Button
		expect(shield.button_pressed and (workshop.get_node("doran") as Button).button_pressed
			and root.gui_get_focus_owner() == shield,
			"the workshop opens on the selected shield and wearer with focus on the same item")
		expect(return_to_rewards.text == "전리품으로" and workshop_depart.text == "밀물 회랑으로"
			and (workshop.get_node("Enhance") as Button).text.contains("+1 강화"),
			"the workshop keeps both the reward return and the named next battle alongside enhancement")
		await _capture("live-dyke-workshop-selected-shield")
		return_to_rewards.pressed.emit()
		screen = game.modal.get_node("EquipmentScreen")
		expect(screen.has_node("opening_charm") and (screen.get_node("guard_shield") as Button).text.contains("도란 장착")
			and FileAccess.get_sha256(game.save_path) == saved_reward,
			"returning shows both rewards and the saved wearer without writing a checkpoint")
		(screen.get_node("opening_charm") as Button).pressed.emit()
		(screen.get_node("doran") as Button).pressed.emit()
		(screen.get_node("RewardWorkshop") as Button).pressed.emit()
		workshop = game.modal.get_node("EquipmentScreen")
		expect((workshop.get_node("opening_charm") as Button).button_pressed and (workshop.get_node("doran") as Button).button_pressed
			and (workshop.get("_after") as Label).text.contains("방패 밀치기"),
			"a chosen recipient carries over for a shared charm")
		(workshop.get_node("dyke_sword") as Button).pressed.emit()
		(workshop.get_node("Enhance") as Button).pressed.emit()
		var upgraded: Dictionary = Checkpoint.progress(game.save_path).equipment
		expect(upgraded.levels.dyke_sword == 1 and upgraded.stones == 3 and upgraded.equipped.doran.weapon == "guard_shield",
			"enhancing from the reward workshop saves one upgrade and preserves the equipped reward")
		(workshop.get_node("Return") as Button).pressed.emit()
		screen = game.modal.get_node("EquipmentScreen")
		expect((screen.get_node("opening_charm") as Button).button_pressed and (screen.get_node("doran") as Button).button_pressed
			and root.gui_get_focus_owner() == screen.get_node("opening_charm"),
			"returning from a different workshop item restores the original charm comparison")
		await _capture("live-dyke-workshop-restored-charm")
	await _capture("live-dyke-next-battle")
	var next_battle := screen.get_node_or_null("CoastalDeparture") as Button
	expect(next_battle != null and next_battle.text == "밀물 회랑으로",
		"the dyke reward offers the unlocked corridor by name")
	if next_battle != null:
		DirAccess.make_dir_absolute(obstruction)
		next_battle.pressed.emit()
		await SceneWait.after_preparation(game)
		expect(Checkpoint.read(game.save_path) == "coastal_harbor"
			and Checkpoint.progress(game.save_path).equipment.equipped.doran.weapon == "guard_shield",
			"a blocked departure preserves the awarded and equipped shield")
		for child in game.modal.get_children():
			if child is Button and child.text == "돌아가기":
				child.pressed.emit()
				break
		expect(root.gui_get_focus_owner() == next_battle and screen.is_visible_in_tree(),
			"canceling departure restores the reward panel and its focus")
		DirAccess.remove_absolute(obstruction)
		next_battle.pressed.emit()
		await SceneWait.after_preparation(game)
		expect(game.stage == "tide_corridor" and Checkpoint.read(game.save_path) == "tide_corridor"
			and Checkpoint.progress(game.save_path).equipment.equipped.doran.weapon == "guard_shield"
			and Checkpoint.progress(game.save_path).equipment.levels.dyke_sword == 1,
			"one reward-screen press starts the corridor with the equipped shield and enhancement")
		game.go("coastal_harbor", false)
	game.queue_free()
	await process_frame
	game = _launch(save_fixture)
	expect(is_instance_valid(game.chapter_replay_button), "the title still offers chapter replay from an expansion checkpoint")
	game._continue_play()
	expect(game.stage == "coastal_harbor" and game.equipment_state.equipped.doran.weapon == "guard_shield",
		"a fresh game instance can continue at the harbor with the reward equipped")
	expect(game.coastal_supply == "oil", "a fresh game instance restores the supply preference")
	expect(_loadout_text(game, "doran").contains("수호 방패"), "continuing at the harbor restores the equipped weapon summary")
	(game.hud.get_node("CoastalRecords") as Button).pressed.emit()
	var dyke_retry := game.modal.get_node_or_null("Retry_windbreak_dyke") as Button
	expect(dyke_retry != null and dyke_retry.size.y >= 44 and not game.modal.has_node("Retry_tide_corridor"),
		"only the cleared dyke offers a direct retry even before the first rematch record")
	if dyke_retry != null:
		await _capture("live-harbor-record-retry")
		DirAccess.make_dir_absolute(obstruction)
		dyke_retry.pressed.emit()
		await SceneWait.after_preparation(game)
		for child in game.modal.get_children():
			if child is Button and child.text == "돌아가기":
				child.pressed.emit()
				break
		expect(root.gui_get_focus_owner() == dyke_retry and Checkpoint.read(game.save_path) == "coastal_harbor",
			"canceling a failed record launch returns to the same card and keeps the harbor saved")
		DirAccess.remove_absolute(obstruction)
		dyke_retry.pressed.emit()
		await SceneWait.after_preparation(game)
		expect(game.stage == "windbreak_dyke" and Checkpoint.read(game.save_path) == "windbreak_dyke"
			and game.equipment_state.equipped.doran.weapon == "guard_shield",
			"one record press starts the named stage with the saved loadout")
		game.go("coastal_harbor", false)
	else:
		game._resume()
	game._commit_equipment(func(state: Dictionary) -> Dictionary:
		var armed := Equipment.equip(state, "leon", "dyke_sword")
		var path := Equipment.choose_path(armed, "dyke_sword", "headwind")
		return Equipment.equip(path, "leon", "opening_charm"))
	expect(_loadout_text(game, "leon").contains("맞바람 제방검 +1 / 틈새 부적"), "the summary combines the enhancement, upgrade path and equipped charm")
	var before_change := _loadout_text(game, "leon")
	obstruction = game.save_path + ".tmp"
	DirAccess.make_dir_absolute(obstruction)
	game._commit_equipment(func(state: Dictionary) -> Dictionary: return Equipment.enhance(state, "dyke_sword"))
	DirAccess.remove_absolute(obstruction)
	expect(_loadout_text(game, "leon") == before_change, "a failed equipment save leaves the harbor summary untouched")
	await _capture("live-harbor-loadout")
	game.hud.get_node("DykeDeparture").pressed.emit()
	await SceneWait.after_preparation(game)
	expect(game.arena.heroes_by_id.doran.info.skills[2].damage == 42 and game.roster.doran.skills[2].damage == 38,
		"the reward boosts only the expansion loadout")
	arena = game.arena
	arena.set_process(false)
	runner = arena.foes[0]
	leader = arena.heroes[0]
	leader.at = Vector2(530, 430)
	runner.at = Vector2(910, 430)
	runner.attack_wait = 0.0
	arena.step(0.016)
	arena.move_on_ground(Vector2(535, 520))
	for index in 108:
		arena.step(1.0 / 60.0)
	expect(arena._dyke_counters.get(leader, 0.0) > arena.clock, "a successful dodge arms the equipped charm")
	game._refresh_battle()
	expect(game.objective.text == "틈새 부적 · 레온의 반격 기술 ‘푸른 돌진’", "the dodge names the charm, wearer and skill")
	expect(game.skill_tags[0].text.begins_with("반격 ") and game.skill_gauges[0].visible,
		"the usable dash displays the counter timer and gauge")
	expect(game.skill_tags[0].text == "반격 4초", "the counter shows four seconds at normal speed")
	arena.simulation_speed = 0.75
	game._refresh_battle()
	expect(game.skill_tags[0].text == "반격 6초", "the counter timer accounts for slow battle speed")
	arena.simulation_speed = 1.0
	arena.select(3)
	game._refresh_battle()
	expect(not game.skill_tags[0].text.begins_with("반격 "), "a different wearer does not inherit the counter timer")
	arena.select(0)
	leader.cooldowns[0] = 1.0
	game._refresh_battle()
	expect(game.skill_buttons[0].disabled and game.skill_tags[0].text == "1초 남음", "cooldown takes precedence over the counter")
	leader.cooldowns[0] = 0.0
	arena.range_slot = 0
	game._refresh_battle()
	expect(game.skill_tags[0].text == "조준 중", "aiming keeps its cue during the counter window")
	arena.range_slot = -1
	game._refresh_battle()
	await _capture("live-dyke-counter-ready")
	var enemy_before := runner.hp
	expect(arena.quick_cast(0) and runner.hp == enemy_before - 39,
		"the equipped attack path and charm boost the actual skill to the capped damage")
	game._refresh_battle()
	expect(game.objective.text == "맞바람 + 틈새 부적 · 반격 위력 +6", "the combined cue names both sources and reports the capped bonus")
	expect(arena.get("coastal_contract_met") == true, "the controlled hero's successful charm counter meets the dyke contract")
	var progress := game.hud.get_node_or_null("CoastalContractProgress") as Label
	expect(progress != null and "조건 달성" in progress.text
		and game.equipment_state.gold == 50, "the dyke tracks the actual counter and leaves payout for victory")
	leader.cooldowns[0] = 0.0
	game._refresh_battle()
	expect(not game.skill_tags[0].text.begins_with("반격 ") and not game.skill_gauges[0].visible,
		"a consumed counter does not reappear when the skill is ready")
	await _capture("live-dyke-counter-hit")
	expect(arena._dyke_dash_damage(leader, 33) == 37 and game.cue_text == "맞바람 · 반격 위력 +4",
		"the next hit does not claim the spent charm")
	arena.dyke_exposed_until = arena.clock
	arena._dyke_counters[leader] = arena.clock + 1.0
	expect(arena._dyke_dash_damage(leader, 33) == 36 and game.cue_text == "틈새 부적 · 반격 위력 +3",
		"outside the enemy's opening the cue names only the charm")
	game.arena.foes[0].hp = 0
	game.arena.step(0.016)
	await create_timer(0.85).timeout
	if is_instance_valid(game.modal) and game.modal.name == "CoastalRematchResult":
		(game.modal.get_node("SecondaryAction") as Button).pressed.emit()
	expect(game.stage == "coastal_harbor" and game.equipment_state.stones == 3, "repeating the dyke cannot award extra stones")
	expect(game.equipment_state.get("gold") == 75 and "windbreak_dyke" in game.equipment_state.get("contracts", []),
		"the qualified rematch pays 25 gold beside the unchanged first-clear gold")
	game._commit_equipment(func(state: Dictionary) -> Dictionary: return Equipment.choose_path(state, "dyke_sword", "riposte"))
	game.hud.get_node("DykeDeparture").pressed.emit()
	await SceneWait.after_preparation(game)
	arena = game.arena
	arena.set_process(false)
	leader = arena.heroes[0]
	var doran := arena.heroes[3]
	leader.at = Vector2(460, 430)
	doran.at = Vector2(450, 430)
	for index in [1, 2]:
		arena.heroes[index].at = Vector2(720, 430 + index * 30)
	leader.shield = 41
	arena.select(3)
	expect(arena.quick_cast(2) and leader.shield == 42 and doran.shield == 42,
		"the upgraded barrier raises both shields to the expected strength")
	game._refresh_battle()
	expect(game.objective.text == "백금 방벽 · 보호막 2명 · 최대 +42 · 수호 방패 · 추가 보호막 최대 +4 · 2명",
		"the barrier cue shows the largest actual gear bonus and counts only affected allies")
	await _capture("live-dyke-guard-gear")
	arena.select(0)
	for index in [1, 2]:
		arena.heroes[index].at = Vector2(820, 430 + index * 30)
	game._notice("이전 안내")
	expect(not arena.quick_cast(2) and leader.cooldowns[2] == 0.0 and game.cue_text.contains("보호막 증가 없음"),
		"quick guard preserves cooldown when it cannot raise existing shields")
	leader.cooldowns[2] = 0.0
	leader.shield = 29
	expect(arena.quick_cast(2) and leader.shield == 32
		and game.cue_text == "푸른 결의 · 레온 보호막 +3 · 되받이 제방검 · 추가 보호막 +3 · 1명",
		"riposte shows only the gear shield actually added above an existing shield")
	var triggers := arena.coastal_gear_triggers
	expect(triggers.get("되받이 제방검", 0) == 1 and triggers.get("수호 방패", 0) == 1,
		"the results count each effective guard cast once even when it shields two allies")
	var passive := _combat_sample(game, false)
	var active := _combat_sample(game, true)
	expect(active.won and (not passive.won or active.time <= passive.time * 0.80),
		"responding to the charge gives the starter party a substantial advantage over no input")
	expect(active.leader_hp > 0 and active.leader_hp > passive.leader_hp, "the response protects Leon better than watching the battle")
	_check_dyke_moving_escape(game)
	_check_legacy_gold(game.save_path + "-legacy")
	await _check_shield_paths(game)
	await _check_healing_feedback(game)
	await _check_dyke_contract_preparation(game)
	for fixture in [game.save_path, game.settings_path]:
		if FileAccess.file_exists(fixture):
			DirAccess.remove_absolute(fixture)
	game.queue_free()
	await process_frame
	print("Coastal expansion checks: %d failure(s)" % failures)
	quit(int(failures != 0))

func _check_dyke_contract_preparation(game: Game) -> void:
	var state := Equipment.grant_reward(Equipment.grant_reward({}, "coastal_arrival"), "dyke_clear")
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return state, "coastal_harbor")
	game.go("coastal_harbor", false, 0, false)
	var shortcut := game.hud.get_node_or_null("DykeContractPrep") as Button
	expect(shortcut != null and "준비" in shortcut.text and shortcut.size.y >= 44,
		"the harbor offers a touch-sized shortcut for preparing the unready contract")
	if shortcut == null:
		return
	var before := FileAccess.get_sha256(game.save_path)
	shortcut.pressed.emit()
	var screen := game.modal.get_node("EquipmentScreen")
	var charm := screen.get_node("opening_charm") as Button
	expect(charm.button_pressed and (screen.get_node("CoastalDeparture") as Button).disabled
		and not (game.hud.get_node("DykeDeparture") as Button).disabled and FileAccess.get_sha256(game.save_path) == before,
		"opening contract preparation selects the item without equipping or saving")
	(screen.get_node("Return") as Button).pressed.emit()
	expect(root.gui_get_focus_owner() == shortcut,
		"closing harbor preparation restores focus to its shortcut")
	(game.hud.get_node("CoastalRecords") as Button).pressed.emit()
	var prep := game.modal.get_node_or_null("RecordDykeContractPrep") as Button
	expect(prep != null and "미장착" in game.modal.get_node("RecordContract_windbreak_dyke").text,
		"the record explains missing gear and opens the same item directly")
	if prep == null:
		return
	prep.pressed.emit()
	screen = game.modal.get_node("EquipmentScreen")
	(screen.get_node("doran") as Button).pressed.emit()
	(screen.get_node("Equip") as Button).pressed.emit()
	(screen.get_node("Return") as Button).pressed.emit()
	var checked := game.modal.get_node("RecordDykeContractPrep") as Button
	expect("도란 장착" in game.modal.get_node("RecordContract_windbreak_dyke").text
		and root.gui_get_focus_owner() == checked and "도란" in shortcut.text,
		"after equipment changes the harbor and record show the current wearer")
	checked.pressed.emit()
	screen = game.modal.get_node("EquipmentScreen")
	var launch := screen.get_node("CoastalDeparture") as Button
	var obstruction := game.save_path + ".tmp"
	DirAccess.make_dir_absolute(obstruction)
	var equipped_hash := FileAccess.get_sha256(game.save_path)
	launch.pressed.emit()
	await SceneWait.after_preparation(game)
	expect(game.stage == "coastal_harbor" and FileAccess.get_sha256(game.save_path) == equipped_hash,
		"a blocked preparation departure keeps the saved build at the harbor")
	DirAccess.remove_absolute(obstruction)
	for node in game.modal.get_children():
		if node is Button and node.text == "다시 시도":
			node.pressed.emit()
			break
	await SceneWait.after_preparation(game)
	expect(game.stage == "windbreak_dyke" and game.arena.heroes[game.arena.focus].info.id == "doran"
		and Checkpoint.progress(game.save_path).equipment.equipped.doran.charm == "opening_charm",
		"retrying departure starts the dyke with its equipped charm wearer already selected")
	var progress := game.hud.get_node_or_null("CoastalContractProgress") as Label
	expect(progress != null and "회피 후 반격" in progress.text and not progress.text.contains("조건 달성"),
		"a restarted preparatory encounter shows the pending contract without carrying over previous success")

func _check_shield_paths(game: Game) -> void:
	var state := {}
	for reward: String in Equipment.REWARD_ORDER.slice(0, 3):
		state = Equipment.grant_reward(state, reward)
	state = Equipment.equip(Equipment.enhance(state, "guard_shield"), "doran", "guard_shield")
	var focused := Equipment.choose_path(state, "guard_shield", "shield_focus")
	var spread := Equipment.choose_path(focused, "guard_shield", "shield_spread")
	var battle := Arena.new()
	battle.configure(Equipment.battle_party(game.original_party, focused), game.enemies, "windbreak_dyke")
	battle.select(3)
	var doran := battle.heroes[3]
	var base := int(game.original_party[3].skills[2].damage)
	var forged := base + Equipment.weapon_bonus(state, "guard_shield")
	doran.shield = forged + 2
	expect(battle.quick_cast(2) and doran.shield == forged + 4
		and battle.coastal_gear_triggers.get("집중 수호 방패") == 1,
		"focused barrier adds its own four points and tops off a partial existing shield")
	battle.free()

	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return spread, "windbreak_dyke")
	game.go("windbreak_dyke", false, 0, false)
	battle = game.arena
	battle.set_process(false)
	battle.select(3)
	doran = battle.heroes[3]
	doran.at = Vector2(460, 430)
	var leon := battle.heroes[0]
	var rian := battle.heroes[1]
	var edda := battle.heroes[2]
	edda.at = doran.at + Vector2(60, 0)
	leon.at = doran.at + Vector2(220, 0)
	rian.at = doran.at - Vector2(220, 0)
	leon.hp = 60
	rian.hp = 50
	leon.shield = 2
	doran.shield = forged + 1
	edda.shield = forged + 1
	battle.preview(2)
	battle.aim_cursor = doran.at
	expect(battle.aim_feedback().contains("보호막 증가 없음") and not battle.aim_feedback().contains("손을 떼어 사용"),
		"the preview reports no increase when all allies already have strong shields")
	game._refresh_battle()
	await _capture("coastal-guard-no-gain-1.288")
	game._aim_pointer_input(0, doran.at, true, false)
	game._aim_pointer_input(0, doran.at, false, false)
	expect(doran.cooldowns[2] == 0.0 and battle.range_slot == 2 and not doran.shield_spread_checked and leon.shield == 2,
		"releasing without a primary gain preserves aim, cooldown and shield spread")
	doran.shield = 0
	battle.aim_cursor = doran.at
	expect(battle.aim_feedback().contains("도란 보호막 +44"),
		"only a primary ally who can actually gain a shield is counted")
	expect(battle.aim_feedback().contains("분산 레온 +4"), "the preview names the outside target and the actual four shield points")
	edda.shield = forged - 9
	expect(battle.aim_feedback().contains("보호막 2명 · 최대 +44"),
		"several protected allies report the number and largest actual increase")
	edda.shield = forged + 1
	game._refresh_battle()
	var aim_plate := game.hud.get_node_or_null("BattleCuePlate") as Panel
	expect(aim_plate != null and aim_plate.visible and aim_plate.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and aim_plate.get_global_rect().has_point(game.objective.get_global_rect().position)
		and aim_plate.get_global_rect().end.x < game.cancel_aim.get_global_rect().position.x,
		"the aim cue stays on its own plate without taking touch input or overlapping cancel")
	await _capture("coastal-spread-shield-aim-1.281")
	await _capture("coastal-guard-gain-aim-1.282")
	await _capture("coastal-aim-contrast-1.283")
	battle.aim_cursor += Vector2(90, 0)
	expect(battle.aim_feedback().contains("분산 리안 +6"), "moving the aim changes which outside ally will receive the shield")
	battle.aim_cursor = doran.at
	expect(battle.cast(2, battle.aim_cursor) and doran.shield == forged and leon.shield == 6 and rian.shield == 0
		and battle.coastal_gear_triggers.get("분산 수호 방패") == 1,
		"aimed spread matches the preview and preserves the normal shield value")
	game._refresh_battle()
	expect(aim_plate != null and aim_plate.visible and game.objective.text == "백금 방벽 · 도란 보호막 +44 · 분산 레온 +4",
		"the actual spread result remains readable after the aim is released")
	await _capture("coastal-cast-contrast-1.284")
	await _capture("coastal-guard-result-1.285")
	await _capture("coastal-guard-retry-1.288")
	game.cue_timeout = 0.0
	game._refresh_battle()
	expect(aim_plate != null and aim_plate.visible and game.objective.text != game.cue_text,
		"the stage objective becomes readable again after the cast result expires")
	doran.cooldowns[2] = 0.0
	doran.shield = 0
	leon.shield = 0
	battle.preview(2)
	battle.aim_cursor = doran.at
	expect(not battle.aim_feedback().contains("분산"), "the preview disappears once the spread is spent")
	expect(battle.quick_cast(2) and leon.shield == 0 and battle.coastal_gear_triggers.get("분산 수호 방패") == 1,
		"spreading never recurs during the same battle")
	battle.effects.clear()
	doran.cooldowns[2] = 0.0
	game._refresh_battle()
	for held in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * game.skill_buttons[2].get_global_rect().get_center()
		touch.pressed = held
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
	expect(leon.shield == forged and rian.shield == 0 and doran.cooldowns[2] > 0.0 and battle.range_slot == -1
		and game.cue_text.begins_with("백금 방벽 · 레온 보호막 +44")
		and battle.coastal_gear_triggers.get("분산 수호 방패") == 1,
		"one quick-guard touch protects the more vulnerable ally without reusing the spent spread")
	game._refresh_battle()
	await _capture("coastal-guard-redirect-1.290")

	battle = Arena.new()
	battle.configure(Equipment.battle_party(game.original_party, spread), game.enemies, "last_ferry")
	battle.select(3)
	doran = battle.heroes[3]
	for ally in battle.heroes:
		ally.at = doran.at
	expect(battle.quick_cast(2) and doran.shield_spread_checked
		and not battle.coastal_gear_triggers.has("분산 수호 방패"),
		"a fresh battle checks its first effective cast, with no bonus counted when everyone is already in range")
	battle.free()

func _check_healing_feedback(game: Game) -> void:
	game.go("windbreak_dyke", false, 0, false)
	var battle := game.arena
	battle.set_process(false)
	battle.select(3)
	var doran := battle.heroes[3]
	var leon := battle.heroes[0]
	var edda := battle.heroes[2]
	doran.at = Vector2(390, 430)
	leon.at = Vector2(530, 420)
	edda.at = Vector2(600, 460)
	battle.heroes[1].at = Vector2(275, 420)
	leon.hp = leon.max_hp - 60
	battle.preview(1)
	battle.aim_cursor = Vector2(500, 430)
	expect(battle.aim_feedback().contains("레온 체력 +42"), "only the injured ally appears in the recovery preview")
	edda.hp = edda.max_hp - 15
	expect(battle.aim_feedback().contains("회복 2명 · 최대 +42"), "several recoveries report their count and largest actual amount")
	game._refresh_battle()
	await _capture("coastal-heal-aim-1.286")
	expect(battle.cast(1, battle.aim_cursor) and edda.hp == edda.max_hp and leon.hp == leon.max_hp - 18
		and game.cue_text == "온기의 맹세 · 회복 2명 · 최대 +42", "the healing result matches the preview and cannot exceed max HP")
	game._refresh_battle()
	await _capture("coastal-heal-cast-1.286")
	battle.effects.clear()
	doran.cooldowns[1] = 0.0
	leon.hp = leon.max_hp
	var rian := battle.heroes[1]
	rian.hp = rian.max_hp - 30
	battle.preview(1)
	game._refresh_battle()
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * Vector2(500, 430)
	touch.pressed = true
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	expect(battle.aim_feedback().contains("회복이 필요한 동료 없음")
		and not battle.aim_feedback().contains("손을 떼어 사용"), "a range with only full-health allies warns against release")
	game._refresh_battle()
	await _capture("coastal-heal-no-target-1.287")
	touch = touch.duplicate() as InputEventScreenTouch
	touch.pressed = false
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	expect(doran.cooldowns[1] == 0.0 and battle.range_slot == 1 and rian.hp == rian.max_hp - 30
		and game.cue_text.contains("회복이 필요한 동료 없음"), "releasing over full-health allies keeps aim and cooldown ready")
	game._refresh_battle()
	await _capture("coastal-heal-retry-ready-1.287")
	for held in [true, false]:
		touch = InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * rian.at
		touch.pressed = held
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
	expect(doran.cooldowns[1] > 0.0 and battle.range_slot == -1 and rian.hp == rian.max_hp
		and game.cue_text == "온기의 맹세 · 리안 체력 +30", "the next touch heals the wounded ally without selecting the skill again")
	game._refresh_battle()
	await _capture("coastal-heal-retry-cast-1.287")
	battle.effects.clear()
	doran.cooldowns[1] = 0.0
	rian.at = Vector2(150, 425)
	rian.hp = rian.max_hp - 30
	game._refresh_battle()
	for held in [true, false]:
		touch = InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * game.skill_buttons[1].get_global_rect().get_center()
		touch.pressed = held
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
	expect(rian.hp == rian.max_hp and doran.cooldowns[1] > 0.0 and battle.range_slot == -1
		and game.cue_text == "온기의 맹세 · 리안 체력 +30", "one quick-heal touch reaches an ally beyond the placement range")
	game._refresh_battle()
	await _capture("coastal-heal-edge-1.289")

func _check_legacy_gold(path: String) -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "stage", "coastal_harbor")
	legacy.set_value("progress", "equipment", {
		"reward_ids": ["coastal_arrival", "dyke_clear", "tide_corridor_clear"],
		"equipped": {"leon": {"weapon": "dyke_sword", "charm": "opening_charm"}},
		"levels": {"dyke_sword": 2}, "paths": {"dyke_sword": "headwind"}, "stones": 3,
	})
	legacy.set_value("progress", "coastal_post_visits", ["coastal_toren"])
	legacy.save(path)
	var saved := FileAccess.get_file_as_bytes(path)
	var progress := Checkpoint.progress(path)
	var reread := Checkpoint.progress(path)
	expect(progress.equipment.get("gold") == 80 and reread.equipment == progress.equipment
		and FileAccess.get_file_as_bytes(path) == saved, "an old save derives the earned gold once without rewriting on read")
	expect(progress.equipment.levels.dyke_sword == 2 and progress.equipment.paths.dyke_sword == "headwind"
		and progress.equipment.equipped.leon.charm == "opening_charm" and progress.equipment.stones == 3
		and progress.coastal_post_visits == ["coastal_toren"], "the old loadout and visit survive gold restoration")
	DirAccess.remove_absolute(path)

func _check_dyke_moving_escape(game: Game) -> void:
	game.go("windbreak_dyke", false)
	var arena := game.arena
	arena.set_process(false)
	var leader := arena.heroes[0]
	var runner := arena.foes[0]
	leader.at = Vector2(530, 430)
	runner.at = Vector2(910, 430)
	runner.attack_wait = 0.0
	arena._dyke_turn(runner, 0.0)
	runner.warning = 0.40
	leader.at.y += 3.0
	var evade := game.dyke_evade
	var lane := runner.warning_lane
	arena.move_on_ground(Vector2(1040, 490))
	game._refresh_battle()
	expect(not lane.has_point(arena.goal) and evade.visible,
		"a distant safe endpoint does not hide the escape if the hero will still be in the lane")
	evade.pressed.emit()
	expect(arena.goal == Vector2(530, lane.end.y + Arena.DYKE_ESCAPE_MARGIN),
		"one press replaces the slow diagonal order with a direct exit")
	var hp := leader.hp
	for step in 43:
		arena._hero_turn(leader, 0, 1.0 / 60.0)
		arena._dyke_turn(runner, 1.0 / 60.0)
	expect(leader.hp == hp and not lane.has_point(leader.at),
		"the straight exit avoids the charge and preserves health")

	runner.warning = 0.40
	runner.warning_lane = lane
	leader.at = Vector2(530, 430)
	arena.move_on_ground(Vector2(530, 490))
	game._refresh_battle()
	expect(not evade.visible and arena.goal == Vector2(530, 490),
		"a move that clears the lane in time keeps priority")
	leader.at = Vector2(530, 490)
	arena.move_on_ground(Vector2(535, 430))
	game._refresh_battle()
	expect(evade.visible and arena.dyke_escape_destination() == leader.at,
		"the shortcut can stop an existing move before it enters the lane")
	expect(game.impact_warning.visible and game.impact_warning_text.text.contains("경로 위험")
		and game.impact_warning_source.text == "제방 달음꾼 · 어깨 돌진",
		"the dyke identifies the charge before the moving hero enters its lane")
	evade.pressed.emit()
	arena._hero_turn(leader, 0, 1.0 / 60.0)
	expect(not arena.goal_active and leader.at == Vector2(530, 490),
		"the escape stops a risky move at the current safe location")
	expect(not game.impact_warning.visible, "stopping outside the charge clears its route warning")
	leader.at = Vector2(530, 430)
	runner.warning = 0.10
	arena.order_attack(runner)
	expect(arena.evade_dyke_charge() and arena.evade_dyke_charge() and arena.counterattack_pending(),
		"repeating the escape during a late warning keeps the pending attack target")

func _launch(path: String) -> Game:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = path
	game.settings_path = path + "-settings.cfg"
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	return game

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func _loadout_text(game: Game, wearer: String) -> String:
	var summary := game.hud.get_node_or_null("CoastalLoadout/" + wearer)
	return summary.text if summary != null else ""

func _capture(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	var capture_index := maxi(args.find("--capture-armor"), maxi(args.find("--capture-loadout"), maxi(args.find("--capture-counter"), args.find("--capture-guard"))))
	capture_index = maxi(capture_index, args.find("--capture-reward"))
	capture_index = maxi(capture_index, args.find("--capture-next-battle"))
	capture_index = maxi(capture_index, args.find("--capture-record-art"))
	var capture_case := ("--capture-counter" in args and name.begins_with("live-dyke-counter-")) or (
		"--capture-guard" in args and name == "live-dyke-guard-gear") or (
		"--capture-loadout" in args and name == "live-harbor-loadout") or (
		"--capture-armor" in args and name.begins_with("live-dyke-armor-")) or (
		"--capture-reward" in args and name == "live-harbor-first-reward") or (
		"--capture-next-battle" in args and name == "live-dyke-next-battle")
	capture_case = capture_case or ("--capture-supply" in args and name.begins_with("live-coastal-supply-"))
	capture_case = capture_case or ("--capture-supply-rules" in args and name.begins_with("coastal-supply-rules-"))
	capture_case = capture_case or ("--capture-supply-current" in args and name.begins_with("coastal-supply-current-"))
	capture_case = capture_case or ("--capture-supply-icons" in args and name.begins_with("live-coastal-supply-icons-"))
	capture_case = capture_case or ("--capture-supply-gain" in args and name.begins_with("live-coastal-supply-gain-"))
	capture_case = capture_case or ("--capture-bandage-switch" in args and name.begins_with("live-coastal-bandage-switch"))
	capture_case = capture_case or ("--capture-bandage-remote" in args and name.begins_with("coastal-bandage-remote-"))
	capture_case = capture_case or ("--capture-spread-shield" in args and name == "coastal-spread-shield-aim-1.281")
	capture_case = capture_case or ("--capture-guard-gain" in args and name == "coastal-guard-gain-aim-1.282")
	capture_case = capture_case or ("--capture-aim-contrast" in args and name == "coastal-aim-contrast-1.283")
	capture_case = capture_case or ("--capture-cast-contrast" in args and name == "coastal-cast-contrast-1.284")
	capture_case = capture_case or ("--capture-guard-result" in args and name == "coastal-guard-result-1.285")
	capture_case = capture_case or ("--capture-guard-retry" in args and name.begins_with("coastal-guard-") and name.ends_with("1.288"))
	capture_case = capture_case or ("--capture-healing" in args and name.begins_with("coastal-heal-") and name.ends_with("1.286"))
	capture_case = capture_case or ("--capture-heal-retry" in args and name.begins_with("coastal-heal-") and name.ends_with("1.287"))
	capture_case = capture_case or ("--capture-heal-edge" in args and name == "coastal-heal-edge-1.289")
	capture_case = capture_case or ("--capture-guard-redirect" in args and name == "coastal-guard-redirect-1.290")
	capture_case = capture_case or ("--capture-dyke-dodge" in args and name.begins_with("live-dyke-dodge-"))
	capture_case = capture_case or ("--capture-dyke-timer" in args and name == "live-dyke-opening-countdown")
	capture_case = capture_case or ("--capture-reward-workshop" in args and name.begins_with("live-dyke-reward-workshop"))
	capture_case = capture_case or ("--capture-gear-shortcuts" in args and name.begins_with("live-harbor-gear-"))
	capture_case = capture_case or ("--capture-coastal-records" in args and name == "live-harbor-recent-records")
	capture_case = capture_case or ("--capture-record-retry" in args and name == "live-harbor-record-retry")
	capture_case = capture_case or ("--capture-record-art" in args and name == "live-harbor-record-art")
	capture_case = capture_case or ("--capture-record-workshop" in args and name.begins_with("live-harbor-record-workshop"))
	capture_case = capture_case or ("--capture-record-current-gear" in args and name == "live-harbor-current-gear-records")
	capture_case = capture_case or ("--capture-workshop-selection" in args and name in [
		"live-dyke-workshop-selected-shield", "live-dyke-workshop-restored-charm"])
	if "--capture" not in args and not capture_case:
		return
	await create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var suffix := "-" + args[capture_index + 1] if capture_index >= 0 and capture_index + 1 < args.size() else ""
	expect(frame.save_png(CAPTURES + "%s-%d%s.png" % [name, frame.get_width(), suffix]) == OK, "captured " + name)

func _combat_sample(game: Game, respond: bool) -> Dictionary:
	var arena := Arena.new()
	arena.configure(game.original_party, game.enemies, "windbreak_dyke")
	var runner := arena.foes[0]
	for index in 2400:
		if arena.resolved:
			break
		if respond:
			var leader := arena.heroes[arena.focus]
			if arena.incoming_attack(leader) == runner:
				var offset := 78.0 if leader.at.y < 465.0 else -78.0
				arena.move_on_ground(Vector2(leader.at.x, leader.at.y + offset).clamp(Vector2(170, 326), Vector2(1110, 544)))
			elif arena.clock < arena.dyke_exposed_until and not arena.goal_active and index % 12 == 0:
				arena.order_attack(runner)
				arena.quick_cast(0)
		arena.step(1.0 / 60.0)
	var result := {"won": arena.won, "time": arena.clock, "leader_hp": arena.heroes[0].hp}
	print("%s sample: %s at %.1fs, Leon HP %d" % ["response" if respond else "no-input",
		"victory" if arena.won else ("defeat" if arena.resolved else "still fighting"), result.time, result.leader_hp])
	arena.free()
	return result
