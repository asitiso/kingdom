extends RefCounted

const Checkpoint = preload("res://scripts/checkpoint.gd")

enum ResumePoint {
	INTRO, RELAY_CLUES, BRIDGE_ROUTES, BRIDGE_FIGHT, BRIDGE_RECORD, REPAIR_CHOICES, REPAIR,
	CONTROL_FIGHT, CONTROL_RECORD, WATCH_CHOICES, WATCH,
	MISSION_FIGHT, MISSION_RECORD, ENVELOPE_CLUES, ENVELOPE_RECEIPT, LETTER_DRAFT, ENDING,
}

const ENTRY := "third_ridge_post"
const TITLE := "내일의 소인"
const LOCATION := "산등성이 연락소"
const KEEPER := "연락소지기 단아"
const BACKDROP := "res://assets/backdrops/third_ridge_post.webp"
const BRIDGE := "third_glass_bridge"
const BRIDGE_TITLE := "유리골 다리의 첫 종"
const REPAIR_YARD := "third_repair_yard"
const REPAIR_TITLE := "유리골 수리소"
const CONTROL_POST := "third_east_control_post"
const CONTROL_TITLE := "동쪽 통제소"
const WATCH_ROOM := "third_watch_room"
const WATCH_TITLE := "온휘의 감시실"
const ONHWI := "감독관 온휘"
const FOOTWAY := "footway"
const BELL_ROPE := "bell_rope"
const EVACUATE := "evacuate"
const HOLD_BELL := "hold_bell"
const THIRD_BELL := "third_bell_terrace"
const BATTLE_AREAS := [BRIDGE, CONTROL_POST, THIRD_BELL]
const RETURN_ROOM := "third_return_room"
const RETURN_TITLE := "종루 아래 반송실"
const STAMP_ROOM := "third_stamp_room"
const STAMP_TITLE := "옛 소인실"
const STAMP_IMPRESSION := "res://assets/backdrops/third_stamp_impression.webp"
const EPILOGUE := "third_departure_epilogue"
const FUTURE_KEEPER := "내일의 단아"
const FIRST_WARNING := "셋째 종이 울리면 다리가 닫힙니다.\n첫 종이 울리기 전에 유리골 다리로 와 주세요."
const STAMP_DIALOGUE := [
	[KEEPER, "반송 전표를 소인기에 맞췄어요.\n창밖의 빛이 바뀌었어요. 소인기에 적힌 날짜는 내일이에요."],
	[FUTURE_KEEPER, "첫 편지를 쓴 건 저예요.\n봉쇄 명령이 하루 먼저 집행됐고, 셋째 종에 문이 닫혔어요."],
	[FUTURE_KEEPER, "갇힌 사람들의 이름을 적다가 이 방을 찾았어요.\n이 장치로 우편물을 하루 전으로 보낼 수 있더군요."],
	[KEEPER, "그래서 우리가 첫 종 전에 올 수 있었군요.\n지금 이 편지를 보내면 해율이 받아서 레온에게 전할 거예요."],
]
const ENVELOPE_ART := "res://assets/backdrops/third_blank_envelope.webp"
const RETURN_CLUES := [
	["봉투 뒷면", "덮개에 두 겹의 원과 초승달이 눌려 있습니다.\n빛을 비스듬히 비추자 표식이 또렷해집니다."],
	["반송함 목록", "동쪽 통제소 장부함은 네모 표식을 씁니다.\n옛 소인실에서 온 우편에는 두 겹의 원과 초승달이 찍힙니다."],
]
const RETURN_TRACED := [
	[KEEPER, "반송함에 딸려 온 전표예요. 여기 교대패 번호가 적혀 있어요.\n이 번호가 새겨진 교대패는 지금도 제 주머니에 있죠."],
	["레온", "소인실에서 이 봉투를 접수한 사람은 단아 씨였군요.\n전표에는 내일 날짜와 셋째 종 직후라고 적혀 있어요."],
	[KEEPER, "그때의 제가 우리에게 이 편지를 보낸 거라면,\n무엇을 보고 경고를 썼는지 옛 소인실에서 확인해야겠어요."],
]
const BELL_TITLE := "셋째 종루"
const EVACUATION_TITLE := "종루 아래 대피길"
const BELL_GUARDIAN := "third_bell_guardian"
const BELL_START := [Vector2(586, 451), Vector2(541, 399), Vector2(459, 442), Vector2(511, 507)]
const EVACUATION_START := [Vector2(392, 462), Vector2(319, 403), Vector2(238, 426), Vector2(331, 513)]
const BELL_REFUGES := [Vector2(435, 465), Vector2(940, 492)]
const WATCH_ORDERS := {
	EVACUATE: ["주민부터 건너보내기", "마루가 주민들을 대피길로 안내합니다.\n피난 수레를 두 구간에 걸쳐 호위합니다.",
		"파수병은 아래 우편길로 보내죠.\n마루, 주민들을 맡아 줘요. 제가 종루 열쇠를 가져오겠습니다."],
	HOLD_BELL: ["셋째 종부터 막기", "온휘에게 열쇠를 받아 종루에 들어갑니다.\n수호기의 충전을 끊거나 안전 지대로 피합니다.",
		"종루 열쇠를 받으세요. 마루는 주민들을 데리고 입구에서 기다려 줘요.\n셋째 종을 막으면 제가 대피 신호를 보내겠습니다."],
}
const PRACTICE_GOALS := {
	EVACUATE: "수레 체력 75% 이상으로 도착",
	HOLD_BELL: "셋째 종을 한 번 이상 끊고 울림 없이 승리",
	BRIDGE: "망루 사수가 합류하기 전에 승리",
	CONTROL_POST: "경보를 한 번 이상 끊고 발동 없이 승리",
}
const PRACTICE_MISSIONS := {
	EVACUATE: ["피난 수레 호위", "전술 목표 · " + PRACTICE_GOALS[EVACUATE]],
	HOLD_BELL: ["셋째 종루 전투", "전술 목표 · " + PRACTICE_GOALS[HOLD_BELL]],
	BRIDGE: ["유리골 다리", "돌계단과 아래 우편길에서 각각 시작해 봅니다."],
	CONTROL_POST: ["동쪽 통제소", "수리 결과에 따른 배치와 첫 경보를 비교합니다."],
}
const WATCH_EVIDENCE := {
	FOOTWAY: [["레온", "견습공이 내일 날짜의 봉쇄 명령을 봤어요.\n아직 사람이 남아 있는데 장부에는 벌써 끝났다고 적혀 있어요."],
		[ONHWI, "내일 아침까지 주민들을 건너보내고 다리를 닫으려 했습니다.\n그 완료 도장을 누가 찍었는지 알아봐야겠군요."]],
	BELL_ROPE: [["레온", "둘째 종줄을 뗐는데도 문 안쪽 톱니는 돌았습니다.\n종이 안 울려도 장부의 명령이 집행되나요?"],
		[ONHWI, "종은 주민에게 보내는 신호입니다. 문은 종루가 제어해요.\n명령이 넘어갔다면 문은 이미 움직이고 있을 겁니다."]],
}
const GATE_WARDEN := "gear_warden"
const CONTROL_START := [Vector2(404, 457), Vector2(354, 407), Vector2(316, 487), Vector2(407, 523)]
const FLANK_START := [Vector2(576, 389), Vector2(553, 436), Vector2(482, 397), Vector2(470, 458)]
const CONTROL_ALERT_DELAY := 1.3
const CUT_ROPE_ALERT_DELAY := 6.0
const MARU := "다리 수리공 마루"
const REPAIRS := {
	FOOTWAY: ["대피 발판 고치기", "견습공을 구하고 옆 통로를 엽니다.\n이나가 감시기 가까이에서 전투를 시작합니다.",
		"발판이 버텨 줬어요. 견습공도 건너왔습니다. 돌기둥에 내일 날짜가 찍힌 봉쇄 명령이 붙어 있대요."],
	BELL_ROPE: ["둘째 종줄 떼기", "종줄을 떼어 문이 움직이는지 확인합니다.\n입구에서 시작하고 첫 봉쇄 경보가 늦어집니다.",
		"둘째 종은 잠잠한데 문 안쪽의 톱니가 돌았어요. 누군가 종을 울리지 않고도 문을 닫을 수 있어요."],
}
const SCOUT := "ironwing_scout"
const REINFORCEMENT := "fortress_archer"
const STEPS := "steps"
const POST_ROAD := "post_road"
const ROUTES := {
	STEPS: ["돌계단", "위쪽에 모여 진입합니다.\n이나가 순찰기를 바로 노릴 수 있습니다.",
		[Vector2(490, 394), Vector2(542, 371), Vector2(428, 385), Vector2(471, 444)]],
	POST_ROAD: ["아래 우편길", "아래쪽에서 간격을 벌립니다.\n종의 범위에서 빠져나오기 쉽습니다.",
		[Vector2(503, 479), Vector2(392, 501), Vector2(452, 516), Vector2(334, 458)]],
}
const OPENING := [
	["레온", "해율이 이 봉투를 우리에게 맡겼어요. 선재와 하진의 답장을 전한 날, 산등성이 연락소 앞으로 도착했대요."],
	["수로항법사 이나", "소인이 이상해요. 오늘은 아직 종도 안 울렸는데, 봉투에는 내일 날짜가 찍혀 있어요."],
	[KEEPER, "봉투에 적힌 이름은 제 이름이에요. 글씨도 제 글씨고요. 하지만 저는 이 편지를 쓴 적이 없어요."],
]
const CLUES := [
	["봉투의 소인", "내일 새벽에 찍힌 소인입니다. 편지에는 ‘세 번째 종이 울리면 다리가 닫힌다’고 적혀 있습니다."],
	["다리 통행표", "내일은 유리골 다리에서만 새벽 종을 세 번 울립니다. 첫 종이 울리기 전에는 우편길로 갈 수 있습니다."],
]
const ENDING := [
	["레온", "유리골 다리군요. 종이 울리기 전에 저 건너편에 편지를 전해야겠어요."],
	[KEEPER, "같이 가요. 내일의 제가 편지를 써야 했다면, 오늘의 제가 직접 전하고 싶어요."],
]
const REPAIR_MEETING := [
	["레온", "마루 씨? 단아 씨 앞으로 온 편지에 당신 이름이 적혀 있었어요."],
	[MARU, "쉿, 발판 아래에 견습공이 있어요.\n어젯밤 문이 혼자 닫히면서 제 손에 손잡이만 남았어요."],
	[KEEPER, "편지엔 셋째 종이 울리면 다리가 닫힌다고 쓰여 있어요. 제 글씨인데 저는 쓴 적이 없어요."],
	[MARU, "그럼 셋째 종 전에 움직여야죠. 대피 발판을 먼저 잇거나, 둘째 종줄을 떼서 문이 계속 움직이는지 볼 수 있어요. 어느 쪽부터 할까요?"],
]

