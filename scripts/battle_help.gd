extends Control

signal closed()
signal skills_requested(button: Button)
signal combos_requested(button: Button)

const UI = preload("res://scripts/ui.gd")
const Third = preload("res://scripts/third_prologue.gd")
const SIZE := Vector2(796, 543)
const THIRD_EVACUATION := "third_bell_evacuation"
const GUIDES := {
	Third.BRIDGE: [Third.BRIDGE_TITLE,
		"버튼이 뜨면 ‘이나 · 첫 종 끊기’를 누르세요.\n순찰기를 지정한 뒤 ‘썰물 매듭’을 써도 됩니다.",
		"종이 울리면 망루 사수가 합류합니다. 적을 모두 쓰러뜨리세요."],
	Third.CONTROL_POST: [Third.CONTROL_TITLE,
		"‘봉쇄 경보’에 ‘이나 · 경보 끊기’가 뜨면 누르세요.\n감시기를 지정하고 ‘썰물 매듭’을 써도 됩니다.",
		"붉은 원을 벗어나 공격을 피하고 적을 물리치세요."],
	Third.THIRD_BELL: [Third.BELL_TITLE,
		"충전 중 ‘이나 · 셋째 종 끊기’가 뜨면 누르세요.",
		"상단 체력표로 지정해 집중 공격을 해도 끊을 수 있어요.\n‘안전 지대로’를 누르면 밝은 원으로 이동합니다."],
	THIRD_EVACUATION: [Third.EVACUATION_TITLE,
		"‘호위 시작’을 누르세요. 수레는 가까운 얼어붙은 적을 지나갈 수 있어요. 중간 길목에서는 모든 적을 물리치세요.",
		"피격 경고가 뜨면 ‘이나 · 수레 공격 끊기’나 ‘수레 공격자 지정’을 누르세요.\n지정한 적을 쓰러뜨리면 복귀합니다. 수레가 피난처에 도착하면 승리합니다."],
	"windbreak_dyke": ["바람막이 제방",
		"달음꾼이 어깨를 낮추면 ‘돌진 피하기’를 누르거나 붉은 경로 밖으로 직접 이동하세요.",
		"돌진을 끊거나 피한 뒤 이름표에 ‘빈틈’이 보이면 공격하세요. 어깨 갑옷이 풀려 피해가 온전히 들어갑니다."],
	"tide_corridor": ["밀물 회랑",
		"감시병은 꺼진 표지등에 수압탄을 쏩니다. 붉은 예고가 없는 쪽부터 밝혀도 됩니다.",
		"표지등에 도착하면 같은 쪽 감시병의 방어가 풀립니다. 두 곳을 밝히고 감시병을 쓰러뜨리세요."],
	"sluice_lookout": ["수문 전망대",
		"방패병은 안쪽 사수의 정면을 막습니다. 바깥 사수는 바로 공격할 수 있습니다.",
		"‘방패 뒤로’로 후방에 가거나 방패병을 얼리세요. ‘후방’이나 ‘방호 해제’가 표시되면 안쪽 사수를 공격하세요."],
	"last_ferry": ["마지막 나루",
		"표지등 두 곳을 밝혀 수호기의 방어를 푸세요. 위험 예고가 없는 쪽으로 먼저 갈 수 있습니다.",
		"밀물 파동은 붉은 길 밖으로 피하거나 민트색 ‘!’가 표시된 동료의 기술로 끊으세요. 동료를 고르면 기술 버튼에 ‘파동 중단’이 표시됩니다."],
	"forest": ["사라진 숲길",
		"고블린 궁수를 먼저 노리세요. 후속 무리의 사냥개는 돌진 표시 밖으로 피하세요.",
		"에다로 적을 얼리고 레온을 가까이 보내면 서리 분쇄를 쓸 수 있습니다."],
	"boss": ["고대의 석조 유적",
		"강타나 지진으로 바닥이 붉어지면 표시된 범위 밖으로 이동하세요.",
		"돌갑옷이 생기면 ‘지원군 지정’ 또는 ! 이름표를 눌러 지원군을 먼저 쓰러뜨리세요."],
	"canal": ["안개 도시의 운하",
		"‘가까운 봉인으로’ 또는 푸른 봉인을 누르면 선택한 동료가 도착해 봉인을 끕니다.",
		"봉인 두 곳을 끄면 장막이 사라집니다. 등불령이 등불을 들면 넓은 붉은 원을 피하세요."],
	"bell_tower": ["기억 종탑",
		"종을 준비하면 에다로 얼리거나 표시된 피해량만큼 공격해 끊으세요.",
		"조작 중인 동료는 ‘안전 지대로’ 또는 빛의 이름표로 피하세요. 다른 동료는 거리에 맞춰 먼저 움직입니다."],
	"escort_bridge": ["성채의 돌다리",
		"수레 따라가기를 눌러 곁을 지키세요. 동료가 곁에 있어야 수레가 움직입니다.",
		"수레를 위협하는 적을 먼저 막고, 중간 길목에서는 남은 적을 모두 물리치세요."],
	"sequel_willow_sand_buoy_escort": ["은모래 부표선 호위",
		"‘호위 시작’을 누른 뒤 부표선 곁을 지키세요. 가까운 적이 남아 있으면 배가 멈춥니다.",
		"중간 길목을 지나면 양쪽에서 적이 옵니다. 뒤에서 접근하는 사수도 확인하세요."],
	"sequel_willow_sand_west_quay": ["은모래 서쪽 나루",
		"바깥 사수부터 공격하거나 ‘방패 뒤로’로 돌아 안쪽 사수의 엄호를 우회하세요.",
		"수압탄 예고가 보이면 ‘수압탄 피하기’를 누르거나 붉은 범위 밖으로 이동하세요."],
	"sequel_mooring_patrol": ["정박장 검표대",
		"앞줄의 적이 몰려오면 이나의 ‘썰물 매듭’으로 발을 묶으세요.",
		"붉은 공격 범위를 벗어난 뒤 ‘뒤쪽 사수 지정’을 눌러 공격하세요."],
	"sequel_drydock_escape": ["폐선 조선소 철수로",
		"‘방패 뒤로’로 우회한 뒤 ‘안쪽 사수 공격’을 누르세요. 방패병이 얼거나 쓰러져도 사수를 공격할 수 있습니다.",
		"붉은 원이 나타나면 ‘수압탄 피하기’를 누르거나 범위 밖으로 이동하세요. 적을 모두 물리치면 철수할 수 있습니다."],
	"sequel_salt_cargo_escort": ["달염전 보급 수레 호위",
		"수레나 ‘호위 시작’을 누르세요. 수레 곁을 지키고 길을 막는 적을 쓰러뜨리면 다시 움직입니다.",
		"‘수레 공격자 지정’으로 위협을 노리세요. 지정한 적을 쓰러뜨리면 수레 곁으로 돌아갑니다."],
	"sequel_west_warning_guard": ["쌍탑 망루 앞 전투",
		"망루 파동을 충전할 때 ‘이나 · 파동 끊기’를 누르거나 파수기에 공격을 집중하세요.",
		"거리가 멀면 ‘안전 지대로’를 누르고 빛 안에서 파동이 지나갈 때까지 기다리세요."],
	"sequel_midnight_quay_pursuit": ["자정 부두 추격대",
		"붉은 돌진 경로가 보이면 ‘돌진 피하기’를 누르거나 옆으로 이동하세요.",
		"달음꾼이 제동하면 방어가 풀립니다. ‘달음꾼 공격’을 눌러 빈틈에 반격하세요."],
	"sequel_observatory_defense": ["관측실 입구 등불 방어",
		"아래 버튼으로 등불을 노리는 귀뚜라미를 지정하세요. ‘이나 · 도약 끊기’가 뜨면 눌러 차단하세요.",
		"두 번째 습격은 양쪽에서 옵니다. 불씨를 하나 이상 남기고 적을 모두 물리치세요."],
	"sequel_return_post_guard": ["귀환 우편로 검문",
		"위쪽이나 아래쪽 표지등을 밝히면 같은 쪽 감시병의 방어가 풀립니다. 불을 밝힌 뒤 ‘공격’ 표식으로 감시병을 지정하세요.",
		"첫 점등 뒤 방패병이 합류합니다. 수압탄을 피하면서 두 등을 밝히고 남은 적을 물리치세요."],
	"sequel_west_buoy_guard": ["해식 동굴 부표 방어",
		"회수관의 보라색 침묵 파문에 맞으면 잠시 스킬을 쓸 수 없습니다. 파문 범위 밖으로 이동하세요.",
		"‘이나 · 파문 끊기’가 뜨면 눌러 썰물 매듭을 쓰세요. 회수관과 지원병을 물리치면 부표를 조사할 수 있습니다."],
	"sequel_customs_gallery_guard": ["검표탑 회랑 수호기",
		"회랑 파동이 바닥의 한쪽을 덮습니다. ‘안전 구역으로’를 누르거나 붉은 구역 반대편으로 이동하세요.",
		"파동 뒤 빈틈이 열리면 ‘수호기 공격’을 누르세요. 빈틈이 닫히기 전에 공격하면 피해가 늘어납니다."],
	"sequel_dawn_reply_post": ["새벽 우편소",
		"‘등불 위협 지정’으로 귀뚜라미를 먼저 노리세요.",
		"전장에 ‘등불 도약 · 끊기’가 뜨면 눌러 썰물 매듭을 쓰세요."],
	"sequel_willow_sand_crew_rescue": ["바위턱 구조 작전",
		"‘등불 위협 지정’으로 귀뚜라미부터 노리세요.\n두 번째 습격은 양쪽에서 옵니다.",
		"전장에 ‘등불 도약 · 끊기’가 뜨면 눌러 구조 등불을 지키세요."],
	"sequel_willow_haeon_defense": ["옛 접안장 방어전",
		"두 번째 습격은 양쪽에서 옵니다. ‘등불 도약’은 남은 시간입니다.",
		"‘이나 · 도약 끊기’를 누르면 동료를 바꾸지 않고 썰물 매듭을 씁니다."],
	"sequel_willow_upstream_gate": ["상류 수문 돌파",
		"표지등을 밝히면 같은 쪽 감시병의 방어가 풀립니다. 수압탄 예고가 없는 쪽부터 밝힐 수 있어요.",
		"첫 점등 때 뒤에서 방패병이 들어옵니다. 두 표지등을 밝히고 남은 적을 쓰러뜨리세요."],
	"sequel_willow_old_drain": ["옛 배수로 추격전",
		"파동은 위아래와 좌우를 번갈아 덮습니다.\n범위 안은 ‘안전 구역으로’, 경로만 위험하면 ‘이동 멈추기’.",
		"파동 뒤 ‘수호기 공격’으로 지정하세요. 받는 피해 65% → 135%."],
	"sequel_willow_nameless_archive": ["무명 서고 구출전",
		"첫 종까지 ‘가까운 봉인으로’를 눌러 두 곳 모두 해제하세요. 원본을 확보하면 시간이 멈춥니다.",
		"봉인을 풀 때마다 적이 합류합니다. 감독관의 보라색 파문을 피하거나 이나의 ‘썰물 매듭’으로 끊으세요."],
	"memory_nave": ["기억의 예배실",
		"유나의 기억의 노래 안에서 회복하고 침묵을 풉니다. ‘회복 원으로’를 눌러 이동하세요.",
		"노래 버튼을 전장으로 끌어 붉은 예고 범위 밖에 회복 원을 놓을 수 있습니다."],
	"beacon_platform": ["별빛 봉화대",
		"별빛 파동을 끊으려면 티오의 측량 장치 범위 안에 수호자를 넣으세요.",
		"파수충이 뿔을 들면 몸 주위에 파동이 퍼집니다. 붉은 원 밖으로 물러나세요."],
	"war_memory": ["전쟁의 기억",
		"바닥 절반이 붉어지면 반대편을 누르거나 안전 구역으로 버튼을 사용하세요.",
		"파동이 지나가면 갑옷에 빈틈이 생깁니다. 그때 공격을 집중하세요."],
	"reunion_crossing": ["역참의 돌여울",
		"동료 지원은 한 번 쓸 수 있습니다. 버튼에 복귀할 동료의 이름이 나타납니다.",
		"쓰러진 동료가 없을 때 누르면 살아 있는 동료에게 보호막을 씌웁니다."],
	"void_gate": ["공허의 문",
		"핵의 체력이 절반에 닿아 장막이 생기면 여덟의 합동기를 누르세요.",
		"장막을 깬 뒤에는 붉은 원을 피하며 핵을 마저 공격하세요."]
}
const CONTROLS := [
	["이동과 공격", "바닥을 끌어 이동하고 적이나 보스 체력표를 눌러 공격합니다."],
	["동료 전환", "초상화로 전환합니다. 번호는 준비된 기술, !는 피격 위험입니다."],
	["스킬", "탭으로 즉시 사용 · 끌어 조준 · ‘조준 선택’에서 스킬과 목표 탭"],
	["합동기", "버튼에서 발동 조건과 재사용까지 남은 시간을 확인합니다."]
]

