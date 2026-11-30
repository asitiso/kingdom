extends SceneTree

const Arena = preload("res://scripts/arena.gd")
const Unit = preload("res://scripts/unit.gd")
const STEP := 1.0 / 60.0

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var party: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/party.json"))
	var foes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	var forest := Arena.new()
	forest.configure(party, foes, "forest")
	root.add_child(forest)
	forest.set_process(false)
	var hero := forest.heroes[0]
	hero.walk(hero.at + Vector2(45, -40), 200.0, STEP)
	expect(hero.current_pose().resource_path.contains("_rear"), "walking up-right shows rear art")
	if failures > 0:
		quit(1)
		return
	check_walk(forest)
	for unit in forest.heroes.slice(0, 3):
		check_distinct_walk_cycle(unit)
		check_hit_recovery(unit.info)
	check_hero_attack(forest)
	for index in [1, 2]:
		for facing in [1.0, -1.0]:
			check_ranged_attack(party, foes, index, facing)
	check_enemy_motion(Unit.new(foes.goblin, Vector2.ZERO, false))
	check_enemy_motion(Unit.new(foes.archer, Vector2.ZERO, false))
	check_enemy_motion(Unit.new(foes.golem, Vector2.ZERO, false))
	check_enemy_motion(Unit.new(foes.collector, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.canal_archer, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.bell_keeper, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.fortress_guard, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.fortress_archer, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.chapel_foe, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.astral_guardian, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.war_echo, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.void_herald, Vector2.ZERO, false), false)
	check_enemy_motion(Unit.new(foes.void_core, Vector2.ZERO, false), false)
	check_regional_foes(party, foes)
	check_hero_textures("yuna")
	check_hero_textures("tio")
	forest.queue_free()
	var ruins := Arena.new()
	ruins.configure(party, foes, "boss")
	root.add_child(ruins)
	ruins.set_process(false)
	ruins.simulation_speed = 0.75
	var golem := ruins.foes[0]
	var before := golem.at
	ruins._process(1.0 / 180.0)
	expect(absf(golem.at.distance_to(before) - float(golem.info.speed) * 0.75 / 180.0) < 0.001,
		"the slowest enemy still moves at 180 FPS and reduced battle speed")
	ruins.simulation_speed = 1.0
	check_enemy_attack(ruins)
	check_damage_number_spacing(ruins)
	print("Motion checks: ", failures, " failure(s)")
	quit(1 if failures != 0 else 0)

func check_damage_number_spacing(arena: Arena) -> void:
	arena.effects.clear()
	var hero := arena.heroes[0]
	hero.at = Vector2(500, 414)
	for damage in [4, 14, 2, 3, 6, 8]:
		arena._deal(hero, damage)
	var numbers := arena.effects.filter(func(effect: Dictionary) -> bool: return effect.kind == "number")
	var origins: Dictionary = {}
	for number in numbers:
		origins[number.pos] = true
	expect(numbers.size() == 6 and origins.size() == 6,
		"simultaneous damage numbers leave space between readable labels")

func check_regional_foes(party: Array, foes: Dictionary) -> void:
	for id in ["thorn_hound", "mist_lantern", "astral_scarab"]:
		var enemy := Unit.new(foes[id], Vector2.ZERO, false)
		var poses: Dictionary = {}
		for pose in [Unit.Pose.IDLE, Unit.Pose.STEP_ONE, Unit.Pose.STEP_TWO, Unit.Pose.READY, Unit.Pose.IMPACT, Unit.Pose.RECOVER]:
			var art := enemy.current_pose(pose)
			if art != null and art.get_size() == enemy.current_pose(Unit.Pose.IDLE).get_size():
				poses[art.resource_path] = true
		expect(poses.size() == 6, "%s has six distinct, foot-aligned animation frames" % id)

	var forest := Arena.new()
	forest.configure(party, foes, "forest")
	forest.wave = 2
	forest._spawn_wave()
	var hound := forest.foes[2]
	var hero := forest.heroes[0]
	hound.at = Vector2(660, 405)
	hero.at = Vector2(540, 405)
	hound.attack_wait = 0.0
	var starting_hp := hero.hp
	forest._enemy_turn(hound, STEP)
	expect(forest.impact_source_name(hound).contains("가시 돌진") and hound.warning_at == hero.at
		and hound.at == Vector2(660, 405) and hero.hp == starting_hp, "the hound locks a pounce location before moving or damaging")
	hero.at = Vector2(540, 512)
	forest._enemy_turn(hound, hound.warning)
	expect(hound.at == Vector2(576, 405) and hero.hp == starting_hp, "the pounce lands short of its locked point and misses a hero who moved")
	forest.free()

	var canal := Arena.new()
	canal.configure(party, foes, "canal")
	var lantern := canal.foes[2]
	lantern.at = Vector2(650, 405)
	canal.heroes[0].at = Vector2(440, 405)
	lantern.attack_wait = 0.0
	canal._enemy_turn(lantern, STEP)
	var first_radius := lantern.warning_radius
	lantern.attack_wait = 0.0
	lantern.warning = 0.0
	canal._enemy_turn(lantern, STEP)
	expect(canal.impact_source_name(lantern).contains("등불 파동") and lantern.warning_radius > first_radius
		and lantern.warning_at == canal.heroes[0].at and lantern.warning_total == 1.9,
		"the lantern alternates its normal attack with a slower wider ranged pulse")
	canal.free()

	var platform := Arena.new()
	platform.configure(party, foes, "beacon_platform")
	var scarab := platform.foes[1]
	scarab.at = Vector2(640, 405)
	hero = platform.heroes[0]
	hero.at = Vector2(555, 405)
	scarab.attack_wait = 0.0
	platform._enemy_turn(scarab, STEP)
	expect(platform.impact_source_name(scarab).contains("별껍질 진동") and scarab.warning_at == scarab.at,
		"the scarab opens a shockwave centered on its own shell")
	var before := hero.hp
	platform._enemy_turn(scarab, scarab.warning)
	expect(hero.hp == before - int(scarab.info.damage) and scarab.at == Vector2(640, 405),
		"the shell shockwave hits a nearby hero and the scarab stays at the center")
	platform.free()