static func progress(path: String) -> Dictionary:
	for candidate: String in [path, path + ".tmp"]:
		var checkpoint := ConfigFile.new()
		if not FileAccess.file_exists(candidate) or checkpoint.load(candidate) != OK:
			continue
		var route: Variant = checkpoint.get_value("bridge", "route", "")
		if route is String and ROUTES.has(route):
			var cleared: bool = checkpoint.get_value("bridge", "cleared", false) == true
			var repair: Variant = checkpoint.get_value("repair", "first", "")
			var valid_repair: bool = cleared and repair is String and REPAIRS.has(repair)
			var control_started: bool = valid_repair and checkpoint.get_value("control", "started", false) == true
			var control_cleared: bool = control_started and checkpoint.get_value("control", "cleared", false) == true
			var order: Variant = checkpoint.get_value("watch", "order", "")
			var valid_order: bool = control_cleared and order is String and WATCH_ORDERS.has(order)
			var mission_started: bool = valid_order and checkpoint.get_value("mission", "started", false) == true
			var mission_cleared: bool = mission_started and checkpoint.get_value("mission", "cleared", false) == true
			var envelope_traced: bool = mission_cleared and checkpoint.get_value("envelope", "traced", false) == true
			var clues: Variant = checkpoint.get_value("envelope", "clues", 0)
			var envelope_clues: int = clues if mission_cleared and clues is int and clues in [0, 1, 2, 3] else 0
			return {"route": route, "cleared": cleared, "repair": repair if valid_repair else "",
				"repair_choices_opened": cleared and checkpoint.get_value("repair", "choices_opened", false) == true,
				"control_started": control_started,
				"control_cleared": control_cleared,
				"watch_order": order if valid_order else "",
				"watch_choices_opened": control_cleared and checkpoint.get_value("watch", "choices_opened", false) == true,
				"mission_started": mission_started,
				"mission_cleared": mission_cleared,
				"envelope_clues": envelope_clues,
				"envelope_traced": envelope_traced,
				"letter_prepared": envelope_traced and checkpoint.get_value("ending", "letter_prepared", false) == true,
				"letter_sent": envelope_traced and checkpoint.get_value("ending", "letter_sent", false) == true,
				"bell_rang": checkpoint.get_value("bridge", "bell_rang", false) == true, "source": candidate}
		var opening: Variant = checkpoint.get_value("relay", "clues", 0)
		if not checkpoint.has_section("bridge") and opening is int and opening in [1, 2, 3]:
			return {"route": "", "cleared": false, "opening_clues": opening,
				"bridge_routes_opened": opening == 3 and checkpoint.get_value("relay", "bridge_routes_opened", false) == true,
				"source": candidate}
	return {}

