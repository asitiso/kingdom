extends Control

const Equipment = preload("res://scripts/equipment.gd")
const UI = preload("res://scripts/ui.gd")
const WEARERS := {"leon": "레온", "doran": "도란"}
const GRADES := {"common": "○ 일반", "refined": "◇ 정련", "rare": "◆ 희귀", "relic": "✦ 유물"}
const ICON_DIRECTORY := "res://assets/ui/equipment/"
const DYKE_SWORD_ICON := preload("res://assets/ui/equipment/dyke_sword.png")
const SWORD_PATH_ICONS := {
	"headwind": preload("res://assets/ui/equipment/dyke_sword_headwind.png"),
	"riposte": preload("res://assets/ui/equipment/dyke_sword_riposte.png"),
}
const SHIELD_PATH_ICONS := {
	"shield_focus": ICON_DIRECTORY + "guard_shield_focus.png",
	"shield_spread": ICON_DIRECTORY + "guard_shield_spread.png",
}

signal closed

var _state: Dictionary
var _wearers: Dictionary[String, Dictionary] = {}
var _commit: Callable
var _read_state: Callable
var _load_icon: Callable
var _reward := ""
var _selected := ""
var _wearer := "leon"
var _items: Dictionary[String, Button] = {}
var _wearer_buttons: Dictionary[String, Button] = {}
var _path_buttons: Dictionary[String, Button] = {}
var _focus_order: Array[Button] = []
var _equip: Button
var _enhance: Button
var _enhance_equip: Button
var _swap: Button
var _status: Label
var _resource_balance: Label
var _worn_gear_overview: Button
var _before: Label
var _after: Label
var _before_title: Label
var _after_title: Label
var _before_icon: TextureRect
var _after_icon: TextureRect
var _worn_weapon_details: Button
var _worn_charm_details: Button
var _instruction: Label
var _enhance_plan: Label
var _path_synergy: Label
var _charm_preview: Label
var _trade_button: Button
var _trade_supply: Dictionary
var _trade_supply_hint: Label
var _trade_bandage: Button
var _trade: Control
var _trade_gold: Label
var _trade_status: Label
var _trade_actions: Dictionary[String, Button] = {}
var _trade_balances: Dictionary[String, Label] = {}
var _inventory_scroll: ScrollContainer
var _inventory_list: VBoxContainer
var _departure: Button
var _departure_label := ""
var _departure_charm := ""