func configure(center: Vector2, area: String, close_caption := "뒤로") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, Rect2(center - SIZE * 0.5, SIZE))
	UI.panel(self, Rect2(Vector2.ZERO, SIZE))
	UI.label(self, Rect2(31, 19, 734, 54), "전투 도움말", 39, UI.PAPER, true)
	var skills := UI.button(self, Rect2(614, 23, 152, 49), "동료 기술", Callable(), false, 20)
	skills.name = "CompanionSkillsButton"
	skills.pressed.connect(func() -> void: skills_requested.emit(skills))
	var combos := UI.button(self, Rect2(450, 23, 152, 49), "합동기 안내", Callable(), false, 20)
	combos.name = "ComboGuideButton"
	combos.pressed.connect(func() -> void: combos_requested.emit(combos))
	UI.panel(self, Rect2(30, 83, 736, 185), UI.PANEL_RAISED, Color("#ad8864"))
	var guide: Array = GUIDES[area]
	UI.label(self, Rect2(50, 94, 696, 44), guide[0], 29, UI.GOLD, true).name = "Encounter"
	var tactics := UI.label(self, Rect2(50, 142, 696, 114), "", 23)
	tactics.name = "Tactics"
	tactics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tactics.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	tactics.text = "%s\n%s" % [guide[1], guide[2]]
	UI.label(self, Rect2(31, 279, 734, 39), "기본 조작", 27, UI.PAPER, true)
	for index in CONTROLS.size():
		var y := 323.0 + index * 34.0
		var tip: Array = CONTROLS[index]
		UI.label(self, Rect2(31, y, 130, 32), tip[0], 21, UI.GOLD)
		UI.label(self, Rect2(170, y, 595, 32), tip[1], 21, UI.MUTED)
	var back := UI.button(self, Rect2(614, 474, 152, 51), close_caption, closed.emit, true)
	back.name = "Back"
	back.focus_next = back.get_path_to(skills)
	back.focus_previous = back.get_path_to(combos)
	back.focus_neighbor_top = back.focus_next
	back.focus_neighbor_bottom = NodePath(".")
	back.focus_neighbor_left = NodePath(".")
	back.focus_neighbor_right = NodePath(".")
	skills.focus_next = skills.get_path_to(combos)
	skills.focus_previous = skills.get_path_to(back)
	skills.focus_neighbor_bottom = skills.focus_previous
	skills.focus_neighbor_top = NodePath(".")
	skills.focus_neighbor_left = skills.focus_next
	skills.focus_neighbor_right = NodePath(".")
	combos.focus_next = combos.get_path_to(back)
	combos.focus_previous = combos.get_path_to(skills)
	combos.focus_neighbor_bottom = combos.focus_next
	combos.focus_neighbor_top = NodePath(".")
	combos.focus_neighbor_left = NodePath(".")
	combos.focus_neighbor_right = combos.focus_previous
	back.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
