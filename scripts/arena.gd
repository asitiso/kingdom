extends Node2D

signal ended(won: bool)
signal cue(message: String)
signal cast_feedback(error: String)
signal sound(kind: String)
signal aim_changed()
signal focus_changed()
signal coastal_contract_reached()

enum FieldOrder { IGNORED, MOVE, ATTACK, INTERACTION }
enum LampRoute { UNCHECKED, NO_LAMPS, NEAREST, ALTERNATE, BLOCKED }

const Unit = preload("res://scripts/unit.gd")
const UI = preload("res://scripts/ui.gd")
const BellAttack = preload("res://scripts/bell_attack.gd")
const EscortWagon = preload("res://scripts/escort_wagon.gd")
const THIRD = preload("res://scripts/third_prologue.gd")
const FROST_FOOTING = preload("res://assets/effects/frost_footing.png")
const GOLEM_ARMOR_SHARDS: Array[Texture2D] = [
	preload("res://assets/effects/golem_shard_1.png"),
	preload("res://assets/effects/golem_shard_2.png"),
	preload("res://assets/effects/golem_shard_3.png"),
	preload("res://assets/effects/golem_shard_4.png")
]
const BELL_ATTACK_NAME := "망각의 종"
const FIELD := Rect2(166, 280, 948, 270)
const WEST_BUOY_GUARD_FIELD := Rect2(166, 310, 948, 240)
const GLASS_BRIDGE_FIELD := Rect2(315, 363, 733, 159)
const CONTROL_POST_FIELD := Rect2(295, 378, 755, 163)
const THIRD_BELL_FIELD := Rect2(205, 365, 873, 182)
const DAWN_REPLY_FIELD := Rect2(180, 349, 930, 201)
const HAEON_DEFENSE_FIELD := Rect2(180, 365, 930, 185)
const NAME_VAULT_FIELD := Rect2(174, 348, 934, 202)
const SEQUEL_LAMP := Vector2(675, 376)
const SEQUEL_LAMP_STRENGTH := 3
const SEQUEL_UPPER_GATE := Rect2(760, 280, 50, 130)
const SEQUEL_LOWER_GATE := Rect2(760, 410, 50, 140)
const SEQUEL_GATE_TIME := 4.5
const SEQUEL_GATE_PADDING := 8.0
const SEQUEL_LAMP_ART := preload("res://assets/sprites/tide_lamp.png")
const SEQUEL_MAP := preload("res://scripts/sequel_prologue.gd")
const SEQUEL_TIDE_START := [Vector2(565, 350), Vector2(475, 365), Vector2(420, 438), Vector2(535, 454)]
const SEQUEL_SEAL_START := [Vector2(487, 476), Vector2(400, 453), Vector2(349, 509), Vector2(520, 522)]
const Equipment = preload("res://scripts/equipment.gd")
const COASTAL_SUPPLIES := {"bandage": "응급 붕대", "oil": "장막 기름"}
const DEFAULT_COASTAL_SUPPLY := "bandage"
const BANDAGE_HEALTH_FRACTION := 0.18
const OIL_SHIELD := 20
const DYKE_FIELD := Rect2(166, 320, 948, 230)
const BLACKSTONE_DYKE_FIELD := Rect2(166, 384, 948, 166)
const TIDE_FIELD := Rect2(196, 328, 864, 222)
const UPSTREAM_GATE_FIELD := Rect2(196, 350, 864, 200)
const MIST_ARCHIVE_FIELD := Rect2(196, 338, 864, 212)
const TIDE_LAMPS := [Vector2(546, 384), Vector2(773, 500)]
const SODAM_SUPPLY_LAMPS := [Vector2(524, 350), Vector2(760, 457)]
const TIDE_REINFORCEMENT_ID := "sluice_guard"
const LOOKOUT_FIELD := Rect2(205, 350, 770, 165)
const FERRY_FIELD := Rect2(205, 330, 855, 186)
const FERRY_LAMPS := [Vector2(555, 375), Vector2(758, 500)]
const FERRY_SURGE_WIDTH := 102.0
const FERRY_REINFORCEMENT_ID := "tide_watcher"
const LOOKOUT_RECOVERY := 1.35
const LOOKOUT_COVER_DEPTH := 38.0
const LOOKOUT_COVER_WIDTH := 90.0
const LOOKOUT_FLANK_OFFSET := Vector2(64.0, 62.0)
const DYKE_START := [Vector2(448, 430), Vector2(305, 350), Vector2(310, 488), Vector2(405, 513)]
const DYKE_ART := ["_attack", "_launch", "_impact", "_recover", "_settle"]
const DYKE_DASH_TIME := 0.23
const DYKE_TRACK_WIDTH := 66.0
const DYKE_ESCAPE_MARGIN := 16.0
const DYKE_EXPOSED_TIME := 1.8
const DYKE_BRACE_DAMAGE_SCALE := 0.25
const CANAL_FIELD := Rect2(206, 296, 880, 247)
const TOWER_FIELD := Rect2(185, 302, 909, 243)
const WEST_WARNING_FIELD := Rect2(185, 378, 909, 167)
const DRYWELL_FIELD := Rect2(185, 365, 909, 182)
const DRYWELL_NEAR_LIGHTS := [Vector2(354, 510), Vector2(927, 510)]
const DRYWELL_FAR_LIGHTS := [Vector2(354, 401), Vector2(927, 401)]
const BRIDGE_FIELD := Rect2(175, 302, 923, 248)
const YEONHUI_ESCORT_FIELD := Rect2(175, 353, 923, 197)
const STONESHADE_FIELD := Rect2(175, 376, 970, 174)
const NAVE_FIELD := Rect2(172, 318, 936, 232)
const PLATFORM_FIELD := Rect2(176, 307, 926, 242)
const WAR_FIELD := Rect2(176, 353, 928, 196)
const OLD_DRAIN_FIELD := Rect2(176, 410, 928, 139)
const CROSSING_FIELD := Rect2(167, 347, 944, 203)
const FINAL_FIELD := Rect2(170, 337, 940, 215)
const MAX_FRAME_SECONDS := 0.25
const MAX_STEP_SECONDS := 0.05
const ALLY_VIEW_GAP := 47.0
const ALLY_VIEW_AXES := Vector2(1.0, 0.8)
const FINAL_COMBO_POWER := 300
const COMBO_REUSE_SECONDS := 9.0
const SUPPORT_HEALTH_FRACTION := 0.40
const SUPPORT_SHIELD := 26
const WAR_SWEEP_TIME := 3.4
const WAR_EXPOSED_TIME := 3.3
const WAR_EXPOSED_DAMAGE_SCALE := 1.35
const OLD_DRAIN_ARMOR_DAMAGE_SCALE := 0.65
const HYMN_SECONDS := 5.0
const HYMN_ENTRY_INSET := 12.0
const FREEZE_SECONDS := 4.4
const FIRST_GOLEM_WARNING_SECONDS := 2.3
const GOLEM_FLANK_ESCAPE_SECONDS := 0.65
const FROST_COMBO_REACH := 340.0
const BELL_REFUGE_BUFFER := 0.28
const GOLEM_ARMOR_BREAK_SECONDS := 0.76
const MARK_SECONDS := 7.0
const HYMN_COLOR := Color("#d1f0af")
const INVALID_AIM_COLOR := Color("#ffb09e")
const URGENT_WARNING_EDGE := Color("#ffded3")
const INTERRUPT_AIM_COLOR := Color("#a9f5ec")
const INTERRUPT_BADGE_SECONDS := 1.35
const INTERRUPT_BADGE_SIZE := Vector2(110.0, 28.0)
const SUPPORT_SKILLS := ["heal", "guard", "hymn"]
const INTERRUPT_SKILLS := ["freeze", "disrupt"]
const OATH_DISTANCE := 175.0
const OATH_SECONDS := 6.0
const COMBOS := {
	"frost": {"title":"서리 분쇄", "hint":"빙결 필요", "actors":["leon", "edda"], "pair":"레온 × 에다", "color":Color("#c7eaff"),
		"condition":"에다로 적을 얼린 뒤 그 적을 레온 가까이에 두세요.",
		"effect":"레온이 얼어붙은 적에게 돌진하고 주변의 적도 함께 공격합니다."},
	"pierce": {"title":"약점 관통", "hint":"약점 표식 필요", "actors":["leon", "rian"], "pair":"레온 × 리안", "color":Color("#e0f0a1"),
		"condition":"리안이 표식을 건 적이 레온과 리안 모두에게 가까워야 합니다.",
		"effect":"표식이 붙은 적을 강하게 공격하며 표식을 소모합니다."},
	"canticle": {"title":"기억의 찬가", "hint":"에다 · 노래 범위", "actors":["edda", "yuna"], "pair":"에다 × 유나", "color":HYMN_COLOR,
		"condition":"유나가 기억의 노래를 펼치면 에다를 녹색 원 안으로 이동시키세요.",
		"effect":"원 안의 동료를 회복시키고 침묵을 풀며 보호막을 겁니다."},
	"oath": {"title":"왕국의 맹세", "hint":"근위의 맹세 필요", "actors":["doran", "cain"], "pair":"도란 × 카인", "color":Color("#ffe0a0"),
		"condition":"카인의 근위의 맹세를 쓴 뒤 %.1f초 안에 두 기사를 가까이 두세요.",
		"effect":"두 기사 주변의 동료에게 보호막을 겁니다. 더 큰 보호막은 유지됩니다."},
	"shadow": {"title":"그림자 나침반", "hint":"표식 · 공격 예고", "actors":["sera", "tio"], "pair":"세라 × 티오", "color":Color("#edb8ff"),
		"condition":"세라로 표식을 걸고, 그 적이 두 동료 가까이에서 공격을 준비할 때 쓰세요.",
		"effect":"표식 적에게 피해를 주고 공격 준비를 끊습니다. 표식은 남습니다."}
}
const SILENCE_SECONDS := 2.6
const WAGON_HEIGHT := 108.0
const PRIORITY_ENEMY_COLOR := Color("#ffd291")
const PLATE_AREA := Rect2(112, 107, 1056, 429)
const AIM_RING_SEGMENTS := 12
const AIM_RING_COVERAGE := 0.57
const PLATE_HEIGHT := 36.0
const PLATE_TITLE_SIZE := 22
const PLATE_TITLE_INSET := 5.0
const PLATE_PRIORITY_INSET := 25.0
const PLATE_OFFSETS := [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1),
	Vector2i(1, -1), Vector2i(-1, -1), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 2)]
const PRIORITY_PLATE_OFFSETS := PLATE_OFFSETS + [
	Vector2i(-1, -2), Vector2i(1, -2), Vector2i(0, -3),
	Vector2i(-2, 0), Vector2i(2, 0), Vector2i(-2, -1), Vector2i(2, -1)]
const FORMATION := [Vector2(-85, -65), Vector2(-84, 76), Vector2(70, 57), Vector2(77, -42)]
const START := [Vector2(372, 420), Vector2(232, 362), Vector2(237, 493), Vector2(321, 508)]
const SHELTER_START := [Vector2(372, 420), Vector2(227, 415), Vector2(237, 493), Vector2(321, 508)]
const SALT_CARGO_START := [Vector2(434, 429), Vector2(223, 370), Vector2(350, 363), Vector2(393, 519)]
const WEST_WARNING_START := [Vector2(390, 457), Vector2(250, 411), Vector2(229, 505), Vector2(335, 521)]
const BUOY_ESCORT_START := [Vector2(409, 411), Vector2(226, 405), Vector2(185, 501), Vector2(408, 503)]
const FOREST_START := [Vector2(372, 413), Vector2(240, 304), Vector2(236, 492), Vector2(320, 534)]
const FOREST_WAVES := [
	[["goblin", Vector2(805, 412)], ["archer", Vector2(973, 341)], ["goblin", Vector2(920, 501)]],
	[["goblin", Vector2(885, 359)], ["archer", Vector2(1022, 455)], ["thorn_hound", Vector2(838, 520)], ["archer", Vector2(1071, 317)]]
]
const DAWN_REPLY_WAVES := [
	[["lantern_cricket", Vector2(801, 385), 1.15], ["fortress_guard", Vector2(857, 486), 2.2],
		["mist_lantern", Vector2(1008, 442), 2.6]],
	[["lantern_cricket", Vector2(476, 414), 0.85], ["lantern_cricket", Vector2(973, 374), 1.35],
		["fortress_guard", Vector2(821, 510), 2.2], ["canal_archer", Vector2(1013, 472), 2.9]],
]
const OBSERVATORY_DEFENSE_WAVES := [
	[["lantern_cricket", Vector2(810, 405), 1.75], ["fortress_guard", Vector2(878, 492), 2.2]],
	[["lantern_cricket", Vector2(501, 427), 1.8], ["lantern_cricket", Vector2(939, 389), 2.5],
		["canal_archer", Vector2(997, 475), 2.65]],
]
const CREW_RESCUE_WAVES := [
	[["lantern_cricket", Vector2(799, 399), 1.35], ["fortress_guard", Vector2(877, 478), 2.0],
		["canal_archer", Vector2(1018, 430), 2.55]],
	[["lantern_cricket", Vector2(502, 444), 1.55], ["lantern_cricket", Vector2(942, 386), 2.35],
		["tide_watcher", Vector2(875, 507), 2.75], ["mist_lantern", Vector2(1030, 454), 3.0]],
]
const HAEON_DEFENSE_WAVES := [
	[["lantern_cricket", Vector2(802, 409), 1.6], ["fortress_guard", Vector2(865, 489), 2.0],
		["mist_lantern", Vector2(987, 375), 3.1], ["canal_archer", Vector2(1016, 503), 2.8]],
	[["lantern_cricket", Vector2(539, 477), 1.8], ["lantern_cricket", Vector2(942, 410), 2.5],
		["tide_watcher", Vector2(1010, 485), 3.3], ["canal_archer", Vector2(890, 542), 2.9]],
]
const GOLEM_SUPPORT := [["goblin", Vector2(993, 347)], ["archer", Vector2(1009, 509)]]
const COASTAL_FOES := {
	SEQUEL_MAP.WILLOW_UPSTREAM_GATE: [
		["tide_watcher", Vector2(790, 378), 1.5], ["tide_watcher", Vector2(956, 510), 2.3],
		["lantern_cricket", Vector2(739, 462), 2.5], ["canal_archer", Vector2(1020, 422), 3.0],
		["mist_lantern", Vector2(935, 361), 3.8],
	],
	"windbreak_dyke": [["dyke_runner", Vector2(946, 430)]],
	SEQUEL_MAP.BLACKSTONE_DYKE: [["dyke_runner", Vector2(875, 430)],
		["fortress_guard", Vector2(798, 504), 2.1], ["canal_archer", Vector2(1020, 393), 2.8]],
	SEQUEL_MAP.MIDNIGHT_QUAY_PURSUIT: [["dyke_runner", Vector2(845, 430)],
		["fortress_guard", Vector2(754, 497), 2.2], ["canal_archer", Vector2(1008, 358), 2.7],
		["lantern_cricket", Vector2(678, 373), 1.8]],
	"tide_corridor": [["tide_watcher", Vector2(882, 371)], ["tide_watcher", Vector2(976, 490)]],
	SEQUEL_MAP.REED_SLUICE: [["tide_watcher", Vector2(873, 380)], ["tide_watcher", Vector2(974, 496)],
		["lantern_cricket", Vector2(718, 447), 1.5]],
	SEQUEL_MAP.RETURN_POST_GUARD: [["tide_watcher", Vector2(851, 370), 1.6], ["tide_watcher", Vector2(949, 496), 2.1],
		["lantern_cricket", Vector2(691, 458), 1.7]],
	SEQUEL_MAP.MIST_ARCHIVE: [["tide_watcher", Vector2(845, 375), 1.3], ["tide_watcher", Vector2(950, 501)],
		["mist_lantern", Vector2(743, 453), 2.4]],
	SEQUEL_MAP.SODAM_SUPPLY_GATE: [["tide_watcher", Vector2(851, 379), 1.3], ["tide_watcher", Vector2(947, 499), 2.05],
		["lantern_cricket", Vector2(645, 443), 1.6], ["canal_archer", Vector2(1011, 406), 2.3]],
	"sluice_lookout": [["sluice_guard", Vector2(728, 411)], ["tide_watcher", Vector2(930, 381)],
		["tide_watcher", Vector2(840, 511)], ["fortress_guard", Vector2(784, 358), 2.8]],
	SEQUEL_MAP.LANTERN_GATE: [["sluice_guard", Vector2(718, 416), 1.5], ["tide_watcher", Vector2(932, 367)],
		["tide_watcher", Vector2(902, 497)], ["lantern_cricket", Vector2(650, 477), 2.3]],
	SEQUEL_MAP.GULL_YARD: [["sluice_guard", Vector2(700, 412), 1.6], ["tide_watcher", Vector2(922, 379)],
		["tide_watcher", Vector2(883, 495)], ["mist_lantern", Vector2(790, 353), 2.7]],
	SEQUEL_MAP.WILLOW_SLUICE_PATH: [["sluice_guard", Vector2(716, 412), 1.6], ["tide_watcher", Vector2(898, 373)],
		["tide_watcher", Vector2(887, 498)], ["lantern_cricket", Vector2(622, 473), 1.7],
		["mist_lantern", Vector2(966, 438), 2.9]],
	SEQUEL_MAP.WILLOW_SAND_WEST_QUAY: [["sluice_guard", Vector2(741, 419), 1.6], ["tide_watcher", Vector2(938, 383)],
		["tide_watcher", Vector2(846, 505)], ["lantern_cricket", Vector2(624, 478), 1.6],
		["canal_archer", Vector2(1012, 462), 2.6]],
	SEQUEL_MAP.DRYDOCK_ESCAPE: [["sluice_guard", Vector2(723, 420), 1.6], ["tide_watcher", Vector2(884, 367)],
		["tide_watcher", Vector2(925, 492)], ["lantern_cricket", Vector2(603, 466), 1.6],
		["mist_lantern", Vector2(790, 484), 2.5]],
	"last_ferry": [["ferry_keeper", Vector2(958, 445)]],
	SEQUEL_MAP.REFUGE_LOCK: [[SEQUEL_MAP.REFUGE_WARDEN, Vector2(899, 414), 0.55],
		["lantern_cricket", Vector2(684, 401), 1.2], ["lantern_cricket", Vector2(811, 504), 2.0]],
}
const CANAL_ENEMIES := [["collector", Vector2(940, 417)], ["canal_archer", Vector2(1045, 343)],
	["mist_lantern", Vector2(1047, 509)], ["canal_archer", Vector2(804, 320), 2.3]]
const CANAL_SEALS := [Vector2(475, 335), Vector2(843, 498)]
const WAREHOUSE_SEALS := [Vector2(523, 385), Vector2(809, 505)]
const ARCHIVE_BELL_LIMIT := 30.0
const ARCHIVE_FIELD := Rect2(206, 410, 880, 133)
const ARCHIVE_SEALS := [Vector2(523, 426), Vector2(809, 505)]
const ARCHIVE_REINFORCEMENTS := [
	[["lantern_cricket", Vector2(302, 499), 2.1]],
	[["canal_archer", Vector2(1048, 436), 2.4]],
]
const NORTH_QUAY_SEALS := [Vector2(482, 338), Vector2(840, 500)]
const WAREHOUSE_REINFORCEMENTS := [
	[["canal_archer", Vector2(975, 337), 2.0]],
	[["lantern_cricket", Vector2(975, 520), 1.7]],
]
const NAME_VAULT_SEALS := [Vector2(526, 381), Vector2(785, 501)]
const NAME_VAULT_REINFORCEMENTS := [
	[["canal_archer", Vector2(1006, 370), 2.1]],
	[["lantern_cricket", Vector2(331, 499), 1.65]],
]
const TOWER_ENEMIES := [["bell_keeper", Vector2(879, 408)], ["collector", Vector2(959, 518)],
	["canal_archer", Vector2(1040, 326)], ["mist_lantern", Vector2(745, 333), 2.4]]
const ESCORT_GROUPS := [
	[["fortress_guard", Vector2(696, 391)], ["fortress_archer", Vector2(828, 511)]],
	[["fortress_guard", Vector2(902, 399)], ["fortress_guard", Vector2(1011, 516)],
		["fortress_archer", Vector2(1053, 324)], ["fortress_archer", Vector2(794, 325), 2.2]]
]
const OUTER_ESCORT_GROUPS := [
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(643, 420), 0.65],
		["lantern_cricket", Vector2(579, 357), 1.75], ["lantern_cricket", Vector2(714, 490), 2.8]],
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(1007, 415), 0.8],
		["lantern_cricket", Vector2(913, 496), 1.4], ["mist_lantern", Vector2(1075, 349), 2.5]],
]
const RILL_ESCORT_GROUPS := [
	[["fortress_guard", Vector2(620, 410), 1.55], ["lantern_cricket", Vector2(689, 480), 2.1],
		["canal_archer", Vector2(803, 329), 2.5]],
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(969, 435), 1.7], ["mist_lantern", Vector2(1060, 357), 2.2],
		["lantern_cricket", Vector2(917, 516), 2.6]],
]
const SHELTER_ESCORT_GROUPS := [
	[["fortress_guard", Vector2(623, 400), 1.6], ["lantern_cricket", Vector2(694, 493), 1.7],
		["mist_lantern", Vector2(810, 348), 2.6]],
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(965, 429), 1.1], ["canal_archer", Vector2(1047, 348), 2.1],
		["lantern_cricket", Vector2(928, 508), 2.5]],
]
const SALT_CARGO_ESCORT_GROUPS := [
	[["fortress_guard", Vector2(608, 422), 1.4], ["lantern_cricket", Vector2(663, 489), 1.8],
		["mist_lantern", Vector2(814, 353), 2.6]],
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(934, 435), 1.4], ["lantern_cricket", Vector2(813, 484), 2.1],
		["canal_archer", Vector2(470, 368), 2.6]],
]
const STONESHADE_ESCORT_GROUPS := [
	[["lantern_cricket", Vector2(606, 414), 1.45], ["mist_lantern", Vector2(721, 491), 2.2],
		["canal_archer", Vector2(829, 377), 2.65]],
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(967, 421), 1.05], ["fortress_guard", Vector2(877, 484), 2.15],
		["canal_archer", Vector2(480, 505), 1.6]],
]
const YEONHUI_ESCORT_GROUPS := [
	[["fortress_guard", Vector2(605, 421), 1.45],
		["lantern_cricket", Vector2(670, 486), 2.0], ["mist_lantern", Vector2(791, 365), 2.4]],
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(962, 415), 1.7],
		["fortress_guard", Vector2(856, 478), 2.0], ["canal_archer", Vector2(518, 506), 2.35]],
]
const SHELTER_WAGON_ART := "res://assets/sprites/shelter_water_wagon.png"
const BUOY_ESCORT_ART := "res://assets/sprites/willow_buoy_boat.png"
const BUOY_ESCORT_GROUPS := [
	[["lantern_cricket", Vector2(555, 410), 1.7], ["fortress_guard", Vector2(674, 490), 2.05],
		["mist_lantern", Vector2(777, 365), 2.45]],
	[[SEQUEL_MAP.OUTER_WATCHER, Vector2(945, 410), 1.45], ["lantern_cricket", Vector2(870, 502), 2.25],
		["canal_archer", Vector2(486, 519), 2.5]],
]
const NAVE_ENEMIES := [["chapel_foe", Vector2(885, 411)], ["fortress_guard", Vector2(960, 503)],
	["mist_lantern", Vector2(1022, 346)], ["fortress_archer", Vector2(755, 495), 2.8]]
const PLATFORM_ENEMIES := [["astral_guardian", Vector2(891, 405)], ["astral_scarab", Vector2(973, 499)],
	["fortress_archer", Vector2(1042, 337)], ["fortress_guard", Vector2(745, 352), 2.0]]
const SIGNAL_STAIRS_ENEMIES := [["war_echo", Vector2(810, 421), 0.95],
	["fortress_guard", Vector2(741, 490), 1.8], ["canal_archer", Vector2(1008, 369), 2.5],
	["mist_lantern", Vector2(987, 488), 3.1]]
const ROYAL_WATERWAY_ENEMIES := [["war_echo", Vector2(840, 443), 0.8],
	["tide_watcher", Vector2(929, 377), 2.6], ["fortress_guard", Vector2(752, 487), 1.75],
	["canal_archer", Vector2(1030, 495), 3.5]]
const WAR_ENEMIES := [["war_echo", Vector2(846, 411)], ["fortress_guard", Vector2(942, 505)],
	["fortress_archer", Vector2(1040, 372)], ["fortress_guard", Vector2(732, 362), 2.5]]
const CROSSING_ENEMIES := [["void_herald", Vector2(841, 404)], ["fortress_guard", Vector2(939, 510)],
	["canal_archer", Vector2(1035, 366)], ["fortress_archer", Vector2(750, 509), 2.6]]
const FINAL_ENEMIES := [["void_core", Vector2(850, 410)], ["void_shade", Vector2(950, 548)],
	["canal_archer", Vector2(1040, 501)]]
const FINAL_REINFORCEMENT_ID := "mist_lantern"
const THIRD_EVACUATION_FOES := [["fortress_guard", Vector2(593, 429), 2.6],
	["lantern_cricket", Vector2(621, 515), 3.1], ["canal_archer", Vector2(765, 475), 4.1]]
const THIRD_EVACUATION_SUPPORT := [[THIRD.BELL_GUARDIAN, Vector2(916, 448), 2.6],
	["fortress_archer", Vector2(1011, 514), 3.8]]