func configure(state: Dictionary, party: Array, commit: Callable, read_state: Callable, reward := "", depart := Callable(),
		departure_label := "같은 전투 다시", workshop := Callable(), return_label := "", selection: Dictionary = {},
		load_icon := Callable(), trade_supply: Dictionary = {}) -> void:
	_state = state
	for member: Dictionary in party:
		if WEARERS.has(member.id):
			_wearers[member.id] = member
	_commit = commit
	_read_state = read_state
	_load_icon = load_icon
	_reward = reward
	_trade_supply = trade_supply
	UI.panel(self, Rect2(118, 64, 1044, 592), UI.INK)
	UI.label(self, Rect2(152, 82, 600, 56), "전리품" if not _reward.is_empty() else "우편항 작업대", 40, UI.PAPER, true)
	_resource_balance = UI.label(self, Rect2(814, 90, 310, 42), "", 22, UI.GOLD, true)
	_resource_balance.name = "ResourceBalance"
	_resource_balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _reward.is_empty():
		_worn_gear_overview = UI.button(self, Rect2(476, 86, 152, 51), "장착 장비", _open_worn_gear_overview, false, 22)
		_worn_gear_overview.name = "WornGearOverview"
	if not _trade_supply.is_empty() and _reward.is_empty():
		_trade_button = UI.button(self, Rect2(640, 86, 152, 51), "교역", _open_trade, false, 24)
		_trade_button.name = "Trade"
	var listed: Array = state.owned if _reward.is_empty() else Equipment.REWARDS[_reward].items
	var list_title := "보유 장비"
	if not _reward.is_empty():
		var loot: Dictionary = Equipment.REWARDS[_reward]
		list_title = "금화 +%d" % loot.gold
		if loot.stones > 0:
			list_title += " · 강화석 +%d개" % loot.stones
	UI.label(self, Rect2(156, 142, 292, 32), list_title, 22, UI.GOLD).name = "EquipmentListHeading"
	_sync_inventory(listed)

	for id: String in WEARERS:
		var button := UI.button(self, Rect2(476 + _wearer_buttons.size() * 175, 146, 161, 55),
			WEARERS[id], _select_wearer.bind(id))
		button.name = id
		button.toggle_mode = true
		_wearer_buttons[id] = button
	_enhance_equip = UI.button(self, Rect2(828, 146, 296, 55), "", _enhance_and_equip, false, 21)
	_enhance_equip.name = "EnhanceAndEquip"

	_before = _comparison(Rect2(476, 218, 318, 184))
	_after = _comparison(Rect2(806, 218, 318, 184))
	_before_title = UI.label(self, Rect2(494, 227, 222, 34), "", 21, UI.GOLD, true)
	_after_title = UI.label(self, Rect2(824, 227, 222, 34), "", 21, UI.GOLD, true)
	_before_icon = UI.texture(self, Rect2(722, 225, 60, 60), null, false)
	_before_icon.name = "CurrentGearIcon"
	_after_icon = UI.texture(self, Rect2(1052, 225, 60, 60), null, false)
	_after_icon.name = "SelectedGearIcon"
	if _reward.is_empty():
		_worn_weapon_details = UI.button(self, Rect2(476, 451, 318, 60), "강화·경로 보기", _open_worn_details.bind("weapon"), false, 22)
		_worn_weapon_details.name = "WornWeaponDetails"
		_worn_charm_details = UI.button(self, Rect2(806, 451, 318, 60), "부적 관리", _open_worn_details.bind("charm"), false, 22)
		_worn_charm_details.name = "WornCharmDetails"
	_instruction = UI.label(self, Rect2(480, 406, 644, 29), "", 22, UI.MUTED)
	_instruction.clip_text = true
	_enhance_plan = UI.label(self, Rect2(480, 435, 644, 29), "", 20, UI.MUTED)
	_enhance_plan.clip_text = true
	_path_synergy = UI.label(self, Rect2(480, 526, 644, 24), "", 20, UI.GOLD)
	_path_synergy.name = "PathSynergy"
	_charm_preview = UI.label(self, Rect2(480, 438, 644, 80), "", 22, UI.GOLD)
	_charm_preview.name = "CharmPreview"
	_status = UI.label(self, Rect2(480, 527, 644, 42), "", 22, UI.PAPER, true)
	_status.name = "Status"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip = UI.button(self, Rect2(848, 572, 276, 61), "장착", _equip_selected, true, 24)
	_equip.name = "Equip"
	_enhance = UI.button(self, Rect2(570, 572, 264, 61), "강화", _enhance_selected, false, 22)
	_enhance.name = "Enhance"
	_enhance.add_theme_color_override("font_disabled_color", UI.MUTED)
	_swap = UI.button(self, Rect2(570, 572, 264, 61), "", _swap_charms, false, 22)
	_swap.name = "SwapCharms"
	if workshop.is_valid():
		var open_workshop := UI.button(self, Rect2(570, 572, 264, 61), "작업대로",
			func() -> void: workshop.call({"item": _selected, "wearer": _wearer}), false, 24)
		open_workshop.name = "RewardWorkshop"
	var path_ids := Equipment.SWORD_PATHS.keys()
	if _reward.is_empty() and "guard_shield" in state.owned:
		path_ids.append_array(Equipment.SHIELD_PATHS.keys())
	for id: String in path_ids:
		var sword := Equipment.SWORD_PATHS.has(id)
		var button := UI.button(self, Rect2(476 + 330 * (_path_buttons.size() % 2), 466, 318, 60),
			"", _choose_path.bind(id), false, 22 if sword else 20)
		button.name = id
		button.toggle_mode = true
		button.icon = SWORD_PATH_ICONS[id] if sword else _icon_from_path(SHIELD_PATH_ICONS[id])
		button.add_theme_constant_override("icon_max_width", 34)
		button.add_theme_constant_override("h_separation", 6)
		button.add_theme_color_override("font_disabled_color", UI.PAPER)
		button.add_theme_color_override("icon_disabled_color", Color.WHITE)
		_path_buttons[id] = button
	var back_text := "돌아가기" if _reward.is_empty() else "나중에"
	var back_width := 220
	if depart.is_valid():
		back_text = "우편항으로"
		back_width = 156
	if not return_label.is_empty():
		back_text = return_label
	var back := UI.button(self, Rect2(152, 572, back_width, 61), back_text, closed.emit, false, 24)
	back.name = "Return"
	if depart.is_valid():
		_departure_label = departure_label
		_departure_charm = selection.get("departure_charm", "")
		_departure = UI.button(self, Rect2(320, 572, 236, 61), departure_label, Callable(), false, 24)
		_departure.name = "CoastalDeparture"
		_departure.pressed.connect(depart.bind(_departure))
	for child in get_children():
		if child is Button and child not in _items.values():
			child.gui_input.connect(_handle_cancel)
	_refresh_inventory()
	var selected_wearer: String = selection.get("wearer", _wearer)
	if WEARERS.has(selected_wearer):
		_wearer = selected_wearer
	var selected_item: String = selection.get("item", "")
	if _items.has(selected_item):
		_select(selected_item)
	elif not _reward.is_empty() and listed.size() == 1:
		_select(listed[0])
	else:
		_refresh()
	if _items.is_empty():
		back.grab_focus()
	else:
		var focused_item: Button = _items.get(_selected, _items.values()[0])
		focused_item.grab_focus()

