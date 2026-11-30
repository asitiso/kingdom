extends SceneTree

const Game = preload("res://scripts/game.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://equipment-screen-%d.cfg" % OS.get_process_id()
	game.settings_path = "user://equipment-screen-settings-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	game.go("epilogue", false, 0, false)
	var state := Equipment.grant_reward(Equipment.grant_reward({}, "coastal_arrival"), "dyke_clear")
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return state)
	if not game.has_method("_open_equipment"):
		_expect(false, "the equipment screen can open from a reward")
		DirAccess.remove_absolute(game.save_path)
		quit(1)
		return
	game.call("_open_equipment", "dyke_clear")
	var screen := game.modal.get_node("EquipmentScreen") as Control
	var back := game.modal.get_meta(&"system_back") as Callable
	var return_button := screen.find_child("Return", true, false) as Button
	var equip := screen.find_child("Equip", true, false) as Button
	var guard := screen.find_child("guard_shield", true, false) as Button
	_expect(equip.disabled, "the reward list starts with focus on an item and no equipment selected")
	guard.pressed.emit()
	_expect(not equip.disabled and equip.text == "장착", "one reward click opens an actionable comparison")
	_expect((screen.get("_after_title") as Label).text == "교체 시 보호막 +4",
		"the shield comparison displays the protection gained")
	var projected_guard: Dictionary = Equipment.equip(game.equipment_state, "doran", "guard_shield")
	var guard_strength: int = Equipment.battle_party(game.original_party, projected_guard)[3].skills[2].damage
	_expect((screen.get("_before") as Label).text.contains("백금 방벽 보호막 38")
		and (screen.get("_after") as Label).text.contains("백금 방벽 보호막 %d" % guard_strength),
		"the before and after shield totals match the battle party")
	var current_icon := screen.get_node_or_null("CurrentGearIcon") as TextureRect
	var selected_icon := screen.get_node_or_null("SelectedGearIcon") as TextureRect
	_expect(current_icon != null and current_icon.texture != null and current_icon.texture.resource_path.ends_with("royal_shield.png")
		and selected_icon != null and selected_icon.texture == guard.icon,
		"the reward compares the existing shield icon with the new reward icon")
	await _capture("card-icons-shields")
	await _capture("combat-values-shield")
	equip.pressed.emit()
	_expect(game.equipment_state.equipped.doran.weapon == "guard_shield"
		and Checkpoint.progress(game.save_path).equipment.equipped.doran.weapon == "guard_shield",
		"the second click equips and persists the reward")
	_expect(guard.text.contains("도란 장착"), "the reward list identifies the new wearer after the equip saves")
	_expect(equip.disabled, "repeated taps cannot equip the same reward again")
	back.call()
	_expect(not is_instance_valid(game.modal) and not return_button.is_inside_tree(), "back closes the reward screen")
	game.go("coastal_harbor", false, 0, false)
	game.call("_open_equipment")
	screen = game.modal.get_node("EquipmentScreen") as Control
	var current_weapon := screen.get("_before") as Label
	var current_charm := screen.get("_after") as Label
	_expect(current_weapon.text.contains("배달 검") and current_charm.text == "비어 있음",
		"opening the workshop shows the current weapon and empty charm slot")
	var charm_icon := screen.get_node_or_null("SelectedGearIcon") as TextureRect
	_expect(charm_icon != null and not charm_icon.visible and charm_icon.texture == null,
		"an empty charm slot does not show another item's artwork")
	var weapon_shortcut := screen.get_node_or_null("WornWeaponDetails") as Button
	var charm_shortcut := screen.get_node_or_null("WornCharmDetails") as Button
	_expect(weapon_shortcut != null and charm_shortcut != null and not weapon_shortcut.visible and not charm_shortcut.visible,
		"starter weapons and empty charm slots have no detail shortcuts")
	var starter_icons := true
	for id: String in Equipment.STARTING_WEAPONS.values():
		var icon := (screen.get_node(id) as Button).icon
		starter_icons = starter_icons and icon != null and icon.get_size() == Vector2(128, 128)
	_expect(starter_icons, "both starter equipment buttons display full-sized transparent icon resources")
	await _capture("starter-icons")
	var charm := screen.find_child("opening_charm", true, false) as Button
	charm.pressed.emit()
	equip = screen.find_child("Equip", true, false) as Button
	equip.pressed.emit()
	(screen.find_child("doran", true, false) as Button).pressed.emit()
	_expect(equip.text == "레온 → 도란 장착", "transferring a charm names both wearers before the player confirms")
	_expect(not (screen.get_node("SwapCharms") as Button).visible, "an empty recipient slot only offers the one-way transfer")
	var charm_preview := screen.get_node_or_null("CharmPreview") as Label
	_expect(charm_preview != null and charm_preview.visible and charm_preview.text.contains("레온 · 푸른 돌진 33 → 36")
		and charm_preview.text.contains("도란 · 방패 밀치기 26 → 29"),
		"both wearers' counter values appear in the same charm comparison")
	_expect((screen.get("_instruction") as Label).text.contains("레온 · 푸른 돌진 보정 해제"),
		"the transfer names the bonus that the previous wearer loses")
	await _capture("charm-transfer")
	var obstruction := game.save_path + ".tmp"
	DirAccess.make_dir_absolute(obstruction)
	equip.pressed.emit()
	var status := screen.find_child("Status", true, false) as Label
	_expect(status.text.contains("다시") and game.equipment_state.equipped.leon.charm == "opening_charm",
		"a failed write retains the original wearer and offers retry")
	_expect(charm.text.contains("레온 장착") and not charm.text.contains("도란 장착"),
		"a failed transfer keeps the original wearer in the item list")
	DirAccess.remove_absolute(obstruction)
	equip.pressed.emit()
	_expect(game.equipment_state.equipped.doran.charm == "opening_charm", "the same button retries the transfer")
	_expect(charm.text.contains("도란 장착") and not charm.text.contains("레온 장착"),
		"a saved transfer updates the visible wearer in the item list")
	_expect((screen.get("_instruction") as Label).text == "도란 · 부적",
		"the transfer warning disappears when the new wearer is saved")
	(screen.find_child("dyke_sword", true, false) as Button).pressed.emit()
	_expect((screen.get("_after_title") as Label).text == "교체 시 일반 공격 +2",
		"the sword comparison displays the exact attack gain")
	var projected_sword: Dictionary = Equipment.equip(game.equipment_state, "leon", "dyke_sword")
	var attack_strength: int = Equipment.battle_party(game.original_party, projected_sword)[0].damage
	_expect((screen.get("_before") as Label).text.contains("일반 공격 위력 16")
		and (screen.get("_after") as Label).text.contains("일반 공격 위력 %d" % attack_strength),
		"the sword comparison shows attack power before enemy defenses")
	await _capture("compare-gain")
	var enhance := screen.find_child("Enhance", true, false) as Button
	_expect(enhance.text.contains("1개"), "the workshop shows the next enhancement cost")
	var instruction := screen.get("_instruction") as Label
	var plan := screen.get("_enhance_plan") as Label
	_expect(instruction.text.contains("일반 공격 위력 18 → 19") and
		plan != null and plan.text.contains("+1 1개 · +2 2개 · +3 3개") and plan.text.contains("+3까지 총 6개"),
		"the first sword enhancement shows the exact stat and all remaining costs")
	await _capture("combat-values-sword")
	await _capture("enhance-plan")
	enhance.pressed.emit()
	await _capture("enhance-plan-bought")
	_expect(plan != null and plan.text.contains("+2 2개 · +3 3개") and plan.is_visible_in_tree() and plan.get_visible_line_count() == 1,
		"refreshing after a purchase keeps the remaining costs visible")
	var headwind := screen.get_node("headwind") as Button
	var riposte := screen.get_node("riposte") as Button
	var sword_button := screen.get_node("dyke_sword") as Button
	_expect(headwind.icon != null and riposte.icon != null and headwind.icon != riposte.icon
		and headwind.icon.get_size() == Vector2(128, 128) and riposte.icon.get_size() == Vector2(128, 128),
		"each path offers a distinct full-size icon")
	_expect(headwind.text.contains("제방 빈틈 · 푸른 돌진 33 → 37") and riposte.text.contains("푸른 결의 보호막 24 → 32")
		and instruction.text.contains("경로 무료 변경"), "both exact effects and the free switch are visible before choosing")
	var path_bounds := Vector2(318, 60)
	_expect(headwind.get_combined_minimum_size() == headwind.get_combined_minimum_size().min(path_bounds)
		and riposte.get_combined_minimum_size() == riposte.get_combined_minimum_size().min(path_bounds),
		"both complete path descriptions fit inside their touch targets")
	await _capture("paths")
	headwind.pressed.emit()
	_expect(game.equipment_state.stones == 3 and game.equipment_state.levels.dyke_sword == 1
		and game.equipment_state.paths.dyke_sword == "headwind",
		"the workshop spends the shown amount and preserves enhancement when a path changes")
	_expect(headwind.disabled and headwind.text.contains("적용 중") and not riposte.disabled
		and sword_button.icon == headwind.icon,
		"only the successfully saved path is labeled active")
	DirAccess.make_dir_absolute(obstruction)
	riposte.pressed.emit()
	_expect(game.equipment_state.paths.dyke_sword == "headwind" and headwind.disabled and not riposte.disabled
		and sword_button.icon == headwind.icon,
		"a failed save keeps the previous path active and the alternative available")
	DirAccess.remove_absolute(obstruction)
	riposte.pressed.emit()
	var saved_path: Dictionary = Checkpoint.progress(game.save_path).equipment
	_expect(riposte.disabled and riposte.text.contains("적용 중") and not headwind.disabled and saved_path.paths.dyke_sword == "riposte"
		and saved_path.stones == 3 and saved_path.levels.dyke_sword == 1 and sword_button.icon == riposte.icon,
		"retrying switches the saved path and preserves the enhancement and stones")
	await _capture("paths-active")
	await _capture("sword-path-icons")
	var upgraded_icon := screen.get_node_or_null("SelectedGearIcon") as TextureRect
	_expect(upgraded_icon != null and upgraded_icon.texture == riposte.icon,
		"the selected comparison shows the saved upgrade path icon")
	await _capture("card-icons-sword")
	var opening_preview: Dictionary = game.equipment_state.duplicate(true)
	opening_preview.equipped.leon.charm = "opening_charm"
	opening_preview.equipped.doran.charm = ""
	screen.set("_state", opening_preview)
	screen.call("_refresh")
	var synergy := screen.get_node_or_null("PathSynergy") as Label
	_expect(synergy != null and synergy.visible and synergy.text.contains("푸른 돌진 39")
		and synergy.get_theme_font("font").get_string_size(synergy.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			synergy.get_theme_font_size("font_size")).x <= synergy.size.x,
		"the equipped charm previews the capped damage for the two effects together")
	await _capture("path-combat-synergy")
	game._resume()
	game.call("_open_equipment")
	screen = game.modal.get_node("EquipmentScreen") as Control
	(screen.get_node("doran") as Button).pressed.emit()
	var doran_charm := screen.get("_after") as Label
	_expect((screen.get("_before") as Label).text.contains("수호 방패")
		and doran_charm.text.contains("틈새 부적") and doran_charm.text.contains("방패 밀치기"),
		"one wearer tap shows both equipped items and the matching skill effect")
	_expect((screen.get_node("dyke_sword") as Button).get_combined_minimum_size().x <= 304,
		"the full upgraded title and rarity fit the standard item row")
	await _capture("loadout")
	weapon_shortcut = screen.get_node_or_null("WornWeaponDetails") as Button
	charm_shortcut = screen.get_node_or_null("WornCharmDetails") as Button
	var overview_save := FileAccess.get_sha256(game.save_path)
	_expect(weapon_shortcut != null and weapon_shortcut.visible and charm_shortcut != null and charm_shortcut.visible,
		"the loadout offers one-tap access to the fitted weapon and charm")
	await _capture("loadout-shortcuts")
	if weapon_shortcut != null:
		weapon_shortcut.pressed.emit()
	_expect(screen.get("_selected") == "guard_shield" and (screen.get_node("Enhance") as Button).visible
		and root.gui_get_focus_owner() == screen.find_child("guard_shield", true, false)
		and FileAccess.get_sha256(game.save_path) == overview_save,
		"the weapon shortcut opens its enhancement details without purchasing anything")
	var projected: Dictionary = Equipment.enhance(game.equipment_state, "guard_shield")
	var next_shield: int = Equipment.battle_party(game.original_party, projected)[3].skills[2].damage
	_expect((screen.get("_after_title") as Label).text == "강화 후 +1"
		and (screen.get("_before") as Label).text.contains("백금 방벽 보호막 42")
		and (screen.get("_after") as Label).text.contains("수호 방패 +1")
		and (screen.get("_after") as Label).text.contains("백금 방벽 보호막 %d" % next_shield),
		"the fitted shield shows its next level and the actual post-enhancement combat value")
	await _capture("loadout-shortcut-weapon")
	await _capture("upgrade-preview-worn-1.313")
	var loadout_return := screen.get_node_or_null("WornGearOverview") as Button
	_expect(loadout_return != null and loadout_return.visible, "the equipment detail exposes a loadout return")
	await _capture("return-to-loadout-detail-1.314")
	if loadout_return != null:
		loadout_return.pressed.emit()
	_expect(screen.get("_selected") == "" and screen.get("_wearer") == "doran"
		and (screen.get_node("WornCharmDetails") as Button).visible
		and root.gui_get_focus_owner() == screen.get_node("doran")
		and FileAccess.get_sha256(game.save_path) == overview_save,
		"one action restores the same wearer's loadout and focus without saving")
	if loadout_return == null:
		(screen.get_node("leon") as Button).pressed.emit()
		(screen.get_node("doran") as Button).pressed.emit()
	await _capture("return-to-loadout-overview-1.314")
	if charm_shortcut != null:
		charm_shortcut.pressed.emit()
	_expect(screen.get("_selected") == "opening_charm" and (screen.get_node("Equip") as Button).text == "부적 해제"
		and root.gui_get_focus_owner() == screen.find_child("opening_charm", true, false)
		and FileAccess.get_sha256(game.save_path) == overview_save,
		"the charm shortcut opens its management details without removing it")
	game._resume()
	for reward in ["tide_corridor_clear", "sluice_lookout_clear", "last_ferry_clear"]:
		game._commit_equipment(func(current: Dictionary) -> Dictionary: return Equipment.grant_reward(current, reward))
	var before_reward := FileAccess.get_sha256(game.save_path)
	game.call("_open_equipment", "last_ferry_clear")
	screen = game.modal.get_node("EquipmentScreen") as Control
	equip = screen.get_node("Equip") as Button
	_expect(not equip.disabled and (screen.get("_after") as Label).text.contains("수문 인장")
		and FileAccess.get_sha256(game.save_path) == before_reward,
		"a single reward opens its comparison without writing the loadout")
	await _capture("reward")
	equip.pressed.emit()
	_expect(Checkpoint.progress(game.save_path).equipment.equipped.leon.charm == "sluice_seal",
		"one equip press saves the already previewed reward")
	var seal_hash := FileAccess.get_sha256(game.save_path)
	(screen.get_node("doran") as Button).pressed.emit()
	_expect((screen.get("_instruction") as Label).text.contains("레온 · 공격 중단 보호막 해제")
		and not (screen.get_node("CharmPreview") as Label).visible and FileAccess.get_sha256(game.save_path) == seal_hash,
		"the relic transfer names its own lost effect without showing unrelated counter values")
	game._resume()
	game.call("_open_equipment")
	screen = game.modal.get_node("EquipmentScreen") as Control
	instruction = screen.get("_instruction") as Label
	plan = screen.get("_enhance_plan") as Label
	(screen.get_node("dyke_sword") as Button).pressed.emit()
	enhance = screen.get_node("Enhance") as Button
	_expect(not enhance.disabled and enhance.text.contains("2개") and enhance.text.contains("강화 후 5개"),
		"an affordable enhancement shows both its cost and the remaining stones before purchase")
	_expect(plan != null and plan.text.contains("+2 2개 · +3 3개") and plan.text.contains("+3까지 총 5개")
		and not plan.text.contains("+1 1개"), "the cost plan begins at the current enhancement level")
	await _capture("enhance-available")
	enhance.pressed.emit()
	enhance.pressed.emit()
	_expect(enhance.disabled and enhance.text.contains("최대 강화 +3") and game.equipment_state.stones == 2,
		"a maximum-level item shows its cap and cannot consume more stones")
	_expect(plan != null and not plan.visible, "a capped weapon has no pending enhancement costs")
	await _capture("enhance-max")
	(screen.get_node("guard_shield") as Button).pressed.emit()
	enhance.pressed.emit()
	var before_shortage := FileAccess.get_sha256(game.save_path)
	_expect(enhance.disabled and enhance.text.contains("2개") and enhance.text.contains("1개 부족"),
		"an unaffordable enhancement shows both its cost and the exact shortage")
	_expect(instruction.text.contains("백금 방벽 보호막 44 → 46") and plan != null and plan.text.contains("+3까지 총 5개"),
		"an unaffordable shield enhancement still shows the skill and full cost")
	_expect((screen.get("_after_title") as Label).text == "강화 후 +2"
		and (screen.get("_after") as Label).text.contains("백금 방벽 보호막 46"),
		"the fitted shield keeps its visible stat preview when stones are short")
	var preview_fits := plan != null
	if preview_fits:
		for label: Label in [instruction, plan]:
			var font := label.get_theme_font("font")
			var font_size := label.get_theme_font_size("font_size")
			preview_fits = preview_fits and label.get_line_height() <= label.size.y and (
				font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= label.size.x)
	_expect(preview_fits, "both planning lines fit alongside the existing weapon controls")
	await _capture("enhance-shortage")
	await _capture("upgrade-preview-shortage-1.313")
	enhance.pressed.emit()
	_expect(FileAccess.get_sha256(game.save_path) == before_shortage,
		"a blocked enhancement leaves the checkpoint untouched")
	_expect(enhance.get_combined_minimum_size() == enhance.get_combined_minimum_size().min(Vector2(264, 61)),
		"the cost and shortage lines fit the existing touch target")
	var leon := screen.get_node("leon") as Button
	var doran := screen.get_node("doran") as Button
	var selected_guard := screen.get_node("guard_shield") as Button
	_expect(not leon.disabled, "the other wearer tab stays available during an exclusive weapon comparison")
	if not leon.disabled:
		leon.grab_focus()
		leon.pressed.emit()
	_expect(leon.button_pressed and not selected_guard.button_pressed and (screen.get_node("Equip") as Button).disabled
		and (screen.get("_before") as Label).text.contains("배달 검") and (screen.get("_after") as Label).text.contains("수문 인장"),
		"one tab press clears the incompatible comparison and shows both equipped slots")
	await _capture("wearer-switch")
	(screen.get_node("opening_charm") as Button).pressed.emit()
	doran.pressed.emit()
	_expect((screen.get_node("opening_charm") as Button).button_pressed and doran.button_pressed
		and (screen.get("_after") as Label).text.contains("방패 밀치기") and FileAccess.get_sha256(game.save_path) == before_shortage,
		"switching tabs keeps a shared charm selected and never saves either inspection")
	await _capture("owners")
	var owned_charm := screen.get_node("opening_charm") as Button
	var upgraded_sword := screen.get_node("dyke_sword") as Button
	(screen.get_node("leon") as Button).pressed.emit()
	_expect((screen.get("_before_title") as Label).text == "교체하면 부적 효과 해제"
		and (screen.get("_before") as Label).text.contains("수문 인장"),
		"the comparison identifies the charm effect lost on the target wearer")
	var charm_title := screen.get("_before_title") as Label
	_expect(charm_title.get_theme_font("font").get_string_size(charm_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		charm_title.get_theme_font_size("font_size")).x <= charm_title.size.x,
		"the warning title fits beside the equipment artwork")
	await _capture("compare-charm")
	var exchange := screen.get_node_or_null("SwapCharms") as Button
	_expect(exchange != null and exchange.visible and exchange.text.contains("수문 인장 → 도란"),
		"two occupied slots offer a swap and name where the replaced charm goes")
	if exchange != null:
		await _capture("charm-swap")
		var before_swap := FileAccess.get_sha256(game.save_path)
		DirAccess.make_dir_absolute(obstruction)
		exchange.pressed.emit()
		_expect(FileAccess.get_sha256(game.save_path) == before_swap
			and game.equipment_state.equipped.leon.charm == "sluice_seal"
			and game.equipment_state.equipped.doran.charm == "opening_charm" and exchange.visible,
			"a failed exchange keeps both wearers and allows retry")
		DirAccess.remove_absolute(obstruction)
		exchange.pressed.emit()
		var swap_save: Dictionary = Checkpoint.progress(game.save_path).equipment
		_expect(swap_save.equipped.leon.charm == "opening_charm" and swap_save.equipped.doran.charm == "sluice_seal"
			and swap_save.stones == 1 and not exchange.visible,
			"one confirmed exchange saves both slots together and spends no stones")
		doran.pressed.emit()
		exchange.pressed.emit()
	doran.pressed.emit()
	(screen.get_node("Equip") as Button).pressed.emit()
	_expect(not owned_charm.text.contains("장착") and Checkpoint.progress(game.save_path).equipment.equipped.doran.charm.is_empty(),
		"a saved charm removal clears the wearer label")
	upgraded_sword.pressed.emit()
	(screen.get_node("Equip") as Button).pressed.emit()
	_expect(upgraded_sword.text.contains("되받이 제방검 +3") and upgraded_sword.text.contains("희귀 · 레온 장착")
		and upgraded_sword.get_combined_minimum_size() == upgraded_sword.get_combined_minimum_size().min(Vector2(304, 58)),
		"the longest upgraded name, rarity and wearer fit the standard row")
	var comparison_hash := FileAccess.get_sha256(game.save_path)
	(screen.get_node("courier_sword") as Button).pressed.emit()
	_expect((screen.get("_after_title") as Label).text == "교체 시 일반 공격 -5"
		and (screen.get("_before_title") as Label).text == "교체하면 경로 효과 해제"
		and (screen.get("_before") as Label).text.contains("푸른 결의 보호막 24 → 32")
		and FileAccess.get_sha256(game.save_path) == comparison_hash,
		"previewing a downgrade shows attack loss and the path effect without saving")
	await _capture("compare-loss")
	game._resume()
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return state)
	game.call("_open_equipment")
	screen = game.modal.get_node("EquipmentScreen") as Control
	(screen.get_node("guard_shield") as Button).pressed.emit()
	var enhance_and_equip := screen.get_node_or_null("EnhanceAndEquip") as Button
	_expect(enhance_and_equip != null and enhance_and_equip.visible and not enhance_and_equip.disabled
		and enhance_and_equip.text.contains("+1 강화 후 장착 · 1개") and enhance_and_equip.text.contains("3개 남음"),
		"an affordable unequipped weapon offers a single action with the level, cost, and remaining stones")
	if enhance_and_equip != null:
		var current_party := Equipment.battle_party(game.original_party, game.equipment_state)
		var next_state := Equipment.equip(Equipment.enhance(game.equipment_state, "guard_shield"), "doran", "guard_shield")
		var combined_party := Equipment.battle_party(game.original_party, next_state)
		_expect("보호막 %d→%d" % [current_party[3].skills[2].damage, combined_party[3].skills[2].damage] in enhance_and_equip.text
			and (screen.get("_after") as Label).text.contains("백금 방벽 보호막 42"),
			"the combined button shows the gain from equipped gear while ordinary equip keeps its own preview")
		_expect(enhance_and_equip.get_combined_minimum_size() == enhance_and_equip.get_combined_minimum_size().min(Vector2(296, 55)),
			"the combat gain and material balance fit the combined touch target")
		await _capture("enhance-and-equip")
		await _capture("enhance-and-equip-projection-1.316")
		var before_combined := FileAccess.get_sha256(game.save_path)
		DirAccess.make_dir_absolute(obstruction)
		enhance_and_equip.grab_focus()
		enhance_and_equip.pressed.emit()
		_expect(FileAccess.get_sha256(game.save_path) == before_combined and game.equipment_state.stones == 4
			and game.equipment_state.levels.guard_shield == 0 and game.equipment_state.equipped.doran.weapon == "royal_shield"
			and enhance_and_equip.visible and root.gui_get_focus_owner() == enhance_and_equip,
			"a blocked combined action leaves all three values intact and keeps retry focus")
		DirAccess.remove_absolute(obstruction)
		enhance_and_equip.pressed.emit()
		var purchased: Dictionary = Checkpoint.progress(game.save_path).equipment
		_expect(purchased.equipped.doran.weapon == "guard_shield" and purchased.levels.guard_shield == 1
			and purchased.stones == 3 and not enhance_and_equip.visible,
			"one confirmed action saves the upgrade, equips the item, and consumes one stone")
		enhance_and_equip.pressed.emit()
		_expect(game.equipment_state.stones == 3, "a repeated combined press cannot buy the next enhancement")
	game._resume()
	await _check_trade(game, obstruction)
	game._open_equipment()
	screen = game.modal.get_node("EquipmentScreen") as Control
	var scroll := screen.get_node("InventoryScroll") as ScrollContainer
	await process_frame
	var before_scroll := FileAccess.get_sha256(game.save_path)
	(screen.get_node("WornCharmDetails") as Button).pressed.emit()
	await process_frame
	_expect(scroll.scroll_vertical > 0 and root.gui_get_focus_owner() == scroll.find_child("waterway_marker", true, false)
		and FileAccess.get_sha256(game.save_path) == before_scroll,
		"the equipped charm shortcut reveals a purchased item below the initial inventory view without saving")
	game._resume()
	await _check_shield_paths(game, obstruction)
	for path in [game.save_path, game.settings_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Equipment screen checks: %d failure(s)" % failures)
	quit(int(failures != 0))

func _check_shield_paths(game: Game, obstruction: String) -> void:
	game._open_equipment()
	var screen := game.modal.get_node("EquipmentScreen")
	(screen.find_child("guard_shield", true, false) as Button).pressed.emit()
	var focus := screen.get_node("shield_focus") as Button
	var spread := screen.get_node("shield_spread") as Button
	var before := FileAccess.get_sha256(game.save_path)
	var shield_level: int = game.equipment_state.levels.guard_shield
	var stones: int = game.equipment_state.stones
	_expect(focus.visible and spread.visible and "70금화" in focus.text and "보호막 6까지" in spread.text
		and focus.icon != null and spread.icon != null and FileAccess.get_sha256(game.save_path) == before,
		"the workbench previews two complete paths with icons, effects and current price without saving")
	DirAccess.make_dir_absolute(obstruction)
	focus.pressed.emit()
	_expect(FileAccess.get_sha256(game.save_path) == before and game.equipment_state.gold == 90
		and not focus.button_pressed and "다시 시도" in (screen.get_node("Status") as Label).text,
		"failed unlock keeps the previous balance, route and visible selection")
	DirAccess.remove_absolute(obstruction)
	focus.pressed.emit()
	var saved: Dictionary = Checkpoint.progress(game.save_path).equipment
	_expect(saved.gold == 20 and saved.path_unlocks.guard_shield == 70 and saved.paths.guard_shield == "shield_focus"
		and saved.levels.guard_shield == shield_level and "무료 변경" in spread.text,
		"the successful retry saves one payment and enables free switching")
	var current_shield: int = Equipment.battle_party(game.original_party, saved)[3].skills[2].damage
	var alternate := Equipment.choose_path(saved, "guard_shield", "shield_spread")
	var spread_shield: int = Equipment.battle_party(game.original_party, alternate)[3].skills[2].damage
	_expect("방벽 %d→%d" % [current_shield, spread_shield] in spread.text and "밖 1명" in spread.text
		and "%d까지" % Equipment.SHIELD_PATHS.shield_spread.base in spread.text,
		"the spread option shows the shield decrease and the out-of-range ally benefit before switching")
	_expect("방벽 보호막 %d" % current_shield in focus.text and "→" not in focus.text,
		"the active focus option shows its current value without a projected change")
	_expect(spread.get_combined_minimum_size() == spread.get_combined_minimum_size().min(Vector2(318, 60)),
		"both trade-off values fit in the original path touch target")
	await _capture("shield-path-tradeoff-1.315")
	spread.pressed.emit()
	saved = Checkpoint.progress(game.save_path).equipment
	_expect(saved.gold == 20 and saved.stones == stones and saved.paths.guard_shield == "shield_spread"
		and saved.equipped.doran.weapon == "guard_shield" and saved.levels.guard_shield == shield_level,
		"free switching preserves the equipped item, enhancement and both balances")
	game._resume()

func _check_trade(game: Game, obstruction: String) -> void:
	var state: Dictionary = game.equipment_state
	for reward: String in ["tide_corridor_clear", "sluice_lookout_clear", "last_ferry_clear"]:
		if reward not in state.reward_ids:
			state = Equipment.grant_reward(state, reward)
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return state, "coastal_harbor")
	game.go("coastal_harbor", false, 0, false)
	game.coastal_supply = "oil"
	var initial_settings := ConfigFile.new()
	initial_settings.set_value("gameplay", "coastal_supply", "oil")
	initial_settings.save(game.settings_path)
	game._open_equipment()
	var oil_screen := game.modal.get_node("EquipmentScreen")
	var supply_hash := FileAccess.get_sha256(game.save_path)
	(oil_screen.get_node("Trade") as Button).pressed.emit()
	var oil_trade := game.modal.get_node("CoastalTrade")
	var supply_hint := oil_trade.get_node_or_null("DawnSupplyHint") as Label
	_expect(supply_hint != null and "장막 기름" in supply_hint.text and "응급 붕대 필요" in supply_hint.text
		and not (oil_trade.get_node("dawn_knot") as Button).disabled
		and FileAccess.get_sha256(game.save_path) == supply_hash,
		"trade shows the missing supply requirement before purchase without blocking it or saving")
	await _capture("trade-supply-oil-1.317")
	var prepare := oil_trade.get_node_or_null("PrepareDawnBandage") as Button
	_expect(prepare != null and prepare.visible, "the mismatched charm offers to prepare bandage inside trade")
	await _capture("trade-bandage-shortcut-1.318")
	if prepare != null:
		var saved_settings := FileAccess.get_sha256(game.settings_path)
		var blocked_settings := game.settings_path + ".tmp"
		DirAccess.make_dir_absolute(blocked_settings)
		prepare.pressed.emit()
		_expect(prepare.visible and game.coastal_supply == "oil"
			and FileAccess.get_sha256(game.settings_path) == saved_settings
			and "다시 시도" in (oil_trade.get_node("TradeStatus") as Label).text,
			"failed bandage preparation keeps oil and remains retryable in trade")
		DirAccess.remove_absolute(blocked_settings)
		prepare.pressed.emit()
	var supply_settings := ConfigFile.new()
	supply_settings.load(game.settings_path)
	_expect(game.coastal_supply == "bandage" and supply_settings.get_value("gameplay", "coastal_supply") == "bandage"
		and (game.hud.get_node("CoastalSupplies") as Button).text == "보급품 · 붕대"
		and game.modal.get_node_or_null("CoastalTrade") == oil_trade and "구매·장착 필요" in supply_hint.text
		and prepare != null and not prepare.visible and FileAccess.get_sha256(game.save_path) == supply_hash,
		"one successful tap persists bandage and refreshes trade and harbor without changing the checkpoint")
	await _capture("trade-bandage-prepared-1.318")
	game._resume()
	game.coastal_supply = "bandage"
	game._open_equipment()
	var screen := game.modal.get_node("EquipmentScreen")
	var trade_button := screen.get_node("Trade") as Button
	var before := FileAccess.get_sha256(game.save_path)
	trade_button.pressed.emit()
	var trade := game.modal.get_node("CoastalTrade")
	supply_hint = trade.get_node_or_null("DawnSupplyHint") as Label
	_expect(supply_hint != null and "응급 붕대" in supply_hint.text and "구매·장착 필요" in supply_hint.text
		and FileAccess.get_sha256(game.save_path) == supply_hash,
		"preparing the bandage still shows that the unowned charm must be bought and equipped")
	var buy := trade.get_node("waterway_marker") as Button
	_expect(not buy.disabled and FileAccess.get_sha256(game.save_path) == before,
		"opening trade from the harbor requires no save")
	DirAccess.make_dir_absolute(obstruction)
	buy.pressed.emit()
	_expect(game.equipment_state.gold == 150 and FileAccess.get_sha256(game.save_path) == before
		and "다시 시도" in (trade.get_node("TradeStatus") as Label).text,
		"a failed sale leaves the balance and ownership intact")
	DirAccess.remove_absolute(obstruction)
	var checkpoint_backup := game.save_path + ".test-backup"
	DirAccess.rename_absolute(game.save_path, checkpoint_backup)
	DirAccess.make_dir_absolute(game.save_path)
	buy.pressed.emit()
	_expect(game.equipment_state.gold == 150 and "waterway_marker" not in game.equipment_state.owned
		and Checkpoint.progress(game.save_path, true).is_empty() and not FileAccess.file_exists(obstruction),
		"a sale rejected during file replacement cannot reappear when continuing from the title")
	DirAccess.remove_absolute(game.save_path)
	DirAccess.rename_absolute(checkpoint_backup, game.save_path)
	buy.pressed.emit()
	var persisted: Dictionary = Checkpoint.progress(game.save_path).equipment
	_expect(persisted.gold == 90 and persisted.purchases.waterway_marker == 60
		and "waterway_marker" in persisted.owned and screen.visible
		and game.modal.get_node_or_null("CoastalTrade") == null,
		"buying writes one receipt and opens the equipment comparison immediately")
	_expect((game.hud.get_node("CoastalGold") as Label).text == "금화 90",
		"harbor balance refreshes without reloading the scene")
	buy.pressed.emit()
	var equip := screen.get_node("Equip") as Button
	_expect(game.equipment_state.gold == 90 and (screen.find_child("waterway_marker", true, false) as Button).button_pressed
		and screen.get_node_or_null("InventoryScroll") != null and root.gui_get_focus_owner() == equip,
		"the purchased charm stays selected, with focus on equip and no second charge")
	equip.pressed.emit()
	_expect(Checkpoint.progress(game.save_path).equipment.equipped.leon.charm == "waterway_marker",
		"the purchased charm can be equipped from the selected comparison")
	trade_button.pressed.emit()
	trade = game.modal.get_node_or_null("CoastalTrade")
	var owned := trade.get_node("waterway_marker") as Button
	_expect(owned.text == "장비에서 보기", "reopening trade identifies an owned charm")
	var purchased_hash := FileAccess.get_sha256(game.save_path)
	owned.pressed.emit()
	_expect(screen.visible and equip.text == "부적 해제" and FileAccess.get_sha256(game.save_path) == purchased_hash,
		"viewing again does not purchase or unequip the charm")
	trade_button.pressed.emit()
	var back := game.modal.get_meta(&"system_back") as Callable
	back.call()
	_expect(game.modal != null and screen.visible and root.gui_get_focus_owner() == trade_button,
		"system back returns to gear and restores focus")
	var previous_trade_state := game.equipment_state.duplicate(true)
	trade_button.pressed.emit()
	trade = game.modal.get_node("CoastalTrade")
	(trade.get_node("dawn_knot") as Button).pressed.emit()
	trade_button.pressed.emit()
	trade = game.modal.get_node("CoastalTrade")
	supply_hint = trade.get_node("DawnSupplyHint") as Label
	_expect("부적 장착 필요" in supply_hint.text and "회복 시 연계" not in supply_hint.text,
		"an owned but unworn charm does not claim a bandage heal will trigger it")
	await _capture("trade-readiness-unworn-1.319")
	(trade.get_node("dawn_knot") as Button).pressed.emit()
	equip.pressed.emit()
	var equipped_hash := FileAccess.get_sha256(game.save_path)
	trade_button.pressed.emit()
	trade = game.modal.get_node("CoastalTrade")
	supply_hint = trade.get_node("DawnSupplyHint") as Label
	var dawn := trade.get_node("dawn_knot") as Button
	_expect("착용자 회복 시 연계" in supply_hint.text and "레온 장착 중" in dawn.accessibility_description
		and FileAccess.get_sha256(game.save_path) == equipped_hash,
		"trade reflects Leon's equipped charm and its heal requirement without saving on open")
	await _capture("trade-readiness-equipped-1.319")
	game._resume()
	var supplies := game.hud.get_node("CoastalSupplies") as Button
	supplies.pressed.emit()
	var supply_copy := game.modal.get_node("DialogBody") as Label
	_expect("새벽 매듭 · 레온을 붕대로 회복하면 연계" in supply_copy.text
		and FileAccess.get_sha256(game.save_path) == equipped_hash,
		"the departure supply picker names the equipped bandage recipient without saving")
	await _capture("supply-rules-equipped-1.320")
	(game.modal.get_meta(&"system_back") as Callable).call()
	game._commit_equipment(func(_current: Dictionary) -> Dictionary: return previous_trade_state)