const OPENING_BATTLE_FOES := {
	THIRD.THIRD_BELL: [[THIRD.BELL_GUARDIAN, Vector2(807, 420), 2.3],
		["fortress_guard", Vector2(733, 510), 3.2], ["canal_archer", Vector2(979, 469), 4.1]],
	THIRD.BRIDGE: [[THIRD.SCOUT, Vector2(807, 382), 1.65],
		["fortress_guard", Vector2(675, 495), 2.6], ["canal_archer", Vector2(968, 438), 3.5]],
	THIRD.CONTROL_POST: [[THIRD.GATE_WARDEN, Vector2(818, 411)],
		["fortress_guard", Vector2(664, 507), 2.4], ["canal_archer", Vector2(990, 480), 4.0],
		["lantern_cricket", Vector2(887, 524), 3.3]],
	"forest": FOREST_WAVES[0], "boss": [["golem", Vector2(889, 421)]],
	SEQUEL_MAP.DAWN_REPLY_POST: DAWN_REPLY_WAVES[0],
	SEQUEL_MAP.OBSERVATORY_DEFENSE: OBSERVATORY_DEFENSE_WAVES[0],
	SEQUEL_MAP.WILLOW_SAND_CREW_RESCUE: CREW_RESCUE_WAVES[0],
	SEQUEL_MAP.WILLOW_HAEON_DEFENSE: HAEON_DEFENSE_WAVES[0],
	SEQUEL_MAP.WILLOW_OLD_DRAIN: [["war_echo", Vector2(808, 423), 1.0],
		["fortress_guard", Vector2(905, 499), 2.2], ["canal_archer", Vector2(1040, 459), 2.8],
		["lantern_cricket", Vector2(755, 517), 2.9], ["mist_lantern", Vector2(926, 424), 3.4]],
	SEQUEL_MAP.WILLOW_NAMELESS_ARCHIVE: [[SEQUEL_MAP.SEAL_OVERSEER, Vector2(880, 442), 1.6],
		["fortress_guard", Vector2(781, 488), 2.0], ["canal_archer", Vector2(1008, 417), 3.1],
		["lantern_cricket", Vector2(713, 428), 2.6], ["mist_lantern", Vector2(1017, 516), 3.8]],
	SEQUEL_MAP.RETURN_REGISTRY_VAULT: [["war_echo", Vector2(835, 423), 1.1],
		["canal_archer", Vector2(973, 375), 2.35], ["lantern_cricket", Vector2(702, 503), 2.15],
		["mist_lantern", Vector2(952, 507), 2.8]],
	SEQUEL_MAP.NAME_VAULT: [["collector", Vector2(861, 421), 1.65],
		["fortress_guard", Vector2(749, 440), 2.0], ["mist_lantern", Vector2(969, 490), 2.8]],
	"canal": CANAL_ENEMIES, "bell_tower": TOWER_ENEMIES, "escort_bridge": ESCORT_GROUPS[0],
	SEQUEL_MAP.SEALED_WAREHOUSE: [[SEQUEL_MAP.SEAL_OVERSEER, Vector2(868, 406), 1.35],
		["lantern_cricket", Vector2(692, 408), 1.5], ["mist_lantern", Vector2(958, 473), 2.5]],
	SEQUEL_MAP.CENTRAL_TIDE_TOWER: [[SEQUEL_MAP.TIDE_CLOCK_GUARDIAN, Vector2(852, 419), 1.6],
		["mist_lantern", Vector2(958, 349), 2.0], ["lantern_cricket", Vector2(736, 504), 2.7]],
	SEQUEL_MAP.DRYWELL_GATE: [[SEQUEL_MAP.TIDE_CLOCK_GUARDIAN, Vector2(863, 420), 1.65],
		["fortress_guard", Vector2(743, 498), 1.9], ["canal_archer", Vector2(1029, 403), 2.75],
		["lantern_cricket", Vector2(949, 533), 3.25]],
	SEQUEL_MAP.RILL_PINE_ROAD: [["lantern_cricket", Vector2(730, 399), 1.3],
		["fortress_guard", Vector2(794, 493), 2.1], ["canal_archer", Vector2(1001, 348), 1.7],
		["mist_lantern", Vector2(988, 469), 2.8]],
	"memory_nave": NAVE_ENEMIES, "beacon_platform": PLATFORM_ENEMIES, "war_memory": WAR_ENEMIES,
	SEQUEL_MAP.SIGNAL_STAIRS: SIGNAL_STAIRS_ENEMIES,
	SEQUEL_MAP.CUSTOMS_GALLERY_GUARD: [["war_echo", Vector2(793, 433), 0.95],
		["fortress_guard", Vector2(845, 496), 1.9], ["canal_archer", Vector2(1002, 371), 2.7]],
	SEQUEL_MAP.ROYAL_WATERWAY: ROYAL_WATERWAY_ENEMIES,
	"reunion_crossing": CROSSING_ENEMIES, "void_gate": FINAL_ENEMIES,
	SEQUEL_MAP.BATTLE: [["black_sluice_guard", Vector2(921, 415), 1.3],
		["lantern_cricket", Vector2(798, 340), 3.1], ["lantern_cricket", Vector2(901, 337), 4.4],
		["lantern_cricket", Vector2(920, 500), 5.5]],
	SEQUEL_MAP.OUTER_MAIL: OUTER_ESCORT_GROUPS[0],
	SEQUEL_MAP.MOORING_PATROL: [[SEQUEL_MAP.OUTER_WATCHER, Vector2(766, 408), 1.8],
		["lantern_cricket", Vector2(683, 485), 1.1], ["fortress_guard", Vector2(795, 467), 2.2],
		["canal_archer", Vector2(1006, 352), 2.4], ["mist_lantern", Vector2(1002, 489), 3.0]],
	SEQUEL_MAP.WEST_BUOY_GUARD: [[SEQUEL_MAP.SEAL_OVERSEER, Vector2(756, 416), 1.6],
		["fortress_guard", Vector2(803, 502), 2.3], ["canal_archer", Vector2(973, 369), 2.4],
		["lantern_cricket", Vector2(952, 482), 2.1]],
	SEQUEL_MAP.RILL_DISPATCH: RILL_ESCORT_GROUPS[0],
	SEQUEL_MAP.SHELTER_ESCORT: SHELTER_ESCORT_GROUPS[0],
	SEQUEL_MAP.SALT_CARGO_ESCORT: SALT_CARGO_ESCORT_GROUPS[0],
	SEQUEL_MAP.STONESHADE_MAIL: STONESHADE_ESCORT_GROUPS[0],
	SEQUEL_MAP.YEONHUI_ESCORT: YEONHUI_ESCORT_GROUPS[0],
	SEQUEL_MAP.WILLOW_BUOY_ESCORT: BUOY_ESCORT_GROUPS[0],
	SEQUEL_MAP.NORTH_LIGHTHOUSE_BATTLE: [[SEQUEL_MAP.TIDE_CLOCK_GUARDIAN, Vector2(851, 415), 1.8],
		["canal_archer", Vector2(1006, 351), 2.3], ["lantern_cricket", Vector2(740, 499), 1.8]],
	SEQUEL_MAP.WEST_WARNING_GUARD: [[SEQUEL_MAP.TIDE_CLOCK_GUARDIAN, Vector2(854, 423), 1.75],
		["fortress_guard", Vector2(723, 398), 1.9], ["canal_archer", Vector2(1016, 385), 2.3],
		["lantern_cricket", Vector2(751, 508), 2.1]],
	SEQUEL_MAP.RILL_RETURN: [["fortress_guard", Vector2(762, 411), 1.9], ["lantern_cricket", Vector2(707, 504), 1.0],
		["canal_archer", Vector2(1013, 343), 2.1], ["mist_lantern", Vector2(980, 495), 3.1],
		["astral_scarab", Vector2(877, 389), 2.6]],
	SEQUEL_MAP.NORTH_QUAY: [["black_sluice_guard", Vector2(852, 411), 2.0],
		["fortress_guard", Vector2(674, 398), 1.2], ["canal_archer", Vector2(1006, 341), 2.5],
		["mist_lantern", Vector2(983, 503), 3.4]],
}

var heroes: Array[Unit] = []
var heroes_by_id: Dictionary[String, Unit] = {}
var foes: Array[Unit] = []
var enemy_bank: Dictionary
var focus := 0
var is_sequel := false
var is_glass_bridge := false
var is_east_control_post := false
var is_third_bell := false
var is_third_evacuation := false
var first_bridge_bell_rang := false
var third_warning_interruptions := 0
var third_warning_releases := 0
var is_dawn_reply_post := false
var is_crew_rescue := false
var is_haeon_defense := false
var is_observatory_defense := false
var is_outer_mail := false
var is_rill_dispatch := false
var is_shelter_escort := false
var is_salt_cargo_escort := false
var is_stoneshade_mail := false
var is_yeonhui_escort := false
var is_buoy_escort := false
var outer_escort_started := false
var sequel_lamp_hits := 0
var sequel_sealed_lane := Rect2()
var sequel_sealed_until := 0.0
var coastal_supply := ""
var coastal_supply_used := false
var order_target: Unit
var _dodge_attack_target: Unit
var _dodge_warning_number := -1
var _dodge_destination_safe := false
var health_plate_area := PLATE_AREA
var hud_obstacles: Array[Rect2] = []
var _plate_title_widths: Dictionary[String, float] = {}
static var _ellipse_points := _unit_arc(0.0, TAU, 49)
static var _aim_ring_arcs := _unit_ring_arcs()
var goal: Vector2
var goal_active := false
var range_slot := -1:
	set(slot):
		if range_slot != slot:
			if slot >= 0:
				_dodge_attack_target = null
			range_slot = slot
			aim_cursor = Vector2.INF
			queue_redraw()
			aim_changed.emit()
var aim_enemy: Unit
var aim_cursor := Vector2.INF:
	set(point):
		if aim_cursor != point or aim_enemy != null:
			aim_enemy = null
			aim_cursor = point
			queue_redraw()
var simulation_speed := 1.0
var combo_wait := 0.0
var oath_left := 0.0
var linked := false
var frost_lesson_completed := false
var _first_frost_target: Unit
var enemy_combo_preview: Unit:
	set(target):
		if enemy_combo_preview != target:
			enemy_combo_preview = target
			queue_redraw()
var won := false
var resolved := false
var last_companion_loss := ""
var last_selected_hero := 0
var coastal_gear_triggers: Dictionary[String, int] = {}
var coastal_contract_met := false
var wagon_defeating_attack := ""
var is_forest := false
var is_dyke := false
var is_blackstone_dyke := false
var is_midnight_quay_pursuit := false
var is_tide := false
var is_reed_sluice := false
var is_mist_archive := false
var is_return_post_guard := false
var is_sodam_supply_gate := false
var is_upstream_gate := false
var is_lookout := false
var is_ferry := false
var is_refuge_ferry := false
var _lookout_open_until := 0.0
var _tide_lamp_art: Texture2D
var dyke_exposed_until := 0.0
var _dyke_brake_until := 0.0
var _dyke_dash_left := 0.0
var _dyke_origin := Vector2.ZERO
var _dyke_end := Vector2.ZERO
var _dyke_risk: Array[Unit] = []
var _dyke_hit: Array[Unit] = []
var _dyke_counters: Dictionary[Unit, float] = {}
var _dyke_poses: Array[Texture2D] = []
var _dyke_dust: Array[Texture2D] = []
var is_boss := false
var is_canal := false
var is_warehouse := false
var is_west_buoy_guard := false
var is_nameless_archive := false
var archive_letters_secured_at := -1.0
var is_name_vault := false
var is_north_quay := false
var is_central_tide := false
var is_drywell_gate := false
var drywell_safe_near := true
var is_north_lighthouse := false
var is_west_warning_guard := false
var is_nave := false
var is_platform := false
var is_war_memory := false
var is_signal_stairs := false
var is_royal_waterway := false
var is_customs_gallery_guard := false
var is_return_registry_vault := false
var is_old_drain := false
var is_crossing := false
var is_final := false
var final_combo_used := false
var _reinforcement: Unit
var support_spent := false
var war_exposed_left := 0.0
var old_drain_sweeps_survived := 0
var old_drain_sweeps_hit := 0
var hymn_at := Vector2.ZERO
var hymn_left := 0.0
var hymn_radius := 0.0
var hymn_power := 0
var hymn_pulses_left := 0
var bell: BellAttack
var escort: EscortWagon
var escort_follow := false
var escort_resume_after_attack := false
var wagon_art: Texture2D
var seals: Array[bool] = []
var seal_order := -1
var _archive_resume_seal := -1
var boss_phase := 1
var preparations: Array[String] = []
var wave := 1
var incoming := 0.0
var clock := 0.0
var effects: Array[Dictionary] = []
var _retry_pose_sources: Dictionary[Array, Unit] = {}

func configure(party: Array, enemies: Dictionary, area: String, prepared: Array[String] = [],
		retry_pose_sources: Dictionary[Array, Unit] = {}, tide_entry := false, third_entry := "") -> void:
	_retry_pose_sources = retry_pose_sources
	is_forest = area == "forest"
	is_blackstone_dyke = area == SEQUEL_MAP.BLACKSTONE_DYKE
	is_midnight_quay_pursuit = area == SEQUEL_MAP.MIDNIGHT_QUAY_PURSUIT
	is_dyke = area == "windbreak_dyke" or is_blackstone_dyke or is_midnight_quay_pursuit
	is_reed_sluice = area == SEQUEL_MAP.REED_SLUICE
	is_mist_archive = area == SEQUEL_MAP.MIST_ARCHIVE
	is_return_post_guard = area == SEQUEL_MAP.RETURN_POST_GUARD
	is_sodam_supply_gate = area == SEQUEL_MAP.SODAM_SUPPLY_GATE
	is_upstream_gate = area == SEQUEL_MAP.WILLOW_UPSTREAM_GATE
	is_tide = area == "tide_corridor" or is_reed_sluice or is_mist_archive or is_sodam_supply_gate or is_upstream_gate or is_return_post_guard
	is_lookout = area in ["sluice_lookout", SEQUEL_MAP.LANTERN_GATE, SEQUEL_MAP.GULL_YARD,
		SEQUEL_MAP.WILLOW_SLUICE_PATH, SEQUEL_MAP.WILLOW_SAND_WEST_QUAY, SEQUEL_MAP.DRYDOCK_ESCAPE]
	is_refuge_ferry = area == SEQUEL_MAP.REFUGE_LOCK
	is_ferry = area == "last_ferry" or is_refuge_ferry
	is_boss = area == "boss"
	is_nameless_archive = area == SEQUEL_MAP.WILLOW_NAMELESS_ARCHIVE
	is_warehouse = area == SEQUEL_MAP.SEALED_WAREHOUSE or is_nameless_archive
	is_west_buoy_guard = area == SEQUEL_MAP.WEST_BUOY_GUARD
	is_name_vault = area == SEQUEL_MAP.NAME_VAULT
	is_north_quay = area == SEQUEL_MAP.NORTH_QUAY
	is_central_tide = area == SEQUEL_MAP.CENTRAL_TIDE_TOWER
	is_drywell_gate = area == SEQUEL_MAP.DRYWELL_GATE
	is_north_lighthouse = area == SEQUEL_MAP.NORTH_LIGHTHOUSE_BATTLE
	is_west_warning_guard = area == SEQUEL_MAP.WEST_WARNING_GUARD
	is_canal = area == "canal" or is_warehouse or is_north_quay or is_name_vault
	is_nave = area == "memory_nave"
	is_platform = area == "beacon_platform"
	is_signal_stairs = area == SEQUEL_MAP.SIGNAL_STAIRS
	is_royal_waterway = area == SEQUEL_MAP.ROYAL_WATERWAY
	is_customs_gallery_guard = area == SEQUEL_MAP.CUSTOMS_GALLERY_GUARD
	is_return_registry_vault = area == SEQUEL_MAP.RETURN_REGISTRY_VAULT
	is_old_drain = area == SEQUEL_MAP.WILLOW_OLD_DRAIN
	is_war_memory = area == "war_memory" or is_signal_stairs or is_royal_waterway or is_return_registry_vault or is_old_drain or is_customs_gallery_guard
	is_crossing = area == "reunion_crossing"
	is_final = area == "void_gate"
	is_sequel = area == SEQUEL_MAP.BATTLE
	is_glass_bridge = area == THIRD.BRIDGE
	is_east_control_post = area == THIRD.CONTROL_POST
	is_third_bell = area == THIRD.THIRD_BELL
	is_third_evacuation = is_third_bell and third_entry == THIRD.EVACUATE
	is_dawn_reply_post = area == SEQUEL_MAP.DAWN_REPLY_POST
	is_crew_rescue = area == SEQUEL_MAP.WILLOW_SAND_CREW_RESCUE
	is_haeon_defense = area == SEQUEL_MAP.WILLOW_HAEON_DEFENSE
	is_observatory_defense = area == SEQUEL_MAP.OBSERVATORY_DEFENSE
	is_outer_mail = area == SEQUEL_MAP.OUTER_MAIL
	is_rill_dispatch = area == SEQUEL_MAP.RILL_DISPATCH
	is_shelter_escort = area == SEQUEL_MAP.SHELTER_ESCORT
	is_salt_cargo_escort = area == SEQUEL_MAP.SALT_CARGO_ESCORT
	is_stoneshade_mail = area == SEQUEL_MAP.STONESHADE_MAIL
	is_yeonhui_escort = area == SEQUEL_MAP.YEONHUI_ESCORT
	is_buoy_escort = area == SEQUEL_MAP.WILLOW_BUOY_ESCORT
	enemy_bank = enemies
	if is_west_buoy_guard:
		var inspector: Dictionary = enemies[SEQUEL_MAP.SEAL_OVERSEER].merged({"name": "부표 회수관", "hp": 285}, true)
		enemy_bank = enemies.merged({SEQUEL_MAP.SEAL_OVERSEER: inspector}, true)
	elif is_name_vault:
		enemy_bank = enemies.merged({
			"collector": enemies["collector"].merged({"name": "창고 감독관", "hp": 390, "damage": 24, "radius": 104}, true),
		}, true)
	elif area == SEQUEL_MAP.GULL_YARD:
		enemy_bank = enemies.merged({
			"sluice_guard": enemies["sluice_guard"].merged({"name": "회항장 방패병", "hp": 325, "damage": 30}, true),
			"tide_watcher": enemies["tide_watcher"].merged({"hp": 162, "damage": 26, "rate": 3.1}, true),
			"mist_lantern": enemies["mist_lantern"].merged({"hp": 120, "damage": 18}, true),
		}, true)
	elif is_mist_archive:
		enemy_bank = enemies.merged({
			"tide_watcher": enemies["tide_watcher"].merged({"hp": 155, "damage": 23, "rate": 3.0}, true),
			"mist_lantern": enemies["mist_lantern"].merged({"hp": 114, "damage": 16}, true),
		}, true)
	elif is_customs_gallery_guard:
		var warden: Dictionary = enemies["war_echo"].merged({"name": "검표탑 수호기", "hp": 430, "damage": 17, "reach": 228}, true)
		enemy_bank = enemies.merged({"war_echo": warden}, true)
	elif is_signal_stairs:
		enemy_bank = enemies.merged({
			"war_echo": enemies["war_echo"].merged({"name": "돌등 수호기", "hp": 610, "damage": 18}, true),
			"fortress_guard": enemies["fortress_guard"].merged({"hp": 156, "damage": 18}, true),
			"canal_archer": enemies["canal_archer"].merged({"hp": 104, "damage": 15}, true),
			"mist_lantern": enemies["mist_lantern"].merged({"hp": 99, "damage": 14}, true),
		}, true)
	elif is_royal_waterway:
		enemy_bank = enemies.merged({
			"war_echo": enemies["war_echo"].merged({"name": "왕실 수로 수호기", "hp": 600, "damage": 21}, true),
			"tide_watcher": enemies["tide_watcher"].merged({"hp": 142, "damage": 22}, true),
			"fortress_guard": enemies["fortress_guard"].merged({"hp": 150}, true),
		}, true)
	elif is_return_registry_vault:
		enemy_bank = enemies.merged({
			"war_echo": enemies["war_echo"].merged({"name": "명부 수호기", "hp": 560, "damage": 22}, true),
			"canal_archer": enemies["canal_archer"].merged({"hp": 105, "damage": 16}, true),
			"mist_lantern": enemies["mist_lantern"].merged({"hp": 113, "damage": 16}, true),
		}, true)
	elif is_old_drain:
		enemy_bank = enemies.merged({
			"war_echo": enemies["war_echo"].merged({"name": "배수로 수호기", "hp": 590, "damage": 22}, true),
		}, true)
	elif is_drywell_gate:
		enemy_bank = enemies.merged({
			SEQUEL_MAP.TIDE_CLOCK_GUARDIAN: enemies[SEQUEL_MAP.TIDE_CLOCK_GUARDIAN].merged({"name": "마른샘 파수기", "hp": 590, "damage": 22}, true),
			"fortress_guard": enemies["fortress_guard"].merged({"hp": 145}, true),
			"canal_archer": enemies["canal_archer"].merged({"hp": 100}, true),
			"lantern_cricket": enemies["lantern_cricket"].merged({"hp": 91}, true),
		}, true)
	elif is_blackstone_dyke:
		enemy_bank = enemies.merged({
			"dyke_runner": enemies["dyke_runner"].merged({"name": "검은돌 달음꾼", "hp": 290, "damage": 40, "windup": 1.75}, true),
			"fortress_guard": enemies["fortress_guard"].merged({"hp": 125, "damage": 17}, true),
			"canal_archer": enemies["canal_archer"].merged({"hp": 94, "damage": 17}, true),
		}, true)
	elif is_midnight_quay_pursuit:
		enemy_bank = enemies.merged({
			"dyke_runner": enemies["dyke_runner"].merged({"name": "부두 달음꾼", "hp": 290, "windup": 1.7}, true),
		}, true)
	preparations.assign(prepared)
	var formation := DYKE_START if is_dyke or is_tide or is_lookout or is_ferry else (FOREST_START if is_forest else START)
	if is_sequel:
		formation = SEQUEL_TIDE_START if tide_entry else SEQUEL_SEAL_START
	elif is_glass_bridge:
		formation = THIRD.ROUTES.get(third_entry, THIRD.ROUTES[THIRD.STEPS])[2]
		focus = int(third_entry != THIRD.POST_ROAD)
	elif is_east_control_post:
		formation = THIRD.FLANK_START if third_entry == THIRD.FOOTWAY else THIRD.CONTROL_START
		focus = 1
	elif is_third_bell:
		formation = THIRD.EVACUATION_START if is_third_evacuation else THIRD.BELL_START
		focus = 0 if is_third_evacuation else 1
	elif is_buoy_escort:
		formation = BUOY_ESCORT_START
	elif is_salt_cargo_escort:
		formation = SALT_CARGO_START
	elif is_west_warning_guard:
		formation = WEST_WARNING_START
	elif is_shelter_escort or is_stoneshade_mail or is_yeonhui_escort:
		formation = SHELTER_START
	for index in party.size():
		var at: Vector2 = formation[index]
		var spawn_point := at.clamp(DRYWELL_FIELD.position, DRYWELL_FIELD.end) if is_drywell_gate else (
			_clamp(at) if is_lookout or is_blackstone_dyke or is_haeon_defense or is_old_drain or is_nameless_archive else at)
		var hero := _spawn(party[index], spawn_point, true)
		heroes.append(hero)
		heroes_by_id[hero.info.id] = hero
	if is_glass_bridge:
		_spawn_group(OPENING_BATTLE_FOES[area])
		_reinforcement = _spawn(enemy_bank[THIRD.REINFORCEMENT], Vector2(1045, 375), false)
		_reinforcement.attack_wait = 2.2
	elif is_east_control_post:
		_spawn_group(OPENING_BATTLE_FOES[area])
		foes[0].attack_wait = THIRD.CUT_ROPE_ALERT_DELAY if third_entry == THIRD.BELL_ROPE else THIRD.CONTROL_ALERT_DELAY
	elif is_third_bell:
		if is_third_evacuation:
			escort = EscortWagon.new()
			wagon_art = load("res://assets/sprites/escort_wagon.png")
			_spawn_group(THIRD_EVACUATION_FOES)
		else:
			bell = BellAttack.new()
			bell.lights = THIRD.BELL_REFUGES
			_spawn_group(OPENING_BATTLE_FOES[area])
	elif is_dyke:
		_spawn_group(COASTAL_FOES[area])
		for suffix: String in DYKE_ART:
			_dyke_poses.append(load("res://assets/sprites/dyke_runner%s.png" % suffix))
		for frame in range(1, 5):
			_dyke_dust.append(load("res://assets/effects/limestone_contact_%d.png" % frame))
	elif is_tide:
		seals.assign([true, true])
		if area != "tide_corridor":
			focus = 1
		_spawn_group(COASTAL_FOES[area])
		for index in seals.size():
			foes[index].info = foes[index].info.duplicate()
			foes[index].info.name = "위쪽 감시병" if index == 0 else "아래쪽 감시병"
		foes[1].attack_wait = 1.75
		var patrol_name := "기록실 방패병" if is_mist_archive else ("갈대 수문 방패병" if is_reed_sluice else "회랑 방패병")
		if is_sodam_supply_gate:
			patrol_name = "보급 수문 방패병"
		elif is_upstream_gate:
			patrol_name = "상류 수문 방패병"
		elif is_return_post_guard:
			patrol_name = "우편로 방패병"
		var patrol: Dictionary = enemy_bank[TIDE_REINFORCEMENT_ID].merged({
			"name": patrol_name,
			"hp": 135, "damage": 20, "reach": 105,
		}, true)
		_reinforcement = _spawn(patrol, Vector2(225, 510) if is_upstream_gate else Vector2(1000, 425), false)
		_reinforcement.attack_wait = 2.4
		_tide_lamp_art = load("res://assets/sprites/tide_lamp.png")
	elif is_lookout:
		_spawn_group(COASTAL_FOES[area])
		if area != "sluice_lookout":
			focus = 1
		if area == SEQUEL_MAP.LANTERN_GATE:
			foes[0].info = foes[0].info.merged({"name": "등불문 방패병"}, true)
		elif area == SEQUEL_MAP.WILLOW_SLUICE_PATH:
			foes[0].info = foes[0].info.merged({"name": "수문길 방패병"}, true)
		elif area == SEQUEL_MAP.WILLOW_SAND_WEST_QUAY:
			foes[0].info = foes[0].info.merged({"name": "서쪽 나루 방패병"}, true)
		elif area == SEQUEL_MAP.DRYDOCK_ESCAPE:
			foes[0].info = foes[0].info.merged({"name": "조선소 방패병"}, true)
		for index in [1, 2]:
			foes[index].info = foes[index].info.duplicate()
			foes[index].info.name = "안쪽 수압사수" if index == 1 else "바깥 수압사수"
		foes[1].attack_wait = 1.15
		foes[2].attack_wait = 2.0
	elif is_ferry:
		seals.assign([true, true])
		if is_refuge_ferry:
			focus = 1
		_spawn_group(COASTAL_FOES[area])
		var watcher: Dictionary = enemy_bank[FERRY_REINFORCEMENT_ID].merged({
			"hp": 115, "damage": 18, "reach": 252, "rate": 5.2,
		}, true)
		_reinforcement = _spawn(watcher, Vector2(1018, 348), false)
		_reinforcement.attack_wait = 2.8
		_tide_lamp_art = load("res://assets/sprites/tide_lamp.png")
	elif is_sequel or protects_signal_lamp():
		sequel_lamp_hits = SEQUEL_LAMP_STRENGTH
		focus = 1
		_spawn_group(OPENING_BATTLE_FOES[area])
	elif is_boss:
		if preparations.has("ward"):
			for hero in heroes:
				hero.shield = 24
		_spawn_group(OPENING_BATTLE_FOES[area])
	elif is_canal:
		seals.resize(CANAL_SEALS.size())
		seals.fill(true)
		focus = 1
		_spawn_group(OPENING_BATTLE_FOES[area])
		if is_nameless_archive:
			foes[0].info = foes[0].info.merged({"name": "서고 감독관"}, true)
		elif is_north_quay:
			foes[0].info = foes[0].info.merged({"name": "북포구 수호기"}, true)
	elif area == "bell_tower" or is_central_tide or is_north_lighthouse or is_west_warning_guard or is_drywell_gate:
		bell = BellAttack.new()
		if is_drywell_gate:
			bell.lights = DRYWELL_NEAR_LIGHTS
			bell.wait = 2.4
		focus = 1
		_spawn_group(OPENING_BATTLE_FOES[area])
		if is_north_lighthouse:
			foes[0].info = foes[0].info.duplicate()
			foes[0].info.name = "북등대 파수기"
		elif is_west_warning_guard:
			foes[0].info = foes[0].info.merged({"name": "쌍탑 파수기"}, true)
	elif area == "escort_bridge" or requires_escort_order():
		escort = EscortWagon.new()
		var wagon_path := "res://assets/sprites/postal_wagon.png" if is_postal_escort() else "res://assets/sprites/escort_wagon.png"
		if is_shelter_escort:
			wagon_path = SHELTER_WAGON_ART
		elif is_buoy_escort:
			wagon_path = BUOY_ESCORT_ART
		wagon_art = load(wagon_path)
		escort_follow = not requires_escort_order()
		focus = 1
		_spawn_group(OPENING_BATTLE_FOES[area])
	elif is_nave or is_west_buoy_guard or area in [SEQUEL_MAP.RILL_PINE_ROAD, SEQUEL_MAP.RILL_RETURN, SEQUEL_MAP.MOORING_PATROL]:
		focus = 1
		_spawn_group(OPENING_BATTLE_FOES[area])
	elif is_platform:
		focus = 1
		_spawn_group(OPENING_BATTLE_FOES[area])
	elif is_war_memory or is_crossing or is_final:
		_spawn_group(OPENING_BATTLE_FOES[area])
		if is_signal_stairs or is_royal_waterway or is_return_registry_vault or is_old_drain or is_customs_gallery_guard:
			foes[0].attacks = 1
		if is_old_drain:
			focus = 1
		if is_final:
			# Retain the sprites before the cut-in so deployment needs no texture loads.
			_reinforcement = _spawn(enemy_bank[FINAL_REINFORCEMENT_ID], Vector2(1030, 355), false)
			_reinforcement.attack_wait = 2.8
	else:
		_spawn_wave()
	last_selected_hero = focus
	_retry_pose_sources = {}