func _sync_inventory(listed: Array) -> void:
	if listed.size() > 6 and _inventory_scroll == null:
		_inventory_scroll = ScrollContainer.new()
		_inventory_scroll.name = "InventoryScroll"
		_inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_inventory_scroll.follow_focus = true
		_inventory_scroll.scroll_deadzone = 12
		add_child(_inventory_scroll)
		UI.place(_inventory_scroll, Rect2(152, 184, 304, 373))
		_inventory_list = VBoxContainer.new()
		_inventory_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_inventory_list.add_theme_constant_override("separation", 5)
		_inventory_scroll.add_child(_inventory_list)
		for button in _items.values():
			button.reparent(_inventory_list, false)
	var parent: Control = self if _inventory_list == null else _inventory_list
	for id: String in listed:
		if _items.has(id):
			continue
		var button := UI.button(parent, Rect2(152, 184 + _items.size() * 63, 304, 58), "", _select.bind(id), false, 21)
		button.name = id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 58
		button.add_theme_constant_override("h_separation", 10)
		for style in [&"normal", &"hover", &"pressed", &"disabled"]:
			var frame := button.get_theme_stylebox(style)
			frame.content_margin_left = 10
			frame.content_margin_right = 10
		button.toggle_mode = true
		button.icon = _item_icon(id)
		button.add_theme_constant_override("icon_max_width", 42)
		button.gui_input.connect(_handle_cancel)
		_items[id] = button

func _open_trade() -> void:
	if is_instance_valid(_trade):
		return
	_trade = Control.new()
	_trade.name = "CoastalTrade"
	get_parent().add_child(_trade)
	UI.place(_trade, Rect2(0, 0, 1280, 720))
	UI.panel(_trade, Rect2(118, 64, 1044, 592), UI.INK)
	UI.label(_trade, Rect2(152, 82, 620, 56), "우편항 교역", 40, UI.PAPER, true)
	var worn: String = _state.equipped[_wearer].charm
	var current := "부적 없음" if worn.is_empty() else Equipment.item_title(_state, worn)
	var wearer := UI.label(_trade, Rect2(510, 90, 320, 42), "%s · %s" % [WEARERS[_wearer], current], 21, UI.MUTED)
	wearer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_trade_gold = UI.label(_trade, Rect2(850, 90, 274, 42), "", 24, UI.GOLD, true)
	_trade_gold.name = "TradeGold"
	_trade_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for index in Equipment.TRADE_ITEMS.size():
		var id: String = Equipment.TRADE_ITEMS[index]
		var left := 152.0 + index * 496
		UI.panel(_trade, Rect2(left, 154, 476, 356), UI.PANEL_RAISED, Color("#928083"))
		UI.texture(_trade, Rect2(left + 14, 168, 90, 90), _item_icon(id), false)
		UI.label(_trade, Rect2(left + 112, 172, 350, 44), Equipment.ITEMS[id].name, 31, UI.PAPER, true)
		UI.label(_trade, Rect2(left + 112, 216, 350, 32), "◆ 희귀 부적 · 레온 / 도란", 21, UI.GOLD)
		var description := UI.label(_trade, Rect2(left + 22, 263, 432, 102), Equipment.trade_effect(id), 23)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size = Vector2(432, 102)
		description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_trade_balances[id] = UI.label(_trade, Rect2(left + 22, 419, 272, 60), "", 22, UI.GOLD)
		var action := UI.button(_trade, Rect2(left + 308, 419, 146, 60), "", _trade_item.bind(id), true, 21)
		action.name = id
		_trade_actions[id] = action
		if id == "dawn_knot":
			_trade_supply_hint = UI.label(_trade, Rect2(left + 22, 359, 280, 56), "", 21, UI.GOLD, true)
			_trade_supply_hint.name = "DawnSupplyHint"
			_trade_bandage = UI.button(_trade, Rect2(left + 308, 362, 146, 50), "붕대 준비", _prepare_bandage, false, 21)
			_trade_bandage.name = "PrepareDawnBandage"
			_trade_bandage.gui_input.connect(_handle_cancel)
	_trade_status = UI.label(_trade, Rect2(154, 519, 970, 40), "", 22, UI.PAPER, true)
	_trade_status.name = "TradeStatus"
	var back := UI.button(_trade, Rect2(152, 572, 220, 61), "장비로 돌아가기", close_active, false, 24)
	back.name = "TradeReturn"
	for button in _trade_actions.values():
		button.gui_input.connect(_handle_cancel)
	back.gui_input.connect(_handle_cancel)
	hide()
	_refresh_trade()
	for action in _trade_actions.values():
		if not action.disabled:
			action.grab_focus()
			return
	back.grab_focus()

