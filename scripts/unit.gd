extends RefCounted

enum Pose {
	IDLE, STEP_ONE, STEP_TWO, PASSING, READY, IMPACT, RECOVER, HIT, PASSING_RETURN,
	SETTLE_ONE, SETTLE_TWO, PRE_CONTACT, FOLLOW_THROUGH, HIT_SETTLE
}
enum ArtSet { ALL, WALKING }

const WALK_CYCLE := [Pose.STEP_ONE, Pose.PASSING, Pose.SETTLE_ONE, Pose.STEP_TWO, Pose.PASSING_RETURN, Pose.SETTLE_TWO]
const PREPARE_TIME := 0.11
const CONTACT_TIME := 0.12
const RECOVER_TIME := 0.17
const RELEASE_TIME := CONTACT_TIME + RECOVER_TIME
const PRE_CONTACT_WINDOW := 0.045
const FOLLOW_THROUGH_WINDOW := 0.055
const HIT_SETTLE_WINDOW := 0.10
const HERO_FRONT := ["", "_walk", "_stride", "_pass", "_ready", "_attack", "_recover", "_hit", "_pass_alt",
	"_settle_one", "_settle_two", "_attack_release", "_attack_follow", "_hit_settle"]
const HERO_REAR := ["_rear", "_rear_walk", "_rear_stride", "_rear_pass", "_rear_ready", "_rear_attack",
	"_rear_recover", "_rear_hit", "_rear_pass_alt", "_rear_settle_one", "_rear_settle_two",
	"_rear_attack_release", "_rear_attack_follow", "_rear_hit_settle"]
const FOE_FRONT := ["", "_walk", "_stride", "", "_attack", "_impact", "_recover", "_hit", ""]
const FOE_REAR := ["_rear", "_rear_walk", "_rear_stride", "_rear", "_rear_ready", "_rear_attack", "_rear_recover", "_rear_hit", "_rear"]
const POSE_FALLBACKS := {
	Pose.PASSING_RETURN: Pose.PASSING,
	Pose.SETTLE_ONE: Pose.IDLE,
	Pose.SETTLE_TWO: Pose.IDLE,
	Pose.PRE_CONTACT: Pose.READY,
	Pose.FOLLOW_THROUGH: Pose.IMPACT,
	Pose.HIT_SETTLE: Pose.HIT,
}

var info: Dictionary
var front_art: Array[Texture2D]
var rear_art: Array[Texture2D]
var at: Vector2
var hp: int
var max_hp: int
var ally: bool
var heading := Vector2.RIGHT
var side := 1.0
var facing_away := false
var cooldowns: Array[float] = [0.0, 0.0, 0.0]
var attack_wait := 0.65
var gait := 0.0
var walked := false
var hit_time := 0.0
var swing := 0.0
var windup_target: RefCounted
var frozen := 0.0
var marked := 0.0
var mute_left := 0.0
var shield := 0
var warning := 0.0
var warning_total := 0.0
var warning_radius := 0.0
var warning_power := 0
var warning_at := Vector2.ZERO
var warning_lane := Rect2()
var warning_mutes := false
var death := 0.0
var attacks := 0
var interrupt_shields_used := 0
var waterway_marker_checked := false
var shield_spread_checked := false
var tint: Color

func _init(spec: Dictionary, pos: Vector2, friendly: bool, art := ArtSet.ALL, pose_source: RefCounted = null) -> void:
	info = spec
	at = pos
	ally = friendly
	side = 1.0 if ally else -1.0
	heading = Vector2(side, 0.0)
	max_hp = int(info.hp)
	hp = max_hp
	front_art = pose_source.front_art if pose_source != null else _load_poses(info.id, HERO_FRONT if ally else FOE_FRONT, art)
	rear_art = pose_source.rear_art if pose_source != null else _load_poses(info.id, HERO_REAR if ally else FOE_REAR, art)
	tint = Color.html(info.tint)

static func _load_poses(id: String, suffixes: Array, art: ArtSet) -> Array[Texture2D]:
	var poses: Array[Texture2D] = []
	poses.resize(Pose.size())
	var loaded: Dictionary[String, Texture2D] = {}
	for slot in suffixes.size():
		if not _uses_pose(slot, art):
			continue
		var suffix: String = suffixes[slot]
		if not loaded.has(suffix):
			loaded[suffix] = _sprite(id + suffix)
		poses[slot] = loaded[suffix]
	for pose: Pose in POSE_FALLBACKS:
		if poses[pose] == null:
			poses[pose] = poses[POSE_FALLBACKS[pose]]
	poses.make_read_only()
	return poses

static func _sprite(id: String) -> Texture2D:
	var path := _sprite_path(id)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

static func _uses_pose(slot: int, art: ArtSet) -> bool:
	return art == ArtSet.ALL or slot == Pose.IDLE or slot in WALK_CYCLE