func retry_pose_sources() -> Dictionary[Array, Unit]:
	var sources: Dictionary[Array, Unit] = {}
	for unit: Unit in heroes + foes:
		sources[[unit.ally, unit.info.id]] = unit
	if _reinforcement != null:
		sources[[false, _reinforcement.info.id]] = _reinforcement
	return sources

func _spawn(spec: Dictionary, at: Vector2, ally: bool) -> Unit:
	var pose_source: Unit
	if not _retry_pose_sources.is_empty():
		pose_source = _retry_pose_sources.get([ally, spec.id])
	return Unit.new(spec, at, ally, Unit.ArtSet.ALL, pose_source)

func _spawn_wave() -> void:
	_spawn_group(FOREST_WAVES[wave - 1])

func _spawn_group(group: Array, replace := true) -> void:
	if replace:
		foes.clear()
	for row in group:
		var foe := _spawn(enemy_bank[row[0]], row[1], false)
		# An optional first-attack delay staggers early warnings from added enemies.
		if row.size() > 2:
			foe.attack_wait = row[2]
		foes.append(foe)

func _process(dt: float) -> void:
	var elapsed := minf(dt, MAX_FRAME_SECONDS) * simulation_speed
	var steps := ceili(elapsed / MAX_STEP_SECONDS)
	if steps <= 0:
		return
	var substep := elapsed / float(steps)
	for index in steps:
		step(substep)

func real_seconds(remaining: float) -> float:
	return remaining / simulation_speed

func dyke_counter_remaining(hero: Unit) -> float:
	return maxf(0.0, _dyke_counters.get(hero, 0.0) - clock)

func move_destination() -> Vector2:
	return goal if goal_active and not resolved and heroes[focus].hp > 0 else Vector2.INF

func incoming_attack(hero: Unit) -> Unit:
	if resolved or hero.hp <= 0:
		return null
	return _incoming_attack_at(hero.at, true)

func incoming_wagon_attack() -> Unit:
	if resolved or escort == null or escort.hp <= 0:
		return null
	return _incoming_attack_at(escort.at, false)

func _incoming_attack_at(point: Vector2, affects_hero: bool) -> Unit:
	var attacker: Unit
	var soonest := INF
	var bell_casting := bell != null and bell.charge_left > 0.0
	if affects_hero and bell_casting and foes[0].hp > 0 and not bell.in_light(point):
		attacker = foes[0]
		soonest = bell.charge_left
	for foe in foes:
		if foe.hp <= 0 or foe.frozen > 0.0 or foe.warning <= 0.0 or foe.warning >= soonest:
			continue
		if is_sequel and foe == foes[0] and foe.warning_lane.has_area():
			continue
		if bell != null and foe == foes[0] and (bell_casting or foe.warning >= bell.wait):
			continue
		var threatened := _warning_area_contains(foe, point)
		if foe.warning_lane.has_area():
			threatened = affects_hero and (foe.warning_lane.has_point(point) if is_dyke or is_ferry else in_war_lane(point, foe.warning_lane))
		if threatened:
			attacker = foe
			soonest = foe.warning
	return attacker

func _is_bell_attack(attacker: Unit) -> bool:
	return bell != null and bell.charge_left > 0.0 and attacker == foes[0]

func impact_time(attacker: Unit) -> float:
	return bell.charge_left if _is_bell_attack(attacker) else attacker.warning

func impact_source_name(attacker: Unit) -> String:
	var source: String = attacker.info.name
	if _is_bell_attack(attacker):
		return source + " · " + bell_attack_name()
	if attacker.warning_lane.has_area() and not is_dyke:
		return source + " · " + ("밀물 파동" if is_ferry else _war_sweep_name())
	var attack := _foe_attack_name(attacker)
	return source if attack.is_empty() else source + " · " + attack

func _foe_attack_name(unit: Unit) -> String:
	if unit.warning_mutes:
		return "침묵의 파문"
	if unit.attacks <= 0:
		return ""
	if is_glass_bridge and unit.info.id == THIRD.SCOUT and unit.attacks == 1:
		return "첫 종"
	if _is_starfall(unit):
		return "별빛 파동"
	if _is_void_surge(unit):
		return "공허의 폭주"
	if unit.info.id == "mist_lantern" and unit.attacks % 2 != 0:
		return ""
	return unit.info.get("attack_name", "")

func _warning_area_contains(foe: Unit, point: Vector2) -> bool:
	return _oval_distance(point, foe.warning_at) <= foe.warning_radius

func protects_signal_lamp() -> bool:
	return is_dawn_reply_post or is_crew_rescue or is_haeon_defense or is_observatory_defense

static func lamp_leap_time(foe: Unit) -> float:
	return foe.warning if foe.frozen <= 0.0 and foe.warning_at == SEQUEL_LAMP else 0.0

static func lamp_cricket_name(foe: Unit) -> String:
	return "왼쪽 귀뚜라미" if foe.at.x < SEQUEL_LAMP.x else "오른쪽 귀뚜라미"

func dawn_post_lamp_threat() -> Unit:
	if not protects_signal_lamp() or resolved or sequel_lamp_hits <= 0:
		return null
	var target: Unit
	var closest := INF
	var soonest := INF
	for foe in foes:
		if foe.hp <= 0 or foe.info.id != "lantern_cricket":
			continue
		var leap := lamp_leap_time(foe)
		if leap > 0.0:
			if leap < soonest:
				soonest = leap
				target = foe
		elif soonest == INF:
			var distance := foe.at.distance_squared_to(SEQUEL_LAMP)
			if distance < closest:
				closest = distance
				target = foe
	return target

func can_interrupt_lamp_leap(threat: Unit) -> bool:
	if not protects_signal_lamp() or resolved or range_slot >= 0 or threat == null or threat.hp <= 0:
		return false
	var ina := heroes_by_id.get("ina") as Unit
	return lamp_leap_time(threat) > 0.0 and ina != null and ina.skill_ready(0) \
		and ina.at.distance_to(threat.at) <= float(ina.info.skills[0].reach)

func interrupt_lamp_leap(threat: Unit) -> bool:
	if not can_interrupt_lamp_leap(threat) or threat != dawn_post_lamp_threat():
		return false
	return _cast_skill(heroes_by_id["ina"], 0, Vector2.INF, false, threat, true)

func sequel_wave_interrupt_target() -> Unit:
	if not (is_west_buoy_guard or is_west_warning_guard) or resolved or range_slot >= 0:
		return null
	var threat := foes[0]
	var charging := bell.charge_left > 0.0 if is_west_warning_guard else threat.warning > 0.0 and threat.warning_mutes
	if threat.hp <= 0 or not charging:
		return null
	var ina := heroes_by_id.get("ina") as Unit
	return threat if ina != null and ina.skill_ready(0) and ina.at.distance_to(threat.at) <= float(ina.info.skills[0].reach) else null

func interrupt_sequel_wave(threat: Unit) -> bool:
	if threat == null or threat != sequel_wave_interrupt_target():
		return false
	return _cast_skill(heroes_by_id["ina"], 0, Vector2.INF, false, threat, true)

func third_warning_time() -> float:
	if resolved or not (is_glass_bridge or is_east_control_post or (is_third_bell and bell != null)):
		return 0.0
	var threat := foes[0]
	if threat.hp <= 0 or (is_glass_bridge and threat.attacks != 1):
		return 0.0
	return bell.charge_left if bell != null else threat.warning

func third_interrupt_target() -> Unit:
	if range_slot >= 0:
		return null
	var threat: Unit
	if is_third_evacuation and outer_escort_started:
		threat = incoming_wagon_attack()
	elif third_warning_time() > 0.0:
		threat = foes[0]
	if threat == null:
		return null
	var ina := heroes_by_id.get("ina") as Unit
	if ina == null or not ina.skill_ready(0) or ina.at.distance_to(threat.at) > float(ina.info.skills[0].reach):
		return null
	return threat

func interrupt_third_attack(threat: Unit) -> bool:
	if threat == null or threat != third_interrupt_target():
		return false
	return _cast_skill(heroes_by_id["ina"], 0, Vector2.INF, false, threat, true)

func step(dt: float) -> void:
	clock += dt
	_age_effects(dt)
	queue_redraw()
	for unit in heroes + foes:
		unit.tick(dt)
	if resolved:
		return
	combo_wait = maxf(0.0, combo_wait - dt)
	oath_left = maxf(0.0, oath_left - dt)
	war_exposed_left = maxf(0.0, war_exposed_left - dt)
	if incoming > 0.0:
		incoming -= dt
		if incoming <= 0.0:
			_spawn_wave()
	if archive_bell_missed():
		sound.emit("bell_toll")
		_finish(false)
		return
	if not _has_living(heroes) or (protects_signal_lamp() and sequel_lamp_hits <= 0):
		_finish(false)
		return
	if escort != null:
		_step_escort(dt)
		if resolved:
			return
	elif not _has_living(foes) and incoming <= 0.0 and (not (is_tide or is_ferry or is_warehouse or is_north_quay or is_name_vault) or seal_count() == 0):
		if is_forest and wave == 1:
			wave = 2
			incoming = 4.0
			for hero in heroes:
				if hero.hp > 0:
					hero.hp = mini(hero.max_hp, hero.hp + 26)
			cue.emit("추격대가 온다! 살아 있는 동료는 체력을 회복했다.")
		elif protects_signal_lamp() and wave == 1:
			wave = 2
			if is_haeon_defense:
				_spawn_group(HAEON_DEFENSE_WAVES[1])
				cue.emit("양쪽에서 접근합니다. 해온이 편지를 옮기는 동안 등불을 지키세요.")
			elif is_observatory_defense:
				_spawn_group(OBSERVATORY_DEFENSE_WAVES[1])
				cue.emit("두 번째 습격 · 귀뚜라미가 양쪽에서 관측실 등불을 노립니다.")
			else:
				_spawn_group(CREW_RESCUE_WAVES[1] if is_crew_rescue else DAWN_REPLY_WAVES[1])
				cue.emit("양쪽에서 접근합니다. 선원들이 배에 오를 때까지 등불을 지키세요." if is_crew_rescue else
					"두 번째 습격 · 양쪽의 귀뚜라미가 등불을 노립니다.")
		else:
			_finish(true)
		return
	if bell != null:
		_step_bell(dt)
	if hymn_left > 0.0:
		_step_hymn(dt)
	if heroes[focus].hp <= 0:
		for index in heroes.size():
			if heroes[index].hp > 0:
				select(index, false)
				break
	for index in heroes.size():
		_hero_turn(heroes[index], index, dt)
	if is_boss and boss_phase == 1 and foes[0].hp * 5 <= foes[0].max_hp * 3:
		boss_phase = 2
		for entry in GOLEM_SUPPORT:
			var support: Dictionary = enemy_bank[entry[0]]
			if entry[0] == "archer":
				support = support.duplicate()
				if preparations.has("tracks"):
					support.hp = roundi(float(support.hp) * 0.65)
			foes.append(_spawn(support, entry[1], false))
	for foe in foes:
		_enemy_turn(foe, dt)
	if is_glass_bridge and first_bridge_bell_rang and _reinforcement != null:
		foes.append(_reinforcement)
		_reinforcement = null
		cue.emit("첫 종이 울렸습니다 · 망루 사수가 합류합니다.")
		sound.emit("bell_toll")

func _hero_turn(unit: Unit, index: int, dt: float) -> void:
	if unit.hp <= 0:
		return
	var leader := heroes[focus]
	if index == focus and goal_active:
		var destination := _sequel_gate_waypoint(unit.at, goal) if is_sequel else goal
		unit.walk(destination, float(unit.info.speed), dt)
		goal_active = unit.at.distance_to(goal) > 2.0
		if not goal_active and seal_order >= 0:
			_open_seal()
		return
	if index == focus and counterattack_pending():
		if bell != null:
			if bell.charge_left > 0.0:
				return
		elif is_war_memory and active_war_lane().has_area():
			return
		elif is_dyke and foes[0].hp > 0 and foes[0].warning_lane.has_area():
			return
		elif is_tide or is_ferry:
			if is_ferry:
				var keeper := foes[0]
				if keeper.hp > 0 and keeper.warning > 0.0 and keeper.frozen <= 0.0:
					return
			var target := _dodge_attack_target
			var reach := float(unit.info.reach)
			var approach := unit.at if unit.at.distance_squared_to(target.at) <= reach * reach else (
				target.at.move_toward(unit.at, reach * 0.84))
			if (_round_path_threat(approach, 1) != null if is_ferry
					else not _round_warning_path_clear(unit, _clamp(approach))):
				return
		elif is_boss:
			var golem := foes[0]
			if (golem.hp > 0 and golem.warning > 0.0 and golem.frozen <= 0.0
					and (golem.attacks == _dodge_warning_number or _warning_area_contains(golem, unit.at))):
				return
		var target_name: String = _dodge_attack_target.info.name
		order_attack(_dodge_attack_target)
		if not is_dyke or dyke_counter_remaining(unit) <= 0.0:
			cue.emit("회피 완료 · %s 공격 재개" % target_name)
	if index == focus and escort_follow and unit.at.distance_to(escort.at) > 108.0:
		_walk_around(unit, escort.at + Vector2(-49, 35), dt)
		return
	var hold_bell_refuge := false
	if index != focus and bell != null and bell.charge_left > 0.0:
		hold_bell_refuge = bell.in_light(unit.at)
		if not hold_bell_refuge:
			var entry := _clamp(bell.refuge_entry(unit.at))
			var speed := float(unit.info.speed)
			var travel_time := unit.at.distance_to(entry) / speed
			if bell.charge_left <= travel_time + BELL_REFUGE_BUFFER:
				unit.walk(entry, speed, dt)
				return
	if index != focus and is_war_memory:
		var lane := active_war_lane()
		if lane.has_area():
			if in_war_lane(unit.at, lane):
				unit.walk(_war_safe_point(unit.at, lane), float(unit.info.speed), dt)
			return
	if index != focus and (is_boss or is_final):
		var boss := foes[0]
		if boss.warning > 0.25 and boss.frozen <= 0.0 and _oval_distance(unit.at, boss.warning_at) < boss.warning_radius * 1.02:
			var escape := boss.warning_at.direction_to(unit.at)
			if escape == Vector2.ZERO:
				escape = Vector2.LEFT
			if is_boss and boss.warning > GOLEM_FLANK_ESCAPE_SECONDS and float(unit.info.reach) < 150.0 and absf(escape.x) > 0.2:
				# Give the melee companion the lower exit while there is time to turn.
				var lower_flank := Vector2(-escape.y, escape.x) * signf(escape.x)
				escape = (escape + lower_flank * 0.75).normalized()
			_walk_around(unit, unit.at + escape * 220.0, dt)
			return
	if unit.windup_target != null:
		if unit.swing <= Unit.RELEASE_TIME:
			_release_strike(unit)
		return
	if unit.swing > 0.0:
		return
	var target := order_target if order_target != null and order_target.hp > 0 else _nearest(unit.at, foes)
	if target == null:
		if index != focus and not hold_bell_refuge:
			var anchor := escort.at if escort != null else leader.at
			_walk_around(unit, anchor + FORMATION[index], dt)
		return
	var distance := unit.at.distance_to(target.at)
	var reach := float(unit.info.reach)
	if distance <= reach and unit.attack_wait <= 0.0:
		if _hold_first_frost_finisher(target, int(unit.info.damage)):
			return
		unit.attack_wait = float(unit.info.rate)
		unit.queue_attack(target, target.at - unit.at)
		return
	if hold_bell_refuge or (index == focus and target != order_target):
		return
	var direction := target.at.direction_to(unit.at)
	if direction == Vector2.ZERO:
		direction = Vector2.LEFT
	if (is_forest or is_boss) and index != focus and distance <= reach:
		if _space_party_member(unit, target, direction, distance, reach, dt):
			return
	if distance > reach:
		var flank := 0.0 if index == focus else (float(index) - 1.5) * 0.31
		_walk_around(unit, target.at + direction.rotated(flank) * reach * 0.84, dt)
	elif index != focus and reach > 150.0 and distance < 96.0:
		_walk_around(unit, target.at + direction * reach * 0.77, dt)

func _space_party_member(unit: Unit, target: Unit, direction: Vector2, distance: float, reach: float, dt: float) -> bool:
	var current_gap := _closest_party_gap(unit, unit.at)
	if current_gap >= ALLY_VIEW_GAP * ALLY_VIEW_GAP:
		return false
	var warning: Unit
	if is_boss and foes[0].warning > 0.0 and foes[0].frozen <= 0.0:
		warning = foes[0]
		if _warning_area_contains(warning, unit.at):
			return false
	var radius := maxf(distance, minf(56.0, reach * 0.9))
	var speed := float(unit.info.speed) * 0.8
	var best := unit.at
	var best_gap := current_gap
	for turn in [-PI / 3.0, PI / 3.0]:
		var candidate := _clamp(target.at + direction.rotated(turn) * radius)
		if candidate.distance_squared_to(target.at) > reach * reach:
			continue
		var next := unit.at.move_toward(candidate, speed * dt)
		if warning != null and (_warning_area_contains(warning, candidate) or _warning_area_contains(warning, next)):
			continue
		var gap := _closest_party_gap(unit, candidate)
		if gap > best_gap and _closest_party_gap(unit, next) > current_gap:
			best = candidate
			best_gap = gap
	if best == unit.at:
		return false
	unit.walk(best, speed, dt)
	return true

func _closest_party_gap(unit: Unit, point: Vector2) -> float:
	var nearest := INF
	for peer in heroes:
		if peer != unit and peer.hp > 0:
			nearest = minf(nearest, ((peer.at - point) * ALLY_VIEW_AXES).length_squared())
	return nearest

func _walk_around(unit: Unit, destination: Vector2, dt: float) -> void:
	var push := Vector2.ZERO
	for peer in (heroes if unit.ally else foes):
		if peer == unit or peer.hp <= 0:
			continue
		var separation := unit.at - peer.at
		var distance := separation.length()
		if distance < 53.0:
			push += (Vector2.UP if is_zero_approx(distance) else separation / distance) * (53.0 - distance)
	var next := _clamp(destination + push * 2.2)
	if is_sequel and unit.ally:
		next = _sequel_gate_waypoint(unit.at, next)
	unit.walk(next, float(unit.info.speed), dt)

func sequel_gate() -> Rect2:
	return sequel_sealed_lane if clock < sequel_sealed_until and foes[0].hp > 0 else Rect2()

static func _segment_meets_gate(from: Vector2, to: Vector2, gate: Rect2) -> bool:
	if gate.has_point(from) or gate.has_point(to):
		return true
	var corners := [gate.position, Vector2(gate.end.x, gate.position.y), gate.end, Vector2(gate.position.x, gate.end.y)]
	for index in 4:
		if Geometry2D.segment_intersects_segment(from, to, corners[index], corners[(index + 1) % 4]) != null:
			return true
	return false

func _sequel_gate_waypoint(from: Vector2, destination: Vector2) -> Vector2:
	var lane := sequel_gate()
	if not lane.has_area():
		return destination
	var gate := lane.grow(SEQUEL_GATE_PADDING)
	var from_left := from.x <= gate.get_center().x
	var near_x := gate.position.x - 2.0 if from_left else gate.end.x + 2.0
	if gate.has_point(from):
		return Vector2(near_x, from.y)
	if gate.has_point(destination):
		return Vector2(near_x, destination.y)
	if not _segment_meets_gate(from, destination, gate):
		return destination
	var opening := gate.end.y + 14.0 if lane == SEQUEL_UPPER_GATE else gate.position.y - 14.0
	if from.x >= gate.position.x and from.x <= gate.end.x:
		return Vector2(gate.position.x - 2.0 if destination.x < gate.get_center().x else gate.end.x + 2.0, opening)
	if absf(from.y - opening) > 1.0:
		return Vector2(near_x, opening)
	return Vector2(gate.end.x + 2.0 if from_left else gate.position.x - 2.0, opening)

func _sequel_dash_blocked(from: Vector2, landing: Vector2) -> bool:
	var gate := sequel_gate()
	return gate.has_area() and _segment_meets_gate(from, landing, gate.grow(SEQUEL_GATE_PADDING))

func _release_strike(unit: Unit) -> void:
	var target := unit.windup_target as Unit
	if (target == null or target.hp <= 0 or unit.at.distance_to(target.at) > float(unit.info.reach) + 10.0
			or _hold_first_frost_finisher(target, int(unit.info.damage))):
		unit.cancel_attack()
		return
	unit.show_impact(target.at - unit.at)
	if float(unit.info.reach) >= 150.0:
		effects.append({"kind":"trace", "from":unit.at, "pos":target.at, "tint":unit.tint, "life":0.23, "total":0.23})
	else:
		effects.append({"kind":"slash", "pos":target.at - Vector2(0, 40), "angle":unit.heading.angle(), "tint":unit.tint, "life":0.26, "total":0.26})
	_deal(target, int(unit.info.damage), "", unit.at)
	if unit == heroes[focus]:
		sound.emit("tap")