static func resume_point(record: Dictionary) -> ResumePoint:
	if record.is_empty():
		return ResumePoint.INTRO
	if record.route.is_empty():
		return ResumePoint.BRIDGE_ROUTES if record.bridge_routes_opened else ResumePoint.RELAY_CLUES
	if record.letter_sent:
		return ResumePoint.ENDING
	if record.letter_prepared:
		return ResumePoint.LETTER_DRAFT
	if record.envelope_traced:
		return ResumePoint.ENVELOPE_RECEIPT
	if record.envelope_clues != 0:
		return ResumePoint.ENVELOPE_CLUES
	if record.mission_cleared:
		return ResumePoint.MISSION_RECORD
	if record.mission_started:
		return ResumePoint.MISSION_FIGHT
	if not record.watch_order.is_empty():
		return ResumePoint.WATCH
	if record.watch_choices_opened:
		return ResumePoint.WATCH_CHOICES
	if record.control_cleared:
		return ResumePoint.CONTROL_RECORD
	if record.control_started:
		return ResumePoint.CONTROL_FIGHT
	if not record.repair.is_empty():
		return ResumePoint.REPAIR
	if record.repair_choices_opened:
		return ResumePoint.REPAIR_CHOICES
	return ResumePoint.BRIDGE_RECORD if record.cleared else ResumePoint.BRIDGE_FIGHT

