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
	if Checkpoint.describe("tide_corridor").is_empty():
		push_error("The tidal corridor checkpoint is missing.")
		quit(1)
		return
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://tide-corridor-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + "-settings.cfg"
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	game.stage = "epilogue"
	var starter := Equipment.grant_reward({}, "coastal_arrival")
	game._commit_equipment(func(_state: Dictionary) -> Dictionary: return starter, "coastal_harbor")
	game.go("coastal_harbor", false, 0, false)
	_expect(not game.hud.has_node("TideDeparture"), "the route stays locked before the dyke reward")
	var cleared := Equipment.grant_reward(starter, "dyke_clear")
	game._commit_equipment(func(_state: Dictionary) -> Dictionary: return cleared)
	game.go("coastal_harbor", false, 0, false)
	(game.hud.get_node("TideDeparture") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	var arena := game.arena
	arena.set_process(false)
	_expect(game.stage == "tide_corridor" and Checkpoint.read(game.save_path) == "tide_corridor", "the unlocked route commits before departure")
	_expect(arena.foes.size() == 2 and arena.seal_count() == 2, "two watchers and two unlit lamps initialize")
	_expect(_title(arena, arena.foes[0]).ends_with("방어") and _title(arena, arena.foes[1]).ends_with("방어"),
		"both unlit watchers show intact defense")
	var first_guard := arena.foes[0]
	first_guard.attack_wait = 0.0
	arena.step(0.016)
	_expect(first_guard.warning_at == arena._seal_point(0), "a watcher covers its own unlit lamp")
	game._refresh_battle()
	await _capture("live-tide-warning")
	_expect(game.canal_seal_button.text == "예고 없는 쪽으로", "the shortcut names its safer alternative while a lamp is covered")
	game.canal_seal_button.pressed.emit()
	_expect(arena.seal_order == 1, "the shortcut chooses the unthreatened lamp")
	arena.order(arena._seal_point(0) - Vector2(0, 42))
	_expect(arena.seal_order == 0, "direct selection can override the safer route")
	var second: Vector2 = arena._seal_point(1)
	arena.order(second - Vector2(0, 42))
	_expect(arena.seal_order == 1, "the far lamp can be selected directly and first")
	for index in 240:
		if arena.seal_count() < 2:
			break
		arena.step(1.0 / 60.0)
	_expect(arena.seal_count() == 1 and arena.seals[0], "walking to the selected lamp lights it")
	var reinforcement := arena.foes[-1]
	_expect(arena.foes.size() == 3 and reinforcement.info.id == "sluice_guard"
		and reinforcement.attack_wait >= 2.2, "the first lamp admits a delayed melee reinforcement")
	var upper_hp: int = arena.foes[0].hp
	var lower_hp: int = arena.foes[1].hp
	arena._deal(arena.foes[0], 20)
	arena._deal(arena.foes[1], 20)
	_expect(arena.foes[0].hp == upper_hp - 7 and arena.foes[1].hp == lower_hp - 20,
		"lighting the lower lamp releases only the lower watcher's protection")
	game._refresh_battle()
	_expect(_title(arena, reinforcement) == "회랑 방패병" and not arena.tide_watcher_protected(reinforcement),
		"the reinforcement has a separate nameplate and no lamp protection")
	_expect(_title(arena, arena.foes[0]).ends_with("방어") and _title(arena, arena.foes[1]).ends_with("방어 해제"),
		"the first lamp marks only its own watcher as open")
	_expect(game.objective.text == "점등 완료 · 아래쪽 감시병의 방어가 풀렸습니다.",
		"lighting the lower lamp names the newly vulnerable watcher")
	arena.queue_redraw()
	await _capture("live-tide-first-lamp")
	for foe in arena.foes:
		foe.hp = 0
	arena.step(0.016)
	_expect(not arena.resolved, "defeating the watchers does not complete the unlit corridor")
	_expect(arena.seek_nearest_seal(), "one shortcut selects the remaining lamp")
	for index in 240:
		if arena.resolved:
			break
		arena.step(1.0 / 60.0)
	_expect(arena.won and arena.seal_count() == 0, "movement remains available after the enemies fall")
	_expect(arena.foes.size() == 3, "lighting the second lamp does not deploy another reinforcement")
	_expect(not game.cue_text.contains("감시병의 방어"), "lighting a defeated watcher's lamp does not suggest attacking it")
	var victory_art := game._scene_art_paths(game.next_scene_to_prepare)
	_expect("res://assets/backdrops/coastal_harbor.webp" in victory_art
		and "res://assets/backdrops/sluice_lookout.webp" in victory_art
		and Checkpoint.read(game.save_path) == "coastal_harbor",
		"the saved first victory prepares the harbor and unlocked lookout before the outcome opens")
	await create_timer(0.85).timeout
	_expect(game.stage == "coastal_harbor" and game.equipment_state.stones == 6,
		"first clearance returns to the harbor and awards two stones")
	_expect(game.equipment_state.get("gold") == 80 and (game.modal.get_node("DialogBody") as Label).text.contains("금화 30"),
		"the corridor victory records 80 gold and shows the 30-gold award")
	await _capture("live-tide-reward")
	var workshop := game.modal.get_node_or_null("TertiaryAction") as Button
	if workshop != null:
		workshop.pressed.emit()
	var next_battle := game.modal.get_node_or_null("EquipmentScreen/CoastalDeparture") as Button
	_expect(next_battle != null and next_battle.text == "수문 전망대로",
		"the workshop from a corridor victory offers the lookout by name")
	if next_battle != null:
		next_battle.pressed.emit()
		await SceneWait.after_preparation(game)
		_expect(game.stage == "sluice_lookout" and Checkpoint.read(game.save_path) == "sluice_lookout",
			"the workshop starts the unlocked lookout in one press")
		game.go("coastal_harbor", false)
	_expect(Equipment.grant_reward(game.equipment_state, "tide_corridor_clear").is_empty(), "the corridor reward cannot be granted again")
	game.go("title", false)
	game._continue_play()
	_expect(game.stage == "coastal_harbor" and game.equipment_state.stones == 6 and game.hud.has_node("TideDeparture"),
		"continue restores the cleared route and its reward")
	var focused := game.equipment_state
	for index in 3:
		focused = Equipment.enhance(focused, "dyke_sword")
	var balanced := game.equipment_state
	for item in ["dyke_sword", "guard_shield"]:
		for index in 2:
			balanced = Equipment.enhance(balanced, item)
	_expect(focused.stones == 0 and focused.levels.dyke_sword == 3 and balanced.stones == 0
		and balanced.levels.dyke_sword == 2 and balanced.levels.guard_shield == 2,
		"the earned stones support either a focused +3 or two +2 upgrades")
	_check_led_battle(game)
	_check_lamp_travel_warning(game)
	await _check_stop_lamp_travel(game)
	_check_tide_escape(game)
	_check_tide_counterattack(game)
	await _check_trade_charms(game)
	for fixture in [game.save_path, game.settings_path]:
		if FileAccess.file_exists(fixture):
			DirAccess.remove_absolute(fixture)
	game.queue_free()
	await process_frame
	print("Tide corridor checks: %d failure(s)" % failures)
	quit(int(failures != 0))

func _check_trade_charms(game: Game) -> void:
	var state := Equipment.grant_reward(game.equipment_state, "sluice_lookout_clear")
	state = Equipment.grant_reward(state, "last_ferry_clear")
	state = Equipment.equip(Equipment.purchase(state, "waterway_marker"), "leon", "waterway_marker")
	state = Equipment.equip(Equipment.purchase(state, "dawn_knot"), "doran", "dawn_knot")
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return state, "coastal_harbor")
	game.go("tide_corridor", false)
	var battle := game.arena
	battle.set_process(false)
	var leon := battle.heroes[0]
	var doran := battle.heroes[3]
	leon.shield = 3
	game._refresh_battle()
	_expect("물길 표식 · 보호막 +9" in game.canal_seal_button.text,
		"the lamp action previews the difference to the marker shield cap")
	await _capture("tide-waterway-shield-preview-1.280")
	battle.select(3)
	game._refresh_battle()
	_expect(not game.canal_seal_button.text.contains("물길 표식"),
		"other companions do not inherit the equipped marker preview")
	battle.select(0)
	leon.shield = 15
	game._refresh_battle()
	_expect("물길 표식 · 보호막 유지" in game.canal_seal_button.text,
		"enough shield shows that the first lamp will add nothing")
	battle.preview(0)
	game._refresh_battle()
	_expect(not game.canal_seal_button.text.contains("물길 표식"), "manual aiming suppresses the optional preview")
	battle.range_slot = -1
	leon.shield = 3
	leon.at = battle._seal_approach(0)
	battle._approach_seal(0)
	battle.step(0.016)
	_expect(leon.shield == 12 and battle.seal_count() == 1 and battle.coastal_gear_triggers.get("물길 표식") == 1,
		"the equipped marker grants nine shield on the first lamp and records the activation")
	game._refresh_battle()
	_expect(not game.canal_seal_button.text.contains("물길 표식"), "the spent marker disappears from the last lamp action")
	await _capture("tide-waterway-shield-used-1.280")
	leon.shield = 0
	leon.at = battle._seal_approach(1)
	battle._approach_seal(1)
	battle.step(0.016)
	_expect(leon.shield == 0 and battle.seal_count() == 0 and battle.coastal_gear_triggers.get("물길 표식") == 1,
		"lighting a second lamp does not recharge the marker")
	battle.select(3)
	doran.at = leon.at + Vector2(60, 0)
	leon.hp = leon.max_hp - 6
	battle.prepare_coastal_supply("bandage")
	_expect(not battle.use_coastal_supply() and leon.hp == leon.max_hp - 6 and not battle.coastal_supply_used,
		"bandaging a healthy wearer cannot proc Dawn Knot or spend the bandage")
	doran.hp = doran.max_hp - 16
	_expect(battle.use_coastal_supply() and doran.hp == doran.max_hp and leon.hp == leon.max_hp
		and battle.coastal_gear_triggers.get("새벽 매듭") == 1 and not battle.use_coastal_supply(),
		"the bandage heals its wearer and caps the nearby ally heal at missing HP once")
	game.go("tide_corridor", false, 0, false)
	battle = game.arena
	battle.set_process(false)
	leon = battle.heroes[0]
	doran = battle.heroes[3]
	leon.shield = 15
	leon.at = battle._seal_approach(0)
	battle._approach_seal(0)
	battle.step(0.016)
	leon.shield = 3
	leon.at = battle._seal_approach(1)
	battle._approach_seal(1)
	battle.step(0.016)
	_expect(leon.shield == 3 and not battle.coastal_gear_triggers.has("물길 표식"),
		"an already stronger shield consumes the first-lamp check without recording a trigger")
	battle.select(3)
	doran.hp = doran.max_hp - 16
	leon.hp = leon.max_hp - 30
	doran.at = leon.at + Vector2(141, 0)
	battle.prepare_coastal_supply("bandage")
	_expect(battle.use_coastal_supply() and leon.hp == leon.max_hp - 30
		and not battle.coastal_gear_triggers.has("새벽 매듭"),
		"an ally outside the reach does not heal or record an activation")
	battle.select(0)
	leon.hp = leon.max_hp
	doran.hp = 45
	var edda := battle.heroes[2]
	edda.hp = edda.max_hp - 4
	edda.at = doran.at + Vector2(145, 0)
	battle.prepare_coastal_supply("bandage")
	game._refresh_battle()
	var bonus := game.hud.get_node_or_null("CoastalDawnKnot/Bonus") as Label
	_expect(bonus != null and not bonus.is_visible_in_tree(), "the bonus is hidden while no wounded ally is close enough")
	edda.at = doran.at + Vector2(45, 0)
	game.cue_timeout = 0.0
	game._refresh_battle()
	_expect(bonus != null and bonus.is_visible_in_tree() and "에다 +4" in bonus.text
		and game.coastal_supply_button.text.contains("도란 · 체력 +28"),
		"the preview names both recipients and caps the bonus at missing health")
	await _capture("tide-dawn-knot-preview-1.279")
	battle.preview(1)
	game._refresh_battle()
	_expect(bonus != null and not bonus.is_visible_in_tree(), "aiming hides the unavailable bonus")
	battle.range_slot = -1
	game._refresh_battle()
	game.coastal_supply_button.pressed.emit()
	_expect(battle.focus == 0 and doran.hp == 73 and edda.hp == edda.max_hp
		and battle.coastal_gear_triggers.get("새벽 매듭") == 1,
		"the off-focus recipient's Dawn Knot heals the nearby ally without changing control")
	_expect(bonus != null and not bonus.is_visible_in_tree(), "the bonus forecast disappears after the bandage is spent")
	await _capture("tide-dawn-knot-used-1.279")