func _enemy_turn(unit: Unit, dt: float) -> void:
	if is_dyke and unit == foes[0]:
		_dyke_turn(unit, dt)
		return
	if unit.hp <= 0 or unit.frozen > 0.0:
		return
	if bell != null and unit == foes[0] and bell.charge_left > 0.0:
		return
	if unit.warning > 0.0:
		unit.warning = maxf(0.0, unit.warning - dt)
		if unit.warning <= 0.0:
			unit.show_impact(Vector2.ZERO)
			if unit.warning_lane.has_area():
				if is_ferry:
					_release_ferry_surge(unit)
				elif is_sequel:
					sequel_sealed_lane = unit.warning_lane
					sequel_sealed_until = clock + SEQUEL_GATE_TIME
					unit.warning_lane = Rect2()
					sound.emit("heavy")
				else:
					_release_war_sweep(unit)
				return
			var attack_source := impact_source_name(unit)
			if is_glass_bridge and unit.info.id == THIRD.SCOUT and unit.attacks == 1:
				first_bridge_bell_rang = true
			elif is_east_control_post and unit.info.id == THIRD.GATE_WARDEN:
				third_warning_releases += 1
			var golem_contact: bool = unit.info.id == "golem"
			if golem_contact:
				var contact := unit.at + Vector2(unit.side * 74.0, 2.0)
				effects.append({"kind":"stone_contact", "pos":contact, "tint":Color("#f4cf9d"), "life":0.34, "total":0.34})
			if unit.info.id in ["thorn_hound", "lantern_cricket"]:
				var leap := maxf(0.0, unit.at.distance_to(unit.warning_at) - 36.0)
				unit.at = _clamp(unit.at.move_toward(unit.warning_at, leap))
			if unit.info.id == "lantern_cricket" and unit.warning_at == SEQUEL_LAMP and sequel_lamp_hits > 0:
				sequel_lamp_hits -= 1
				if sequel_lamp_hits == 0:
					if is_haeon_defense:
						cue.emit("접안장 등불이 꺼졌습니다")
					elif is_crew_rescue:
						cue.emit("구조 등불이 꺼졌습니다")
					elif is_observatory_defense:
						cue.emit("관측실 등불이 꺼졌습니다")
					else:
						cue.emit("우편소 등불이 꺼졌습니다" if is_dawn_reply_post else "일곱 번째 등불이 꺼졌습니다")
				else:
					cue.emit("등불 피격 · 남은 불씨 %d" % sequel_lamp_hits)
			var flash := Color("#e6a4f4") if unit.warning_mutes else Color("#ffb274")
			if ((is_tide or is_lookout or is_ferry or is_royal_waterway) and unit.info.id == "tide_watcher") or unit.info.id == SEQUEL_MAP.OUTER_WATCHER:
				effects.append({"kind": "trace", "from": unit.at, "pos": unit.warning_at + Vector2(0, 48),
					"tint": unit.tint, "life": 0.23, "total": 0.23})
			_burst(unit.warning_at, unit.warning_radius, unit.tint if unit.info.has("attack_name") else flash, 0.49)
			for hero in _within(unit.warning_at, unit.warning_radius, heroes):
				if hero == heroes[focus] and ((golem_contact and unit.attacks == _dodge_warning_number)
						or (is_ferry and unit == foes[0]) or is_tide):
					_dodge_attack_target = null
				_deal(hero, unit.warning_power, attack_source)
				if unit.warning_mutes and hero.hp > 0 and not _in_hymn(hero.at):
					hero.mute_left = SILENCE_SECONDS
					if hero == heroes[focus]:
						range_slot = -1
			if escort != null and escort.hp > 0 and _warning_area_contains(unit, escort.at):
				_hit_escort(unit.warning_power, attack_source)
			if golem_contact:
				var finished_strike := "지진" if unit.warning_radius > float(unit.info.radius) else "바위 강타"
				cue.emit(finished_strike + " 종료 · 거인이 자세를 가다듬습니다.")
			if is_lookout and unit == foes[0]:
				_lookout_open_until = clock + LOOKOUT_RECOVERY
				cue.emit("방패병이 자세를 가다듬습니다. 지금 안쪽 사수를 공격하세요.")
			sound.emit("silence_wave" if unit.warning_mutes else ("heavy" if is_boss else "tap"))
		return
	if unit.swing > 0.0:
		return
	var target := _nearest(unit.at, heroes)
	if target == null:
		return
	var aim := target.at
	if unit.info.id == "lantern_cricket" and sequel_lamp_hits > 0:
		aim = SEQUEL_LAMP
	if is_tide:
		var lamp := _tide_lamp_index(unit)
		if lamp >= 0 and seals[lamp]:
			aim = _seal_point(lamp)
	if is_lookout and unit == foes[0] and aim.x >= unit.at.x:
		return
	if escort != null and (unit.info.id == SEQUEL_MAP.OUTER_WATCHER or unit.at.distance_to(escort.at) <= unit.at.distance_to(aim) + 120.0):
		aim = escort.at
	if unit.at.distance_to(aim) > float(unit.info.reach):
		if is_lookout and unit == foes[0]:
			return
		_walk_around(unit, aim, dt)
		return
	if unit.attack_wait > 0.0:
		return
	unit.look_toward(aim - unit.at)
	unit.attacks += 1
	var golem: bool = unit.info.id == "golem"
	var enraged := golem and boss_phase == 2
	var quake := golem and (unit.attacks % 3 == 0 or (enraged and unit.attacks % 2 == 0))
	var starfall := _is_starfall(unit)
	var surge := _is_void_surge(unit)
	var lantern_wave: bool = unit.info.id == "mist_lantern" and unit.attacks % 2 == 0
	var war_sweep: bool = unit.info.id == "war_echo" and unit.attacks % 2 == 0
	unit.warning_lane = Rect2()
	unit.warning_mutes = (unit.info.id == "chapel_foe" and unit.attacks % 2 == 0) \
		or (unit.info.id == SEQUEL_MAP.SEAL_OVERSEER and unit.attacks % 2 == 1)
	unit.warning_at = unit.at if quake or unit.info.id == "astral_scarab" else aim
	if is_lookout and unit == foes[0]:
		unit.warning_at = unit.at - Vector2(102, 0)
	unit.warning_radius = 176.0 if unit.warning_mutes else (226.0 if quake else float(unit.info.radius))
	unit.warning_total = 1.85 if unit.warning_mutes else (2.1 if quake else float(unit.info.windup))
	unit.warning_power = int(unit.info.damage) + (12 if quake else 0)
	if golem and unit.attacks == 1:
		unit.warning_total = FIRST_GOLEM_WARNING_SECONDS
	elif starfall:
		unit.warning_radius = 183.0
		unit.warning_total = 2.2
		unit.warning_power += 8
	elif surge:
		unit.warning_radius = 191.0
		unit.warning_total = 2.15
		unit.warning_power += 9
	elif lantern_wave:
		unit.warning_radius = 134.0
		unit.warning_total = 1.9
	elif war_sweep:
		var axis := _war_sweep_axis()
		var field := _ground()
		var half := field.size[axis] * 0.5
		unit.warning_lane = field
		unit.warning_lane.size[axis] = half
		if heroes[focus].at[axis] >= field.get_center()[axis]:
			unit.warning_lane.position[axis] += half
		unit.look_toward(unit.warning_lane.get_center() - unit.at)
		unit.warning_total = WAR_SWEEP_TIME
		unit.warning_power += 13
	elif is_sequel and unit == foes[0] and unit.attacks % 2 == 0:
		unit.warning_lane = SEQUEL_UPPER_GATE if heroes[focus].at.y < SEQUEL_LOWER_GATE.position.y else SEQUEL_LOWER_GATE
		unit.warning_total = 2.1
	elif is_ferry and unit == foes[0] and unit.attacks % 2 == 0:
		var lane_top := clampf(heroes[focus].at.y - FERRY_SURGE_WIDTH * 0.5,
			FERRY_FIELD.position.y, FERRY_FIELD.end.y - FERRY_SURGE_WIDTH)
		unit.warning_lane = Rect2(FERRY_FIELD.position.x, lane_top, FERRY_FIELD.size.x, FERRY_SURGE_WIDTH)
		unit.warning_total = 2.25
		unit.warning_power += 6
	unit.warning = unit.warning_total
	var rate_scale := 0.64 if enraged else 1.0
	if unit.info.id == "void_core" and final_combo_used:
		rate_scale = 0.80
	unit.attack_wait = unit.warning_total + float(unit.info.rate) * rate_scale
	if golem:
		var pattern := "지진" if quake else "바위 강타"
		cue.emit(("격앙 · " if enraged else "") + pattern + " · 붉은 범위 밖으로 이동")
	elif unit.warning_mutes:
		cue.emit("침묵의 파문 · 보라색 범위를 피하거나 빙결로 끊으세요" if is_warehouse or is_west_buoy_guard else "침묵의 파문 · 붉은 범위 밖으로 이동")
	elif starfall:
		cue.emit("별빛 파동 · 측량 장치로 끊거나 붉은 원 밖으로 이동")
	elif surge:
		cue.emit("공허의 폭주 · 붉은 원 밖으로 이동")
	elif war_sweep:
		cue.emit(_war_sweep_name() + " · 붉게 표시된 전장 반대편으로 이동")
	elif is_ferry and unit.warning_lane.has_area():
		cue.emit("밀물 파동 · 붉은 길 밖으로 피하거나 표시된 기술로 끊으세요.")
	elif unit.info.id == "lantern_cricket" and aim == SEQUEL_LAMP and sequel_lamp_hits > 0 and not protects_signal_lamp():
		cue.emit("등불 도약 예고 · 썰물 매듭으로 끊으세요")

func _release_ferry_surge(unit: Unit) -> void:
	var lane := unit.warning_lane
	var source := impact_source_name(unit)
	unit.warning_lane = Rect2()
	for hero in heroes:
		if hero.hp > 0 and lane.has_point(hero.at):
			if hero == heroes[focus]:
				_dodge_attack_target = null
			_deal(hero, unit.warning_power, source)
	effects.append({"kind": "war_flash", "pos": lane.position, "size": lane.size,
		"tint": Color("#8ff5e7"), "life": 0.49, "total": 0.49})
	cue.emit("밀물 파동이 지나갔습니다.")
	sound.emit("heavy")

func _dyke_turn(unit: Unit, dt: float) -> void:
	if unit.hp <= 0:
		return
	if _dyke_dash_left > 0.0:
		_advance_dyke_dash(unit, dt)
		return
	if unit.frozen > 0.0:
		return
	if unit.warning > 0.0:
		for hero in heroes:
			if unit.warning_lane.has_point(hero.at) and hero not in _dyke_risk:
				_dyke_risk.append(hero)
		unit.warning = maxf(0.0, unit.warning - dt)
		if unit.warning <= 0.0:
			_dyke_dash_left = DYKE_DASH_TIME
			_dyke_hit.clear()
			_advance_dyke_dash(unit, 0.0)
		return
	var leader := heroes[focus]
	if unit.attack_wait > 0.0 and clock < dyke_exposed_until:
		return
	if unit.at.distance_to(leader.at) > float(unit.info.reach) or absf(leader.at.y - unit.at.y) > 24.0:
		var approach := leader.at - Vector2(signf(leader.at.x - unit.at.x) * 220.0, 0)
		unit.walk(_clamp(approach), float(unit.info.speed), dt)
		return
	if unit.attack_wait > 0.0:
		return
	var direction := -1.0 if leader.at.x < unit.at.x else 1.0
	_dyke_origin = unit.at
	_dyke_end = _clamp(unit.at + Vector2(direction * 475.0, 0.0))
	var left := minf(_dyke_origin.x, _dyke_end.x) - 22.0
	unit.warning_lane = Rect2(left, unit.at.y - DYKE_TRACK_WIDTH * 0.5,
		absf(_dyke_origin.x - _dyke_end.x) + 44.0, DYKE_TRACK_WIDTH)
	unit.look_toward(Vector2(direction, 0))
	unit.attacks += 1
	unit.warning_total = float(unit.info.windup)
	unit.warning = unit.warning_total
	unit.attack_wait = unit.warning_total + DYKE_DASH_TIME + float(unit.info.rate)
	unit.warning_power = int(unit.info.damage)
	_dyke_risk.clear()
	for hero in heroes:
		if unit.warning_lane.has_point(hero.at):
			_dyke_risk.append(hero)
	cue.emit("어깨 돌진 · 붉은 경로 밖으로 이동하세요.")

func _advance_dyke_dash(unit: Unit, dt: float) -> void:
	var previous := unit.at
	_dyke_dash_left = maxf(0.0, _dyke_dash_left - dt)
	unit.at = _dyke_origin.lerp(_dyke_end, 1.0 - _dyke_dash_left / DYKE_DASH_TIME)
	var swept := Rect2(Vector2(minf(previous.x, unit.at.x) - 22.0, unit.warning_lane.position.y),
		Vector2(absf(unit.at.x - previous.x) + 44.0, unit.warning_lane.size.y))
	for hero in heroes:
		if hero.hp > 0 and hero not in _dyke_hit and swept.has_point(hero.at):
			_dyke_hit.append(hero)
			if hero == heroes[focus]:
				_dodge_attack_target = null
			_deal(hero, unit.warning_power, impact_source_name(unit))
	if _dyke_dash_left > 0.0:
		return
	var counter_ready: Unit
	var counter_window := float(Equipment.ITEMS.opening_charm.duration)
	for hero in _dyke_risk:
		if hero.hp > 0 and hero not in _dyke_hit and not unit.warning_lane.has_point(hero.at) and hero.info.get("dyke_counter_charm", false):
			_dyke_counters[hero] = clock + counter_window
			counter_ready = hero
	unit.warning_lane = Rect2()
	dyke_exposed_until = clock + DYKE_EXPOSED_TIME
	_dyke_brake_until = clock + 0.32
	effects.append({"kind": "dyke_dust", "pos": unit.at, "tint": Color.WHITE, "life": 0.32, "total": 0.32})
	if counter_ready != null:
		cue.emit("틈새 부적 · %s의 반격 기술 ‘%s’" % [counter_ready.info.name, counter_ready.info.skills[0].name])
	else:
		cue.emit("돌진이 지나갔습니다. 달음꾼이 제동하는 동안 반격하세요.")
	sound.emit("heavy")

func _is_starfall(unit: Unit) -> bool:
	return unit.info.id == "astral_guardian" and unit.attacks % 2 == 0

func starfall_source() -> Unit:
	if not is_platform or resolved:
		return null
	var guardian := foes[0]
	if guardian.hp > 0 and guardian.warning > 0.0 and guardian.frozen <= 0.0 and _is_starfall(guardian):
		return guardian
	return null

func can_interrupt_starfall(source: Unit) -> bool:
	if source == null:
		return false
	var tio: Unit = heroes_by_id.get("tio")
	return tio != null and tio.skill_ready(0) and tio.at.distance_to(source.at) <= float(tio.info.skills[0].reach)

func _is_void_surge(unit: Unit) -> bool:
	return unit.info.id == "void_core" and unit.attacks % 2 == 0

func active_war_lane() -> Rect2:
	if is_war_memory and not resolved and foes[0].hp > 0 and foes[0].warning > 0.0:
		return foes[0].warning_lane
	return Rect2()

func _war_sweep_name() -> String:
	if is_old_drain:
		return "배수로 파동"
	if is_return_registry_vault:
		return "보관실 파동"
	if is_royal_waterway:
		return "수로 역류"
	if is_customs_gallery_guard:
		return "회랑 파동"
	return "돌등 파동" if is_signal_stairs else "전쟁의 파동"

func _war_sweep_axis() -> int:
	if is_old_drain:
		return Vector2.AXIS_Y if foes[0].attacks % 4 == 2 else Vector2.AXIS_X
	return Vector2.AXIS_Y if is_royal_waterway or is_return_registry_vault or is_customs_gallery_guard else Vector2.AXIS_X

func dyke_escape_destination() -> Vector2:
	if not is_dyke or resolved or range_slot >= 0:
		return Vector2.INF
	var hero := heroes[focus]
	var runner := _dyke_path_threat(goal if goal_active else hero.at)
	if hero.hp <= 0 or runner == null:
		return Vector2.INF
	var lane := runner.warning_lane
	var field := _ground()
	if field.has_point(hero.at) and not lane.has_point(hero.at):
		return hero.at
	var x := minf(hero.at.x, field.end.x - 1.0)
	var upper := Vector2(x, lane.position.y - DYKE_ESCAPE_MARGIN)
	var lower := Vector2(x, lane.end.y + DYKE_ESCAPE_MARGIN)
	if not field.has_point(upper):
		return lower
	if not field.has_point(lower):
		return upper
	return upper if hero.at.distance_squared_to(upper) <= hero.at.distance_squared_to(lower) else lower

func _dyke_path_threat(destination: Vector2) -> Unit:
	var runner := foes[0]
	var lane := runner.warning_lane
	if runner.hp <= 0 or runner.warning <= 0.0 or runner.frozen > 0.0 or not lane.has_area():
		return null
	var hero := heroes[focus]
	var travel := float(hero.info.speed) * maxf(0.0, runner.warning - MAX_STEP_SECONDS)
	return runner if lane.has_point(hero.at.move_toward(destination, travel)) else null

func evade_dyke_charge() -> bool:
	return _evade_and_keep_target(dyke_escape_destination())

func in_war_lane(at: Vector2, lane: Rect2) -> bool:
	var axis := _war_sweep_axis()
	var split := _ground().get_center()[axis]
	return lane.has_area() and (at[axis] < split) == (lane.position[axis] < split)

func _war_safe_point(at: Vector2, lane: Rect2, margin := 32.0) -> Vector2:
	var axis := _war_sweep_axis()
	var split := _ground().get_center()[axis]
	at[axis] = split + (margin if lane.position[axis] < split else -margin)
	return at

func old_drain_can_stop() -> bool:
	return is_old_drain and range_slot < 0 and movement_route_threat() != null \
		and incoming_attack(heroes[focus]) == null

func old_drain_damage_percent() -> int:
	var scale := WAR_EXPOSED_DAMAGE_SCALE if war_exposed_left > 0.0 else OLD_DRAIN_ARMOR_DAMAGE_SCALE
	return roundi(scale * 100.0)

func old_drain_escape_destination() -> Vector2:
	if not is_old_drain or range_slot >= 0:
		return Vector2.INF
	var hero := heroes[focus]
	var lane := active_war_lane()
	if hero.hp <= 0 or not in_war_lane(hero.at, lane):
		return Vector2.INF
	var travel := float(hero.info.speed) * maxf(0.0, foes[0].warning - MAX_STEP_SECONDS)
	if goal_active and not in_war_lane(hero.at.move_toward(goal, travel), lane):
		return Vector2.INF
	var destination := _war_safe_point(hero.at, lane)
	if hero.at.distance_to(destination) <= travel:
		return destination
	# Leave room for movement to finish short of the destination.
	var near_edge := _war_safe_point(hero.at, lane, 4.0)
	return near_edge if hero.at.distance_to(near_edge) <= travel else Vector2.INF

func evade_war_lane() -> bool:
	var at := heroes[focus].at
	var lane := active_war_lane()
	if not in_war_lane(at, lane):
		if old_drain_can_stop():
			goal_active = false
			return true
		return false
	var destination := old_drain_escape_destination() if is_old_drain else _war_safe_point(at, lane)
	if destination == Vector2.INF:
		return false
	var previous_target := order_target if order_target != null else _dodge_attack_target
	_move_to(destination)
	if previous_target != null and previous_target.hp > 0:
		_dodge_attack_target = previous_target
		_dodge_destination_safe = true
	return true

func _release_war_sweep(unit: Unit) -> void:
	var lane := unit.warning_lane
	var attack_source := impact_source_name(unit)
	unit.warning_lane = Rect2()
	var active := heroes[focus]
	if is_old_drain and active.hp > 0:
		if in_war_lane(active.at, lane):
			old_drain_sweeps_hit += 1
		else:
			old_drain_sweeps_survived += 1
	for hero in heroes:
		if hero.hp > 0 and in_war_lane(hero.at, lane):
			if hero == heroes[focus]:
				_dodge_attack_target = null
			_deal(hero, unit.warning_power, attack_source)
	war_exposed_left = WAR_EXPOSED_TIME
	var flash_tint := Color("#a1e9ec") if is_royal_waterway else Color("#f7a685")
	effects.append({"kind":"war_flash", "pos":lane.position, "size":lane.size, "tint":flash_tint,
		"life":0.49, "total":0.49})
	cue.emit(_war_sweep_name() + "이 지나갔습니다.")
	sound.emit("war_impact")

func support_candidate() -> Unit:
	for hero in heroes:
		if hero.hp <= 0:
			return hero
	return null

func can_request_support() -> bool:
	return is_crossing and not resolved and not support_spent and _has_living(heroes) and _has_living(foes)

static func support_return_hp(hero: Unit) -> int:
	return roundi(hero.max_hp * SUPPORT_HEALTH_FRACTION)

func request_support() -> bool:
	if not can_request_support():
		return false
	support_spent = true
	var returning := support_candidate()
	if returning != null:
		var active := heroes[focus]
		var anchor := active if active.hp > 0 else _nearest(active.at, heroes)
		var landing := _clamp(anchor.at + FORMATION[heroes.find(returning)] * 0.65)
		returning.revive(landing, support_return_hp(returning))
		if returning == active:
			goal_active = false
		_show_number(returning.at - Vector2(0, _height(returning) * 0.62), "+%d" % returning.hp, HYMN_COLOR, 0.67)
	for hero in heroes:
		if hero.hp > 0:
			hero.shield = maxi(hero.shield, SUPPORT_SHIELD)
			_burst(hero.at, 59.0, Color("#f9da96"), 0.67)
	cue.emit("%s 복귀 · 파티 보호막" % returning.info.name if returning != null else "동료의 지원 · 파티 보호막")
	sound.emit("reunion_call")
	return true

func final_barrier_hp() -> int:
	return floori(foes[0].max_hp * 0.5)

func final_barrier_active() -> bool:
	return is_final and not final_combo_used and foes[0].hp == final_barrier_hp()

func final_combo_ready() -> bool:
	return final_barrier_active() and not resolved and _has_living(heroes)

func release_final_combo() -> bool:
	if not final_combo_ready():
		return false
	final_combo_used = true
	range_slot = -1
	var core := foes[0]
	_interrupt_warning(core)
	core.cancel_attack()
	core.attack_wait = maxf(core.attack_wait, 2.2)
	_deal(core, FINAL_COMBO_POWER)
	for hero in heroes:
		if hero.hp > 0:
			hero.hp = mini(hero.max_hp, hero.hp + 26)
			hero.shield = maxi(hero.shield, 24)
	_burst(core.at, 224.0, Color("#ffe7ac"), 1.10)
	_deploy_reinforcement()
	cue.emit("장막이 무너졌습니다 · 안개 등불령 등장")
	sound.emit("final_combo")
	return true

func _deploy_reinforcement() -> void:
	if _reinforcement == null:
		return
	foes.append(_reinforcement)
	_burst(_reinforcement.at, 56.0, _reinforcement.tint, 0.8)
	_reinforcement = null

func _in_hymn(point: Vector2) -> bool:
	return hymn_left > 0.0 and _oval_distance(point, hymn_at) <= hymn_radius

func can_seek_hymn() -> bool:
	if resolved or hymn_left <= 0.0:
		return false
	var hero := heroes[focus]
	return hero.hp > 0 and not _in_hymn(hero.at)

func seek_hymn() -> bool:
	if not can_seek_hymn():
		return false
	var start := heroes[focus].at
	var scale := maxf(0.0, hymn_radius - HYMN_ENTRY_INSET) / _oval_distance(start, hymn_at)
	_move_to(hymn_at.lerp(start, scale))
	return true

func _step_hymn(dt: float) -> void:
	hymn_left = maxf(0.0, hymn_left - dt)
	if hymn_pulses_left > 0 and hymn_left <= float(hymn_pulses_left):
		hymn_pulses_left -= 1
		_pulse_hymn()

func _pulse_hymn() -> void:
	_burst(hymn_at, hymn_radius, HYMN_COLOR, 0.62)
	for hero in _within(hymn_at, hymn_radius, heroes):
		_restore_from_hymn(hero, hymn_power)

func _restore_from_hymn(hero: Unit, amount: int) -> void:
	hero.mute_left = 0.0
	_restore_health(hero, amount)

func _restore_health(hero: Unit, amount: int) -> void:
	var restored := mini(hero.max_hp - hero.hp, amount)
	if restored > 0:
		hero.hp += restored
		_show_number(hero.at - Vector2(0, _height(hero) * 0.70), "+%d" % restored, Color("#e3ffd2"), 0.85)

func bell_attack_name() -> String:
	if is_third_bell:
		return "셋째 종"
	if is_drywell_gate:
		return "봉쇄 파동"
	if is_north_lighthouse:
		return "등대 파동"
	if is_west_warning_guard:
		return "망루 파동"
	return "회수 파동" if is_central_tide else BELL_ATTACK_NAME

func _step_bell(dt: float) -> void:
	var keeper := foes[0]
	if keeper.hp <= 0:
		bell.cancel()
		return
	match bell.step(dt, keeper.frozen <= 0.0):
		BellAttack.Transition.BEGINS:
			if is_drywell_gate:
				bell.lights = DRYWELL_NEAR_LIGHTS if drywell_safe_near else DRYWELL_FAR_LIGHTS
				drywell_safe_near = not drywell_safe_near
			keeper.warning = 0.0
			keeper.cancel_attack()
			cue.emit("셋째 종 · 충전을 끊거나 밝은 곳으로 피하세요." if is_third_bell else
				"%s · 공격을 집중하거나 밝은 곳으로 피하세요." % bell_attack_name())
			sound.emit("bell_charge")
		BellAttack.Transition.RINGS:
			if is_third_bell:
				third_warning_releases += 1
			keeper.show_impact(Vector2.ZERO)
			keeper.attack_wait = maxf(keeper.attack_wait, 1.6)
			var attack_source := "%s · %s" % [keeper.info.name, bell_attack_name()]
			for hero in heroes:
				if hero.hp > 0 and not bell.in_light(hero.at):
					if hero == heroes[focus]:
						_dodge_attack_target = null
					_deal(hero, BellAttack.TOLL_DAMAGE, attack_source)
			_burst(keeper.at, 410.0, Color("#c79cfb"), 0.70)
			cue.emit("셋째 종이 울렸습니다. 다음 충전을 끊으세요." if is_third_bell else (
				"%s이 지나갔습니다." % bell_attack_name() if is_central_tide or is_north_lighthouse or is_west_warning_guard or is_drywell_gate else "망각의 종이 울렸습니다."))
			sound.emit("bell_toll")

func can_seek_bell_light() -> bool:
	if bell == null or resolved or bell.charge_left <= 0.0:
		return false
	var hero := heroes[focus]
	return hero.hp > 0 and not bell.in_light(hero.at)

func seek_bell_light() -> bool:
	if not can_seek_bell_light():
		return false
	_move_to_bell_light(bell.refuge_entry(heroes[focus].at))
	return true

func _move_to_bell_light(light: Vector2) -> void:
	var previous_target := order_target if order_target != null else _dodge_attack_target
	_move_to(light)
	if bell.charge_left > 0.0 and previous_target != null and previous_target.hp > 0:
		_dodge_attack_target = previous_target
		_dodge_destination_safe = true

func is_escort_blocker(foe: Unit) -> bool:
	if escort == null or escort.hp <= 0 or resolved or foe.ally or foe.hp <= 0:
		return false
	if escort.arrived():
		return escort.leg == 0
	if is_third_evacuation and foe.frozen > 0.0:
		return false
	return escort.at.distance_to(foe.at) <= EscortWagon.THREAT_DISTANCE

func nearest_escort_blocker() -> Unit:
	if escort == null or not outer_escort_started or resolved or escort.hp <= 0:
		return null
	var closest: Unit
	var distance_squared := INF
	for foe in foes:
		if not is_escort_blocker(foe):
			continue
		var distance := escort.at.distance_squared_to(foe.at)
		if distance < distance_squared:
			closest = foe
			distance_squared = distance
	return closest

func _step_escort(dt: float) -> void:
	if escort.hp <= 0:
		_finish(false)
		return
	if requires_escort_order() and not outer_escort_started:
		escort.motion = EscortWagon.Motion.NEEDS_GUARD
		return
	if escort_resume_after_attack and (order_target == null or order_target.hp <= 0):
		escort_resume_after_attack = false
		order_target = null
		escort_follow = true
	var guard := _nearest(escort.at, heroes)
	var threat := _nearest(escort.at, foes)
	var blocked := nearest_escort_blocker() != null if is_third_evacuation else (threat != null and is_escort_blocker(threat))
	escort.step(dt, guard != null and escort.at.distance_to(guard.at) <= EscortWagon.GUARD_DISTANCE, blocked)
	if escort.arrived():
		if escort.leg == 1:
			_finish(true)
		elif threat == null:
			escort.leg = 1
			wave = 2
			if is_shelter_escort:
				_spawn_group(SHELTER_ESCORT_GROUPS[1])
			elif is_salt_cargo_escort:
				_spawn_group(SALT_CARGO_ESCORT_GROUPS[1])
			elif is_stoneshade_mail:
				_spawn_group(STONESHADE_ESCORT_GROUPS[1])
			elif is_yeonhui_escort:
				_spawn_group(YEONHUI_ESCORT_GROUPS[1])
			elif is_buoy_escort:
				_spawn_group(BUOY_ESCORT_GROUPS[1])
			elif is_rill_dispatch:
				_spawn_group(RILL_ESCORT_GROUPS[1])
			elif is_outer_mail:
				_spawn_group(OUTER_ESCORT_GROUPS[1])
			elif is_third_evacuation:
				_spawn_group(THIRD_EVACUATION_SUPPORT)
			else:
				_spawn_group(ESCORT_GROUPS[1])
			if is_buoy_escort:
				cue.emit("앞에는 검표수호기, 뒤에는 사수입니다. 부표선을 지키세요.")
			elif is_stoneshade_mail or is_yeonhui_escort or is_salt_cargo_escort:
				cue.emit("앞에는 검표수호기, 뒤에는 사수입니다. 수레를 지키세요.")
			elif is_third_evacuation:
				cue.emit("종지기 수호기가 길을 막습니다. 피난 수레를 지키세요.")
			else:
				cue.emit("중간 길목을 통과했습니다. 앞쪽에서 검표수호기가 옵니다." if requires_escort_order() else "중간 길목을 통과했습니다. 앞쪽에서 추격대가 옵니다.")

func _hit_escort(power: int, attack_source: String) -> void:
	var amount := escort.hurt(power)
	if escort.hp <= 0:
		wagon_defeating_attack = attack_source
	_show_number(escort.at - Vector2(0, 64), str(amount), Color("#ffb293"), 0.56)
	cue.emit(wagon_name() + "가 공격받고 있습니다.")

func is_postal_escort() -> bool:
	return is_outer_mail or is_rill_dispatch or is_stoneshade_mail or is_yeonhui_escort

func requires_escort_order() -> bool:
	return is_postal_escort() or is_shelter_escort or is_salt_cargo_escort or is_buoy_escort or is_third_evacuation

func wagon_name() -> String:
	if is_buoy_escort:
		return "부표선"
	if is_yeonhui_escort:
		return "연희의 수레"
	if is_shelter_escort:
		return "물 수레"
	if is_salt_cargo_escort:
		return "보급 수레"
	return "우편 수레" if is_postal_escort() else "피난 수레"

func follow_wagon() -> void:
	if escort == null or resolved:
		return
	var starting_evacuation := is_third_evacuation and not outer_escort_started
	order_target = null
	goal_active = false
	range_slot = -1
	if requires_escort_order():
		outer_escort_started = true
	escort_resume_after_attack = false
	escort_follow = true
	if starting_evacuation:
		cue.emit("지정한 적을 쓰러뜨리면 수레 곁으로 돌아갑니다.")