static func valid_practice_record_key(key: String) -> bool:
	if key.get_slice_count("/") != 2:
		return false
	var mission := key.get_slice("/", 0)
	var variant := key.get_slice("/", 1)
	match mission:
		BRIDGE:
			return ROUTES.has(variant)
		CONTROL_POST:
			return REPAIRS.has(variant)
		EVACUATE, HOLD_BELL:
			return variant.is_empty()
	return false

static func save_opening_clue(path: String, index: int) -> Error:
	if index < 0 or index >= CLUES.size():
		return ERR_INVALID_PARAMETER
	var current := progress(path)
	if not current.get("route", "").is_empty():
		return ERR_UNAVAILABLE
	var saved: int = current.get("opening_clues", 0)
	var clues := saved | (1 << index)
	if clues == saved:
		return OK
	if not current.is_empty():
		return _write_progress(path, current.source, "relay", "clues", clues)
	var checkpoint := ConfigFile.new()
	checkpoint.set_value("relay", "clues", clues)
	return _commit_progress(checkpoint, path, path)

static func save_bridge_routes_opened(path: String) -> Error:
	var current := progress(path)
	if current.get("opening_clues", 0) != 3:
		return ERR_UNAVAILABLE
	if current.bridge_routes_opened:
		return OK
	return _write_progress(path, current.source, "relay", "bridge_routes_opened", true)

static func save_bridge(path: String, route: String, cleared: bool, bell_rang := false) -> Error:
	if not ROUTES.has(route):
		return ERR_INVALID_PARAMETER
	var current := progress(path)
	if current.get("cleared", false):
		return OK
	var checkpoint := ConfigFile.new()
	checkpoint.set_value("bridge", "route", route)
	checkpoint.set_value("bridge", "cleared", cleared)
	checkpoint.set_value("bridge", "bell_rang", bell_rang)
	return _commit_progress(checkpoint, path, current.get("source", path))

