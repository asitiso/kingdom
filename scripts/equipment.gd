extends RefCounted

const ITEMS := {
	"courier_sword": {"name": "배달 검", "grade": "common", "slot": "weapon", "wearer": "leon"},
	"royal_shield": {"name": "근위 방패", "grade": "common", "slot": "weapon", "wearer": "doran"},
	"dyke_sword": {"name": "제방검", "grade": "refined", "slot": "weapon", "wearer": "leon",
		"effect": "basic_damage", "base": 2, "per_level": 1},
	"guard_shield": {"name": "수호 방패", "grade": "refined", "slot": "weapon", "wearer": "doran",
		"effect": "platinum_barrier", "base": 4, "per_level": 2},
	"opening_charm": {"name": "틈새 부적", "grade": "rare", "slot": "charm", "effect": "dodge_counter",
		"base": 3, "duration": 4.0},
	"sluice_seal": {"name": "수문 인장", "grade": "relic", "slot": "charm", "effect": "interrupt_shield",
		"base": 8, "uses": 2},
	"waterway_marker": {"name": "물길 표식", "grade": "rare", "slot": "charm",
		"effect": "lighting_shield", "base": 12, "price": 60},
	"dawn_knot": {"name": "새벽 매듭", "grade": "rare", "slot": "charm",
		"effect": "bandage_ally", "fraction": 0.08, "reach": 140.0, "price": 60},
}
const TRADE_ITEMS := ["waterway_marker", "dawn_knot"]
const SWORD_PATHS := {
	"headwind": {"name": "맞바람 제방검", "effect": "exposed_dash", "base": 4},
	"riposte": {"name": "되받이 제방검", "effect": "blue_resolve_shield", "base": 8},
}
const SHIELD_PATH_PRICE := 70
const SHIELD_PATHS := {
	"shield_focus": {"name": "집중 수호 방패", "short_name": "집중", "base": 4},
	"shield_spread": {"name": "분산 수호 방패", "short_name": "분산", "base": 6},
}
const STARTING_WEAPONS := {"leon": "courier_sword", "doran": "royal_shield"}
const ENHANCE_TOTALS := [0, 1, 3, 6]
const REWARD_ORDER := ["coastal_arrival", "dyke_clear", "tide_corridor_clear", "sluice_lookout_clear", "last_ferry_clear"]
const REWARDS := {
	"coastal_arrival": {"gold": 20, "stones": 2, "items": ["courier_sword", "royal_shield", "dyke_sword"]},
	"dyke_clear": {"gold": 30, "stones": 2, "items": ["guard_shield", "opening_charm"]},
	"tide_corridor_clear": {"gold": 30, "stones": 2, "items": []},
	"sluice_lookout_clear": {"gold": 30, "stones": 2, "items": []},
	"last_ferry_clear": {"gold": 40, "stones": 0, "items": ["sluice_seal"]},
}
const CONTRACTS := {
	"windbreak_dyke": {"reward": "dyke_clear", "gold": 25, "hint": "틈새 부적 반격",
		"condition": "틈새 부적 장착 · 돌진을 피한 뒤 반격"},
	"last_ferry": {"reward": "last_ferry_clear", "gold": 25, "hint": "밀물 파동 중단",
		"condition": "기술로 수호기의 밀물 파동 중단"},
}