func order(point: Vector2) -> FieldOrder:
	if resolved:
		return FieldOrder.IGNORED
	if range_slot >= 0:
		cast(range_slot, point)
		return FieldOrder.INTERACTION
	var enemy: Unit
	if escort != null:
		if _wagon_badge().grow(8).has_point(point):
			follow_wagon()
			return FieldOrder.INTERACTION
		if _wagon_rect().grow(8).has_point(point):
			enemy = _hit_enemy_plate(point, true)
			if enemy == null:
				follow_wagon()
				return FieldOrder.INTERACTION
	for index in seals.size():
		var seal := _seal_point(index)
		var watcher := _lamp_attack_target(index)
		if watcher != null and _displayed_seal_badge(index).grow(4.0).has_point(point):
			order_attack(watcher)
			return FieldOrder.ATTACK
		if seals[index] and _canal_seal_badge(seal).has_point(point):
			enemy = _hit_enemy_plate(point)
			if enemy == null:
				_approach_seal(index)
				return FieldOrder.INTERACTION
			break
	var refuge := Vector2.INF
	if bell != null:
		for light: Vector2 in bell.lights:
			if _light_badge(light).grow(9).has_point(point):
				refuge = light
				break
	if enemy == null and refuge == Vector2.INF:
		enemy = _hit_enemy(point)
	if enemy != null:
		order_attack(enemy)
		return FieldOrder.ATTACK
	for index in seals.size():
		var seal := _seal_point(index)
		if seals[index] and Rect2(seal - Vector2(58, 63), Vector2(116, 89)).has_point(point):
			_approach_seal(index)
			return FieldOrder.INTERACTION
	if refuge != Vector2.INF:
		_move_to_bell_light(refuge)
		return FieldOrder.INTERACTION
	return FieldOrder.MOVE if move_on_ground(point) else FieldOrder.IGNORED

func move_on_ground(point: Vector2, continuing_drag := false) -> bool:
	if resolved or range_slot >= 0 or heroes[focus].hp <= 0 or not _ground().has_point(point):
		return false
	var resume_target: Unit
	var warning_number := -1
	var safe_destination := false
	if is_boss:
		var golem := foes[0]
		var warning_active := golem.hp > 0 and golem.warning > 0.0 and golem.frozen <= 0.0
		safe_destination = not warning_active or _oval_distance(_clamp(point), golem.warning_at) > golem.warning_radius + 3.0
		if continuing_drag and _dodge_attack_target != null and _dodge_attack_target.hp > 0:
			resume_target = _dodge_attack_target
			warning_number = _dodge_warning_number
		elif (order_target != null and order_target.hp > 0 and warning_active
				and _warning_area_contains(golem, heroes[focus].at)):
			resume_target = order_target
			warning_number = golem.attacks
	_move_to(point)
	_dodge_attack_target = resume_target
	_dodge_warning_number = warning_number
	_dodge_destination_safe = safe_destination
	return true

func counterattack_pending() -> bool:
	return _dodge_destination_safe and _dodge_attack_target != null and _dodge_attack_target.hp > 0

func order_attack(enemy: Unit, resume_escort := false) -> void:
	if enemy == _first_frost_target:
		_first_frost_target = null
	_dodge_attack_target = null
	order_target = enemy
	goal_active = false
	seal_order = -1
	_archive_resume_seal = -1
	escort_resume_after_attack = outer_escort_started and (is_third_evacuation or (is_salt_cargo_escort and resume_escort))
	escort_follow = false

func _move_to(destination: Vector2) -> void:
	_dodge_attack_target = null
	order_target = null
	seal_order = -1
	_archive_resume_seal = -1
	escort_resume_after_attack = false
	escort_follow = false
	goal = _clamp(destination)
	goal_active = true

func seal_count() -> int:
	return seals.count(true)

func archive_bell_missed() -> bool:
	return is_nameless_archive and clock >= ARCHIVE_BELL_LIMIT and seal_count() > 0

static func archive_seal_name(index: int) -> String:
	return "위쪽 봉인" if index == 0 else "아래쪽 봉인"

static func tide_lamp_side(index: int) -> String:
	return "위쪽" if index == 0 else "아래쪽"

func seal_shortcut_target() -> int:
	if seals.is_empty() or resolved or heroes[focus].hp <= 0:
		return -1
	if archive_seal_resume_pending():
		return _archive_resume_seal
	return seal_order if seal_order >= 0 else _nearest_seal(is_tide or is_ferry)

func archive_seal_resume_pending() -> bool:
	return _archive_resume_seal >= 0 and seals[_archive_resume_seal]

func archive_seal_resume_blocked() -> bool:
	return archive_seal_resume_pending() and (goal_active or _round_path_threat(_seal_approach(_archive_resume_seal)) != null)

func seek_nearest_seal() -> bool:
	if seal_order >= 0 or archive_seal_resume_blocked():
		return false
	var nearest := seal_shortcut_target()
	if nearest < 0:
		return false
	_approach_seal(nearest)
	return true

func coastal_lamp_route() -> LampRoute:
	var nearest := _nearest_seal()
	if nearest < 0:
		return LampRoute.NO_LAMPS
	if _lamp_path_clear(_seal_approach(nearest)):
		return LampRoute.NEAREST
	return LampRoute.ALTERNATE if _nearest_seal(true, nearest) >= 0 else LampRoute.BLOCKED

func can_stop_waterway_move() -> bool:
	if resolved or range_slot >= 0 or not goal_active:
		return false
	var hero := heroes[focus]
	if hero.hp <= 0:
		return false
	if is_ferry:
		return _round_path_threat(goal, 1) != null and _ferry_escape_path_clear(hero.at)
	if is_nameless_archive:
		return incoming_attack(hero) == null and movement_route_threat() != null
	return is_tide and not _lamp_path_clear(goal) and _lamp_path_clear(hero.at)

func stop_waterway_move() -> bool:
	if not can_stop_waterway_move():
		return false
	if is_nameless_archive and seal_order >= 0:
		_archive_resume_seal = seal_order
	goal_active = false
	seal_order = -1
	return true

func tide_escape_destination() -> Vector2:
	if not is_tide or resolved or range_slot >= 0:
		return Vector2.INF
	var hero := heroes[focus]
	var warning := incoming_attack(hero)
	if warning == null or (goal_active and _lamp_path_clear(goal)):
		return Vector2.INF
	return _round_warning_escape(hero, warning, _ground())

func evade_tide_attack() -> bool:
	return _evade_and_keep_target(tide_escape_destination())

func archive_escape_destination() -> Vector2:
	if not is_nameless_archive or resolved or range_slot >= 0:
		return Vector2.INF
	var hero := heroes[focus]
	var warning := incoming_attack(hero)
	if warning == null or (goal_active and _round_warning_path_clear(hero, goal)):
		return Vector2.INF
	return _round_warning_escape(hero, warning, _ground())

func evade_archive_attack() -> bool:
	var destination := archive_escape_destination()
	var interrupted_seal := seal_order if seal_order >= 0 else _archive_resume_seal
	if destination == Vector2.INF or not move_on_ground(destination):
		return false
	_archive_resume_seal = interrupted_seal
	return true