static func save_repair_choices_opened(path: String) -> Error:
	var current := progress(path)
	if not current.get("cleared", false):
		return ERR_UNAVAILABLE
	if current.repair_choices_opened or not current.repair.is_empty():
		return OK
	return _write_progress(path, current.source, "repair", "choices_opened", true)

static func save_repair(path: String, repair: String) -> Error:
	if not REPAIRS.has(repair):
		return ERR_INVALID_PARAMETER
	var current := progress(path)
	if not current.get("cleared", false):
		return ERR_UNAVAILABLE
	if not current.repair.is_empty():
		return OK if current.repair == repair else ERR_ALREADY_IN_USE
	return _write_progress(path, current.source, "repair", "first", repair)

static func save_control_post(path: String, cleared: bool) -> Error:
	var current := progress(path)
	if current.get("repair", "").is_empty() or (cleared and not current.control_started):
		return ERR_UNAVAILABLE
	if current.control_cleared or (current.control_started and not cleared):
		return OK
	return _write_progress(path, current.source, "control", "cleared" if cleared else "started", true)

static func save_watch_choices_opened(path: String) -> Error:
	var current := progress(path)
	if not current.get("control_cleared", false):
		return ERR_UNAVAILABLE
	if current.watch_choices_opened or not current.watch_order.is_empty():
		return OK
	return _write_progress(path, current.source, "watch", "choices_opened", true)

static func save_watch_order(path: String, order: String) -> Error:
	if not WATCH_ORDERS.has(order):
		return ERR_INVALID_PARAMETER
	var current := progress(path)
	if not current.get("control_cleared", false):
		return ERR_UNAVAILABLE
	if not current.watch_order.is_empty():
		return OK if current.watch_order == order else ERR_ALREADY_IN_USE
	return _write_progress(path, current.source, "watch", "order", order)

static func save_mission(path: String, cleared: bool) -> Error:
	var current := progress(path)
	if current.get("watch_order", "").is_empty() or (cleared and not current.mission_started):
		return ERR_UNAVAILABLE
	if current.mission_cleared or (current.mission_started and not cleared):
		return OK
	return _write_progress(path, current.source, "mission", "cleared" if cleared else "started", true)

static func save_envelope_clue(path: String, index: int) -> Error:
	if index < 0 or index >= RETURN_CLUES.size():
		return ERR_INVALID_PARAMETER
	var current := progress(path)
	if not current.get("mission_cleared", false):
		return ERR_UNAVAILABLE
	var clues: int = current.envelope_clues | (1 << index)
	if current.envelope_traced or current.envelope_clues == clues:
		return OK
	return _write_progress(path, current.source, "envelope", "clues", clues)

static func save_envelope_trace(path: String) -> Error:
	var current := progress(path)
	if not current.get("mission_cleared", false):
		return ERR_UNAVAILABLE
	if current.envelope_traced:
		return OK
	if current.envelope_clues != (1 << RETURN_CLUES.size()) - 1:
		return ERR_UNAVAILABLE
	return _write_progress(path, current.source, "envelope", "traced", true)

static func save_letter_draft(path: String) -> Error:
	var current := progress(path)
	if not current.get("envelope_traced", false):
		return ERR_UNAVAILABLE
	if current.letter_prepared or current.letter_sent:
		return OK
	return _write_progress(path, current.source, "ending", "letter_prepared", true)

static func save_first_letter(path: String) -> Error:
	var current := progress(path)
	if current.get("letter_sent", false):
		return OK
	if not current.get("letter_prepared", false):
		return ERR_UNAVAILABLE
	return _write_progress(path, current.source, "ending", "letter_sent", true)

static func _write_progress(path: String, source: String, section: String, key: String, value: Variant) -> Error:
	var checkpoint := ConfigFile.new()
	var loaded := checkpoint.load(source)
	if loaded != OK:
		return loaded
	checkpoint.set_value(section, key, value)
	return _commit_progress(checkpoint, path, source)

static func _commit_progress(checkpoint: ConfigFile, path: String, source: String) -> Error:
	if source != path:
		var recovered := DirAccess.rename_absolute(source, path)
		if recovered != OK:
			return recovered
	return Checkpoint.commit_config(checkpoint, path)