func check_hero_textures(id: String) -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % id))
	var unit := Unit.new(spec, Vector2.ZERO, true)
	for pose in [Unit.Pose.IDLE, Unit.Pose.STEP_ONE, Unit.Pose.STEP_TWO, Unit.Pose.READY,
		Unit.Pose.IMPACT, Unit.Pose.RECOVER, Unit.Pose.HIT]:
		expect(unit.front_art[pose] != null and unit.rear_art[pose] != null,
			"%s has both front and rear textures for pose %s" % [id, Unit.Pose.keys()[pose]])

func check_enemy_motion(enemy: Unit, has_second_step := true) -> void:
	var front := enemy.front_art[Unit.Pose.STEP_ONE]
	var rear := enemy.rear_art[Unit.Pose.STEP_TWO if has_second_step else Unit.Pose.STEP_ONE]
	expect(front != null and front.resource_path.ends_with("_walk.png")
		and rear != null and rear.resource_path.contains("_rear_"), "%s has front and rear walking contact sprites" % enemy.info.id)
	enemy.look_toward(Vector2(-30, -40))
	enemy.hurt(1)
	expect(enemy.current_pose().resource_path.ends_with("_rear_hit.png"), "%s uses a dedicated rear recoil pose" % enemy.info.id)

func check_walk(arena: Arena) -> void:
	var angles: Array[Vector2] = [Vector2(72, 38), Vector2(-72, 38), Vector2(72, -38), Vector2(-72, -38)]
	for unit in arena.heroes:
		for index in angles.size():
			unit.walk(unit.at + angles[index], 200.0, STEP)
			var sprite := unit.current_pose().resource_path
			expect(sprite.contains("_rear") == (index >= 2) and unit.sprite_flip() == (1.0 if index % 2 == 0 else -1.0),
				"%s faces %s while walking" % [unit.info.id, angles[index]])
		unit.walk(unit.at + Vector2(0, -60), 200.0, STEP)
		expect(unit.sprite_flip() == -1.0 and unit.current_pose().resource_path.contains("_rear"), "vertical movement keeps the last side")
		var visits: Dictionary = {}
		for frame in 35:
			unit.tick(STEP)
			unit.walk(unit.at + Vector2(60, -20), 210.0, STEP)
			visits[unit.current_pose().resource_path] = true
		var frame_count := 6 if unit.info.id in ["leon", "rian", "edda"] else 4
		expect(visits.size() == frame_count, "%s uses %d distinct rear poses over a gait cycle" % [unit.info.id, frame_count])

func check_distinct_walk_cycle(unit: Unit) -> void:
	for heading in [Vector2(2, 1), Vector2(2, -1)]:
		unit.look_toward(heading)
		unit.walked = false
		var resting := unit.current_pose()
		var frames: Dictionary = {}
		unit.walked = true
		for phase in 6:
			unit.gait = float(phase)
			var frame := unit.current_pose()
			frames[frame.resource_path] = true
		unit.walked = false
		var direction := "rear" if heading.y < 0.0 else "front"
		expect(frames.size() == 6 and not frames.has(resting.resource_path) and unit.current_pose() == resting,
			"%s's %s walk has six distinct steps and uses the idle pose only when stopped" % [unit.info.id, direction])