func ferry_escape_destination(lamp_route := LampRoute.UNCHECKED) -> Vector2:
	if not is_ferry or resolved or range_slot >= 0:
		return Vector2.INF
	if lamp_route == LampRoute.UNCHECKED:
		lamp_route = coastal_lamp_route()
	if lamp_route == LampRoute.NEAREST or lamp_route == LampRoute.ALTERNATE:
		return Vector2.INF
	var hero := heroes[focus]
	if hero.hp <= 0 or _lamp_path_clear(goal if goal_active else hero.at):
		return Vector2.INF
	if goal_active and FERRY_FIELD.has_point(hero.at) and _ferry_escape_path_clear(hero.at):
		return hero.at
	var attacker := foes[0]
	var lane := attacker.warning_lane
	var candidates: Array[Vector2] = []
	if lane.has_area():
		candidates.assign([Vector2(hero.at.x, lane.position.y - 6.0), Vector2(hero.at.x, lane.end.y + 6.0)])
	else:
		var origin := attacker.warning_at
		var radius := attacker.warning_radius + 6.0
		var radial := (origin.direction_to(hero.at) * Vector2(1.0, 1.45)).normalized()
		for direction: Vector2 in [radial, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			candidates.append(origin + direction * Vector2(radius, radius / 1.45))
	var reach := float(hero.info.speed) * maxf(0.0, attacker.warning - MAX_STEP_SECONDS)
	var reach_squared := reach * reach
	var best := _nearest_ferry_escape(hero, candidates, reach_squared)
	if best != Vector2.INF or not lane.has_area():
		return best

	var diagonal: Array[Vector2] = []
	for exit_point in candidates:
		var vertical := exit_point.y - hero.at.y
		var max_side := sqrt(maxf(0.0, reach_squared - vertical * vertical))
		if max_side <= 0.0 or not FERRY_FIELD.has_point(exit_point):
			continue
		for offset: float in [24.0, 48.0, 72.0, 96.0, max_side]:
			var dx := minf(offset, max_side)
			diagonal.append(Vector2(maxf(FERRY_FIELD.position.x, exit_point.x - dx), exit_point.y))
			diagonal.append(Vector2(minf(FERRY_FIELD.end.x - 1.0, exit_point.x + dx), exit_point.y))
			if dx == max_side:
				break
	return _nearest_ferry_escape(hero, diagonal, reach_squared)

func _nearest_ferry_escape(hero: Unit, candidates: Array[Vector2], reach_squared: float) -> Vector2:
	var best_distance := reach_squared
	var best := Vector2.INF
	for point in candidates:
		var distance := hero.at.distance_squared_to(point)
		if distance <= best_distance and FERRY_FIELD.has_point(point) and _ferry_escape_path_clear(point):
			best = point
			best_distance = distance
	return best

func _ferry_escape_path_clear(destination: Vector2) -> bool:
	# Movement stops within two ground units of the goal, which is three on the oval's Y scale.
	return _lamp_path_clear(destination) and _round_path_threat(destination, 1, 3.0) == null

func evade_ferry_attack() -> bool:
	return _evade_and_keep_target(ferry_escape_destination())

func _evade_and_keep_target(destination: Vector2) -> bool:
	if destination == Vector2.INF:
		return false
	var previous_target := order_target if order_target != null else _dodge_attack_target
	if not move_on_ground(destination):
		return false
	if previous_target != null and previous_target.hp > 0:
		_dodge_attack_target = previous_target
		_dodge_destination_safe = true
	return true

func _nearest_seal(avoid_warnings := false, excluded := -1) -> int:
	var nearest := -1
	var best_distance := INF
	var at := heroes[focus].at
	for index in seals.size():
		if not seals[index] or index == excluded:
			continue
		var approach := _seal_approach(index)
		if avoid_warnings and not _lamp_path_clear(approach):
			continue
		var distance := at.distance_squared_to(approach)
		if distance < best_distance:
			nearest = index
			best_distance = distance
	return nearest

func _lamp_path_clear(destination: Vector2) -> bool:
	if is_tide:
		return _round_path_threat(destination) == null
	if not is_ferry:
		return _incoming_attack_at(destination, true) == null
	var attacker := foes[0]
	if attacker.hp <= 0 or attacker.warning <= 0.0 or attacker.frozen > 0.0:
		return true
	var hero := heroes[focus]
	var at_impact := hero.at.move_toward(_clamp(destination), float(hero.info.speed) * attacker.warning)
	return not attacker.warning_lane.has_point(at_impact) if attacker.warning_lane.has_area() else (
		not _warning_area_contains(attacker, at_impact))

func movement_route_threat() -> Unit:
	if resolved or heroes[focus].hp <= 0:
		return null
	if is_lookout:
		return lookout_water_threat()
	if not goal_active:
		return null
	if is_old_drain:
		var lane := active_war_lane()
		var hero := heroes[focus]
		var at_impact := hero.at.move_toward(goal, float(hero.info.speed) * foes[0].warning)
		return foes[0] if in_war_lane(at_impact, lane) else null
	if is_dyke:
		return _dyke_path_threat(goal)
	if is_tide or is_nameless_archive:
		return _round_path_threat(goal)
	if is_ferry:
		var shot := _round_path_threat(goal, 1)
		var keeper := foes[0]
		if (shot == null or keeper.warning <= shot.warning) and not _lamp_path_clear(goal):
			return keeper
		return shot
	return null

func _round_path_threat(destination: Vector2, first_foe := 0, clearance := 0.0) -> Unit:
	var hero := heroes[focus]
	var target := _clamp(destination)
	var speed := float(hero.info.speed)
	var threat: Unit
	for index in range(first_foe, foes.size()):
		var foe := foes[index]
		if foe.hp <= 0 or foe.frozen > 0.0 or foe.warning <= 0.0 or (threat != null and foe.warning >= threat.warning):
			continue
		var at_impact := hero.at.move_toward(target, speed * foe.warning)
		if _oval_distance(at_impact, foe.warning_at) <= foe.warning_radius + clearance:
			threat = foe
	return threat

func _seal_approach(index: int) -> Vector2:
	return _seal_point(index) + Vector2(-18, 13)

func _seal_point(index: int) -> Vector2:
	if is_name_vault:
		return NAME_VAULT_SEALS[index]
	if is_warehouse:
		return ARCHIVE_SEALS[index] if is_nameless_archive else WAREHOUSE_SEALS[index]
	if is_north_quay:
		return NORTH_QUAY_SEALS[index]
	if is_ferry:
		return FERRY_LAMPS[index]
	if is_sodam_supply_gate:
		return SODAM_SUPPLY_LAMPS[index]
	return TIDE_LAMPS[index] if is_tide else CANAL_SEALS[index]

func _tide_lamp_index(unit: Unit) -> int:
	if not is_tide or unit.ally:
		return -1
	var index := foes.find(unit)
	return index if index < seals.size() else -1

func tide_watcher_protected(unit: Unit) -> bool:
	var lamp := _tide_lamp_index(unit)
	return lamp >= 0 and seals[lamp]

func ferry_damage_percent() -> int:
	return [100, 55, 25][seal_count()]

func lookout_protects(unit: Unit, source_at := Vector2.INF) -> bool:
	if not is_lookout or unit != foes[1] or unit.hp <= 0:
		return false
	var guard := foes[0]
	return (guard.hp > 0 and guard.frozen <= 0.0 and clock >= _lookout_open_until
		and unit.at.x >= guard.at.x + LOOKOUT_COVER_DEPTH
		and absf(unit.at.y - guard.at.y) <= LOOKOUT_COVER_WIDTH
		and (source_at == Vector2.INF or source_at.x < guard.at.x + LOOKOUT_COVER_DEPTH))

func lookout_flank_destination() -> Vector2:
	if not is_lookout or resolved or range_slot >= 0:
		return Vector2.INF
	var hero := heroes[focus]
	var watcher := foes[1]
	if hero.hp <= 0 or not lookout_protects(watcher, hero.at):
		return Vector2.INF
	if goal_active and not lookout_protects(watcher, goal):
		return Vector2.INF
	var guard := foes[0]
	var x := minf(guard.at.x + LOOKOUT_FLANK_OFFSET.x, LOOKOUT_FIELD.end.x - 2.0)
	var best := Vector2.INF
	var distance := INF
	for side: float in [-1.0, 1.0]:
		var y := clampf(guard.at.y + side * LOOKOUT_FLANK_OFFSET.y, LOOKOUT_FIELD.position.y + 2.0, LOOKOUT_FIELD.end.y - 2.0)
		var point := Vector2(x, y)
		var travel := hero.at.distance_squared_to(point)
		if travel < distance and not lookout_protects(watcher, point) and _round_warning_path_clear(hero, point):
			best = point
			distance = travel
	return best

func _round_warning_path_clear(hero: Unit, destination: Vector2) -> bool:
	var speed := float(hero.info.speed)
	# The impact may resolve one simulation step after the projected position.
	var margin := speed * MAX_STEP_SECONDS * 1.45
	for foe in foes:
		if foe.hp <= 0 or foe.frozen > 0.0 or foe.warning <= 0.0:
			continue
		var at_impact := hero.at.move_toward(destination, speed * foe.warning)
		if _warning_area_contains(foe, destination) or _oval_distance(at_impact, foe.warning_at) <= foe.warning_radius + margin:
			return false
	return true

func seek_lookout_flank() -> bool:
	var destination := lookout_flank_destination()
	return destination != Vector2.INF and move_on_ground(destination)

func lookout_water_threat() -> Unit:
	if not is_lookout or resolved:
		return null
	var hero := heroes[focus]
	if hero.hp <= 0:
		return null
	var speed := float(hero.info.speed)
	var warning: Unit
	for watcher in [foes[1], foes[2]]:
		if watcher.hp <= 0 or watcher.frozen > 0.0 or watcher.warning <= 0.0 or (warning != null and watcher.warning >= warning.warning):
			continue
		var at_impact := hero.at.move_toward(goal, speed * watcher.warning) if goal_active else hero.at
		if _warning_area_contains(watcher, at_impact):
			warning = watcher
	return warning

func lookout_escape_destination() -> Vector2:
	if range_slot >= 0:
		return Vector2.INF
	var warning := lookout_water_threat()
	if warning == null:
		return Vector2.INF
	var hero := heroes[focus]
	if goal_active and LOOKOUT_FIELD.has_point(hero.at) and _round_warning_path_clear(hero, hero.at):
		return hero.at
	return _round_warning_escape(hero, warning, LOOKOUT_FIELD)

func _round_warning_escape(hero: Unit, warning: Unit, field: Rect2) -> Vector2:
	var speed := float(hero.info.speed)
	var outward := (warning.warning_at.direction_to(hero.at) * Vector2(1, 1.45)).normalized()
	if outward == Vector2.ZERO:
		outward = Vector2.LEFT
	var best := Vector2.INF
	var distance := INF
	for direction in 8:
		var offset := outward.rotated(direction * TAU / 8.0) * Vector2(1, 1.0 / 1.45)
		var point := warning.warning_at + offset * (warning.warning_radius + speed * MAX_STEP_SECONDS * 1.45 + 4.0)
		var travel := hero.at.distance_squared_to(point)
		if travel < distance and field.has_point(point) and _round_warning_path_clear(hero, point):
			best = point
			distance = travel
	return best

func evade_lookout_water_shot() -> bool:
	var destination := lookout_escape_destination()
	return destination != Vector2.INF and move_on_ground(destination)

func _approach_seal(index: int) -> void:
	_move_to(_seal_approach(index))
	seal_order = index

func _open_seal() -> void:
	var index := seal_order
	var at := _seal_point(index)
	seals[index] = false
	seal_order = -1
	_burst(at, 61.0, UI.GOLD if is_tide or is_ferry else Color("#b0edeb"), 0.74)
	var message: String
	if is_nameless_archive:
		_spawn_group(ARCHIVE_REINFORCEMENTS[index], false)
		if seal_count() == 0:
			archive_letters_secured_at = clock
			message = "편지 원본 확보 · 폐기 중단"
		else:
			message = "봉인 해제 1/2 · 증원 합류"
	elif is_warehouse:
		_spawn_group(WAREHOUSE_REINFORCEMENTS[index], false)
		message = "봉인 해제 %d/2 · 증원이 합류했습니다." % (2 - seal_count())
	elif is_name_vault:
		_spawn_group(NAME_VAULT_REINFORCEMENTS[index], false)
		var threat := "오른쪽 사수" if index == 0 else "왼쪽 등불귀뚜라미"
		message = "봉인 해제 %d/2 · %s 등장" % [2 - seal_count(), threat]
	elif is_north_quay:
		message = "봉인 해제 %d/2 · 수호기가 받는 피해 %d%%" % [2 - seal_count(), 100 - 40 * seal_count()]
	elif is_ferry:
		if seal_count() == 0:
			_deploy_reinforcement()
			message = "수호기 방어 해제 · 수로 감시병 등장"
		else:
			message = "첫 점등 · 수호기가 받는 피해 %d%%" % ferry_damage_percent()
	elif is_tide:
		if seal_count() == 0:
			message = "항로 점등 완료 · 남은 적을 막으세요." if is_sodam_supply_gate else "표지등 두 곳을 밝혔습니다."
		else:
			_deploy_reinforcement()
			if foes[index].hp > 0:
				message = "점등 완료 · %s의 방어가 풀렸습니다." % foes[index].info.name
			else:
				message = "표지등을 밝혔습니다. 남은 표지등으로 이동하세요."
			if is_reed_sluice or is_mist_archive or is_sodam_supply_gate or is_upstream_gate or is_return_post_guard:
				message += " 방패병이 합류했습니다."
	else:
		message = "기억 장막이 걷혔습니다. 회수꾼을 공격하세요." if seal_count() == 0 else "봉인 하나를 해제했습니다. 회수꾼의 장막이 약해집니다."
	if is_tide or is_ferry:
		var shielded := _apply_waterway_marker(heroes[focus])
		if not shielded.is_empty():
			message += " / " + shielded
	cue.emit(message)
	sound.emit("magic")

static func waterway_marker_pending(hero: Unit) -> bool:
	return hero.info.get("coastal_trade_charm") == "waterway_marker" and not hero.waterway_marker_checked

static func waterway_marker_gain(hero: Unit) -> int:
	return maxi(0, int(Equipment.ITEMS.waterway_marker.base) - hero.shield) if waterway_marker_pending(hero) else 0

func _apply_waterway_marker(hero: Unit) -> String:
	if not waterway_marker_pending(hero):
		return ""
	var gained := waterway_marker_gain(hero)
	hero.waterway_marker_checked = true
	var item: Dictionary = Equipment.ITEMS.waterway_marker
	if gained <= 0:
		return ""
	hero.shield += gained
	_record_coastal_gear_trigger(item.name)
	_show_number(hero.at - Vector2(0, 66), "보호막 +%d" % gained, Color("#bde5ff"), 0.85)
	return "%s · %s 보호막 +%d" % [item.name, hero.info.name, gained]

func select(index: int, manual := true) -> void:
	if resolved or heroes[index].hp <= 0:
		return
	if manual:
		last_selected_hero = index
	if focus == index:
		return
	_dodge_attack_target = null
	focus = index
	range_slot = -1
	goal_active = false
	seal_order = -1
	_archive_resume_seal = -1
	focus_changed.emit()

func preview(slot: int) -> void:
	if not resolved and heroes[focus].skill_ready(slot):
		range_slot = slot
		aim_cursor = Vector2.INF

func preview_at_enemy(enemy: Unit) -> void:
	if aim_enemy != enemy or aim_cursor != enemy.at:
		aim_cursor = enemy.at
		aim_enemy = enemy
		queue_redraw()

func _has_aim_destination() -> bool:
	return aim_cursor != Vector2.INF and (aim_enemy == null or aim_enemy.hp > 0)

func can_aim_support() -> bool:
	return _has_ready_aim() and heroes[focus].info.skills[range_slot].kind in SUPPORT_SKILLS

func can_aim_attack() -> bool:
	return _has_ready_aim() and heroes[focus].info.skills[range_slot].kind not in SUPPORT_SKILLS

func _has_ready_aim() -> bool:
	return not resolved and range_slot >= 0 and heroes[focus].skill_ready(range_slot)

func aim_reaches(point: Vector2) -> bool:
	var caster := heroes[focus]
	return caster.at.distance_to(point) <= float(caster.info.skills[range_slot].reach)

func support_aim_reaches(ally: Unit) -> bool:
	var caster := heroes[focus]
	var skill: Dictionary = caster.info.skills[range_slot]
	return ally.hp > 0 and aim_reaches(ally.at) and (skill.kind != "hymn" or _ground().has_point(ally.at))

func aim_feedback() -> String:
	if resolved or range_slot < 0 or not _has_aim_destination():
		return ""
	var unit := heroes[focus]
	if not unit.skill_ready(range_slot):
		return ""
	var skill: Dictionary = unit.info.skills[range_slot]
	var aim := _skill_aim(unit, skill, aim_cursor, false, aim_enemy)
	if not aim.error.is_empty():
		return aim.error
	var count: int = aim.targets.size()
	var group := "동료" if skill.kind in SUPPORT_SKILLS else "적"
	var coverage := "%s %d명" % [group, count] if count > 0 else "설치 가능"
	if aim.has("guard_gains"):
		coverage = _guard_coverage(aim)
	elif aim.has("heal_gains"):
		coverage = _heal_coverage(aim.heal_gains)
	if aim.has("interrupts"):
		coverage += " · 공격 중단 %d명" % aim.interrupts.size()
	if aim.has("spread_target"):
		coverage += " · 분산 %s +%d" % [aim.spread_target.info.name, aim.spread_gain]
	return "%s · %s · 손을 떼어 사용" % [skill.name, coverage]

func _guard_coverage(aim: Dictionary) -> String:
	var gains: Dictionary = aim.guard_gains
	if gains.is_empty():
		return "보호막 유지 · 맹세 연계 준비"
	if gains.size() == 1:
		var recipient: Unit = gains.keys()[0]
		return "%s 보호막 +%d" % [recipient.info.name, gains[recipient]]
	return "보호막 %d명 · 최대 +%d" % [gains.size(), aim.guard_max_gain]

func _heal_coverage(gains: Dictionary) -> String:
	if gains.size() == 1:
		var recipient: Unit = gains.keys()[0]
		return "%s 체력 +%d" % [recipient.info.name, gains[recipient]]
	return "회복 %d명 · 최대 +%d" % [gains.size(), gains.values().max()]

func _quick_support_center(caster: Unit, reach: float, radius: float, candidates: Array[Unit]) -> Vector2:
	var center := Vector2.INF
	var has_direct_target := false
	var lowest_fraction := 1.0
	var nearest_distance := INF
	for hero in candidates:
		var distance := caster.at.distance_to(hero.at)
		var directly_reachable := distance <= reach
		if has_direct_target and not directly_reachable:
			continue
		var candidate := hero.at
		if not directly_reachable:
			# Leave a small margin so rounding cannot put the aim center outside its range.
			candidate = caster.at.move_toward(hero.at, maxf(0.0, reach - 0.01))
			if _oval_distance(hero.at, candidate) > radius:
				continue
		var fraction := float(hero.hp) / hero.max_hp
		if (directly_reachable and not has_direct_target) or fraction < lowest_fraction \
				or (is_equal_approx(fraction, lowest_fraction) and distance < nearest_distance):
			center = candidate
			has_direct_target = directly_reachable
			lowest_fraction = fraction
			nearest_distance = distance
	return center

func _interruptible_attack_time(foe: Unit, kind: String) -> float:
	if kind == "freeze" and _is_bell_attack(foe):
		return bell.charge_left
	if kind == "dash" and is_ferry and not foe.warning_lane.has_area():
		return INF
	return foe.warning if foe.warning > 0.0 else INF

func ferry_interrupt_slot(caster: Unit) -> int:
	var boss := _ferry_wave_source()
	if boss == null:
		return -1
	var distance := caster.at.distance_to(boss.at)
	for slot in caster.info.skills.size():
		if caster.skill_ready(slot) and _skill_reaches_ferry_wave(caster.info.skills[slot], distance):
			return slot
	return -1

func _ferry_wave_source() -> Unit:
	if not is_ferry or resolved:
		return null
	var boss := foes[0]
	return boss if boss.hp > 0 and boss.warning > 0.0 and boss.warning_lane.has_area() else null

func _skill_reaches_ferry_wave(skill: Dictionary, distance: float) -> bool:
	return (skill.kind == "dash" or skill.kind in INTERRUPT_SKILLS) and distance <= float(skill.reach)

func _quick_interrupt_target(caster: Unit, reach: float, kind: String) -> Unit:
	var target: Unit
	var soonest := INF
	var nearest_distance := INF
	for foe in foes:
		if foe.hp <= 0:
			continue
		var remaining := _interruptible_attack_time(foe, kind)
		if remaining == INF or remaining > soonest:
			continue
		var distance := caster.at.distance_to(foe.at)
		if distance <= reach and (remaining < soonest or distance < nearest_distance):
			target = foe
			soonest = remaining
			nearest_distance = distance
	return target

func _skill_aim(unit: Unit, skill: Dictionary, point: Vector2, quick := false, exact_enemy: Unit = null,
		current_plates: Variant = null) -> Dictionary:
	var kind: String = skill.kind
	var support := kind in SUPPORT_SKILLS
	var center := point
	var target: Unit
	var keep_order := false
	if quick and kind == "heal" and point == Vector2.INF:
		var wounded := heroes.filter(func(hero: Unit) -> bool: return hero.hp > 0 and hero.hp < hero.max_hp)
		if wounded.is_empty():
			return {"center": unit.at, "error": "회복이 필요한 동료가 없습니다."}
		center = _quick_support_center(unit, float(skill.reach), float(skill.radius), wounded)
		if center == Vector2.INF:
			return {"center": unit.at, "error": "빠른 회복이 닿지 않습니다. 동료에게 더 가까이 가세요."}
	elif kind == "hymn":
		if point == Vector2.INF:
			center = unit.at
		elif not _ground().has_point(point):
			return {"center": center, "error": "이동할 수 있는 바닥을 고르세요."}
	elif support:
		if point == Vector2.INF:
			center = unit.at
			if quick and kind == "guard" and unit.info.id != "cain":
				var shield := int(skill.damage)
				var radius := float(skill.radius)
				var candidates := heroes.filter(func(ally: Unit) -> bool: return ally.hp > 0 and ally.shield < shield)
				if not candidates.any(func(ally: Unit) -> bool: return _oval_distance(ally.at, unit.at) <= radius):
					var redirected := _quick_support_center(unit, float(skill.reach), radius, candidates)
					if redirected != Vector2.INF:
						center = redirected
	elif exact_enemy != null:
		target = exact_enemy
		center = exact_enemy.at
	else:
		var wave_target := _ferry_wave_source() if quick and point == Vector2.INF else null
		var starfall := starfall_source() if quick and point == Vector2.INF and kind == "disrupt" and unit.info.id == "tio" else null
		if wave_target != null and _skill_reaches_ferry_wave(skill, unit.at.distance_to(wave_target.at)):
			target = wave_target
			keep_order = counterattack_pending() or (order_target != null and order_target.hp > 0)
		elif can_interrupt_starfall(starfall):
			target = starfall
		elif order_target != null and order_target.hp > 0:
			target = order_target
		elif quick and point == Vector2.INF and kind in INTERRUPT_SKILLS:
			target = _quick_interrupt_target(unit, float(skill.reach), kind)
		if target == null:
			target = _nearest(unit.at, foes)
		if point == Vector2.INF:
			center = target.at if target != null else Vector2.INF
		else:
			var picked := _hit_enemy(point, current_plates)
			if picked != null:
				target = picked
				center = picked.at
	if center == Vector2.INF:
		return {"center": center, "error": "스킬을 쓸 적이 필요합니다."}
	if unit.at.distance_to(center) > float(skill.reach):
		return {"center": center, "error": "사거리 밖입니다. 더 가까운 위치를 고르세요.", "out_of_range": true}
	if is_sequel and kind == "dash" and _sequel_dash_blocked(unit.at, _clamp(center + center.direction_to(unit.at) * 48)):
		return {"center": center, "error": "봉인된 통로를 넘어 돌진할 수 없습니다."}
	var targets := _within(center, float(skill.radius), heroes if support else foes)
	var error := ""
	if targets.is_empty() and kind != "hymn":
		error = "효과 범위 안에 동료가 없습니다." if support else "효과 범위 안에 적이 없습니다."
	var aim := {"center": center, "target": target, "targets": targets, "error": error}
	if keep_order:
		aim["keep_order"] = true
	if kind in INTERRUPT_SKILLS or (kind == "dash" and is_ferry):
		aim.interrupts = targets.filter(func(foe: Unit) -> bool:
			return _interruptible_attack_time(foe, kind) < INF)
	if kind == "guard":
		var gains := {}
		var maximum := 0
		var shield := int(skill.damage)
		for ally in targets:
			var gain := shield - ally.shield
			if gain > 0:
				gains[ally] = gain
				maximum = maxi(maximum, gain)
		aim["guard_gains"] = gains
		aim["guard_max_gain"] = maximum
		if gains.is_empty() and not targets.is_empty() and unit.info.id != "cain":
			aim.error = "보호막 증가 없음" if quick else "보호막 증가 없음 · 다른 위치를 고르세요."
		var spread_amount := int(skill.get("shield_spread_amount", 0))
		if spread_amount > 0 and not unit.shield_spread_checked and not gains.is_empty():
			var recipient := _spread_shield_target(targets, spread_amount)
			if recipient != null:
				aim["spread_target"] = recipient
				aim["spread_gain"] = spread_amount - recipient.shield
	elif kind == "heal":
		var gains := {}
		var power := int(skill.damage)
		for ally in targets:
			var gain := mini(ally.max_hp - ally.hp, power)
			if gain > 0:
				gains[ally] = gain
		aim["heal_gains"] = gains
		if gains.is_empty() and not targets.is_empty():
			aim.error = "범위 안에 회복이 필요한 동료 없음 · 위치를 다시 고르세요."
	return aim

func quick_cast(slot: int) -> bool:
	return cast(slot, Vector2.INF, true)

func prepare_coastal_supply(id: String) -> void:
	if (is_dyke or is_tide or is_lookout or is_ferry) and COASTAL_SUPPLIES.has(id):
		coastal_supply = id
		coastal_supply_used = false

func coastal_supply_gain(hero: Unit) -> int:
	if hero.hp <= 0:
		return 0
	match coastal_supply:
		"bandage":
			return clampi(hero.max_hp - hero.hp, 0, roundi(hero.max_hp * BANDAGE_HEALTH_FRACTION))
		"oil":
			return maxi(0, OIL_SHIELD - hero.shield)
	return 0

func coastal_supply_recipient() -> Unit:
	var active := heroes[focus]
	if coastal_supply != "bandage" or active.hp != active.max_hp:
		return active
	var lowest: Unit
	for hero in heroes:
		if hero.hp <= 0 or hero.hp * 2 > hero.max_hp:
			continue
		if lowest == null or hero.hp * lowest.max_hp < lowest.hp * hero.max_hp:
			lowest = hero
	return lowest if lowest != null else active

func use_coastal_supply(recipient: Unit = null) -> bool:
	if coastal_supply.is_empty() or coastal_supply_used or resolved or range_slot >= 0:
		return false
	if recipient != null and recipient != coastal_supply_recipient():
		return false
	var hero := recipient if recipient != null else heroes[focus]
	if hero.hp <= 0:
		return false
	var bandage := coastal_supply == "bandage"
	var amount := coastal_supply_gain(hero)
	if amount <= 0:
		cue.emit("체력이 가득합니다. 응급 붕대를 보관했습니다." if bandage else "보호막이 충분합니다. 장막 기름을 보관했습니다.")
		return false
	var effect: String
	if bandage:
		_restore_health(hero, amount)
		effect = "체력 +%d" % amount
	else:
		hero.shield += amount
		effect = "보호막 %d" % hero.shield
	coastal_supply_used = true
	var tint := Color("#c2ffd7") if bandage else Color("#bde5ff")
	_burst(hero.at, 45.0, tint, 0.45)
	var message := "%s · %s %s" % [COASTAL_SUPPLIES[coastal_supply], hero.info.name, effect]
	if bandage:
		var ally_heal := _apply_dawn_knot(hero)
		if not ally_heal.is_empty():
			message += " / " + ally_heal
	cue.emit(message)
	queue_redraw()
	return true

func dawn_knot_target(hero: Unit) -> Unit:
	if hero.info.get("coastal_trade_charm") != "dawn_knot":
		return null
	var reach := float(Equipment.ITEMS.dawn_knot.reach)
	var recipient: Unit
	for ally in heroes:
		if ally == hero or ally.hp <= 0 or ally.hp >= ally.max_hp or hero.at.distance_squared_to(ally.at) > reach * reach:
			continue
		if recipient == null or ally.hp * recipient.max_hp < recipient.hp * ally.max_hp:
			recipient = ally
	return recipient

static func dawn_knot_gain(recipient: Unit) -> int:
	if recipient == null:
		return 0
	return mini(recipient.max_hp - recipient.hp, roundi(recipient.max_hp * Equipment.ITEMS.dawn_knot.fraction))

func _apply_dawn_knot(hero: Unit) -> String:
	var recipient := dawn_knot_target(hero)
	var amount := dawn_knot_gain(recipient)
	if amount <= 0:
		return ""
	var item: Dictionary = Equipment.ITEMS.dawn_knot
	_restore_health(recipient, amount)
	_record_coastal_gear_trigger(item.name)
	_burst(recipient.at, 35.0, Color("#c2ffd7"), 0.45)
	return "%s · %s +%d" % [item.name, recipient.info.name, amount]

func cast_aimed_attack_at(enemy: Unit) -> bool:
	if not can_aim_attack() or not foes.has(enemy) or enemy.hp <= 0:
		return false
	return cast(range_slot, Vector2.INF, false, enemy)

func cast(slot: int, point := Vector2.INF, quick := false, exact_enemy: Unit = null) -> bool:
	return _cast_skill(heroes[focus], slot, point, quick, exact_enemy)

func ferry_companion_interrupt(index: int, slot: int) -> bool:
	if index < 0 or index >= heroes.size() or index == focus or slot < 0 or range_slot >= 0:
		return false
	var hero := heroes[index]
	if ferry_interrupt_slot(hero) != slot:
		return false
	return _cast_skill(hero, slot, Vector2.INF, true, null, true)

func _cast_skill(unit: Unit, slot: int, point: Vector2, quick: bool, exact_enemy: Unit, assisting := false) -> bool:
	if resolved or not unit.skill_ready(slot):
		return false
	var skill: Dictionary = unit.info.skills[slot]
	var kind: String = skill.kind
	var aim := _skill_aim(unit, skill, point, quick, exact_enemy)
	cast_feedback.emit(aim.error)
	if not aim.error.is_empty():
		if quick and not assisting:
			if aim.get("out_of_range", false):
				preview(slot)
			else:
				range_slot = -1
		return false
	var keep_order: bool = assisting or aim.get("keep_order", false)
	if not keep_order:
		_dodge_attack_target = null
	var center: Vector2 = aim.center
	if kind == "hymn":
		hymn_at = center
		hymn_left = HYMN_SECONDS
		hymn_radius = float(skill.radius)
		hymn_power = int(skill.damage)
		hymn_pulses_left = int(HYMN_SECONDS) - 1
		range_slot = -1
		unit.cooldowns[slot] = float(skill.cooldown)
		unit.show_impact(center - unit.at)
		_pulse_hymn()
		sound.emit("hymn")
		return true
	var target: Unit = aim.target
	var targets: Array[Unit] = aim.targets
	var source_at := unit.at
	if kind == "guard" and unit.info.id == "cain":
		oath_left = OATH_SECONDS
	if not assisting:
		range_slot = -1
	unit.cooldowns[slot] = float(skill.cooldown)
	unit.show_impact(center - unit.at)
	if kind == "dash":
		unit.at = _clamp(center + center.direction_to(unit.at) * 48)
		if not assisting:
			goal_active = false
			seal_order = -1
	if kind not in SUPPORT_SKILLS and target != null and not keep_order:
		order_target = target
	var color := HYMN_COLOR if kind == "heal" else (Color("#a1defc") if kind == "freeze" else unit.tint)
	if kind == "guard":
		_apply_guard(unit, skill, aim)
		_burst(center, float(skill.radius), color, 0.58)
		sound.emit("magic")
		return true
	var interrupted := 0
	var relic_uses_before := unit.interrupt_shields_used
	for affected in targets:
		match kind:
			"heal":
				_restore_health(affected, int(aim.heal_gains.get(affected, 0)))
			_:
				if kind == "mark":
					affected.marked = MARK_SECONDS
				if kind == "freeze":
					var was_sweep := is_war_memory and affected.warning_lane.has_area()
					var was_ferry_surge := is_ferry and affected.warning_lane.has_area()
					var was_gate_seal := is_sequel and affected == foes[0] and affected.warning_lane.has_area()
					var was_warehouse_silence := is_warehouse and affected == foes[0] and affected.warning_mutes
					var was_covering := is_lookout and affected == foes[0] and lookout_protects(foes[1])
					if _interrupt_warning(affected, unit, true):
						if was_sweep:
							cue.emit("빙결로 " + _war_sweep_name() + "을 끊었습니다.")
						elif was_ferry_surge:
							cue.emit("빙결로 밀물 파동을 끊었습니다.")
						elif was_gate_seal:
							cue.emit("빙결로 통로 봉인을 끊었습니다.")
						elif was_warehouse_silence:
							cue.emit("빙결로 침묵의 파문을 끊었습니다.")
					affected.frozen = FREEZE_SECONDS
					affected.attack_wait = maxf(affected.attack_wait, FREEZE_SECONDS)
					if was_covering:
						cue.emit("방패병이 얼었습니다. 이제 안쪽 사수를 공격하세요.")
				if kind == "disrupt" and _interrupt_warning(affected, unit, true):
					interrupted += 1
				if is_ferry and kind == "dash" and affected.warning_lane.has_area() and _interrupt_warning(affected, unit, true):
					interrupted += 1
				var damage := int(skill.damage)
				if is_dyke and kind == "dash":
					damage = _dyke_dash_damage(unit, damage)
				_deal(affected, damage, "", source_at)
	if (is_forest and wave == 1 and kind == "freeze" and unit.info.id == "edda"
			and _first_frost_target == null and not frost_lesson_completed):
		_first_frost_target = combo_target("frost")
	_burst(center, float(skill.radius), color, 0.58)
	if kind == "heal":
		cue.emit("%s · %s" % [skill.name, _heal_coverage(aim.heal_gains)])
	if interrupted > 0:
		if unit.interrupt_shields_used == relic_uses_before:
			cue.emit("공격 준비 중단 · %d명" % interrupted)
		sound.emit("interrupt")
	else:
		sound.emit("magic")
	return true

func _apply_guard(caster: Unit, skill: Dictionary, aim: Dictionary) -> void:
	var shield := int(skill.damage)
	var focus_bonus := int(skill.get("shield_focus_bonus", 0))
	var gear_bonus := int(skill.get("equipment_shield_bonus", 0)) - focus_bonus
	var without_path := shield - focus_bonus
	var gear_targets := 0
	var focus_targets := 0
	var largest_gear_gain := 0
	var largest_focus_gain := 0
	var gains: Dictionary = aim.guard_gains
	for ally: Unit in gains:
		var gear_gain := without_path - maxi(ally.shield, without_path - gear_bonus)
		var focus_gain := shield - maxi(ally.shield, without_path)
		if gear_gain > 0:
			gear_targets += 1
			largest_gear_gain = maxi(largest_gear_gain, gear_gain)
		if focus_gain > 0:
			focus_targets += 1
			largest_focus_gain = maxi(largest_focus_gain, focus_gain)
		ally.shield += int(gains[ally])
	var message := ""
	if gear_targets > 0:
		_record_coastal_gear_trigger(skill.equipment_shield_source)
		var amount := "최대 +%d" % largest_gear_gain if gear_targets > 1 else "+%d" % largest_gear_gain
		message = "%s · 추가 보호막 %s · %d명" % [skill.equipment_shield_source, amount, gear_targets]
	if focus_targets > 0:
		var name: String = Equipment.SHIELD_PATHS.shield_focus.name
		_record_coastal_gear_trigger(name)
		var amount := "최대 +%d" % largest_focus_gain if focus_targets > 1 else "+%d" % largest_focus_gain
		message = "%s · 추가 보호막 %s · %d명" % [name, amount, focus_targets]
	var spread_amount := int(skill.get("shield_spread_amount", 0))
	if not gains.is_empty() and spread_amount > 0 and not caster.shield_spread_checked:
		caster.shield_spread_checked = true
		var spread := _apply_spread_shield(aim.get("spread_target"), spread_amount)
		if not spread.is_empty():
			message = spread
	var result := "%s · %s" % [skill.name, _guard_coverage(aim)]
	if not message.is_empty():
		result += " · " + message
	cue.emit(result)

func _spread_shield_target(targets: Array[Unit], shield: int) -> Unit:
	var recipient: Unit
	for ally in heroes:
		if ally.hp <= 0 or ally.shield >= shield or ally in targets:
			continue
		if recipient == null or ally.hp * recipient.max_hp < recipient.hp * ally.max_hp:
			recipient = ally
	return recipient

func _apply_spread_shield(recipient: Unit, shield: int) -> String:
	if recipient == null:
		return ""
	var gained := shield - recipient.shield
	recipient.shield = shield
	var name: String = Equipment.SHIELD_PATHS.shield_spread.name
	_record_coastal_gear_trigger(name)
	_show_number(recipient.at - Vector2(0, 66), "보호막 +%d" % gained, Color("#bde5ff"), 0.85)
	_burst(recipient.at, 38.0, Color("#bde5ff"), 0.45)
	return "분산 %s +%d" % [recipient.info.name, gained]

func _dyke_dash_damage(hero: Unit, base: int) -> int:
	var headwind: bool = hero.info.get("dyke_headwind", false) and clock < dyke_exposed_until
	var charm := dyke_counter_remaining(hero) > 0.0
	var sources: Array[String] = []
	if headwind:
		sources.append("맞바람")
	if charm:
		_dyke_counters.erase(hero)
		if Equipment.dyke_charm_bonus(base) > 0:
			sources.append("틈새 부적")
			if is_dyke and hero == heroes[focus]:
				_reach_coastal_contract()
	var bonus := Equipment.dyke_dash_bonus(base, headwind, charm)
	if bonus > 0:
		for source: String in sources:
			_record_coastal_gear_trigger(source)
		cue.emit("%s · 반격 위력 +%d" % [" + ".join(sources), bonus])
	return base + bonus

func _record_coastal_gear_trigger(item: String) -> void:
	coastal_gear_triggers[item] = coastal_gear_triggers.get(item, 0) + 1

func combo_for_hud() -> String:
	var preferred := "frost"
	match heroes[focus].info.id:
		"rian":
			preferred = "pierce"
		"yuna":
			preferred = "canticle"
		"cain", "doran":
			preferred = "oath"
		"sera", "tio":
			preferred = "shadow"
	if not _combo_pair_present(preferred):
		for id: String in COMBOS:
			if _combo_pair_present(id):
				preferred = id
				break
	if combo_wait > 0.0 or resolved or combo_target(preferred) != null:
		return preferred
	for id: String in COMBOS:
		if id != preferred and combo_target(id) != null:
			return id
	return preferred

func _combo_pair_present(id: String) -> bool:
	var actors: Array = COMBOS[id].actors
	return heroes_by_id.has(actors[0]) and heroes_by_id.has(actors[1])

func party_combo_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in COMBOS:
		if _combo_pair_present(id):
			ids.append(id)
	return ids

func can_prepare_frost_lesson() -> bool:
	if resolved or frost_lesson_completed or combo_wait > 0.0:
		return false
	var edda: Unit = heroes_by_id.get("edda")
	var leon: Unit = heroes_by_id.get("leon")
	if edda == null or leon == null or not edda.skill_ready(0) or leon.hp <= 0 or leon.mute_left > 0.0:
		return false
	var skill: Dictionary = edda.info.skills[0]
	var aim := _skill_aim(edda, skill, Vector2.INF, true)
	if not aim.error.is_empty():
		return false
	for enemy: Unit in aim.targets:
		var damage := _marked_damage(enemy, int(skill.damage))
		if enemy.hp > maxi(0, damage - enemy.shield) and leon.at.distance_to(enemy.at) < FROST_COMBO_REACH:
			return true
	return false

func _hold_first_frost_finisher(target: Unit, power: int) -> bool:
	return (target == _first_frost_target and target.frozen > 0.0 and not frost_lesson_completed
		and _marked_damage(target, power) >= target.hp + target.shield and combo_target("frost") == target)

func combo_hint(id: String) -> String:
	if id == "oath" and oath_left > 0.0 and _combo_pair_present(id):
		if heroes_by_id["doran"].at.distance_to(heroes_by_id["cain"].at) > OATH_DISTANCE:
			return "두 기사 접근"
	return COMBOS[id].hint

func combo_target(id := "") -> Unit:
	if combo_wait > 0.0 or resolved:
		return null
	if id.is_empty():
		id = combo_for_hud()
	if not COMBOS.has(id):
		return null
	var actors: Array = COMBOS[id].actors
	var lead: Unit = heroes_by_id.get(actors[0])
	var partner: Unit = heroes_by_id.get(actors[1])
	if lead == null or partner == null or lead.hp <= 0 or partner.hp <= 0 or lead.mute_left > 0.0 or partner.mute_left > 0.0:
		return null
	if id == "canticle":
		return lead if _in_hymn(lead.at) else null
	if id == "oath":
		return lead if oath_left > 0.0 and lead.at.distance_to(partner.at) <= OATH_DISTANCE else null
	var candidate: Unit = null
	var nearest := 300.0 if id == "shadow" else FROST_COMBO_REACH
	for foe in foes:
		if foe.hp <= 0:
			continue
		if id == "frost":
			if foe.frozen <= 0.0:
				continue
			if is_sequel and _sequel_dash_blocked(lead.at, _clamp(foe.at + foe.at.direction_to(lead.at) * 54)):
				continue
			if foe == order_target and lead.at.distance_to(foe.at) < FROST_COMBO_REACH:
				return foe
		if id == "pierce":
			if foe.marked <= 0.0 or partner.at.distance_to(foe.at) > 440.0:
				continue
			if foe == order_target and lead.at.distance_to(foe.at) < 340.0:
				return foe
		if id == "shadow":
			if foe.marked <= 0.0 or foe.warning <= 0.0 or partner.at.distance_to(foe.at) > 315.0:
				continue
			if foe == order_target and lead.at.distance_to(foe.at) < 300.0:
				return foe
		var distance := lead.at.distance_to(foe.at)
		if distance < nearest:
			nearest = distance
			candidate = foe
	return candidate

func combo(id := "") -> bool:
	if id.is_empty():
		id = combo_for_hud()
	var target := combo_target(id)
	if target == null:
		cue.emit("합동기 조건을 다시 확인하세요.")
		return false
	var definition: Dictionary = COMBOS[id]
	var lead := heroes_by_id[definition.actors[0]]
	var partner := heroes_by_id[definition.actors[1]]
	var source_at := lead.at
	_dodge_attack_target = null
	linked = true
	combo_wait = COMBO_REUSE_SECONDS
	range_slot = -1
	match id:
		"frost":
			frost_lesson_completed = true
			lead.show_impact(target.at - lead.at)
			lead.at = _clamp(target.at + target.at.direction_to(lead.at) * 54)
			order_target = target
			goal_active = false
			seal_order = -1
			_deal(target, 124, "", source_at)
			for foe in _within(target.at, 122.0, foes):
				if foe != target:
					_deal(foe, 49, "", source_at)
			_burst(target.at, 142.0, definition.color, 0.82)
		"pierce":
			lead.show_impact(target.at - lead.at)
			partner.show_impact(target.at - partner.at)
			_deal(target, 112, "", partner.at)
			target.marked = 0.0
			effects.append({"kind":"trace", "from":partner.at, "pos":target.at, "tint":definition.color, "life":0.48, "total":0.48})
			_burst(target.at, 64.0, definition.color, 0.70)
		"canticle":
			lead.show_impact(hymn_at - lead.at)
			partner.show_impact(hymn_at - partner.at)
			for hero in _within(hymn_at, hymn_radius, heroes):
				_restore_from_hymn(hero, 24)
				hero.shield = maxi(hero.shield, 32)
			_burst(hymn_at, hymn_radius, definition.color, 0.82)
		"oath":
			oath_left = 0.0
			lead.show_impact(partner.at - lead.at)
			partner.show_impact(lead.at - partner.at)
			var center := (lead.at + partner.at) * 0.5
			for hero in _within(center, 185.0, heroes):
				hero.shield = maxi(hero.shield, 48)
			_burst(center, 185.0, definition.color, 0.86)
		"shadow":
			lead.show_impact(target.at - lead.at)
			partner.show_impact(target.at - partner.at)
			_interrupt_warning(target, partner)
			target.attack_wait = maxf(target.attack_wait, 2.4)
			_deal(target, 78, "", partner.at)
			effects.append({"kind":"trace", "from":partner.at, "pos":target.at, "tint":definition.color, "life":0.50, "total":0.50})
			_burst(target.at, 114.0, definition.color, 0.80)
	cue.emit("%s · %s" % [definition.title, definition.pair])
	sound.emit("combo")
	return true

func _interrupt_warning(foe: Unit, caster: Unit = null, from_skill := false) -> bool:
	if foe.warning <= 0.0:
		return false
	if from_skill and is_ferry and not is_refuge_ferry and foe == foes[0] and foe.warning_lane.has_area():
		_reach_coastal_contract()
	foe.warning = 0.0
	foe.warning_lane = Rect2()
	if is_dyke and foe == foes[0]:
		_dyke_risk.clear()
		dyke_exposed_until = clock + DYKE_EXPOSED_TIME
		cue.emit("돌진 중단 · 달음꾼의 방어가 풀렸습니다.")
	elif is_lookout and foe == foes[0]:
		_lookout_open_until = clock + LOOKOUT_RECOVERY
		cue.emit("방패 밀치기 중단 · 안쪽 사수의 방호가 풀렸습니다.")
	elif is_glass_bridge and foe.info.id == THIRD.SCOUT and foe.attacks == 1:
		cue.emit("첫 종을 막았습니다 · 망루 사수가 합류하지 않습니다.")
	elif is_east_control_post and foe.info.id == THIRD.GATE_WARDEN:
		third_warning_interruptions += 1
		cue.emit("봉쇄 경보를 끊었습니다.")
	_show_interruption(foe)
	if caster != null and caster.info.get("sluice_relic_equipped", false):
		_apply_sluice_relic(caster)
	return true

func _reach_coastal_contract() -> void:
	if coastal_contract_met:
		return
	coastal_contract_met = true
	coastal_contract_reached.emit()

static func sluice_relic_remaining(caster: Unit) -> int:
	return maxi(0, int(Equipment.ITEMS.sluice_seal.uses) - caster.interrupt_shields_used)

func _apply_sluice_relic(caster: Unit) -> void:
	var item: Dictionary = Equipment.ITEMS.sluice_seal
	if sluice_relic_remaining(caster) == 0:
		return
	var recipient: Unit
	for hero in heroes:
		if hero.hp > 0 and (recipient == null or hero.hp < recipient.hp):
			recipient = hero
	if recipient == null or recipient.shield >= int(item.base):
		return
	var gained := int(item.base) - recipient.shield
	recipient.shield = int(item.base)
	caster.interrupt_shields_used += 1
	_record_coastal_gear_trigger(item.name)
	_show_number(recipient.at - Vector2(0, 66), "인장 +%d" % gained, Color("#c4f3e7"), 0.85)
	var remaining := sluice_relic_remaining(caster)
	var charges := "%d회 남음" % remaining if remaining > 0 else "발동 소진"
	cue.emit("수문 인장 · %s 보호막 +%d · %s" % [recipient.info.name, gained, charges])

func _show_interruption(foe: Unit) -> void:
	for effect in effects:
		if effect.kind == "interrupt" and effect.unit == foe:
			effect.life = INTERRUPT_BADGE_SECONDS
			return
	effects.append({"kind":"interrupt", "unit":foe, "life":INTERRUPT_BADGE_SECONDS, "total":INTERRUPT_BADGE_SECONDS})

func _finish(success: bool) -> void:
	_dodge_attack_target = null
	won = success
	resolved = true
	range_slot = -1
	ended.emit(success)

func defeat_cause() -> String:
	if escort != null and escort.hp <= 0:
		return wagon_name() + " 정지 · " + wagon_defeating_attack if not wagon_defeating_attack.is_empty() else ""
	return last_companion_loss if not _has_living(heroes) else ""

func _marked_damage(unit: Unit, power: int) -> int:
	return roundi(float(power) * (1.36 if unit.marked > 0.0 else 1.0))

func _deal(unit: Unit, power: int, attack_source := "", source_at := Vector2.INF) -> void:
	if is_boss and unit == foes[0] and boss_protected():
		power = maxi(1, roundi(power * boss_armor_multiplier()))
	elif is_canal and unit == foes[0]:
		power = maxi(1, roundi(power * (1.0 - 0.4 * seal_count())))
	elif tide_watcher_protected(unit):
		power = maxi(1, roundi(power * 0.35))
	elif lookout_protects(unit, source_at):
		power = maxi(1, roundi(power * 0.35))
	elif is_ferry and unit == foes[0] and seal_count() > 0:
		power = maxi(1, roundi(power * (float(ferry_damage_percent()) / 100.0)))
	elif is_war_memory and unit == foes[0] and war_exposed_left > 0.0:
		power = roundi(float(power) * WAR_EXPOSED_DAMAGE_SCALE)
	elif is_old_drain and unit == foes[0]:
		power = maxi(1, roundi(float(power) * OLD_DRAIN_ARMOR_DAMAGE_SCALE))
	elif is_dyke and unit == foes[0] and clock >= dyke_exposed_until:
		power = maxi(1, roundi(float(power) * DYKE_BRACE_DAMAGE_SCALE))
	var damage := _marked_damage(unit, power)
	var was_sealed := is_final and unit == foes[0] and not final_combo_used
	if was_sealed:
		damage = mini(damage, maxi(0, unit.hp - final_barrier_hp()))
	var previous_hp := unit.hp
	var pending_third_alarm: bool = is_east_control_post and unit.info.id == THIRD.GATE_WARDEN and unit.warning > 0.0
	var actual := unit.hurt(damage)
	if pending_third_alarm and previous_hp > 0 and unit.hp <= 0:
		third_warning_interruptions += 1
	if (is_boss and boss_phase == 2 and not unit.ally and unit != foes[0] and foes[0].hp > 0
			and previous_hp > 0 and unit.hp <= 0 and not boss_protected()):
		var golem := foes[0]
		var origin := golem.at - Vector2(0, _height(golem) * 0.46)
		effects.append({"kind":"golem_armor_break", "pos":origin, "tint":Color.WHITE,
			"life":GOLEM_ARMOR_BREAK_SECONDS, "total":GOLEM_ARMOR_BREAK_SECONDS})
		cue.emit("돌갑옷이 깨졌습니다. 암석 거인을 공격하세요.")
	if unit.ally and previous_hp > 0 and unit.hp <= 0:
		last_companion_loss = "%s 이탈 · %s" % [unit.info.name, attack_source] if not attack_source.is_empty() else ""
	if was_sealed and actual > 0 and final_barrier_active():
		cue.emit("장막이 드러났습니다. ‘여덟의 합동기’를 누르세요.")
	if bell != null and unit == foes[0] and bell.charge_left > 0.0:
		if unit.hp <= 0:
			if is_third_bell:
				third_warning_interruptions += 1
			bell.cancel()
		elif bell.on_hit(actual, unit.frozen > 0.0):
			if is_third_bell:
				third_warning_interruptions += 1
			unit.attack_wait = maxf(unit.attack_wait, 1.5)
			_burst(unit.at, 122.0, Color("#e1cefa"), 0.60)
			_show_interruption(unit)
			cue.emit("셋째 종의 울림을 끊었습니다." if is_third_bell else (
				"%s을 끊었습니다." % bell_attack_name() if is_central_tide or is_north_lighthouse or is_west_warning_guard or is_drywell_gate else "망각의 울림을 끊었습니다."))
			sound.emit("bell_break")
	var number_origin := unit.at - Vector2(0, _height(unit) * 0.60)
	var number_color := Color("#ffcfb8") if unit.ally else Color("#fff1d0")
	var impact_copy := str(actual) if actual > 0 else ("장막" if was_sealed and final_barrier_active() else "방어")
	_show_number(number_origin, impact_copy,
		number_color if actual > 0 else Color("#bfe7ff"), 0.56)
	if actual > 0:
		effects.append({"kind":"impact", "pos":unit.at - Vector2(0, _height(unit) * 0.42), "tint":unit.tint, "life":0.18, "total":0.18})

func _show_number(origin: Vector2, copy: String, tint: Color, life: float) -> void:
	var occupied: Array[Rect2] = []
	for effect in effects:
		if effect.kind == "number" and effect.life > 0.20:
			var baseline := _number_baseline(effect)
			occupied.append(Rect2(baseline - Vector2(23, 23), Vector2(46, 27)))
	for row in 5:
		for column in [0, -1, 1]:
			var point := origin + Vector2(column * 46.0, -row * 30.0)
			var area := Rect2(point - Vector2(23, 23), Vector2(46, 27))
			if not occupied.any(func(other: Rect2) -> bool: return area.intersects(other)):
				effects.append({"kind":"number", "pos":point, "copy":copy, "tint":tint, "life":life, "total":life})
				return

func _number_baseline(number: Dictionary) -> Vector2:
	return number.pos - Vector2(0.0, (1.0 - float(number.life) / number.total) * 34.0)

func _burst(point: Vector2, radius: float, color: Color, life: float) -> void:
	effects.append({"kind":"burst", "pos":point, "radius":radius, "tint":color, "life":life, "total":life})

func _age_effects(dt: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].life -= dt
		if effects[index].life <= 0.0:
			effects.remove_at(index)

func _hit_enemy_plate(point: Vector2, blocker_only := false, current_plates: Variant = null) -> Unit:
	if not health_plate_area.has_point(point):
		return null
	var plates: Array[Dictionary] = health_plates() if current_plates == null else current_plates
	for plate in plates:
		if not plate.unit.ally and plate.rect.has_point(point) and (not blocker_only or plate.escort_blocker):
			return plate.unit
	return null

func _hit_enemy(point: Vector2, current_plates: Variant = null) -> Unit:
	var plate_target := _hit_enemy_plate(point, false, current_plates)
	if plate_target != null:
		return plate_target
	var candidates: Array[Unit] = foes.duplicate()
	candidates.sort_custom(func(a: Unit, b: Unit) -> bool: return a.at.y > b.at.y)
	for foe in candidates:
		var height := _height(foe)
		if foe.hp > 0 and Rect2(foe.at - Vector2(height * 0.44, height), Vector2(height * 0.88, height + 13.0)).has_point(point):
			return foe
	return null

func _nearest(point: Vector2, units: Array[Unit]) -> Unit:
	var result: Unit
	var best := INF
	for unit in units:
		var distance := point.distance_squared_to(unit.at)
		if unit.hp > 0 and distance < best:
			result = unit
			best = distance
	return result

func _has_living(units: Array[Unit]) -> bool:
	return units.any(func(unit: Unit) -> bool: return unit.hp > 0)

func _within(point: Vector2, radius: float, units: Array[Unit]) -> Array[Unit]:
	return units.filter(func(unit: Unit) -> bool: return unit.hp > 0 and _oval_distance(unit.at, point) <= radius)

func _ground() -> Rect2:
	if is_west_buoy_guard:
		return WEST_BUOY_GUARD_FIELD
	if is_glass_bridge:
		return GLASS_BRIDGE_FIELD
	if is_east_control_post:
		return CONTROL_POST_FIELD
	if is_third_bell:
		return THIRD_BELL_FIELD
	if is_name_vault:
		return NAME_VAULT_FIELD
	if is_haeon_defense:
		return HAEON_DEFENSE_FIELD
	if protects_signal_lamp():
		return DAWN_REPLY_FIELD
	if is_ferry:
		return FERRY_FIELD
	if is_lookout:
		return LOOKOUT_FIELD
	if is_tide:
		if is_upstream_gate:
			return UPSTREAM_GATE_FIELD
		return MIST_ARCHIVE_FIELD if is_mist_archive else TIDE_FIELD
	if is_dyke:
		return BLACKSTONE_DYKE_FIELD if is_blackstone_dyke else DYKE_FIELD
	if escort != null:
		if is_yeonhui_escort or is_buoy_escort:
			return YEONHUI_ESCORT_FIELD
		return STONESHADE_FIELD if is_stoneshade_mail else BRIDGE_FIELD
	if is_west_warning_guard:
		return WEST_WARNING_FIELD
	if bell != null:
		return DRYWELL_FIELD if is_drywell_gate else TOWER_FIELD
	if is_nave:
		return NAVE_FIELD
	if is_platform:
		return PLATFORM_FIELD
	if is_war_memory:
		return OLD_DRAIN_FIELD if is_old_drain else WAR_FIELD
	if is_crossing:
		return CROSSING_FIELD
	if is_final:
		return FINAL_FIELD
	if is_nameless_archive:
		return ARCHIVE_FIELD
	return CANAL_FIELD if is_canal else FIELD

func _clamp(point: Vector2) -> Vector2:
	var ground := _ground()
	return point.clamp(ground.position, ground.end)

func _oval_distance(a: Vector2, b: Vector2) -> float:
	return ((a - b) * Vector2(1, 1.45)).length()

func boss_protected() -> bool:
	return golem_support_count() > 0

func golem_support_count() -> int:
	if not is_boss or boss_phase != 2 or foes[0].hp <= 0:
		return 0
	var remaining := 0
	for index in range(1, foes.size()):
		remaining += int(foes[index].hp > 0)
	return remaining

func golem_support_target() -> Unit:
	if not boss_protected() or resolved or range_slot >= 0 or heroes[focus].hp <= 0:
		return null
	var candidates := foes.filter(func(foe: Unit) -> bool: return foe != foes[0] and foe != order_target)
	return _nearest(heroes[focus].at, candidates)

func boss_armor_multiplier() -> float:
	return 0.45 if preparations.has("rune") else 0.18

func boss_unit() -> Unit:
	return foes[0] if is_boss or is_nave or is_platform or is_war_memory or is_crossing or is_final or is_ferry or is_blackstone_dyke or is_midnight_quay_pursuit or bell != null else null

func _height(unit: Unit) -> float:
	if unit.info.has("height"):
		return float(unit.info.height)
	if unit.info.id == "golem":
		return 190.0
	if unit.info.id == "void_core":
		return 176.0
	if unit.info.id in ["bell_keeper", "chapel_foe", "astral_guardian", "war_echo", "void_herald"]:
		return 150.0
	return 114.0 if unit.info.id == "doran" else 104.0

static func _unit_arc(start: float, end: float, count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.resize(count)
	for index in count:
		var angle := lerpf(start, end, float(index) / (count - 1))
		points[index] = Vector2(cos(angle), sin(angle))
	return points

static func _unit_ring_arcs() -> Array[PackedVector2Array]:
	var arcs: Array[PackedVector2Array] = []
	var span := TAU / AIM_RING_SEGMENTS
	var half_segment := AIM_RING_COVERAGE * span * 0.5
	for index in AIM_RING_SEGMENTS:
		var angle := index * span
		arcs.append(_unit_arc(angle - half_segment, angle + half_segment, 6))
	return arcs

func _ellipse(center: Vector2, rx: float, ry: float, color: Color, line: Color, line_width := 2.0,
		underlay := Color.TRANSPARENT) -> void:
	var transform_points := Transform2D(Vector2(rx, 0), Vector2(0, ry), center)
	var points: PackedVector2Array = transform_points * _ellipse_points
	if color.a > 0.0:
		draw_colored_polygon(points, color)
	if underlay.a > 0.0:
		draw_polyline(points, underlay, line_width + 3.4, true)
	if line.a > 0.0:
		draw_polyline(points, line, line_width, true)

func _draw_aim_ring(center: Vector2, radii: Vector2, tint: Color, width: float) -> void:
	var transform_points := Transform2D(Vector2(radii.x, 0), Vector2(0, radii.y), center)
	for template in _aim_ring_arcs:
		var arc: PackedVector2Array = transform_points * template
		draw_polyline(arc, Color("#211c2d"), width + 3.0, true)
		draw_polyline(arc, tint, width, true)

func _draw() -> void:
	if heroes.is_empty():
		return
	if not seals.is_empty():
		_draw_canal_seals()
	if is_sequel:
		var gate := sequel_gate()
		if gate.has_area():
			_draw_sequel_gate(gate, 1.0)
	if is_sequel or protects_signal_lamp():
		var lamp_lit := sequel_lamp_hits > 0
		var hue := UI.GOLD if lamp_lit else Color("#8499ad")
		_ellipse(SEQUEL_LAMP, 33, 13, Color(hue, 0.15), hue, 2.6, UI.INK)
		draw_texture_rect(SEQUEL_LAMP_ART, Rect2(SEQUEL_LAMP - Vector2(29, 57), Vector2(58, 59)), false,
			Color.WHITE if lamp_lit else Color("#71839c"))
	if bell != null:
		_draw_bell_lights()
	if hymn_left > 0.0:
		_draw_hymn()
	var destination := move_destination()
	if destination != Vector2.INF:
		UI.draw_move_destination(self, destination)
	var leader := heroes[focus]
	if leader.hp > 0:
		_ellipse(leader.at + Vector2(0, -4), 38, 16, Color(0.36, 0.72, 1.0, 0.22), Color("#d0ecff"), 2.8)
	if order_target != null and order_target.hp > 0:
		_ellipse(order_target.at, 39, 16, Color(1.0, 0.53, 0.29, 0.14), Color("#ffb875"))
	var plates := health_plates()
	var invalid_aim := _draw_skill_aim(leader, plates) if range_slot >= 0 and leader.skill_ready(range_slot) else Vector2.INF
	_draw_area_warnings(leader)
	var units: Array[Unit] = heroes + foes
	units.sort_custom(func(a: Unit, b: Unit) -> bool: return a.at.y < b.at.y)
	if escort != null:
		_draw_escort_route()
	var wagon_drawn := escort == null
	for unit in units:
		if not wagon_drawn and unit.at.y >= escort.at.y:
			_draw_wagon()
			wagon_drawn = true
		_draw_unit(unit)
	if not wagon_drawn:
		_draw_wagon()
	if _boss_hides_hero(leader):
		_draw_unit(leader, true)
	for fx in effects:
		if fx.kind != "interrupt":
			_draw_effect(fx)
	_draw_interrupt_badges()
	if not resolved and enemy_combo_preview != null and enemy_combo_preview.hp > 0:
		_draw_combo_badge(enemy_combo_preview)
	if invalid_aim != Vector2.INF:
		_draw_invalid_aim(invalid_aim)
	if bell != null:
		_draw_bell_light_badges()
	if not seals.is_empty():
		_draw_canal_seal_badges()
	var lamp_warning := active_lamp_leap() if range_slot >= 0 else null
	if lamp_warning != null:
		_draw_attack_badge(lamp_warning, _foe_attack_name(lamp_warning))
	for entry in plates:
		_draw_health_plate(entry)
	if escort != null:
		_draw_route_badge()
		_draw_wagon_badge()

func _draw_skill_aim(leader: Unit, plates: Array[Dictionary]) -> Vector2:
	var skill: Dictionary = leader.info.skills[range_slot]
	var outline := Color("#222e39") if is_forest else Color.TRANSPARENT
	_ellipse(leader.at, float(skill.reach), float(skill.reach), Color(0.4, 0.73, 1.0, 0.06), Color("#b5d9ff"),
		2.7 if is_forest else 2.0, outline)
	if not _has_aim_destination():
		return Vector2.INF
	var aim := _skill_aim(leader, skill, aim_cursor, false, aim_enemy, plates)
	var center: Vector2 = aim.center
	var radius: float = skill.radius
	var valid: bool = aim.error.is_empty()
	var tint := HYMN_COLOR if skill.kind in SUPPORT_SKILLS else Color("#ffdb9c")
	if not valid:
		tint = INVALID_AIM_COLOR
	_ellipse(center, radius, radius / 1.45, Color(tint, 0.15), Color.TRANSPARENT)
	_draw_aim_ring(center, Vector2(radius, radius / 1.45), tint, 3.5)
	if not valid:
		return center
	var interrupts: Array = aim.get("interrupts", [])
	for target: Unit in aim.targets:
		if aim.has("guard_gains") and not aim.guard_gains.has(target):
			continue
		if aim.has("heal_gains") and not aim.heal_gains.has(target):
			continue
		var stops_attack := interrupts.has(target)
		var marker := INTERRUPT_AIM_COLOR if stops_attack else tint
		_ellipse(target.at, 27, 10, Color(marker, 0.28), marker, 2.4)
		if stops_attack:
			_ellipse(target.at, 35, 15, Color.TRANSPARENT, marker, 2.8)
	if aim.has("spread_target"):
		var recipient: Unit = aim.spread_target
		var spread_tint := Color("#a5ddff")
		_ellipse(recipient.at, 31, 12, Color(spread_tint, 0.24), spread_tint, 3.0)
	_ellipse(center, 6, 4, Color(tint, 0.5), tint, 2.0)
	return Vector2.INF

func _draw_invalid_aim(center: Vector2) -> void:
	for edge in [Vector2(8, 8), Vector2(8, -8)]:
		draw_line(center - edge, center + edge, Color("#3a2027"), 6.0, true)
		draw_line(center - edge, center + edge, INVALID_AIM_COLOR, 3.0, true)

func _draw_hymn() -> void:
	var glow := 0.62 + 0.21 * sin(clock * 5.0)
	_ellipse(hymn_at, hymn_radius, hymn_radius / 1.45, Color(0.46, 0.70, 0.32, 0.23),
		Color(HYMN_COLOR, glow), 3.0)
	_ellipse(hymn_at, hymn_radius - 9.0, (hymn_radius - 9.0) / 1.45, Color.TRANSPARENT,
		Color("#76975d"), 1.0)
	for index in 8:
		var angle := TAU * float(index) / 8.0 + clock * 0.24
		var jewel := hymn_at + Vector2(cos(angle), sin(angle) / 1.45) * (hymn_radius - 9.0)
		draw_circle(jewel, 2.7, HYMN_COLOR, true, -1, true)

func _draw_escort_route() -> void:
	var destination: Vector2 = EscortWagon.ROUTE[escort.leg + 1]
	var color := Color("#bfebec")
	_ellipse(destination, 38.0, 15.0, Color(color, 0.12), Color(color, 0.72), 2.0)

func _route_badge_rect() -> Rect2:
	var destination: Vector2 = EscortWagon.ROUTE[escort.leg + 1]
	var label_center_x := destination.x
	if escort.leg == 1 and (is_shelter_escort or is_salt_cargo_escort or is_buoy_escort):
		label_center_x -= 60.0 if is_buoy_escort else 45.0
	var label_y := 482.0 if is_stoneshade_mail else 520.0
	var label := Rect2(Vector2(label_center_x - 54, label_y), Vector2(108, 25))
	if is_third_evacuation:
		label.position.y = destination.y + 19.0
		for obstacle in hud_obstacles:
			if label.intersects(obstacle):
				label.position.y = obstacle.position.y - label.size.y - 4.0
		var wagon_clearance := _wagon_badge().grow(4.0)
		if label.intersects(wagon_clearance):
			label.position.y = wagon_clearance.end.y
			if _plate_overlaps(label, hud_obstacles):
				label.position.y = wagon_clearance.position.y - label.size.y
	return label

func _draw_route_badge() -> void:
	var label := _route_badge_rect()
	var color := Color("#bfebec")
	draw_rect(label, Color("#182735"))
	draw_rect(label, Color(color, 0.75), false, 1.2)
	var destination_name := "외곽 우편함" if is_outer_mail else "피난처"
	if is_rill_dispatch:
		destination_name = "우편선"
	elif is_stoneshade_mail:
		destination_name = "돌그늘 우편함"
	elif is_yeonhui_escort:
		destination_name = "등불 쉼터"
	elif is_buoy_escort:
		destination_name = "은모래 입구"
	elif is_salt_cargo_escort:
		destination_name = "염전 창고"
	draw_string(UI.BODY, label.position + Vector2(4, 18), "중간 길목" if escort.leg == 0 else destination_name,
		HORIZONTAL_ALIGNMENT_CENTER, 100, 17, color)

func _wagon_rect() -> Rect2:
	var height := 81.0 if is_buoy_escort else WAGON_HEIGHT
	var width := (float(wagon_art.get_width()) / wagon_art.get_height() * height) if wagon_art != null else 126.0
	return Rect2(escort.at - Vector2(width * 0.5, height), Vector2(width, height))

func _wagon_badge() -> Rect2:
	return Rect2(escort.at + Vector2(-56, 7), Vector2(112, 25))

func _draw_wagon() -> void:
	if wagon_art == null:
		return
	var rect := _wagon_rect()
	_ellipse(escort.at, rect.size.x * 0.44, 15.0, Color(0.08, 0.1, 0.12, 0.46), Color.TRANSPARENT)
	if escort.motion == EscortWagon.Motion.MOVING:
		rect.position.y += sin(clock * 14.0) * 1.5
	var tint := Color("#ffbfa5") if escort.hit_time > 0.0 else Color.WHITE
	if escort.hp <= 0:
		tint = Color("#969094")
	draw_texture_rect(wagon_art, rect, false, tint)

func _draw_wagon_badge() -> void:
	var label := _wagon_badge()
	var color := Color("#c5e8eb") if escort_follow else UI.GOLD
	draw_rect(label, Color("#192337"))
	draw_rect(label, color, false, 1.2)
	draw_string(UI.BODY, label.position + Vector2(3, 19), wagon_name(), HORIZONTAL_ALIGNMENT_CENTER, 106, 18, color)

func _draw_bell_lights() -> void:
	var charging := bell.charge_left > 0.0
	if charging:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.28, 0.14, 0.42, 0.16))
	for light: Vector2 in bell.lights:
		var radius := BellAttack.LIGHT_RADIUS
		var glow := Color("#ffdf9a")
		_ellipse(light, radius, radius / 1.45, Color(glow, 0.24 if charging else 0.13), Color("#2e2639"), 5.0)
		_ellipse(light, radius, radius / 1.45, Color.TRANSPARENT, Color(glow, 0.9 if charging else 0.64), 2.6)
		for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var edge: Vector2 = light + direction * Vector2(radius, radius / 1.45)
			var inward: Vector2 = edge - direction * 11.0
			var across: Vector2 = direction.orthogonal() * 7.0
			draw_polyline(PackedVector2Array([edge + across, inward, edge - across]), glow, 3.0, true)