static func sprite_paths(id: String, friendly: bool, art := ArtSet.ALL) -> PackedStringArray:
	var paths := PackedStringArray()
	for suffixes in [HERO_FRONT, HERO_REAR] if friendly else [FOE_FRONT, FOE_REAR]:
		for slot in suffixes.size():
			if not _uses_pose(slot, art):
				continue
			var path := _sprite_path(id + str(suffixes[slot]))
			if path not in paths:
				paths.append(path)
	return paths

static func _sprite_path(id: String) -> String:
	return "res://assets/sprites/%s.png" % id

func look_toward(direction: Vector2) -> void:
	if direction.length_squared() <= 0.001:
		return
	heading = direction.normalized()
	# Small lateral and vertical corrections should not flip the sprite during a stride.
	if absf(heading.x) >= 0.18:
		side = signf(heading.x)
	if absf(heading.y) >= 0.23:
		facing_away = heading.y < 0.0

func sprite_flip() -> float:
	return side if ally else -side

func queue_attack(target: RefCounted, direction: Vector2) -> void:
	look_toward(direction)
	windup_target = target
	swing = PREPARE_TIME + RELEASE_TIME

func show_impact(direction: Vector2) -> void:
	look_toward(direction)
	windup_target = null
	swing = RELEASE_TIME

func cancel_attack() -> void:
	windup_target = null
	swing = 0.0

func pose_kind() -> Pose:
	if windup_target != null or warning > 0.0:
		return Pose.READY
	if swing > RECOVER_TIME:
		return Pose.IMPACT
	if hit_time > 0.0:
		return Pose.HIT
	if swing > 0.0:
		return Pose.RECOVER
	if walked:
		return WALK_CYCLE[int(gait) % WALK_CYCLE.size()]
	return Pose.IDLE

func current_pose(kind := -1) -> Texture2D:
	var slot := pose_kind() if kind < 0 else kind
	var angle := rear_art if facing_away and rear_art[Pose.IDLE] != null else front_art
	var selected := angle[slot]
	# Select the transition sprite inside the current attack or recoil phase.
	match slot:
		Pose.READY:
			if windup_target != null and swing <= RELEASE_TIME + PRE_CONTACT_WINDOW:
				selected = angle[Pose.PRE_CONTACT]
		Pose.IMPACT:
			if swing > RECOVER_TIME and swing <= RECOVER_TIME + FOLLOW_THROUGH_WINDOW:
				selected = angle[Pose.FOLLOW_THROUGH]
		Pose.HIT:
			if hit_time > 0.0 and hit_time <= HIT_SETTLE_WINDOW:
				selected = angle[Pose.HIT_SETTLE]
	if selected == null and slot == Pose.IMPACT:
		selected = angle[Pose.READY]
	if selected == null and slot == Pose.HIT:
		selected = angle[Pose.RECOVER]
	return selected if selected != null else angle[Pose.IDLE]

func tick(dt: float) -> void:
	walked = false
	if hp <= 0:
		death += dt
		return
	attack_wait = maxf(0.0, attack_wait - dt)
	hit_time = maxf(0.0, hit_time - dt)
	swing = maxf(0.0, swing - dt)
	frozen = maxf(0.0, frozen - dt)
	marked = maxf(0.0, marked - dt)
	mute_left = maxf(0.0, mute_left - dt)
	for index in cooldowns.size():
		cooldowns[index] = maxf(0.0, cooldowns[index] - dt)

func skill_ready(slot: int) -> bool:
	return hp > 0 and mute_left <= 0.0 and cooldowns[slot] <= 0.0

func walk(goal: Vector2, speed: float, dt: float) -> void:
	var direction := goal - at
	if direction.length_squared() <= 0.09:
		return
	var step := at.move_toward(goal, speed * dt)
	if step == at:
		return
	var moved := at.distance_to(step)
	look_toward(direction)
	cancel_attack()
	at = step
	var stride := 18.0 if info.id in ["doran", "golem"] else 13.0
	gait = fposmod(gait + moved / stride, WALK_CYCLE.size())
	walked = true

func hurt(amount: int) -> int:
	var blocked := mini(amount, shield)
	shield -= blocked
	var actual := mini(hp, amount - blocked)
	hp -= actual
	if actual > 0:
		hit_time = 0.24
	if hp <= 0:
		cancel_attack()
		warning = 0.0
	return actual

func revive(point: Vector2, health: int) -> void:
	at = point
	hp = clampi(health, 1, max_hp)
	death = 0.0
	hit_time = 0.0
	walked = false
	frozen = 0.0
	mute_left = 0.0
	marked = 0.0
	shield = 0
	warning = 0.0
	warning_lane = Rect2()
	attack_wait = 0.55
	cancel_attack()