func _check_lamp_travel_warning(game: Game) -> void:
	game.go("tide_corridor", false)
	var arena := game.arena
	arena.set_process(false)
	var hero := arena.heroes[0]
	var upper := arena._seal_approach(0)
	var lower := arena._seal_approach(1)
	hero.at = Vector2(350, 430)
	var upper_guard := arena.foes[0]
	upper_guard.warning_at = hero.at.lerp(upper, 0.5)
	upper_guard.warning_radius = 24.0
	upper_guard.warning = hero.at.distance_to(upper_guard.warning_at) / float(hero.info.speed)
	game._refresh_battle()
	_expect(not arena._warning_area_contains(upper_guard, upper) and game.canal_seal_button.text == "예고 없는 쪽으로",
		"the shortcut identifies a shot mid-route even when the nearest destination is clear")
	game.canal_seal_button.pressed.emit()
	_expect(arena.seal_order == 1, "the shortcut chooses the lamp with the safer route")
	arena.move_on_ground(hero.at)
	var lower_guard := arena.foes[1]
	lower_guard.warning_at = hero.at.lerp(lower, 0.5)
	lower_guard.warning_radius = 24.0
	lower_guard.warning = hero.at.distance_to(lower_guard.warning_at) / float(hero.info.speed)
	game._refresh_battle()
	_expect(game.canal_seal_button.disabled and game.canal_seal_button.text == "공격을 피한 뒤 점등"
		and not arena.seek_nearest_seal() and arena.seal_order == -1,
		"when both travel paths are threatened the shortcut waits instead of ordering a risky walk")
	arena.order(arena._seal_point(0) - Vector2(0, 42))
	_expect(arena.seal_order == 0, "direct lamp selection still permits a manual choice")
	arena.move_on_ground(hero.at)
	lower_guard.warning = 0.0
	upper_guard.warning_at = upper
	upper_guard.warning = 0.10
	game._refresh_battle()
	_expect(not game.canal_seal_button.disabled and arena.seek_nearest_seal() and arena.seal_order == 0,
		"the nearer lamp is available if the shot ends before the hero arrives")
	game.go("tide_corridor", false, 0, false)
	arena = game.arena
	arena.set_process(false)
	game._refresh_battle()
	var shortcut := game.canal_seal_button.get_global_rect().get_center()
	_touch(shortcut, true)
	game.party_buttons[1].pressed.emit()
	_touch(shortcut, false)
	_expect(arena.focus == 1 and arena.seal_order < 0,
		"releasing a lamp shortcut held before a manual switch does not move the new companion")
	_touch(shortcut, true)
	arena.heroes[1].hp = 0
	arena.step(0.016)
	_touch(shortcut, false)
	_expect(arena.focus == 0 and arena.seal_order < 0,
		"releasing a lamp shortcut held before a knockout does not move the replacement companion")
	game._refresh_battle()
	_touch(shortcut, true)
	_touch(shortcut, false)
	_expect(arena.seal_order >= 0, "a fresh lamp tap moves the replacement companion")