func _draw_bell_light_badges() -> void:
	for light: Vector2 in bell.lights:
		var badge := _light_badge(light)
		var glow := Color("#ffdf9a")
		draw_rect(badge, Color("#242637"))
		draw_rect(badge, glow, false, 1.6)
		draw_string(UI.HEADING, badge.position + Vector2(5.0, 24.0), "안전 지대",
			HORIZONTAL_ALIGNMENT_CENTER, badge.size.x - 10.0, 22, glow)

func _light_badge(point: Vector2) -> Rect2:
	var size := Vector2(132.0, 34.0)
	var gap := BellAttack.LIGHT_RADIUS + 10.0
	var left := point.x < FIELD.get_center().x
	var x := point.x - gap - size.x if left else point.x + gap
	var label_y := minf(point.y, 480.0) if is_drywell_gate else point.y
	return Rect2(Vector2(x, label_y - size.y * 0.5), size)

func _draw_canal_seals() -> void:
	for index in seals.size():
		var point := _seal_point(index)
		if is_tide or is_ferry:
			var lit := not seals[index]
			var hue := UI.GOLD if lit else Color("#a7eee3")
			_ellipse(point, 32, 13, Color(hue, 0.16), hue, 2.6, UI.INK)
			if _tide_lamp_art != null:
				draw_texture_rect(_tide_lamp_art, Rect2(point - Vector2(29, 57), Vector2(58, 59)), false,
					Color.WHITE if lit else Color("#8ea5bf"))
			if index == seal_order:
				_ellipse(point, 40, 18, Color.TRANSPARENT, UI.GOLD, 3.0, UI.INK)
			continue
		var color := Color("#a7eee3") if seals[index] else Color("#718985")
		var phi := clock * 2.8 + index * 0.6
		_ellipse(point, 33.0, 15.0, Color(color, 0.12), Color(color, 0.85), 2.4)
		_ellipse(point, 26.0, 11.0, Color.TRANSPARENT, Color(color, 0.45))
		if seals[index]:
			var center := point - Vector2(0.0, 13.0 + sin(phi) * 3.0)
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -9), center + Vector2(7, 0),
				center + Vector2(0, 9), center + Vector2(-7, 0)]), color)
		if index == seal_order:
			_ellipse(point, 40.0, 19.0, Color.TRANSPARENT, UI.GOLD, 3.0, UI.INK)

func _canal_seal_badge(point: Vector2) -> Rect2:
	var badge := Rect2(point - Vector2(66, 76 if is_tide or is_ferry else 68), Vector2(132, 36 if is_tide or is_ferry else 34))
	if is_sodam_supply_gate and point == SODAM_SUPPLY_LAMPS[0]:
		badge.position -= Vector2(48, 24)
	return badge

func _displayed_seal_badge(index: int) -> Rect2:
	var badge := _canal_seal_badge(_seal_point(index))
	if seals[index]:
		return badge
	if not (is_tide or is_ferry):
		return Rect2()
	badge.position.x += -82.0 if index == 0 else 101.0
	badge.size.x = 114.0
	if _lamp_attack_target(index) != null:
		badge.position.y -= 16.0
		badge.size.y = 44.0
	return badge

func has_targetable_lamp_watchers() -> bool:
	return is_upstream_gate or is_return_post_guard