func _refresh_trade() -> void:
	_trade_gold.text = "보유 금화 %d" % _state.gold
	var buttons: Array[Button] = []
	for id: String in Equipment.TRADE_ITEMS:
		var action := _trade_actions[id]
		var price: int = Equipment.ITEMS[id].price
		var remaining: int = _state.gold - price
		var owned: bool = id in _state.owned
		action.disabled = not owned and remaining < 0
		action.text = "장비에서 보기" if owned else "%d금화 구매" % price
		if owned:
			var wearer := _equipped_by(id)
			_trade_balances[id].text = "보유 중 · 미장착" if wearer.is_empty() else "%s 장착 중" % WEARERS[wearer]
		else:
			_trade_balances[id].text = "구매 후 %d금화" % remaining if remaining >= 0 else "금화 %d 부족" % -remaining
		if not action.disabled:
			buttons.append(action)
	var has_bandage: bool = _trade_supply.id == "bandage"
	var charm_worn := not _equipped_by("dawn_knot").is_empty()
	var condition := "응급 붕대 필요"
	if has_bandage:
		if charm_worn:
			condition = "착용자 회복 시 연계"
		else:
			condition = "부적 장착 필요" if "dawn_knot" in _state.owned else "구매·장착 필요"
	_trade_supply_hint.text = "현재 %s\n%s" % [_trade_supply.name, condition]
	_trade_supply_hint.add_theme_color_override("font_color", Color("#b5e8d3") if has_bandage and charm_worn else UI.GOLD)
	_trade_actions["dawn_knot"].accessibility_description = "%s · %s · %s" % [
		_trade_balances["dawn_knot"].text, _trade_supply.name, condition]
	_trade_bandage.visible = not has_bandage
	if _trade_bandage.visible:
		buttons.append(_trade_bandage)
	buttons.append(_trade.get_node("TradeReturn"))
	_link_focus(buttons)

func _prepare_bandage() -> void:
	if not is_instance_valid(_trade) or not _trade_bandage.visible:
		return
	var prepared: Dictionary = _trade_supply.prepare_bandage.call()
	if prepared.is_empty():
		_trade_status.text = "붕대를 준비하지 못했습니다. 다시 시도하세요."
		return
	_trade_supply.merge(prepared, true)
	_trade_status.text = "응급 붕대를 출전 보급품으로 준비했습니다."
	_refresh_trade()
	var dawn := _trade_actions["dawn_knot"]
	(dawn if not dawn.disabled else _trade.get_node("TradeReturn")).grab_focus()

func _trade_item(id: String) -> void:
	if not is_instance_valid(_trade):
		return
	var action := _trade_actions[id]
	if action.disabled:
		return
	if id in _state.owned:
		_show_trade_comparison(id)
		return
	if _commit.call(Equipment.purchase.bind(id)) != OK:
		_trade_status.text = "구매를 저장하지 못했습니다. 다시 시도하세요."
		return
	_state = _read_state.call()
	_sync_inventory(_state.owned)
	_refresh_inventory()
	_show_trade_comparison(id)
	_status.text = "%s 구매 완료" % Equipment.ITEMS[id].name

func _show_trade_comparison(id: String) -> void:
	close_active()
	_select(id)
	if _equip.disabled or _state.equipped[_wearer].charm == id:
		_items[id].grab_focus()
	else:
		_equip.grab_focus()
	if _inventory_scroll != null:
		_inventory_scroll.ensure_control_visible.call_deferred(_items[id])