func check_hero_attack(arena: Arena) -> void:
	var hero := arena.heroes[0]
	var foe := arena.foes[0]
	for index in range(1, arena.heroes.size()):
		arena.heroes[index].hp = 0
	for index in range(1, arena.foes.size()):
		arena.foes[index].hp = 0
	hero.at = Vector2(522, 423)
	foe.at = Vector2(575, 399)
	foe.attack_wait = 30.0
	hero.attack_wait = 0.0
	arena.order(foe.at - Vector2(0, 27))
	var before := foe.hp
	arena.step(STEP)
	expect(foe.hp == before and hero.current_pose().resource_path.ends_with("_rear_ready.png"), "rear windup plays before normal attack damage")
	for frame in 5:
		arena.step(STEP)
	expect(foe.hp == before and hero.current_pose().resource_path.ends_with("_rear_attack_release.png"),
		"Leon's release pose comes before normal attack damage")
	for frame in 2:
		arena.step(STEP)
	var reduced := before - int(hero.info.damage)
	expect(foe.hp == reduced and hero.current_pose().resource_path.ends_with("_rear_attack.png"), "contact applies normal damage once on the matching frame")
	for frame in 5:
		arena.step(STEP)
	expect(foe.hp == reduced and hero.current_pose().resource_path.ends_with("_rear_attack_follow.png"),
		"Leon's follow-through pose keeps the existing contact damage")
	for frame in 5:
		arena.step(STEP)
	expect(foe.hp == reduced and hero.current_pose().resource_path.ends_with("_rear_recover.png"), "recovery is visually distinct and adds no damage")
	for frame in 15:
		arena.step(STEP)
	hero.attack_wait = 0.0
	arena.step(STEP)
	arena.order(Vector2(385, 503))
	for frame in 16:
		arena.step(STEP)
	expect(foe.hp == reduced and hero.at.x < 500.0, "movement cancels queued damage and starts immediately")
	hero.at = Vector2(522, 423)
	hero.attack_wait = 0.0
	arena.order(foe.at - Vector2(0, 27))
	arena.step(STEP)
	var skill_applied := arena.cast(0)
	var skill_hp := reduced - int(hero.info.skills[0].damage)
	expect(skill_applied and foe.hp == skill_hp and hero.windup_target == null, "manual skill lands immediately and replaces an unfinished basic attack")
	for frame in 12:
		arena.step(STEP)
	expect(foe.hp == skill_hp, "the replaced basic attack never deals a second hit")

func check_ranged_attack(party: Array, foes: Dictionary, index: int, facing: float) -> void:
	var arena := Arena.new()
	arena.configure(party, foes, "forest")
	arena.select(index)
	var unit := arena.heroes[index]
	var foe := arena.foes[0]
	for peer in arena.heroes:
		if peer != unit:
			peer.hp = 0
	for other in arena.foes:
		if other != foe:
			other.hp = 0
	unit.at = Vector2(488, 421)
	unit.attack_wait = 0.0
	foe.at = unit.at + Vector2(160, 56.0 * facing)
	foe.frozen = 30.0
	arena.order_attack(foe)
	var before := foe.hp
	var reduced := before - int(unit.info.damage)
	var shown: Array[String] = []
	var damage_frames: Array[String] = []
	var trace_matches := true
	for tick in 23:
		var hp := foe.hp
		arena.step(STEP)
		var pose := unit.current_pose().resource_path.get_file()
		if not shown.has(pose):
			shown.append(pose)
		if foe.hp != hp:
			damage_frames.append(pose)
			trace_matches = trace_matches and arena.effects.any(func(effect: Dictionary) -> bool: return effect.kind == "trace")
	var stem := str(unit.info.id) + ("_rear" if facing < 0.0 else "")
	var expected := [stem + "_ready.png", stem + "_attack_release.png", stem + "_attack.png",
		stem + "_attack_follow.png", stem + "_recover.png"]
	expect(shown == expected and damage_frames == [stem + "_attack.png"] and foe.hp == reduced and trace_matches,
		"%s uses five ranged attack poses with exactly one contact damage and trace" % stem)
	arena.free()

func check_hit_recovery(spec: Dictionary) -> void:
	var unit := Unit.new(spec, Vector2.ZERO, true)
	for heading in [Vector2(2, 1), Vector2(2, -1)]:
		unit.look_toward(heading)
		var stem := str(spec.id) + ("_rear" if heading.y < 0.0 else "")
		var before := unit.hp
		unit.hurt(1)
		var impact_matches := unit.hp == before - 1 and unit.current_pose().resource_path.ends_with(stem + "_hit.png")
		unit.tick(0.15)
		var settle_matches := unit.current_pose().resource_path.ends_with(stem + "_hit_settle.png")
		unit.tick(0.10)
		expect(impact_matches and settle_matches and unit.hp == before - 1 and unit.pose_kind() == Unit.Pose.IDLE,
			"%s recoil settles without extending damage or the hit timer" % stem)

func check_enemy_attack(arena: Arena) -> void:
	var golem := arena.foes[0]
	var hero := arena.heroes[0]
	for index in range(1, arena.heroes.size()):
		arena.heroes[index].hp = 0
	hero.attack_wait = 30.0
	golem.at = Vector2(810, 426)
	hero.at = Vector2(635, 347)
	golem.attack_wait = 0.0
	var before := hero.hp
	arena.step(STEP)
	expect(golem.warning > 0.0 and golem.current_pose().resource_path.ends_with("_rear_ready.png"), "golem raises its fist in the same direction as its warning")
	expect(hero.hp == before, "enemy anticipation does not deal damage")
	golem.warning = STEP * 0.5
	arena.step(STEP)
	expect(hero.hp < before and golem.current_pose().resource_path.ends_with("_rear_attack.png"), "golem impact and area damage happen on the same frame")

func expect(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		printerr("FAIL ", label)