func _lamp_attack_target(index: int) -> Unit:
	if not has_targetable_lamp_watchers() or seals[index] or resolved or range_slot >= 0 or heroes[focus].hp <= 0:
		return null
	var watcher := foes[index]
	return watcher if watcher.hp > 0 else null

func _draw_canal_seal_badges() -> void:
	for index in seals.size():
		var badge := _displayed_seal_badge(index)
		if not badge.has_area():
			continue
		var chosen := index == seal_order
		var edge := UI.GOLD if chosen else Color("#a7eee3")
		var name := "해제 목표" if chosen else "기억 봉인"
		var text_y := 24.0
		if is_nameless_archive:
			name = archive_seal_name(index)
		elif is_warehouse or is_north_quay or is_name_vault:
			name = "해제 목표" if chosen else ("위쪽 봉인" if index == 0 else "아래쪽 봉인")
		if is_tide or is_ferry:
			edge = UI.GOLD if chosen or not seals[index] else Color("#a7eee3")
			name = "점등 완료" if not seals[index] else ("점등하러 이동" if chosen else ("위쪽 표지등" if index == 0 else "아래쪽 표지등"))
			if has_targetable_lamp_watchers():
				name = tide_lamp_side(index) + (" 점등" if not seals[index] else (" 이동" if chosen else " 표지등"))
				var watcher := _lamp_attack_target(index)
				if watcher != null:
					name = tide_lamp_side(index) + (" 지정" if watcher == order_target else " 공격")
					text_y = 28.0
		draw_rect(badge, Color("#162438"))
		draw_rect(badge, edge, false, 2.2 if chosen else 1.3)
		draw_string(UI.HEADING, badge.position + Vector2(5, text_y), name,
			HORIZONTAL_ALIGNMENT_CENTER, badge.size.x - 10.0, 22, edge)

func _draw_area_warnings(leader: Unit) -> void:
	var warnings := foes.filter(func(foe: Unit) -> bool: return foe.warning > 0.0)
	var urgent := incoming_attack(leader) if warnings.size() > 1 else null
	if not warnings.has(urgent) or _is_bell_attack(urgent):
		urgent = null
	for foe in warnings:
		if foe != urgent:
			_draw_warning(foe, false)
	if urgent != null:
		_draw_warning(urgent, true)

func _draw_warning(unit: Unit, urgent: bool) -> void:
	var progress := 1.0 - unit.warning / unit.warning_total
	if unit.warning_lane.has_area():
		if is_ferry:
			_draw_ferry_surge(unit.warning_lane, progress, urgent)
		elif is_dyke:
			_draw_dyke_warning(unit.warning_lane, progress, unit.side)
		elif is_sequel:
			_draw_sequel_gate(unit.warning_lane, progress * 0.7)
		else:
			_draw_war_warning(unit.warning_lane, progress, urgent)
		return

	var rad := unit.warning_radius
	var center := unit.warning_at
	var violet := (is_warehouse or is_west_buoy_guard) and unit.warning_mutes
	var edge := URGENT_WARNING_EDGE if urgent else Color("#ff9b8e")
	if violet:
		edge = Color("#f3d4ff") if urgent else Color("#dda5ff")
	_ellipse(center, rad, rad / 1.45, Color(0.45, 0.12, 0.64, 0.36) if violet else Color(0.7, 0.08, 0.09, 0.24), Color("#341d2c"), 10.0 if urgent else 7.0)
	_ellipse(center, rad, rad / 1.45, Color.TRANSPARENT, edge, 6.2 if urgent else 3.4)
	_ellipse(center, maxf(1.0, rad * progress), maxf(1.0, rad * progress / 1.45),
		Color(0.72, 0.30, 0.95, 0.37) if violet else Color(1.0, 0.29, 0.17, 0.31), Color("#dda5ff") if violet else Color("#ff9d72"))
	for tick in 12:
		var direction := Vector2.from_angle(float(tick) * TAU / 12.0)
		direction.y /= 1.45
		var emphasis := urgent and tick % 3 == 0
		draw_line(center + direction * (rad - 2.0), center + direction * (rad - (20.0 if emphasis else 12.0)),
			URGENT_WARNING_EDGE if emphasis else Color("#ffb9a6"), 4.5 if emphasis else 2.5, true)
	var font := UI.HEADING
	draw_string(font, center + Vector2(-7, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#fff5d3"))
	var attack := _foe_attack_name(unit)
	var lamp_leap: bool = protects_signal_lamp() and unit.info.id == "lantern_cricket" and unit.warning_at == SEQUEL_LAMP
	if not attack.is_empty() and not is_tide and not lamp_leap:
		_draw_attack_badge(unit, attack)

func active_lamp_leap() -> Unit:
	var threat := dawn_post_lamp_threat()
	return threat if threat != null and lamp_leap_time(threat) > 0.0 else null

static func _attack_badge_rect(unit: Unit) -> Rect2:
	return Rect2(unit.warning_at - Vector2(70, unit.warning_radius / 1.45 + 30), Vector2(140, 25))

static func lamp_leap_button_rect(unit: Unit) -> Rect2:
	var size := Vector2(186, 44)
	return Rect2(_attack_badge_rect(unit).get_center() - size * 0.5, size)

func _draw_attack_badge(unit: Unit, attack: String) -> void:
	var badge := _attack_badge_rect(unit)
	draw_rect(badge, Color("#392335"))
	draw_string(UI.BODY, badge.position + Vector2(2, 18), attack, HORIZONTAL_ALIGNMENT_CENTER,
		badge.size.x - 4, 17, Color("#fad5ff"))

func _draw_ferry_surge(lane: Rect2, progress: float, urgent: bool) -> void:
	draw_rect(lane, Color(0.68, 0.12, 0.20, 0.29 + progress * 0.26))
	draw_rect(lane, Color("#231b36"), false, 10.0 if urgent else 8.0, true)
	draw_rect(lane, URGENT_WARNING_EDGE if urgent else Color("#ffae9a"), false, 6.2 if urgent else 3.8, true)
	var middle := lane.get_center().y
	for index in range(1, 8):
		var x := lane.end.x - lane.size.x * index / 8.0
		draw_polyline(PackedVector2Array([Vector2(x + 13.0, middle - 15.0), Vector2(x, middle),
			Vector2(x + 13.0, middle + 15.0)]), Color("#fff0d9"), 4.0, true)

func _draw_dyke_warning(lane: Rect2, progress: float, direction: float) -> void:
	draw_rect(lane, Color(0.62, 0.08, 0.13, 0.34 + progress * 0.24))
	draw_rect(lane, Color("#98273c"), false, 6.0, true)
	var center := lane.get_center()
	for index in [0.24, 0.5, 0.76]:
		var at := Vector2(lane.position.x + lane.size.x * index, center.y)
		draw_polyline(PackedVector2Array([at + Vector2(-direction * 14, -14), at,
			at + Vector2(-direction * 14, 14)]), Color("#fff0cf"), 5.0, true)

func _draw_sequel_gate(lane: Rect2, intensity: float) -> void:
	var edge := Color("#f5b85e").lerp(Color("#bde7ff"), intensity)
	draw_rect(lane, Color(0.09, 0.12, 0.22, lerpf(0.3, 0.64, intensity)))
	draw_rect(lane, UI.INK, false, 6.0)
	draw_rect(lane, edge, false, 3.0)
	for y in range(roundi(lane.position.y) + 12, roundi(lane.end.y) - 7, 16):
		draw_line(Vector2(lane.position.x + 6, y), Vector2(lane.end.x - 6, y + 6), edge, 2.0, true)

func _draw_war_warning(lane: Rect2, progress: float, urgent: bool) -> void:
	var axis := _war_sweep_axis()
	var split := _ground().get_center()[axis]
	var first_half := lane.position[axis] < split
	var fill := lane
	fill.size[axis] *= progress
	if not first_half:
		fill.position[axis] = lane.end[axis] - fill.size[axis]
	draw_rect(lane, Color(0.73, 0.14, 0.20, 0.26))
	draw_rect(fill, Color(0.96, 0.25, 0.15, 0.17))
	if urgent:
		draw_rect(lane, Color("#341d2c"), false, 10.0, true)
	draw_rect(lane, URGENT_WARNING_EDGE if urgent else Color("#ffb08e"), false, 6.2 if urgent else 3.0, true)
	var edge_start := lane.position
	var edge_end := lane.end
	edge_start[axis] = split
	edge_end[axis] = split
	draw_line(edge_start, edge_end,
		URGENT_WARNING_EDGE if urgent else Color("#fff1ba"), 6.2 if urgent else 4.0, true)
	var label_at := lane.get_center() - Vector2(80, lane.size.y * 0.5 + 33.0)
	if is_royal_waterway:
		label_at = Vector2(lane.position.x - 164, lane.get_center().y - 13)
	draw_rect(Rect2(label_at, Vector2(160, 26)), Color("#442936"))
	draw_string(UI.BODY, label_at + Vector2(2, 19), _war_sweep_name(), HORIZONTAL_ALIGNMENT_CENTER,
		156, 18, Color("#fff0d6"))

func _boss_hides_hero(hero: Unit) -> bool:
	var boss := boss_unit()
	if resolved or hero != heroes[focus] or hero.hp <= 0 or boss == null or boss.hp <= 0 or boss.at.y <= hero.at.y:
		return false
	var height := _height(hero)
	var upper_body := Rect2(hero.at - Vector2(height * 0.22, height * 0.93), Vector2(height * 0.44, height * 0.55))
	var boss_height := _height(boss)
	var body := Rect2(boss.at - Vector2(boss_height * 0.30, boss_height * 0.88), Vector2(boss_height * 0.60, boss_height * 0.78))
	return upper_body.intersection(body).get_area() >= upper_body.get_area() * 0.45

func _draw_unit(unit: Unit, occluded := false) -> void:
	if unit.death > 0.7:
		return
	var pose := Unit.Pose.READY if bell != null and unit == foes[0] and bell.charge_left > 0.0 else unit.pose_kind()
	var art := unit.current_pose(pose)
	if is_dyke and unit == foes[0]:
		if unit.warning > 0.0:
			art = _dyke_poses[0]
		elif _dyke_dash_left > 0.0:
			art = _dyke_poses[1 if _dyke_dash_left > DYKE_DASH_TIME * 0.55 else 2]
		elif clock < _dyke_brake_until:
			art = _dyke_poses[3 if _dyke_brake_until - clock > 0.17 else 4]
	if art == null:
		return
	var height := _height(unit)
	var display_height := height
	var golem_brace := 0.0
	match pose:
		Unit.Pose.READY:
			if unit.info.id == "golem":
				golem_brace = smoothstep(0.0, 0.42, 1.0 - unit.warning / maxf(0.001, unit.warning_total))
				display_height *= lerpf(1.02, 1.10, golem_brace)
		Unit.Pose.IMPACT, Unit.Pose.HIT:
			display_height *= 0.91
		Unit.Pose.RECOVER:
			if unit.info.id == "golem":
				display_height *= lerpf(0.91, 1.0, smoothstep(0.0, Unit.RECOVER_TIME, Unit.RECOVER_TIME - unit.swing))
	var width := float(art.get_width()) / float(art.get_height()) * display_height
	var alpha := 1.0 - clampf(unit.death / 0.7, 0.0, 1.0)
	var breath := sin(unit.gait * TAU / 3.0) * 1.5 if unit.walked else sin(clock * 3.1 + unit.at.x * 0.03)
	var lean := 0.0
	if pose == Unit.Pose.IMPACT or pose == Unit.Pose.RECOVER:
		lean = sin(clampf(unit.swing / Unit.RELEASE_TIME, 0.0, 1.0) * PI) * 15.0
	elif pose == Unit.Pose.HIT:
		lean = -7.0 * pow(unit.hit_time / 0.24, 2.0)
	elif golem_brace > 0.0:
		lean = -12.0 * golem_brace
	if unit.warning > 0.0:
		breath -= sin(clock * 18) * 2.3
	var shift := unit.heading * lean * Vector2(1.0, 0.65)
	var pos := unit.at + shift + Vector2(0.0, breath)
	if not occluded:
		UI.draw_contact_shadow(self, unit.at + Vector2(shift.x * 0.5, 1.0), height * 0.29, alpha)
	var tint := Color(1, 1, 1, alpha)
	if unit.hit_time > 0.17:
		tint = Color(1, 0.81, 0.74, alpha)
	elif unit.frozen > 0.0:
		tint = Color(0.57, 0.81, 1.0, alpha)
	elif unit.mute_left > 0.0:
		tint = Color(0.78, 0.62, 0.83, alpha)
	if occluded:
		tint *= Color(0.86, 0.94, 1.0, 0.70)
	draw_set_transform(pos, shift.x * 0.004, Vector2(unit.sprite_flip(), 1.0))
	draw_texture_rect(art, Rect2(-width / 2.0, -display_height, width, display_height), false, tint)
	draw_set_transform(Vector2.ZERO)
	if occluded or unit.hp <= 0:
		return
	if unit.frozen > 0.0:
		var frost_width := clampf(height * 1.12, 112.0, 180.0)
		var frost_height := frost_width * FROST_FOOTING.get_height() / FROST_FOOTING.get_width()
		var frost_rect := Rect2(unit.at + Vector2(-frost_width * 0.5, 9.0 - frost_height), Vector2(frost_width, frost_height))
		var frost_alpha := lerpf(0.52, 1.0, smoothstep(0.0, 0.48, unit.frozen))
		draw_texture_rect(FROST_FOOTING, frost_rect, false, Color(1.0, 1.0, 1.0, frost_alpha))
	if unit.shield > 0 or (is_boss and unit == foes[0] and boss_protected()):
		_ellipse(unit.at, 33.0, 12.0, Color.TRANSPARENT, Color("#ffe8a9"))
	if is_canal and unit == foes[0] and seal_count() > 0:
		_ellipse(unit.at, 40.0, 17.0, Color(0.43, 0.89, 0.88, 0.14), Color("#a7eee3"))
	if tide_watcher_protected(unit):
		_ellipse(unit.at, 33.0, 12.0, Color.TRANSPARENT, Color("#a7eee3"), 2.0, UI.INK)
	if lookout_protects(unit):
		_ellipse(unit.at, 37.0, 14.0, Color("#dfb06a", 0.16), UI.GOLD, 2.8, UI.INK)
	if is_ferry and unit == foes[0] and seal_count() > 0:
		_ellipse(unit.at, 52.0, 20.0, Color("#7ce4d3", 0.09), Color("#9be7e0"), 2.8, UI.INK)
	if is_final and unit == foes[0] and final_barrier_active():
		_ellipse(unit.at, 66.0, 24.0, Color(0.61, 0.28, 0.78, 0.25), Color("#e1b7fa"), 3.0)

func health_plates() -> Array[Dictionary]:
	# Party HP stays visible in the fixed HUD. Only the controlled hero needs a second meter.
	var ordered: Array[Unit] = [heroes[focus]]
	var boss := boss_unit()
	if order_target != null and order_target.hp > 0 and order_target != boss:
		ordered.append(order_target)
	for enemy in foes:
		if enemy.hp > 0 and enemy != order_target and enemy != boss:
			ordered.append(enemy)
	var upper_bodies: Array[Rect2] = []
	for unit: Unit in heroes + foes:
		if unit.hp > 0:
			var height := _height(unit)
			upper_bodies.append(Rect2(unit.at - Vector2(height * 0.2, height * 0.95), Vector2(height * 0.4, height * 0.4)))
	var plates: Array[Dictionary] = []
	var plate_bounds: Array[Rect2] = []
	var obstacles := hud_obstacles
	if is_third_evacuation and escort != null:
		obstacles = hud_obstacles.duplicate()
		obstacles.append(_route_badge_rect().grow(4.0))
		obstacles.append(_wagon_badge().grow(4.0))
	elif bell != null:
		obstacles = hud_obstacles.duplicate()
		for light: Vector2 in bell.lights:
			obstacles.append(_light_badge(light).grow(9.0))
	elif has_targetable_lamp_watchers() and seal_count() < seals.size():
		obstacles = hud_obstacles.duplicate()
		for index in seals.size():
			if _lamp_attack_target(index) != null:
				obstacles.append(_displayed_seal_badge(index).grow(4.0))
	elif protects_signal_lamp():
		var lamp_warning := active_lamp_leap()
		if lamp_warning != null:
			obstacles = hud_obstacles.duplicate()
			var badge := lamp_leap_button_rect(lamp_warning) if range_slot < 0 else _attack_badge_rect(lamp_warning)
			obstacles.append(badge.grow(4.0))
	var golem_support_active := boss_protected()
	var wagon_clearance := _wagon_badge().grow(8) if escort != null else Rect2()
	for unit in ordered:
		if unit.hp <= 0:
			continue
		var blocker := is_escort_blocker(unit)
		var reinforcement := golem_support_active and not unit.ally
		var name: String = unit.info.name
		if is_haeon_defense and not unit.ally and unit.info.id == "lantern_cricket":
			name = lamp_cricket_name(unit)
		var dyke_runner := is_dyke and unit == foes[0]
		var opening := dyke_runner and clock < dyke_exposed_until
		var tide_lamp := _tide_lamp_index(unit)
		if tide_lamp >= 0:
			opening = not seals[tide_lamp]
			name += " · 방어 해제" if opening else " · 방어"
		elif is_lookout and unit == foes[1]:
			if lookout_protects(unit, heroes[focus].at):
				name += " · 방호"
			else:
				name += " · 후방" if lookout_protects(unit) else " · 방호 해제"
				opening = true
		elif dyke_runner:
			name += " · 빈틈" if opening else " · 방어"
		var title_inset := PLATE_PRIORITY_INSET if blocker or reinforcement else PLATE_TITLE_INSET
		if not _plate_title_widths.has(name):
			_plate_title_widths[name] = ceilf(UI.HEADING.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, PLATE_TITLE_SIZE).x)
		var title_width := _plate_title_widths[name]
		var size := Vector2(maxf(82.0, title_width + title_inset + PLATE_TITLE_INSET), PLATE_HEIGHT)
		var anchor := unit.at - Vector2(0, _height(unit) + 7)
		var origin := (anchor - Vector2(size.x * 0.5, size.y + 2.0)).clamp(health_plate_area.position, health_plate_area.end - size)
		var offsets := PRIORITY_PLATE_OFFSETS if blocker or reinforcement else PLATE_OFFSETS
		var chosen := Rect2()
		for offset: Vector2i in offsets:
			var placed := Rect2(origin + Vector2(offset) * (size + Vector2(11, 5)), size)
			if not health_plate_area.encloses(placed):
				continue
			if blocker and wagon_clearance.intersects(placed):
				continue
			if _plate_overlaps(placed, obstacles) or _plate_overlaps(placed.grow(3), plate_bounds):
				continue
			# Retain a tappable label when every available position overlaps a sprite.
			if not chosen.has_area():
				chosen = placed
			if not _plate_overlaps(placed, upper_bodies):
				chosen = placed
				break
		if chosen.has_area():
			plate_bounds.append(chosen)
			plates.append({"unit": unit, "rect": chosen, "anchor": anchor, "escort_blocker": blocker,
				"golem_support": reinforcement, "title": name, "opening": opening})
	return plates

static func _plate_overlaps(candidate: Rect2, bounds: Array[Rect2]) -> bool:
	for rect in bounds:
		if candidate.intersects(rect):
			return true
	return false

func _draw_health_plate(entry: Dictionary) -> void:
	var unit: Unit = entry.unit
	var rect: Rect2 = entry.rect
	var anchor: Vector2 = entry.anchor
	var priority: bool = entry.escort_blocker or entry.golem_support
	var selected := unit.ally or unit == order_target
	var edge := Color("#a8dafe") if unit.ally else Color("#ffc1a3")
	if priority:
		edge = PRIORITY_ENEMY_COLOR
	edge.a = 1.0 if selected or priority else 0.56
	var connector := anchor.clamp(rect.position, rect.end)
	if connector.distance_to(anchor) > 4.0:
		draw_line(connector, anchor, edge, 1.4, true)
	draw_rect(rect, Color("#151f30"))
	draw_rect(rect, edge, false, 1.25)
	var title_inset := PLATE_PRIORITY_INSET if priority else PLATE_TITLE_INSET
	var title_ink := Color("#bff5e3") if entry.opening else UI.PAPER
	draw_string(UI.HEADING, rect.position + Vector2(title_inset, 23), entry.title, HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x - title_inset - PLATE_TITLE_INSET, PLATE_TITLE_SIZE, title_ink)
	if priority:
		var mark := rect.position + Vector2(5, 5)
		draw_rect(Rect2(mark, Vector2(16, 19)), Color("#704723"))
		draw_string(UI.HEADING, mark + Vector2(0, 15), "!", HORIZONTAL_ALIGNMENT_CENTER, 16, 16, PRIORITY_ENEMY_COLOR)
	var track := Rect2(rect.position + Vector2(6, 29), Vector2(rect.size.x - 12, 4))
	draw_rect(track, Color("#394458"))
	track.size.x *= float(unit.hp) / unit.max_hp
	draw_rect(track, Color("#c6efad") if unit.ally else Color("#ff9b86"))

func _combo_badge(target: Unit) -> Rect2:
	var badge := Rect2(target.at + Vector2(-26.0, 6.0), Vector2(52.0, 25.0))
	badge.position.y = minf(badge.position.y, PLATE_AREA.end.y - badge.size.y)
	for index in seals.size():
		var seal := _displayed_seal_badge(index)
		if not seal.has_area() or not seal.grow(5.0).intersects(badge):
			continue
		var below := seal.end.y + 5.0
		badge.position.y = below if below + badge.size.y <= PLATE_AREA.end.y else seal.position.y - badge.size.y - 5.0
	return badge

func _draw_combo_badge(target: Unit) -> void:
	var badge := _combo_badge(target)
	draw_rect(badge, Color("#322838"))
	draw_rect(badge, Color("#f3c778"), false, 1.6)
	draw_string(UI.BODY, badge.position + Vector2(0.0, 18.0), "연계",
		HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 17, Color("#ffe4a8"))

func _draw_interrupt_badges() -> void:
	var placed: Array[Rect2] = []
	for effect in effects:
		if effect.kind != "interrupt":
			continue
		var foe: Unit = effect.unit
		var at := foe.at - Vector2(INTERRUPT_BADGE_SIZE.x * 0.5, _height(foe) * 0.32)
		var badge := Rect2(at, INTERRUPT_BADGE_SIZE)
		while placed.any(func(previous: Rect2) -> bool: return previous.intersects(badge.grow(2.0))):
			badge.position.y -= INTERRUPT_BADGE_SIZE.y + 5.0
		placed.append(badge)
		var opacity := minf(1.0, float(effect.life) / 0.26)
		draw_rect(badge, Color(Color("#16292b"), opacity))
		draw_rect(badge, Color(INTERRUPT_AIM_COLOR, opacity), false, 1.5)
		draw_string(UI.BODY, badge.position + Vector2(0, 20), "공격 중단",
			HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 19, Color("#e5fff7", opacity))

func _draw_effect(fx: Dictionary) -> void:
	var fade: float = fx.life / fx.total
	var color: Color = fx.tint
	color.a *= fade
	var pos: Vector2 = fx.pos
	match fx.kind:
		"dyke_dust":
			var frame := mini(_dyke_dust.size() - 1, int((1.0 - fade) * _dyke_dust.size()))
			draw_texture_rect(_dyke_dust[frame], Rect2(pos - Vector2(70, 43), Vector2(140, 48)), false, color)
		"golem_armor_break":
			_draw_golem_armor_break(pos, 1.0 - fade)
		"war_flash":
			draw_rect(Rect2(pos, fx.size), Color(color, 0.28 * fade))
		"trace":
			draw_line(fx.from - Vector2(0, 56), pos - Vector2(0, 48), color, 3.5, true)
		"slash":
			var angle: float = fx.angle + lerpf(-1.75, -0.35, 1.0 - fade)
			draw_arc(pos, 33.0, angle, angle + 1.8, 18, color, 4.3, true)
			draw_arc(pos, 29.0, angle + 0.1, angle + 1.64, 18, Color(1.0, 0.95, 0.75, fade), 2.5, true)
		"number":
			var width := UI.HEADING.get_string_size(fx.copy, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
			var at := _number_baseline(fx) - Vector2(width * 0.5, 0.0)
			draw_string_outline(UI.HEADING, at, fx.copy, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, 4, Color(0.1, 0.1, 0.16, fade))
			draw_string(UI.HEADING, at, fx.copy, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, color)
		"impact":
			for ray in 4:
				var direction := Vector2.from_angle(ray * PI * 0.5 + PI * 0.22)
				var edge := pos + direction * lerpf(9.0, 19.0, 1.0 - fade)
				draw_line(edge, edge + direction * (8.0 * fade), color, 2.4, true)
		"stone_contact":
			for chip in 7:
				var direction := Vector2.from_angle(float(chip) * TAU / 7.0)
				var travel := direction * Vector2(49.0, 21.0) * ease(1.0 - fade, 0.5)
				var airborne := sin((1.0 - fade) * PI) * float(9 + 3 * (chip % 3))
				var edge := pos + travel - Vector2(0.0, airborne)
				draw_line(edge, edge + direction * (4.0 + 5.0 * fade), color, 2.0 + 2.0 * fade, true)
		"burst":
			var radius: float = fx.radius * lerpf(0.74, 1.02, ease(1.0 - fade, 0.45))
			_ellipse(pos, radius, radius / 1.45, Color(color, 0.13 * fade), color, 4.0 * fade + 1.0)
			if fade > 0.58:
				_ellipse(pos, radius * 0.89, radius * 0.89 / 1.45, Color.TRANSPARENT, Color("#fff0c3", (fade - 0.58) * 1.65), 2.2)
			for index in 11:
				var angle := float(index) * TAU / 11.0
				var spark := pos + Vector2(cos(angle), sin(angle) / 1.45) * radius
				draw_line(spark, spark - Vector2(2, 13.0 * fade), color, 2.2, true)

func _draw_golem_armor_break(origin: Vector2, progress: float) -> void:
	var spread := 1.0 - pow(1.0 - progress, 2.2)
	var opacity := 1.0 - smoothstep(0.48, 1.0, progress)
	for index in 8:
		var shard := GOLEM_ARMOR_SHARDS[index % GOLEM_ARMOR_SHARDS.size()]
		var direction := Vector2.from_angle(float(index) * TAU / 8.0 + 0.17)
		var launch := direction * Vector2(47.0, 26.0)
		var destination := direction * Vector2(134.0 + 16.0 * (index % 3), 61.0)
		var lift := sin(progress * PI) * (26.0 + 7.0 * (index % 3))
		var fall := 72.0 * progress * progress
		var shard_at := origin + launch.lerp(destination, spread) + Vector2(0.0, fall - lift)
		var spin := (1.0 if index % 2 == 0 else -1.0) * progress * (2.7 + 0.2 * index)
		var art_size := shard.get_size()
		var size := art_size * ((27.0 + 5.0 * (index % 4)) / maxf(art_size.x, art_size.y))
		draw_set_transform(shard_at, spin)
		draw_texture_rect(shard, Rect2(-size * 0.5, size), false, Color(1.0, 1.0, 1.0, opacity))
	draw_set_transform(Vector2.ZERO)
