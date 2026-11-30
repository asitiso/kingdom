extends SceneTree

const Game = preload("res://scripts/game.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Equipment = preload("res://scripts/equipment.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var equipment := Equipment
	expect(equipment.ITEMS.size() == 8, "catalog has eight unique items")
	var starter: Dictionary = equipment.grant_reward({}, "coastal_arrival")
	expect(equipment.complete_contract(starter, "windbreak_dyke").is_empty(),
		"first arrival cannot claim a rematch contract")
	expect(starter.stones == 2 and starter.owned.has("dyke_sword") and starter.equipped.leon.weapon == "courier_sword",
		"arrival grants a choice alongside the original equipped loadout")
	expect(equipment.grant_reward(starter, "coastal_arrival").is_empty()
		and equipment.grant_reward(starter, "tide_corridor_clear").is_empty(),
		"duplicate and out-of-order rewards are rejected")
	var first_upgrade: Dictionary = equipment.enhance(starter, "dyke_sword")
	expect(first_upgrade.stones == 1 and first_upgrade.levels.dyke_sword == 1 and starter.stones == 2,
		"first enhancement creates a candidate without changing the original")
	expect(equipment.enhance(first_upgrade, "dyke_sword").is_empty()
		and equipment.enhance(first_upgrade, "courier_sword").is_empty()
		and equipment.choose_path(first_upgrade, "dyke_sword", "headwind").is_empty(),
		"unaffordable enhancement, unenhanceable weapon and locked path are rejected")

	var cleared: Dictionary = equipment.grant_reward(first_upgrade, "dyke_clear")
	var commissioned := equipment.complete_contract(cleared, "windbreak_dyke")
	var edited := commissioned.duplicate(true)
	edited.contracts.append_array(["windbreak_dyke", "last_ferry", "unknown_area"])
	var normalized := equipment.normalize(edited)
	expect(normalized.gold == 75 and normalized.contracts == ["windbreak_dyke"]
		and equipment.purchase(normalized, "dawn_knot").gold == 15,
		"eligible contracts contribute to trade once and invalid entries do not create gold")
	expect(cleared.stones == 3 and cleared.owned.has("guard_shield") and cleared.owned.has("opening_charm"),
		"first victory awards the shield, charm and two stones once")
	var attack: Dictionary = equipment.choose_path(cleared, "dyke_sword", "headwind")
	var defend: Dictionary = equipment.choose_path(attack, "dyke_sword", "riposte")
	expect(equipment.grade(attack, "dyke_sword") == "rare" and defend.paths.dyke_sword == "riposte"
		and defend.stones == cleared.stones and defend.levels.dyke_sword == 1,
		"switching the rare paths is free and preserves enhancement")
	expect(equipment.equip(defend, "doran", "dyke_sword").is_empty()
		and equipment.equip(defend, "leon", "sluice_seal").is_empty(),
		"the wrong wearer and unowned items are rejected")
	var worn: Dictionary = equipment.equip(defend, "leon", "opening_charm")
	var moved: Dictionary = equipment.equip(worn, "doran", "opening_charm")
	expect(moved.equipped.leon.charm.is_empty() and moved.equipped.doran.charm == "opening_charm"
		and worn.equipped.leon.charm == "opening_charm",
		"equipping a shared charm transfers it to one wearer")
	var removed: Dictionary = equipment.equip(moved, "doran", "")
	expect(removed.equipped.doran.charm.is_empty() and removed.owned.has("opening_charm"),
		"taking off a charm keeps it in the collection")
	var invalid: Dictionary = moved.duplicate(true)
	invalid.owned.append("unknown")
	invalid.equipped.leon.charm = "opening_charm"
	invalid.equipped.doran.weapon = "courier_sword"
	invalid.stones = 500
	invalid.levels.dyke_sword = 99
	var cleaned: Dictionary = equipment.normalize(invalid)
	expect(not cleaned.owned.has("unknown") and cleaned.equipped.doran.weapon == "royal_shield"
		and cleaned.equipped.doran.charm.is_empty() and cleaned.levels.dyke_sword == 2 and cleaned.stones == 1,
		"invalid ownership, wearers, duplication and resource totals are normalized")
	var funded: Dictionary = equipment.grant_reward(moved, "tide_corridor_clear")
	expect(equipment.choose_path(cleared, "guard_shield", "shield_focus").is_empty(),
		"with only 50 gold a shield route cannot be opened")
	var shield := equipment.enhance(funded, "guard_shield")
	var focused_shield := equipment.choose_path(shield, "guard_shield", "shield_focus")
	expect(focused_shield.get("gold") == 10 and focused_shield.get("paths", {}).get("guard_shield") == "shield_focus"
		and focused_shield.get("levels", {}).get("guard_shield") == 1 and shield.gold == 80,
		"one paid choice opens both paths without touching shield level or the source state")
	if not focused_shield.is_empty():
		var spread_shield := equipment.choose_path(focused_shield, "guard_shield", "shield_spread")
		expect(spread_shield.gold == 10 and spread_shield.stones == focused_shield.stones
			and spread_shield.levels.guard_shield == 1 and spread_shield.paths.guard_shield == "shield_spread",
			"switching to the other shield path costs neither gold nor stones")
	expect(equipment.purchase(starter, "waterway_marker") == {}, "a first arrival cannot afford a charm")
	var traded: Variant = equipment.purchase(funded, "waterway_marker")
	expect(traded is Dictionary and traded.get("gold") == 20 and "waterway_marker" in traded.get("owned", [])
		and funded.gold == 80, "a purchase creates one candidate with both the charge and the item")
	if traded is Dictionary and traded.has("purchases"):
		expect(equipment.purchase(traded, "waterway_marker") == {}, "trade cannot charge twice")
		var earlier_price: Dictionary = traded.duplicate(true)
		earlier_price.purchases.waterway_marker = 55
		var earlier_worn := equipment.equip(earlier_price, "doran", "waterway_marker")
		expect(earlier_worn.gold == 25 and earlier_worn.equipped.doran.charm == "waterway_marker",
			"normalization preserves the recorded purchase price and wearer")
		var next_reward := equipment.grant_reward(traded, "sluice_lookout_clear")
		expect(next_reward.gold == 50 and "waterway_marker" in next_reward.owned,
			"a new reward preserves the purchased item and previous payment")
	funded = equipment.grant_reward(funded, "sluice_lookout_clear")
	funded = equipment.enhance(equipment.enhance(funded, "dyke_sword"), "dyke_sword")
	expect(funded.levels.dyke_sword == 3 and funded.stones == 2
		and equipment.enhance(funded, "dyke_sword").is_empty(),
		"eight awarded stones can fund a level-three weapon and leave two stones")
	funded = equipment.grant_reward(funded, "last_ferry_clear")
	expect(funded.owned.has("sluice_seal") and funded.stones == 2
		and equipment.grant_reward(funded, "last_ferry_clear").is_empty(),
		"the relic is awarded once without extra stones")

	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://equipment-qa-%d.cfg" % OS.get_process_id()
	game.settings_path = "user://equipment-qa-settings-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	expect(Checkpoint.save(game.save_path, "star_chart", [], [], false, false, 2) == OK
		and Checkpoint.progress(game.save_path).get("equipment", {}).is_empty(),
		"old saves load without pre-granting expansion equipment")
	game.stage = "epilogue"
	var before := FileAccess.get_file_as_bytes(game.save_path)
	var unlock := func(state: Dictionary) -> Dictionary: return Equipment.grant_reward(state, "coastal_arrival")
	game.replay_mode = true
	expect(game._commit_equipment(unlock, "epilogue") == ERR_UNAUTHORIZED
		and FileAccess.get_file_as_bytes(game.save_path) == before,
		"replay cannot commit equipment or alter the journey save")
	game.replay_mode = false
	var slot := game.save_path + ".tmp"
	expect(DirAccess.make_dir_absolute(slot) == OK
		and game._commit_equipment(unlock, "epilogue") != OK
		and game.equipment_state.is_empty()
		and Checkpoint.read(game.save_path) == "star_chart",
		"a failed first reward leaves both the inventory and the prior stage intact")
	DirAccess.remove_absolute(slot)
	expect(game._commit_equipment(unlock, "epilogue") == OK
		and Checkpoint.progress(game.save_path).stage == "epilogue"
		and Checkpoint.progress(game.save_path).equipment == starter,
		"equipment and the new stage commit together")
	before = FileAccess.get_file_as_bytes(game.save_path)
	expect(game._commit_equipment(unlock, "epilogue") == ERR_INVALID_PARAMETER
		and FileAccess.get_file_as_bytes(game.save_path) == before,
		"repeating a reward action leaves the committed save untouched")
	expect(game._commit_equipment(func(_state: Dictionary) -> Dictionary: return moved) == OK,
		"a saved loadout fixture is ready to continue")
	game.go("title", false)
	game._continue_play()
	expect(game.get("equipment_state") == moved, "continue restores the equipment state")
	expect(DirAccess.make_dir_absolute(slot) == OK, "a staging obstruction simulates storage failure")
	before = FileAccess.get_file_as_bytes(game.save_path)
	var second_upgrade: Dictionary = equipment.enhance(moved, "dyke_sword")
	var enhance_sword := func(state: Dictionary) -> Dictionary: return Equipment.enhance(state, "dyke_sword")
	expect(game._commit_equipment(enhance_sword) != OK
		and game.get("equipment_state") == moved
		and FileAccess.get_file_as_bytes(game.save_path) == before,
		"a failed enhancement commit keeps its stones, level and checkpoint")
	DirAccess.remove_absolute(slot)
	expect(game._commit_equipment(enhance_sword) == OK
		and Checkpoint.progress(game.save_path).equipment == second_upgrade,
		"retry writes the same enhancement once after storage is available")
	DirAccess.rename_absolute(game.save_path, slot)
	expect(Checkpoint.progress(game.save_path, true).equipment == second_upgrade
		and not FileAccess.file_exists(slot), "continue restores equipment from a valid staging file")
	game.go("village", false)
	expect(Checkpoint.progress(game.save_path).equipment.is_empty(), "a new journey starts without expansion equipment")
	for path in [game.save_path, game.settings_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Equipment progression checks: %d failure(s)" % failures)
	quit(int(failures != 0))

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