func _check_stop_lamp_travel(game: Game) -> void:
	game.go("tide_corridor", false)
	var arena := game.arena
	arena.set_process(false)
	var hero := arena.heroes[0]
	var upper := arena._seal_approach(0)
	var watcher := arena.foes[0]
	hero.at = Vector2(350, 430)
	arena.seek_nearest_seal()
	var stop := game.hud.get_node_or_null("TideLampStop") as Button
	_expect(stop != null, "the corridor offers a distinct stop action for a threatened lamp route")
	if stop == null:
		return
	game._refresh_battle()
	_expect(not stop.visible and arena.seal_order == 0, "a safe lamp order proceeds without a stop prompt")
	watcher.warning_at = hero.at.lerp(upper, 0.5)
	watcher.warning_radius = 24.0
	watcher.warning = hero.at.distance_to(watcher.warning_at) / float(hero.info.speed)
	watcher.attacks = 1
	game._refresh_battle()
	_expect(stop.visible and not game.canal_seal_button.visible, "a new shot offers a stop while the current point is safe")
	_expect(game.impact_warning.visible and game.impact_warning_text.text.contains("경로 위험")
		and game.impact_warning_source.text == "위쪽 감시병 · 수압탄",
		"the stop prompt names the watcher whose shot endangers the route")
	var point := stop.get_global_rect().get_center()
	var safe_at := hero.at
	var warning_time := watcher.warning
	_touch(point, true)
	_touch(point, false)
	arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(hero.at == safe_at and not arena.goal_active and arena.seal_order == -1 and arena.seal_count() == 2,
		"one touch cancels the route without moving or lighting either lamp")
	_expect(not game.impact_warning.visible, "stopping a risky walk clears the route warning immediately")
	arena.order(arena._seal_point(0) - Vector2(0, 42))
	game._refresh_battle()
	var target := game.impact_warning.get_node("TargetEnemy") as Button
	target.button_down.emit()
	var lower := arena.foes[1]
	lower.warning_at = hero.at
	lower.warning_radius = 26.0
	lower.warning = 0.12
	lower.attacks = 1
	game._refresh_battle()
	_expect(game.impact_warning_text.text.contains("피격 위험") and game.impact_warning_source.text == "아래쪽 감시병 · 수압탄",
		"a threat at the current position takes priority over the projected route")
	target.pressed.emit()
	_expect(arena.order_target == null and arena.seal_order == 0,
		"a held warning button cannot select a different enemy when the warning changes")
	lower.warning = 0.0
	game._refresh_battle()
	target.button_down.emit()
	target.pressed.emit()
	_expect(arena.order_target == watcher and arena.seal_order == -1,
		"the route-warning button selects the enemy named by the banner")
	arena.order(arena._seal_point(0) - Vector2(0, 42))
	hero.at = watcher.warning_at
	watcher.warning = 0.03
	game._refresh_battle()
	_expect(not stop.visible, "the shortcut does not ask the hero to stop inside an active warning")
	hero.at = safe_at
	watcher.warning = warning_time
	game._refresh_battle()
	_touch(point, true)
	watcher.warning = 0.0
	hero.at = upper
	arena._hero_turn(hero, 0, 1.0 / 60.0)
	game._refresh_battle()
	_touch(point, false)
	_expect(arena.seal_count() == 1 and arena.seal_order == -1 and not arena.goal_active,
		"releasing the old stop button cannot send the hero to the remaining lamp")

	hero.at = safe_at
	var ground := Vector2(690, 435)
	watcher.warning_at = Vector2(454, 432)
	watcher.warning_radius = 32.0
	watcher.warning = 0.5
	watcher.warning_total = 1.5
	arena.move_on_ground(ground)
	game._refresh_battle()
	_expect(stop.visible and not game.canal_seal_button.visible and not game.tide_evade_button.visible
		and arena.seal_order == -1 and game.impact_warning_text.text.contains("경로 위험"),
		"a shot offers the same stop action during an ordinary ground move")
	await _capture("tide-ground-stop-1.311")
	_touch(point, true)
	_touch(point, false)
	arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(hero.at == safe_at and not arena.goal_active and arena.seal_count() == 1
		and not game.impact_warning.visible and game.canal_seal_button.visible,
		"stopping the ground walk clears its warning and restores the remaining lamp action")
	arena.move_on_ground(Vector2(270, 422))
	game._refresh_battle()
	_expect(arena.goal_active and not stop.visible, "a safe ground walk proceeds without a stop prompt")