func _capture(name: String) -> void:
	var suffix := ""
	var args := OS.get_cmdline_user_args()
	if "--paths" in args and not name.begins_with("paths"):
		return
	if "--enhance" in args and not name.begins_with("enhance-"):
		return
	if "--enhance-plan" in args and not name.begins_with("enhance-plan"):
		return
	if "--wearer" in args and name != "wearer-switch":
		return
	if "--owners" in args and name != "owners":
		return
	if "--compare" in args and not name.begins_with("compare-"):
		return
	if "--starter-icons" in args and name != "starter-icons":
		return
	if "--combat-values" in args and not name.begins_with("combat-values-"):
		return
	if "--path-combat" in args and name != "path-combat-synergy":
		return
	if "--charm-transfer" in args and name != "charm-transfer":
		return
	if "--charm-swap" in args and name != "charm-swap":
		return
	if "--sword-path-icons" in args and name != "sword-path-icons":
		return
	if "--card-icons" in args and not name.begins_with("card-icons-"):
		return
	if "--enhance-and-equip" in args and name != "enhance-and-equip":
		return
	if "--loadout-shortcuts" in args and not name.begins_with("loadout-shortcut"):
		return
	if "--upgrade-preview" in args and not name.begins_with("upgrade-preview-"):
		return
	if "--return-to-loadout" in args and not name.begins_with("return-to-loadout-"):
		return
	if "--shield-tradeoff" in args and not name.begins_with("shield-path-tradeoff-"):
		return
	if "--combined-projection" in args and not name.begins_with("enhance-and-equip-projection-"):
		return
	if "--trade-supply" in args and not name.begins_with("trade-supply-"):
		return
	if "--trade-bandage" in args and not name.begins_with("trade-bandage-"):
		return
	if "--trade-readiness" in args and not name.begins_with("trade-readiness-"):
		return
	if "--supply-rules" in args and not name.begins_with("supply-rules-"):
		return
	if "--before" in args:
		suffix = "before"
	elif "--after" in args:
		suffix = "after"
	else:
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := "res://docs/screenshots/coastal-expansion/workshop-%s-%d-%s.png" % [name, frame.get_width(), suffix]
	_expect(frame.save_png(path) == OK, "captured " + name)

func _expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