func close_active() -> void:
	if is_instance_valid(_trade):
		_trade.hide()
		get_parent().remove_child(_trade)
		_trade.queue_free()
		_trade = null
		_trade_actions.clear()
		_trade_balances.clear()
		show()
		_refresh()
		_trade_button.grab_focus()
	else:
		closed.emit()

func _comparison(bounds: Rect2) -> Label:
	UI.panel(self, bounds, UI.PANEL_RAISED, Color("#928083"))
	var label := UI.label(self, Rect2(bounds.position + Vector2(18, 45), Vector2(282, 120)), "", 22)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _select(id: String) -> void:
	_selected = id
	_wearer = Equipment.ITEMS[id].get("wearer", _wearer)
	_status.text = ""
	_refresh()

func _select_wearer(id: String) -> void:
	var owner: String = Equipment.ITEMS.get(_selected, {}).get("wearer", id)
	if owner != id:
		_selected = ""
	_wearer = id
	_status.text = ""
	_refresh()

func _open_worn_details(slot: String) -> void:
	var id: String = _state.equipped[_wearer][slot]
	if not _selected.is_empty() or not _items.has(id):
		return
	_select(id)
	_items[id].grab_focus()
	if _inventory_scroll != null:
		_inventory_scroll.ensure_control_visible.call_deferred(_items[id])

func _open_worn_gear_overview() -> void:
	_selected = ""
	_status.text = ""
	_refresh()
	_wearer_buttons[_wearer].grab_focus()

func _refresh_inventory() -> void:
	_resource_balance.text = "금화 %d · 강화석 %d개" % [_state.gold, _state.stones]
	for id: String in _items:
		var button := _items[id]
		var metadata: String = GRADES[Equipment.grade(_state, id)]
		var wearer := _equipped_by(id)
		if not wearer.is_empty():
			metadata += " · %s 장착" % WEARERS[wearer]
		button.text = "%s\n%s" % [Equipment.item_title(_state, id), metadata]
		if id in ["dyke_sword", "guard_shield"]:
			button.icon = _item_icon(id)