func _check_tide_escape(game: Game) -> void:
	game.go("tide_corridor", false)
	var arena := game.arena
	arena.set_process(false)
	var hero := arena.heroes[0]
	var upper := arena.foes[0]
	var lower := arena.foes[1]
	hero.at = Vector2(505, 427)
	arena.seek_nearest_seal()
	var evade := game.hud.get_node_or_null("TideEvade") as Button
	_expect(evade != null, "the corridor offers a separate escape action inside an active warning")
	if evade == null:
		return
	upper.warning_at = hero.at + Vector2(20, 0)
	upper.warning_radius = 69.0
	upper.warning_power = 38
	upper.warning = 0.55
	lower.warning_at = hero.at + Vector2(-12, -43)
	lower.warning_radius = 35.0
	lower.warning_power = 28
	lower.warning = 0.61
	game._refresh_battle()
	_expect(evade.visible and not game.canal_seal_button.visible and not game.waterway_move_stop.visible,
		"the escape replaces the lamp action when stopping inside the shot is unsafe")
	var point := evade.get_global_rect().get_center()
	_touch(point, true)
	_touch(point, false)
	var destination := arena.move_destination()
	_expect(destination != Vector2.INF and not arena._warning_area_contains(upper, destination)
		and not arena._warning_area_contains(lower, destination) and arena.seal_order == -1,
		"one touch cancels the lamp order and picks a point clear of both shots")
	game._refresh_battle()
	_expect(not evade.visible, "an active escape keeps the selected safe movement")
	var hp := hero.hp
	for frame in 40:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
		arena._enemy_turn(upper, 1.0 / 60.0)
		arena._enemy_turn(lower, 1.0 / 60.0)
	_expect(hero.hp == hp and arena.seal_count() == 2, "the escape avoids both impacts without lighting a lamp")
	upper.warning_at = hero.at
	upper.warning = 0.02
	game._refresh_battle()
	_expect(not evade.visible, "no shortcut is shown when there is no time to leave the shot")
	upper.warning = 0.55
	game._refresh_battle()
	var had_evade := evade.visible
	_touch(point, true)
	upper.warning = 0.0
	game._refresh_battle()
	_touch(point, false)
	_expect(had_evade and arena.seal_order == -1 and not arena.goal_active,
		"releasing a disappeared escape does not select a lamp")