static func normalize(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var claimed: Variant = raw.get("reward_ids", [])
	if not claimed is Array and not claimed is PackedStringArray:
		return {}
	var reward_ids: Array[String] = []
	var owned: Array[String] = []
	var available := 0
	var gold := 0
	for reward_id: String in REWARD_ORDER:
		if reward_id not in claimed:
			break
		var reward: Dictionary = REWARDS[reward_id]
		reward_ids.append(reward_id)
		owned.append_array(reward.items)
		available += int(reward.stones)
		gold += int(reward.gold)
	if reward_ids.is_empty():
		return {}

	var contracts: Array[String] = []
	var completed: Variant = raw.get("contracts", [])
	if completed is Array or completed is PackedStringArray:
		for area: String in CONTRACTS:
			if area in completed and CONTRACTS[area].reward in reward_ids:
				contracts.append(area)
				gold += int(CONTRACTS[area].gold)

	var previous_purchases := _dictionary(raw.get("purchases"))
	var purchases := {}
	for item_id: String in TRADE_ITEMS:
		var paid: Variant = previous_purchases.get(item_id)
		if paid is int and paid > 0 and paid <= gold:
			purchases[item_id] = paid
			gold -= paid
			owned.append(item_id)

	var previous_levels := _dictionary(raw.get("levels"))
	var levels := {}
	for item_id in owned:
		if not ITEMS[item_id].has("per_level"):
			continue
		var stored: Variant = previous_levels.get(item_id)
		var level := clampi(stored, 0, ENHANCE_TOTALS.size() - 1) if stored is int else 0
		while ENHANCE_TOTALS[level] > available:
			level -= 1
		levels[item_id] = level
		available -= ENHANCE_TOTALS[level]

	var stored_stones: Variant = raw.get("stones")
	var stones := clampi(stored_stones, 0, available) if stored_stones is int else available
	var stored_path: Variant = _dictionary(raw.get("paths")).get("dyke_sword")
	var paths := {}
	if "dyke_clear" in reward_ids and stored_path is String and SWORD_PATHS.has(stored_path):
		paths["dyke_sword"] = stored_path
	var shield_payment: Variant = _dictionary(raw.get("path_unlocks")).get("guard_shield")
	var unlocks := {}
	if "guard_shield" in owned and shield_payment is int and shield_payment > 0 and shield_payment <= gold:
		gold -= shield_payment
		unlocks["guard_shield"] = shield_payment
		var shield_path: Variant = _dictionary(raw.get("paths")).get("guard_shield")
		if shield_path is String and SHIELD_PATHS.has(shield_path):
			paths["guard_shield"] = shield_path
	return {"reward_ids": reward_ids, "owned": owned, "equipped": _equipped(raw.get("equipped"), owned),
		"levels": levels, "paths": paths, "stones": stones, "gold": gold, "purchases": purchases,
		"contracts": contracts, "path_unlocks": unlocks}

static func contract_available(state: Dictionary, area: String) -> bool:
	return CONTRACTS.has(area) and CONTRACTS[area].reward in state.get("reward_ids", []) \
		and area not in state.get("contracts", [])

static func complete_contract(current: Dictionary, area: String) -> Dictionary:
	var next := normalize(current)
	if not contract_available(next, area):
		return {}
	next.contracts.append(area)
	return normalize(next)

static func purchase(current: Dictionary, item_id: String) -> Dictionary:
	var next := normalize(current)
	if next.is_empty() or item_id not in TRADE_ITEMS or item_id in next.owned:
		return {}
	var price: int = ITEMS[item_id].price
	if next.gold < price:
		return {}
	next.purchases[item_id] = price
	return normalize(next)

static func trade_effect(item_id: String, compact := false) -> String:
	var item: Dictionary = ITEMS[item_id]
	if item_id == "waterway_marker":
		if compact:
			return "첫 점등 시 자기 보호막 %d까지\n회랑·나루 · 전투당 1회" % item.base
		return "첫 표지등을 켜면 자신의 보호막을\n%d까지 채웁니다.\n밀물 회랑·마지막 나루 · 전투당 1회" % item.base
	if compact:
		return "붕대로 회복 시 근처 동료 1명\n최대 체력의 %d%% 회복\n효과 거리 %d" % [roundi(item.fraction * 100), int(item.reach)]
	return "자신에게 응급 붕대를 쓰면 가까운 부상\n동료 한 명도 최대 체력의 %d%%를 회복합니다.\n거리 %d · 전투당 1회" % [
		roundi(item.fraction * 100), int(item.reach)]

static func grant_reward(current: Dictionary, reward_id: String) -> Dictionary:
	var next := normalize(current)
	if next.is_empty():
		next = {"reward_ids": [], "stones": 0}
	var index: int = next.reward_ids.size()
	if index >= REWARD_ORDER.size() or REWARD_ORDER[index] != reward_id:
		return {}
	next.reward_ids.append(reward_id)
	next.stones += int(REWARDS[reward_id].stones)
	return normalize(next)

static func enhance(current: Dictionary, item_id: String) -> Dictionary:
	var next := normalize(current)
	var levels := _dictionary(next.get("levels"))
	var level: int = levels.get(item_id, ENHANCE_TOTALS.size() - 1)
	if level >= ENHANCE_TOTALS.size() - 1:
		return {}
	var cost: int = ENHANCE_TOTALS[level + 1] - ENHANCE_TOTALS[level]
	if next.stones < cost:
		return {}
	levels[item_id] = level + 1
	next.stones -= cost
	return next

static func choose_path(current: Dictionary, item_id: String, path: String) -> Dictionary:
	var next := normalize(current)
	if "dyke_clear" not in next.get("reward_ids", []) or not path_options(item_id).has(path):
		return {}
	if next.paths.get(item_id) == path:
		return {}
	if item_id == "guard_shield" and not next.path_unlocks.has(item_id):
		if next.gold < SHIELD_PATH_PRICE:
			return {}
		next.path_unlocks[item_id] = SHIELD_PATH_PRICE
	next.paths[item_id] = path
	return normalize(next)

static func path_options(item_id: String) -> Dictionary:
	match item_id:
		"dyke_sword":
			return SWORD_PATHS
		"guard_shield":
			return SHIELD_PATHS
	return {}

static func equip(current: Dictionary, wearer: String, item_id: String) -> Dictionary:
	var next := normalize(current)
	if next.is_empty() or not STARTING_WEAPONS.has(wearer):
		return {}
	var slot := "charm"
	if not item_id.is_empty():
		if item_id not in next.owned:
			return {}
		var item: Dictionary = ITEMS[item_id]
		if item.get("wearer", wearer) != wearer:
			return {}
		slot = item.slot
	if next.equipped[wearer][slot] == item_id:
		return {}
	if slot == "charm" and not item_id.is_empty():
		for member: String in next.equipped:
			if next.equipped[member].charm == item_id:
				next.equipped[member].charm = ""
	next.equipped[wearer][slot] = item_id
	return next

static func swap_charms(current: Dictionary, first: String, second: String) -> Dictionary:
	var next := normalize(current)
	if next.is_empty() or first == second or not next.equipped.has(first) or not next.equipped.has(second):
		return {}
	var first_charm: String = next.equipped[first].charm
	var second_charm: String = next.equipped[second].charm
	if first_charm.is_empty() or second_charm.is_empty():
		return {}
	next.equipped[first].charm = second_charm
	next.equipped[second].charm = first_charm
	return next

static func grade(current: Dictionary, item_id: String) -> String:
	if path_options(item_id).has(_dictionary(current.get("paths")).get(item_id)):
		return "rare"
	return ITEMS.get(item_id, {}).get("grade", "")

static func item_title(current: Dictionary, item_id: String) -> String:
	var path: String = current.paths.get(item_id, "")
	var title: String = path_options(item_id).get(path, ITEMS[item_id]).name
	var level: int = current.levels.get(item_id, 0)
	return "%s +%d" % [title, level] if level > 0 else title

static func weapon_bonus(current: Dictionary, item_id: String) -> int:
	var item: Dictionary = ITEMS.get(item_id, {})
	if item.get("slot") != "weapon":
		return 0
	var level: int = current.get("levels", {}).get(item_id, 0)
	var bonus := int(item.get("base", 0)) + level * int(item.get("per_level", 0))
	if item_id == "guard_shield" and current.get("paths", {}).get(item_id) == "shield_focus":
		bonus += int(SHIELD_PATHS.shield_focus.base)
	return bonus

static func dyke_charm_bonus(base: int) -> int:
	return mini(int(ITEMS.opening_charm.base), floori(base * 0.12))

static func dyke_dash_bonus(base: int, headwind: bool, charm: bool) -> int:
	var bonus := int(SWORD_PATHS.headwind.base) if headwind else 0
	if charm:
		bonus += dyke_charm_bonus(base)
	return mini(bonus, floori(base * 0.20))

static func battle_party(party: Array, current: Dictionary) -> Array:
	var result := party.duplicate(true)
	for hero: Dictionary in result:
		var gear: Dictionary = current.get("equipped", {}).get(hero.id, {})
		var weapon: String = gear.get("weapon", "")
		var path: String = current.get("paths", {}).get(weapon, "")
		var shield_bonus := 0
		var shield_source := ""
		match weapon:
			"dyke_sword":
				hero.damage += weapon_bonus(current, weapon)
				hero["dyke_headwind"] = path == "headwind"
				if path == "riposte":
					shield_bonus = SWORD_PATHS[path].base
					shield_source = SWORD_PATHS[path].name
			"guard_shield":
				shield_bonus = weapon_bonus(current, weapon)
				shield_source = ITEMS[weapon].name
				if path == "shield_focus":
					hero.skills[2]["shield_focus_bonus"] = SHIELD_PATHS.shield_focus.base
				elif path == "shield_spread":
					hero.skills[2]["shield_spread_amount"] = SHIELD_PATHS.shield_spread.base
		if shield_bonus > 0:
			var guard: Dictionary = hero.skills[2]
			guard.damage += shield_bonus
			guard["equipment_shield_bonus"] = shield_bonus
			guard["equipment_shield_source"] = shield_source
		hero["dyke_counter_charm"] = gear.get("charm", "") == "opening_charm"
		hero["sluice_relic_equipped"] = gear.get("charm", "") == "sluice_seal"
		hero["coastal_trade_charm"] = gear.get("charm", "")
	return result

static func _equipped(raw: Variant, owned: Array[String]) -> Dictionary:
	var result := {}
	var worn_charms: Array[String] = []
	var stored := _dictionary(raw)
	for wearer: String in STARTING_WEAPONS:
		var slots := _dictionary(stored.get(wearer))
		var weapon: Variant = slots.get("weapon")
		var charm: Variant = slots.get("charm")
		if not weapon is String or weapon not in owned or ITEMS[weapon].get("wearer") != wearer:
			weapon = STARTING_WEAPONS[wearer]
		if not charm is String or charm not in owned or ITEMS[charm].slot != "charm" or charm in worn_charms:
			charm = ""
		if not charm.is_empty():
			worn_charms.append(charm)
		result[wearer] = {"weapon": weapon, "charm": charm}
	return result

static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
