extends SceneTree

const Arena = preload("res://scripts/arena.gd")
const Gear = preload("res://scripts/equipment.gd")
const AREAS := ["windbreak_dyke", "tide_corridor", "sluice_lookout", "last_ferry"]
var base: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/party.json"))
var enemies: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var shortcut_test := "--dyke-shortcut" in OS.get_cmdline_user_args()
	var areas := ["windbreak_dyke"] if shortcut_test else AREAS
	var policies := ["hold", "respond", "shortcut"] if shortcut_test else ["hold", "respond"]
	var upgraded := {}
	for reward: String in Gear.REWARD_ORDER:
		upgraded = Gear.grant_reward(upgraded, reward)
	upgraded = Gear.choose_path(upgraded, "dyke_sword", "riposte")
	upgraded = Gear.equip(upgraded, "leon", "dyke_sword")
	upgraded = Gear.equip(upgraded, "doran", "guard_shield")
	upgraded = Gear.equip(upgraded, "leon", "sluice_seal")
	for item: String in ["dyke_sword", "guard_shield"]:
		for level in 2:
			upgraded = Gear.enhance(upgraded, item)
	print("loadout,area,policy,supply,result,seconds,survivors,leon_hp,total_hp,uses,gain,gain_target,used_at,lamps_left")
	for loadout: String in ["starter", "upgraded"]:
		var party := base if loadout == "starter" else Gear.battle_party(base, upgraded)
		for area: String in areas:
			for policy: String in policies:
				for supply: String in ["", "bandage", "oil"]:
					_sample(party, loadout, area, policy, supply)
	quit()

func _sample(party: Array, loadout: String, area: String, policy: String, supply: String) -> void:
	var arena := Arena.new()
	arena.configure(party, enemies, area)
	arena.prepare_coastal_supply(supply)
	var gain := 0
	var recipient := "-"
	var spent_at := 0.0
	var uses := 0
	var hint_seen := "-"
	for frame in 4500:
		if arena.resolved:
			break
		var hero := arena.heroes[arena.focus]
		var incoming := arena.incoming_attack(hero)
		var can_respond := policy != "hold" and frame % 18 == 0
		if supply == "bandage" and hint_seen == "-" and hero.hp == hero.max_hp and not arena.coastal_supply_used:
			for ally in arena.heroes:
				if ally.hp > 0 and ally.hp * 2 <= ally.max_hp:
					hint_seen = "%s %d/%d at %.2fs" % [ally.info.id, ally.hp, ally.max_hp, arena.clock]
					break
		if can_respond:
			_respond(arena, incoming, policy == "shortcut")
		if not arena.coastal_supply_used and supply != "" and hero.hp > 0:
			var amount := arena.coastal_supply_gain(hero)
			var due := (supply == "bandage" and amount >= roundi(hero.max_hp * Arena.BANDAGE_HEALTH_FRACTION)) or (
				supply == "oil" and amount >= 10 and incoming != null and incoming.warning <= 0.28
				and arena.incoming_attack(hero) != null)
			if due and arena.use_coastal_supply():
				uses += 1
				gain = amount
				recipient = hero.info.id
				spent_at = arena.clock
		arena.step(1.0 / 60.0)
	var survivors := arena.heroes.filter(func(unit: Arena.Unit) -> bool: return unit.hp > 0).size()
	var hp := 0
	for hero in arena.heroes:
		hp += maxi(0, hero.hp)
	print("%s,%s,%s,%s,%s,%.2f,%d,%d,%d,%d,%d,%s,%.2f,%d" % [
		loadout, area, policy, supply if supply != "" else "none",
		"win" if arena.won else ("loss" if arena.resolved else "timeout"),
		arena.clock, survivors, maxi(0, arena.heroes[0].hp), hp, uses, gain, recipient, spent_at, arena.seal_count()])
	if hint_seen != "-":
		print("hint,%s,%s,%s,%s" % [loadout, area, policy, hint_seen])
	arena.free()

func _respond(arena: Arena, attacker: Arena.Unit, shortcut: bool) -> void:
	var active := arena.heroes[arena.focus]
	var area := Arena.DYKE_FIELD
	if arena.is_tide:
		area = Arena.TIDE_FIELD
	elif arena.is_lookout:
		area = Arena.LOOKOUT_FIELD
	elif arena.is_ferry:
		area = Arena.FERRY_FIELD
	if shortcut and arena.foes[0].warning_lane.has_area():
		if attacker != null:
			arena.evade_dyke_charge()
		return

	if attacker != null:
		if arena.is_ferry and attacker.warning_lane.has_area() and active.skill_ready(0):
			var skill: Dictionary = active.info.skills[0]
			if skill.kind == "dash" and active.at.distance_to(attacker.at) <= float(skill.reach):
				if arena.cast(0, attacker.at):
					return
		var target_y := area.position.y + 12 if active.at.y > area.get_center().y else area.end.y - 12
		arena.move_on_ground(Vector2(active.at.x, target_y))
		return
	if arena.goal_active:
		return
	if arena.seal_count() > 0:
		arena.seek_nearest_seal()
		return
	var priority := [2, 0, 1] if arena.is_lookout else range(arena.foes.size())
	for index in priority:
		var target := arena.foes[index]
		if target.hp > 0:
			arena.order_attack(target)
			if not arena.is_dyke or arena.clock < arena.dyke_exposed_until:
				arena.quick_cast(0)
			break