func _check_tide_counterattack(game: Game) -> void:
	game.go("tide_corridor", false)
	var arena := game.arena
	arena.set_process(false)
	var hero := arena.heroes[0]
	var upper := arena.foes[0]
	var lower := arena.foes[1]
	hero.at = Vector2(535, 425)
	lower.at = Vector2(770, 425)
	upper.warning_at = hero.at
	upper.warning_radius = 65.0
	upper.warning = 0.85
	lower.warning_at = Vector2(690, 420)
	lower.warning_radius = 68.0
	lower.warning = 0.95
	arena.order_attack(lower)
	game._refresh_battle()
	var button := game.hud.get_node("TideEvade") as Button
	var point := button.get_global_rect().get_center()
	_touch(point, true)
	_touch(point, false)
	_expect(arena.goal_active and arena.order_target == null and arena.counterattack_pending(),
		"the tide escape remembers the previously selected enemy")
	for frame in 30:
		arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(not arena.goal_active and arena.order_target == null and arena.counterattack_pending(),
		"the hero waits at the escape point when the attack route is still covered")
	upper.warning = 0.0
	arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(arena.order_target == null and arena.counterattack_pending(),
		"the other watcher's warning can still stop the attack from resuming")
	lower.warning_at = Vector2(1010, 535)
	arena._hero_turn(hero, 0, 1.0 / 60.0)
	_expect(arena.order_target == lower and not arena.counterattack_pending(),
		"the selected attack resumes once its route is safe even if another shot remains")

	hero.at = Vector2(535, 425)
	upper.warning = 0.6
	upper.warning_at = hero.at
	upper.warning_power = 28
	arena.order_attack(lower)
	var stored := arena.evade_tide_attack() and arena.counterattack_pending()
	arena.move_on_ground(Vector2(430, 410))
	_expect(stored and not arena.counterattack_pending(), "a new manual move overrides the queued attack")
	arena.order_attack(lower)
	stored = arena.evade_tide_attack() and arena.counterattack_pending()
	upper.warning = 0.01
	var hp := hero.hp
	arena._enemy_turn(upper, 1.0 / 60.0)
	_expect(stored and hero.hp < hp and not arena.counterattack_pending(), "taking the shot cancels the queued attack")