func _refresh() -> void:
	if _departure != null and not _departure_charm.is_empty():
		_departure.disabled = _equipped_by(_departure_charm).is_empty()
		_departure.text = "부적 장착 필요" if _departure.disabled else _departure_label
	for id: String in _items:
		_items[id].set_pressed_no_signal(id == _selected)
	var item: Dictionary = Equipment.ITEMS.get(_selected, {})
	var slot: String = item.get("slot", "weapon")
	var loadout: Dictionary = _state.equipped[_wearer]
	var before_id: String = loadout[slot]
	var overview := _selected.is_empty() and _reward.is_empty()
	if _reward.is_empty():
		_worn_gear_overview.visible = not overview
		_worn_gear_overview.accessibility_name = "%s 장착 장비 보기" % WEARERS[_wearer]
		_worn_weapon_details.visible = overview and _state.levels.has(loadout.weapon)
		_worn_charm_details.visible = overview and _items.has(loadout.charm)
	_before_icon.texture = _item_icon(loadout.weapon if overview else before_id)
	_after_icon.texture = _item_icon(loadout.charm if overview else _selected)
	_before_icon.visible = _before_icon.texture != null
	_after_icon.visible = _after_icon.texture != null
	_before_title.add_theme_color_override("font_color", UI.GOLD)
	_after_title.add_theme_color_override("font_color", UI.GOLD)
	for id: String in _wearer_buttons:
		_wearer_buttons[id].set_pressed_no_signal(id == _wearer)
	if overview:
		_before_title.text = "장착 무기"
		_after_title.text = "장착 부적"
		_before.text = _description(loadout.weapon)
		_after.text = _description(loadout.charm)
		_instruction.text = "왼쪽 장비를 누르면 같은 부위와 비교합니다."
	else:
		var slot_name := "무기" if slot == "weapon" else "부적"
		_before_title.text = "현재 " + slot_name
		_after_title.text = "선택 장비"
		_before.text = _description(before_id)
		_after.text = _description(_selected) if not _selected.is_empty() else "왼쪽에서 장비를 선택하세요."
		_instruction.text = WEARERS[_wearer] + " · " + slot_name
		if not _selected.is_empty() and before_id != _selected:
			_show_swap_difference(slot, before_id)
	var transfer_from := ""
	if slot == "charm" and not _selected.is_empty():
		var previous_wearer := _equipped_by(_selected)
		if not previous_wearer.is_empty() and previous_wearer != _wearer:
			transfer_from = previous_wearer
	var worn := not _selected.is_empty() and before_id == _selected
	var can_remove := _reward.is_empty() and worn and slot == "charm"
	_equip.disabled = _selected.is_empty() or (worn and not can_remove)
	_equip.text = "부적 해제" if can_remove else ("장착 중" if worn else "장착")
	_swap.visible = _reward.is_empty() and not transfer_from.is_empty() and not before_id.is_empty()
	if _swap.visible:
		_swap.text = "두 부적 교환\n%s → %s" % [Equipment.item_title(_state, before_id), WEARERS[transfer_from]]
	if not transfer_from.is_empty():
		_equip.text = "%s → %s 장착" % [WEARERS[transfer_from], WEARERS[_wearer]]
		var removed: String = Equipment.ITEMS[_selected].name
		if _selected == "opening_charm":
			removed = _wearers[transfer_from].skills[0].name + " 보정"
		elif _selected == "sluice_seal":
			removed = "공격 중단 보호막"
		_instruction.text = "이전 시 %s · %s 해제 · 부적 칸 비움" % [WEARERS[transfer_from], removed]
	_charm_preview.visible = _selected == "opening_charm"
	if _charm_preview.visible:
		var previews := PackedStringArray(["제방 회피 반격 위력"])
		for id: String in WEARERS:
			var skill: Dictionary = _wearers[id].skills[0]
			var base := int(skill.damage)
			previews.append("%s · %s %d → %d" % [WEARERS[id], skill.name, base, base + Equipment.dyke_dash_bonus(base, false, true)])
		_charm_preview.text = "\n".join(previews)

	var level: int = _state.levels.get(_selected, -1)
	var totals := Equipment.ENHANCE_TOTALS
	var max_level := totals.size() - 1
	_enhance.visible = _reward.is_empty() and level >= 0
	_enhance.disabled = not _enhance.visible or level >= max_level
	_enhance.text = "최대 강화 +%d" % max_level
	var can_enhance_and_equip := false
	var advancement := ""
	if not _enhance.disabled:
		var cost: int = totals[level + 1] - totals[level]
		var remaining: int = _state.stones - cost
		_enhance.disabled = remaining < 0
		var balance := "강화석 %d개 부족" % -remaining if remaining < 0 else "강화 후 %d개 남음" % remaining
		_enhance.text = "+%d 강화 · %d개\n%s" % [level + 1, cost, balance]
		can_enhance_and_equip = not worn and remaining >= 0
		var value := _weapon_value(_selected)
		var projected := {"paths": _state.paths, "levels": {_selected: level + 1}}
		var enhanced_value := _weapon_value(_selected, projected)
		_instruction.text = "%s %d → %d" % [_weapon_stat(), value, enhanced_value]
		if can_enhance_and_equip:
			var current_value := _weapon_value(before_id)
			var stat := "일반 공격" if _wearer == "leon" else "보호막"
			_enhance_equip.text = "+%d 강화 후 장착 · %d개\n%s %d→%d · %d개 남음" % [
				level + 1, cost, stat, current_value, enhanced_value, remaining]
			_enhance_equip.accessibility_name = "%s에게 +%d 강화 후 장착" % [WEARERS[_wearer], level + 1]
			_enhance_equip.accessibility_description = "%s %d에서 %d. 강화석 %d개 사용, %d개 남음." % [
				_weapon_stat(), current_value, enhanced_value, cost, remaining]
		if worn:
			_after_title.text = "강화 후 +%d" % (level + 1)
			_after_title.add_theme_color_override("font_color", Color("#b5e8d3"))
			_after.text = _description(_selected, projected)
		var steps := PackedStringArray()
		for next_level in range(level + 1, max_level + 1):
			steps.append("+%d %d개" % [next_level, totals[next_level] - totals[next_level - 1]])
		advancement = "남은 단계 · %s   |   +%d까지 총 %d개" % [" · ".join(steps), max_level, totals[max_level] - totals[level]]
	_enhance_equip.visible = can_enhance_and_equip
	var show_paths: bool = _reward.is_empty() and "dyke_clear" in _state.reward_ids
	var path_choices := Equipment.path_options(_selected) if show_paths else {}
	var shield_locked: bool = _selected == "guard_shield" and not _state.path_unlocks.has(_selected)
	var remainder: int = _state.gold - Equipment.SHIELD_PATH_PRICE
	if path_choices.has("headwind"):
		_instruction.text += "   |   경로 무료 변경"
	_path_synergy.visible = path_choices.has("headwind") and _state.equipped.leon.charm == "opening_charm"
	if _path_synergy.visible:
		var dash := int(_wearers.leon.skills[0].damage)
		_path_synergy.text = "맞바람 + 틈새 부적 · 빈틈과 회피 반격이 겹치면 푸른 돌진 %d" % (
			dash + Equipment.dyke_dash_bonus(dash, true, true))
	elif path_choices.has("shield_spread"):
		_path_synergy.visible = true
		var balance := "무료 변경"
		if shield_locked:
			balance = "해금 후 %d금화" % remainder if remainder >= 0 else "%d금화 부족" % -remainder
		_path_synergy.text = "%s   |   분산 · 처음 보호막을 높인 방벽에서 발동" % balance
	_status.position.y = 548.0 if _path_synergy.visible else 527.0
	_status.size.y = 24.0 if _path_synergy.visible else 42.0
	_enhance_plan.text = advancement
	_enhance_plan.visible = not advancement.is_empty()
	var applied_path: String = _state.paths.get(_selected, "")
	for id: String in _path_buttons:
		var button := _path_buttons[id]
		button.visible = path_choices.has(id)
		if not button.visible:
			continue
		button.disabled = applied_path == id or (shield_locked and remainder < 0)
		button.set_pressed_no_signal(applied_path == id)
		var title: String = path_choices[id].get("short_name", path_choices[id].name)
		if applied_path == id:
			title += " · 적용 중"
		elif shield_locked:
			title += " · %d금화 해금" % Equipment.SHIELD_PATH_PRICE
		elif _selected == "guard_shield":
			title += " · 무료 변경"
		button.text = "%s\n%s" % [title, _path_effect(id)]
	var active: Array[Button] = []
	for child in get_children():
		if child is Button and child.visible and not child.disabled:
			active.append(child)
		elif child == _inventory_scroll and _inventory_list != null:
			for button in _inventory_list.get_children():
				active.append(button)
	if active == _focus_order:
		return
	_focus_order = active
	_link_focus(active)