func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _title(arena: Arena, enemy: Arena.Unit) -> String:
	for plate in arena.health_plates():
		if plate.unit == enemy:
			return plate.title
	return ""

func _capture(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	var capture_index := args.find("--capture-defense")
	var dawn_capture := "--capture-dawn-knot" in args and name.begins_with("tide-dawn-knot-")
	var waterway_capture := "--capture-waterway" in args and name.begins_with("tide-waterway-shield-")
	var ground_stop_capture := "--capture-ground-stop" in args and name == "tide-ground-stop-1.311"
	if "--capture" not in args and not dawn_capture and not waterway_capture and not ground_stop_capture \
			and not (capture_index >= 0 and name in ["live-tide-warning", "live-tide-first-lamp"]):
		return
	await create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var suffix := "-" + args[capture_index + 1] if capture_index >= 0 and capture_index + 1 < args.size() else ""
	_expect(image.save_png(OUTPUT + "%s-%d%s.png" % [name, image.get_width(), suffix]) == OK, "captured " + name)

func _check_led_battle(game: Game) -> void:
	var passive := Arena.new()
	passive.configure(game.original_party, game.enemies, "tide_corridor")
	for frame in 2400:
		if passive.resolved:
			break
		passive.step(1.0 / 60.0)
	_expect(not passive.won and passive.seal_count() == 2, "the no-input sample cannot light either lamp")
	print("Tidal corridor no-input sample: %.1fs without victory." % passive.clock)
	passive.free()
	var arena := Arena.new()
	arena.configure(game.original_party, game.enemies, "tide_corridor")
	for frame in 2400:
		if arena.resolved:
			break
		if not arena.goal_active and arena.seal_count() > 0 and frame % 30 == 0:
			arena.seek_nearest_seal()
		elif arena.seal_count() == 0 and frame % 15 == 0:
			for target in arena.foes:
				if target.hp > 0:
					arena.order_attack(target)
					arena.quick_cast(0)
					break
		arena.step(1.0 / 60.0)
	_expect(arena.won, "lamp orders and normal attacks can clear the corridor with starter equipment")
	if arena.won:
		print("Tidal corridor starter sample: %.1fs." % arena.clock)
	arena.free()

func _expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