func _link_focus(buttons: Array[Button]) -> void:
	for index in buttons.size():
		var button := buttons[index]
		button.focus_next = button.get_path_to(buttons[(index + 1) % buttons.size()])
		button.focus_previous = button.get_path_to(buttons[posmod(index - 1, buttons.size())])

func _handle_cancel(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_active()

func _show_swap_difference(slot: String, before_id: String) -> void:
	var loss := Color("#ffc5bc")
	if slot == "charm":
		if not before_id.is_empty():
			_before_title.text = "교체하면 부적 효과 해제"
			_before_title.add_theme_color_override("font_color", loss)
		return
	var delta := Equipment.weapon_bonus(_state, _selected) - Equipment.weapon_bonus(_state, before_id)
	if delta != 0:
		var stat := "일반 공격" if _wearer == "leon" else "보호막"
		_after_title.text = "교체 시 %s %s%d" % [stat, "+" if delta > 0 else "-", absi(delta)]
		_after_title.add_theme_color_override("font_color", Color("#b5e8d3") if delta > 0 else loss)
	if _state.paths.has(before_id):
		_before_title.text = "교체하면 경로 효과 해제"
		_before_title.add_theme_color_override("font_color", loss)

func _equipped_by(id: String) -> String:
	var slot: String = Equipment.ITEMS[id].slot
	for wearer: String in WEARERS:
		if _state.equipped[wearer][slot] == id:
			return wearer
	return ""

func _item_icon(id: String) -> Texture2D:
	if id.is_empty():
		return null
	if id == "dyke_sword":
		return SWORD_PATH_ICONS.get(_state.paths.get(id, ""), DYKE_SWORD_ICON)
	if id == "guard_shield":
		return _icon_from_path(SHIELD_PATH_ICONS.get(_state.paths.get(id, ""), item_icon_path(id)))
	if _items.has(id):
		return _items[id].icon
	return _icon_from_path(item_icon_path(id))

func _icon_from_path(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return _load_icon.call(path) if _load_icon.is_valid() else load(path) as Texture2D

static func item_icon_path(id: String) -> String:
	return ICON_DIRECTORY + id + ".png"

func _path_effect(id: String) -> String:
	if Equipment.SHIELD_PATHS.has(id):
		var current := _weapon_value("guard_shield")
		var projected := _weapon_value("guard_shield", {"levels": _state.levels, "paths": {"guard_shield": id}})
		if id == "shield_focus":
			return "백금 방벽 보호막 %d" % current if current == projected else "백금 방벽 보호막 %d → %d" % [current, projected]
		var extra: int = Equipment.SHIELD_PATHS.shield_spread.base
		if current != projected:
			return "방벽 %d→%d · 밖 1명 %d까지" % [current, projected, extra]
		return "범위 밖 1명 · 보호막 %d까지" % extra
	if id == "headwind":
		var dash := int(_wearers.leon.skills[0].damage)
		return "제방 빈틈 · 푸른 돌진 %d → %d" % [dash, dash + Equipment.dyke_dash_bonus(dash, true, false)]
	var guard := int(_wearers.leon.skills[2].damage)
	return "푸른 결의 보호막 %d → %d" % [guard, guard + Equipment.SWORD_PATHS.riposte.base]

func _weapon_stat() -> String:
	return "일반 공격 위력" if _wearer == "leon" else "%s 보호막" % _wearers[_wearer].skills[2].name

func _weapon_value(id: String, equipment: Dictionary = {}) -> int:
	var member := _wearers[_wearer]
	var base := int(member.damage) if _wearer == "leon" else int(member.skills[2].damage)
	return base + Equipment.weapon_bonus(_state if equipment.is_empty() else equipment, id)

func _description(id: String, equipment: Dictionary = {}) -> String:
	if id.is_empty():
		return "비어 있음"
	var item: Dictionary = Equipment.ITEMS[id]
	var title := Equipment.item_title(_state if equipment.is_empty() else equipment, id)
	if item.slot == "weapon":
		var path: String = _state.paths.get(id, "")
		var path_line := "" if path.is_empty() or path == "shield_focus" else "\n" + _path_effect(path)
		if path == "shield_spread":
			path_line = "\n첫 방벽으로 보호막이 오르면\n범위 밖 1명도 보호막 %d까지" % Equipment.SHIELD_PATHS.shield_spread.base
		return "%s\n%s %d%s" % [title, _weapon_stat(), _weapon_value(id, equipment), path_line]
	match item.get("effect", ""):
		"dodge_counter":
			var skill: Dictionary = _wearers[_wearer].skills[0]
			return "%s\n돌진을 피한 뒤 %d초 안에\n%s 위력 +%d" % [
				title, int(item.duration), skill.name, Equipment.dyke_dash_bonus(int(skill.damage), false, true)]
		"interrupt_shield":
			return "%s\n공격 중단 시 아군 보호막 +8\n전투당 두 번" % title
		"lighting_shield", "bandage_ally":
			return "%s\n%s" % [title, Equipment.trade_effect(id, true)]
	return title

func _equip_selected() -> void:
	if _equip.disabled:
		return
	var id := "" if _equip.text == "부적 해제" else _selected
	_apply(func(state: Dictionary) -> Dictionary: return Equipment.equip(state, _wearer, id),
		"부적을 해제했습니다." if id.is_empty() else WEARERS[_wearer] + "에게 장착했습니다.")

func _enhance_selected() -> void:
	if not _enhance.disabled:
		_apply(func(state: Dictionary) -> Dictionary: return Equipment.enhance(state, _selected), "강화했습니다.")

func _enhance_and_equip() -> void:
	if _enhance_equip.visible:
		_apply(func(state: Dictionary) -> Dictionary:
			return Equipment.equip(Equipment.enhance(state, _selected), _wearer, _selected),
			"강화한 장비를 %s에게 장착했습니다." % WEARERS[_wearer])

func _swap_charms() -> void:
	if _swap.visible:
		var previous := _equipped_by(_selected)
		_apply(func(state: Dictionary) -> Dictionary: return Equipment.swap_charms(state, _wearer, previous),
			"레온과 도란의 부적을 교환했습니다.")

func _choose_path(id: String) -> void:
	var button := _path_buttons[id]
	if button.disabled or not button.visible:
		return
	var unlocking: bool = _selected == "guard_shield" and not _state.path_unlocks.has(_selected)
	var success := "두 경로를 해금했습니다. 이후 변경은 무료입니다." if unlocking else "업그레이드 경로를 바꿨습니다."
	_apply(Equipment.choose_path.bind(_selected, id), success)

func _apply(operation: Callable, success: String) -> void:
	if _commit.call(operation) == OK:
		_state = _read_state.call()
		_status.text = success
		_refresh_inventory()
		_refresh()
	else:
		_status.text = "저장하지 못했습니다. 같은 버튼을 눌러 다시 시도하세요."
		_refresh()
	if get_viewport().gui_get_focus_owner() == null and _items.has(_selected):
		_items[_selected].grab_focus()
