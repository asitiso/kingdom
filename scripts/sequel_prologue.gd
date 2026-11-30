extends RefCounted

const Progress = preload("res://scripts/sequel_progress.gd")
const ART := "res://assets/backdrops/sequel_first_reply.webp"
const BATTLE := "sequel_sluice"
const HOMECOMING := "sequel_homecoming"
const LUMO := "종지기 루모"
const OUTER_HARBOR := "sequel_outer_harbor"
const CUSTOMS := "sequel_customs"
const CHART := "sequel_chart"
const VOYAGE := "sequel_first_voyage"
const VOYAGE_ARRIVAL_ART := "sequel_voyage_arrival"
const LANDING := "sequel_landing"
const BELL_TOWER := "sequel_evening_bell"
const ERASED_HOUSE := "sequel_erased_house"
const WATERWAY_ARCHIVE := "sequel_waterway_archive"
const INSPECTION := "sequel_inspection_walkway"
const INSPECTION_FLOOD := "sequel_inspection_flooded"
const OBSERVATORY := "sequel_tidal_observatory"
const OBSERVATORY_DEFENSE := "sequel_observatory_defense"
const OBSERVATORY_DEFENSE_TITLE := "관측실 입구 등불 방어"
const RESCUE := "sequel_rescue_gallery"
const RESCUE_FLOOD := "sequel_rescue_gallery_flooded"
const REUNION := "sequel_mira_reunion"
const BLUE_BRIDGE := "sequel_blue_bridge"
const PILLAR_MAILBOX := "sequel_pillar_mailbox"
const PILLAR_MAILBOX_OPEN := "sequel_pillar_mailbox_open"
const CUSTOMS_LEDGER := "sequel_customs_ledger"
const CUSTOMS_GALLERY_GUARD := "sequel_customs_gallery_guard"
const CUSTOMS_GALLERY_GUARD_TITLE := "검표탑 회랑 수호기"
const OLD_BEACON_ROOM := "sequel_old_beacon_room"
const OUTER_MAIL := "sequel_outer_mail"
const OUTER_MAIL_TITLE := "외곽 우편로"
const OUTER_WATCHER := "bronze_route_watcher"
const OUTER_REPLY := "sequel_outer_reply"
const HARAM := "나루 심부름꾼 하람"
const OUTER_REPLY_SCENE := [
	[HARAM, "수레가 도착하기도 전에 저 빈 배가 떠내려왔어요. 등대섬에서 보낸 편지가 한 통 실려 있었고요."],
	["수로항법사 이나", "‘이나에게.’ 이건 어머니 글씨예요. 고향으로 가는 길이 끊긴 날부터 한 번도 소식을 듣지 못했는데…"],
	[HARAM, "방금 쇠사슬 망루에도 불이 들어왔어요. 봉쇄 뒤로 처음이에요. 제가 작은 배를 댈 테니 어디부터 갈지 정해 주세요."],
]
const OUTER_LEAD_DETAILS := {
	Progress.LIGHTHOUSE_SENDER: ["등대섬 발신인", "이나와 함께 편지가 출발한 집을 찾습니다.", "편지를 보낸 집부터 찾아가 이나 어머니의 행방을 묻기로 했습니다."],
	Progress.CHAIN_TOWER_LOG: ["쇠사슬 망루", "하람과 함께 망루의 통과 기록을 확인합니다.", "망루의 장부에서 누가 쇠사슬을 내렸는지 확인하기로 했습니다."],
}
const OUTER_INVESTIGATIONS := {
	Progress.LIGHTHOUSE_SENDER: {
		"area": "sequel_island_keeper_house", "title": "등대섬 관리인의 집", "travel": "등대섬으로",
		"clues": [
			["푸른 봉인", "이나 어머니의 편지에 ‘사슬은 내가 내렸다. 피난선 두 척을 남쪽으로 보낸다’고 적혀 있습니다.", Rect2(280, 302, 180, 136)],
			["덧문 표시", "갓 그은 초크선이 세 번 끊깁니다. 등대지기들이 쓰는 피난 신호입니다.", Rect2(830, 131, 168, 228)],
		],
		"summary": ["수로항법사 이나", "어머니는 피난선을 남쪽으로 보냈어요. 어느 길로 빠져나갔는지는 망루에서 확인할 수 있어요."],
	},
	Progress.CHAIN_TOWER_LOG: {
		"area": "sequel_chain_tower", "title": "쇠사슬 망루", "travel": "쇠사슬 망루로",
		"clues": [
			["통과 장부", "피난선 두 척을 보낸 뒤, 마지막 불빛이 남쪽 종탑에 닿았다고 적혀 있습니다.", Rect2(120, 248, 335, 152)],
			["쇠사슬 도르래", "톱니에 새 기름이 묻어 있습니다. 사슬을 내리는 데 쓴 열쇠가 아직 꽂혀 있습니다.", Rect2(623, 120, 348, 295)],
		],
		"summary": [HARAM, "사슬은 누군가 열쇠로 내렸어요. 장부의 피난선을 누가 보냈는지 등대섬에서 찾아봐요."],
	},
}
const OUTER_SEARCH_REVEAL := ["수로항법사 이나", "어머니가 쇠사슬을 열고 피난선을 보냈어요.\n마지막 불빛이 닿은 곳은 지도에서 지워진 종탑이에요."]
const LOST_BELL := "sequel_lost_bell"
const LOST_BELL_TITLE := "지워진 종탑"
const LOST_BELL_HINT := "망루 장부의 피난 신호는 낮은 음 하나를 길게 울리는 것입니다."
const LOST_BELL_ANSWER := ["수로항법사 이나", "남쪽 해식동굴에서 불빛이 두 번 깜빡였어요. 어머니와 저는 안개 속에서 서로를 찾을 때 저렇게 답했어요."]
const SOUTH_CAVE := "sequel_south_sea_cave"
const SOUTH_CAVE_TITLE := "남쪽 해식동굴"
const REFUGE_LOCK := "sequel_refuge_lock"
const REFUGE_LOCK_TITLE := "마지막 피난선"
const REFUGE_WARDEN := "refuge_anchor_warden"
const SORA := "등대지기 소라"
const SOUTH_CAVE_GROUND := Rect2(147, 371, 988, 109)
const SOUTH_CAVE_START := Vector2(164, 420)
const SOUTH_CAVE_RESIDENTS := [
	["", "쌍등불", Vector2(432, 366), 41.0],
	["sora", "등불을 지키는 사람", Vector2(885, 392), 104.0],
]
const SOUTH_CAVE_LAMPS := ["쌍등불", "두 등불 뒤에 물때표가 놓여 있습니다. 이나가 표의 모서리를 펴자 어릴 때 쓰던 표식이 드러납니다."]
const SOUTH_CAVE_REUNION := [
	[SORA, "이나야. 종이 낮게 한 번 울리는 걸 듣고 네가 온 줄 알았어."],
	["수로항법사 이나", "엄마. 편지에 배를 보낸다는 말만 있어서, 여기까지 와서야 숨을 놓겠어요."],
	[SORA, "두 척은 무사히 갔어. 마지막 피난선만 물길 안에 갇혔단다. 밀물이 들기 전에 안쪽 수문을 열어야 해."],
]
const HAEEON := "해온"
const REFUGE_DAWN := "sequel_refuge_dawn"
const REFUGE_DAWN_TITLE := "피난선이 닿은 나루"
const REFUGE_HOMECOMING := "sequel_refuge_homecoming"
const NORTH_SLUICE := "sequel_north_sluice"
const NORTH_SLUICE_OPEN := "sequel_north_sluice_open"
const NORTH_SLUICE_TITLE := "북쪽 수문"
const NORTH_SLUICE_REVEAL := ["수로항법사 이나", "표찰에 여러 집의 옛 주소가 남아 있어요. 새 주소는 모두 같아요. ‘제4부두.’ 누군가 한꺼번에 옮겨 적었어요."]
const FOURTH_WHARF := "sequel_fourth_wharf"
const FOURTH_WHARF_TITLE := "제4부두"
const SEALED_WAREHOUSE := "sequel_sealed_warehouse"
const SEALED_WAREHOUSE_TITLE := "봉인 창고"
const SEAL_OVERSEER := "seal_overseer"
const BUREAU_HEADQUARTERS := "sequel_bureau_headquarters"
const BUREAU_TITLE := "회수국 본청"
const BUREAU_PRESS := "sequel_bureau_press"
const BUREAU_PRESS_REVEALED := "sequel_bureau_press_revealed"
const BUREAU_PRESS_TITLE := "인장실"
const CENTRAL_TIDE_TOWER := "sequel_central_tide_tower"
const CENTRAL_TIDE_TITLE := "중앙 조수탑"
const TIDE_CLOCK_GUARDIAN := "tide_clock_guardian"
const TIDE_TOWER_STOPPED := ["수로항법사 이나", "자동 회수 신호가 멈췄어요.\n그런데 다음 회수 명령에는 파란 다리가 적혀 있어요. 먼저 건너가 확인해야겠어요."]
const BRIDGE_RECALL := "sequel_blue_bridge_recall"
const BRIDGE_RECALL_TITLE := "파란 다리의 회수 명령"
const BRIDGE_RECALL_GROUND := Rect2(131, 421, 1032, 87)
const BRIDGE_RECALL_RESIDENTS := [
	["haeeon", HAEEON, Vector2(744, 423), 104.0],
	["", "붉은 통지함", Vector2(947, 418), 98.0],
]
const BRIDGE_RECALL_ADDRESS := "파란 다리 04"
const BRIDGE_RECALL_NOTICE := [HAEEON, "새벽에 붉은 통지함이 생겼어요. 제 집은 ‘파란 다리 04’예요. 구역과 집 번호가 모두 같은 명령을 찾아 주세요."]
const BRIDGE_RECALL_CANCELLED := ["수로항법사 이나", "파란 다리 04는 다시 배달받을 수 있어요.\n이미 나간 사본이 더 있는지는 수신 원부를 봐야 알겠어요."]
const INCOMING_LEDGER := "sequel_incoming_ledger"
const INCOMING_LEDGER_TITLE := "수신 원부"
const INCOMING_RECORDS := [
	["IncomingPending", "동쪽 창고 07", "발송 대기", Rect2(190, 131, 244, 266)],
	["IncomingCancelled", "파란 다리 04", "철회 완료", Rect2(509, 131, 237, 267)],
	["IncomingRetry", "물잠긴 골목 02", "재전송 대기", Rect2(838, 130, 239, 266)],
]
const INCOMING_LEDGER_RESULT := ["수로항법사 이나", "두 명령을 보류했어요. 둘 다 수송선 정박장으로 보내려던 명령이에요.\n배가 떠나기 전에 적재 목록을 봐야겠어요."]
const TRANSPORT_MOORING := "sequel_transport_mooring"
const TRANSPORT_MOORING_TITLE := "수송선 정박장"
const MOORING_PATROL := "sequel_mooring_patrol"
const MOORING_PATROL_TITLE := "정박장 검표대"
const TRANSPORT_MOORING_CARGO := [
	["MooringCargoOrange", "주황 천", "동쪽 창고 07 · 남쪽 배수로 03", "물잠긴 골목 02가 빠져 있어요."],
	["MooringCargoBlue", "파란 천", "동쪽 창고 07 · 물잠긴 골목 02", ""],
	["MooringCargoSage", "회녹색 천", "물잠긴 골목 02 · 서쪽 잔교 05", "동쪽 창고 07이 빠져 있어요."],
]
const TRANSPORT_MOORING_ZONES := [Rect2(60, 238, 345, 216), Rect2(475, 233, 339, 221), Rect2(882, 249, 334, 205)]
const TRANSPORT_MOORING_RESULT := ["수로항법사 이나", "이 편지 묶음은 부두에 남겨 둘게요. 송장에는 ‘북쪽 부표’라고 적혀 있어요.\n바다 한가운데서 누가 이 편지들을 받으려 했을까요?"]
const MOORING_PATROL_WARNING := ["수로항법사 이나", "송장에는 ‘북쪽 부표’라고 적혀 있어요.\n편지를 되찾으러 온 검표대가 출항로를 막고 있어요. 먼저 저들을 물리쳐야겠어요."]
const NORTH_BUOY := "sequel_north_buoy"
const NORTH_BUOY_TITLE := "북쪽 부표"
const NORTH_BUOY_LENS := Rect2(218, 82, 310, 314)
const NORTH_BUOY_HORN := Rect2(744, 131, 337, 276)
const NORTH_BUOY_REPLY := ["수로항법사 이나", "들었어요? ‘가라앉은 배달소에 아직 수신인이 있다’고 했어요.\n우리가 보류한 편지의 주소를 하나씩 부르고 있어요."]
const SUNKEN_POST := "sequel_sunken_post"
const SUNKEN_POST_TITLE := "가라앉은 배달소"
const SUNKEN_POST_CLUES := [
	["SunkenPostRack", "보관함", "동쪽 창고 07과 물잠긴 골목 02. 배달되지 못해 보관함으로 돌아온 편지들입니다."],
	["SunkenPostKeeper", "나린에게 묻기", "나린  ·  두 집의 수신인은 살아 있어요. 편지가 지나갈 귀환 우편로가 닫혔을 뿐이에요."],
]
const SUNKEN_POST_ZONES := [Rect2(138, 94, 404, 353), Rect2(840, 187, 180, 260)]
const SUNKEN_POST_RESULT := ["수로항법사 이나", "나린이 옛 귀환 우편로의 입구를 지도에 찍어 줬어요.\n그 길을 열면 두 집부터 편지를 다시 받을 수 있어요."]
const RETURN_POST_ROUTE := "sequel_return_post_route"
const RETURN_POST_GUARD := "sequel_return_post_guard"
const RETURN_POST_GUARD_TITLE := "귀환 우편로 검문"
const RETURN_POST_ROUTE_OPEN := "sequel_return_post_route_open"
const RETURN_POST_ROUTE_TITLE := "옛 귀환 우편로"
const RETURN_POST_WHEEL := Rect2(272, 235, 198, 226)
const RETURN_POST_GATE := Rect2(638, 101, 409, 360)
const RETURN_POST_RESULT := ["수로항법사 이나", "문 너머에 해안 분기소의 등불이 보여요.\n저곳에서 두 집으로 갈 편지를 나눠 실을 수 있어요."]
const RETURN_POST_GUARD_BRIEF := ["수로항법사 이나", "해안 분기소로 가는 길을 감시병들이 막았어요.\n통로의 표지등 두 곳을 밝히면 감시병의 방어를 풀 수 있어요."]
const COASTAL_DISPATCH := "sequel_coastal_dispatch"
const COASTAL_DISPATCH_TITLE := "해안 분기소"
const COASTAL_DISPATCH_ADDRESSES := ["동쪽 창고 07", "물잠긴 골목 02"]
const COASTAL_DISPATCH_TARGETS := ["CoastalDispatchEast", "CoastalDispatchAlley"]
const COASTAL_DISPATCH_ZONES := [Rect2(231, 99, 297, 365), Rect2(752, 110, 297, 354)]
const COASTAL_DISPATCH_RESULT := ["수로항법사 이나", "오래 멈췄던 편지 두 통이 다시 길을 나섰어요.\n동쪽 창고부터 수신 확인을 하러 가요."]
const EAST_WAREHOUSE := "sequel_east_warehouse"
const EAST_WAREHOUSE_TITLE := "동쪽 창고 07"
const EAST_WAREHOUSE_SAEBOM := Rect2(698, 47, 317, 414)
const EAST_WAREHOUSE_HANDOFF := ["창고지기 새봄", "아버지 글씨예요. 떠나기 전날에도 제 생일을 잊지 않으셨네요.\n기다린 보람이 있어요. 제가 받았다고 꼭 적어 주세요."]
const EAST_WAREHOUSE_RECEIPT := ["창고지기 새봄", "동쪽 창고 07, 새봄. 잘 받았습니다.\n골목 02의 받는 분은 물이 차기 전에 수리 공방으로 옮겼어요."]
const REPAIR_WORKSHOP := "sequel_repair_workshop"
const REPAIR_WORKSHOP_TITLE := "물잠긴 골목의 수리 공방"
const REPAIR_WORKSHOP_HANI := Rect2(751, 32, 462, 425)
const REPAIR_WORKSHOP_ARRIVAL := ["수리공 하늬", "물이 차면서 가게를 여기로 옮겼어요.\n골목 02 앞으로 온 편지라면 제 것이 맞아요."]
const REPAIR_WORKSHOP_HANDOFF := ["수리공 하늬", "오빠가 남긴 수문 도면이에요. 물이 차기 전 마지막으로 그린 거죠.\n이 도면이 있으면 이웃들과 골목으로 돌아갈 길을 낼 수 있어요."]
const REPAIR_WORKSHOP_RECEIPT := ["수리공 하늬", "물잠긴 골목 02, 하늬. 잘 받았습니다.\n동쪽 창고에 이어 두 주소의 배달이 모두 끝났네요."]
const ALLEY_DRAIN := "sequel_alley_drain"
const ALLEY_DRAINED_ART := "sequel_alley_drained"
const ALLEY_DRAIN_TITLE := "물잠긴 골목의 귀환"
const ALLEY_BLUEPRINT := Rect2(175, 207, 355, 162)
const ALLEY_WHEEL := Rect2(898, 172, 239, 230)
const ALLEY_DRAIN_RESULT := ["수리공 하늬", "돌길이 다시 보여요. 짐을 들고 돌아오는 이웃들도요.\n이제 골목 02는 배달부에게도 다시 알려 줄 수 있는 주소예요."]
const COASTAL_REGISTER := "sequel_coastal_register"
const COASTAL_REGISTER_TITLE := "해안 우편소의 배달부"
const COASTAL_REGISTER_BOOK := Rect2(334, 210, 607, 205)
const COASTAL_REGISTER_RECEIPTS := ["동쪽 창고 07 · 새봄", "물잠긴 골목 02 · 하늬"]
const COASTAL_REGISTER_RESULT := ["레온", "두 주소를 배달부에 다시 올렸어요.\n다음에 여기 오는 배달부는 새봄과 하늬를 바로 찾아갈 수 있겠죠."]
const COASTAL_REPLIES := "sequel_coastal_replies"
const COASTAL_REPLIES_TITLE := "해안 우편소의 첫 답장"
const COASTAL_REPLY_ZONES := [Rect2(146, 325, 308, 145), Rect2(490, 325, 310, 145), Rect2(843, 325, 307, 145)]
const COASTAL_REPLIES_SAEBOM := "새봄  ·  다음에는 창고 문을 먼저 열어 둘게요. 편지를 기다릴 곳이 생겼으니까요."
const COASTAL_REPLIES_HANI := "하늬  ·  이웃들과 새 우편함을 달았어요. 도면을 보내 준 오빠도 이제 여기로 답장을 받을 수 있어요."
const SALT_ROAD_LETTER := ["은빛 봉인의 편지", "‘두 주소를 되찾은 배달부에게. 우리 마을은 지도에서 먼저 사라졌습니다.\n썰물 때 북쪽 소금길로 와 주세요.’"]
const SALT_ROAD_LETTER_RESULT := ["레온", "지금 지도에는 북쪽 소금길도, 그 너머 마을도 없어요.\n편지에 묻은 소금이 아직 젖어 있어요. 이 편지는 먼 옛날에 온 게 아니에요."]
const NORTH_SALT_ROAD := "sequel_north_salt_road"
const NORTH_SALT_LOW := "sequel_north_salt_low"
const NORTH_SALT_TITLE := "북쪽 소금길"
const NORTH_SALT_NEAR := Rect2(360, 358, 100, 106)
const NORTH_SALT_FAR := Rect2(827, 196, 83, 72)
const NORTH_SALT_HIGH := ["수로항법사 이나", "달 모양 표석은 맞아요. 지금은 길이 물속에 잠겨 있어요.\n썰물이 되면 이 표석을 따라가요."]
const NORTH_SALT_ARRIVAL := ["레온", "저기 불빛이 보여요. 지도에서 사라진 마을에 누군가 살고 있어요.\n편지를 보낸 사람을 찾으러 가요."]
const SALT_VILLAGE := "sequel_salt_village"
const SALT_VILLAGE_TITLE := "소금길 너머 마을"
const SALT_VILLAGE_SODAM := Rect2(656, 25, 545, 434)
const SALT_VILLAGE_ARRIVAL := ["염전지기 소담", "썰물에 건너오셨군요. 은빛 달 인장이 찍힌 편지를 가져오셨나요?"]
const SALT_VILLAGE_SENDER := ["염전지기 소담", "제 인장이 맞아요. 그 편지는 제가 보냈어요.\n지도에서 주소가 사라진 뒤 보급 배들은 우리 앞을 그냥 지나가요."]
const SALT_VILLAGE_TESTIMONY := ["염전지기 소담", "지도는 바뀌었지만 염전 장부에는 예전 주소가 그대로예요.\n거기서 보급 배가 마지막으로 정박한 곳을 찾을 수 있어요."]
const SALT_LEDGER := "sequel_salt_ledger"
const SALT_LEDGER_TITLE := "염전 장부"
const SALT_LEDGER_ZONES := [Rect2(187, 92, 429, 368), Rect2(629, 92, 420, 368)]
const SALT_LEDGER_ENTRIES := [Rect2(231, 244, 342, 72), Rect2(668, 244, 340, 72)]
const SALT_LEDGER_PAGES := [
	["SaltLedgerAddress", "주소 면", "달염전 01", "마을의 옛 주소는 달염전 01입니다."],
	["SaltLedgerBerth", "정박 기록 면", "바람막이 잔교", "마지막 보급선은 바람막이 잔교에 닿았습니다."],
]
const SALT_LEDGER_RESULT := ["수로항법사 이나", "장부의 달염전 01은 우리가 찾아온 마을이에요.\n마지막 보급선이 닿은 바람막이 잔교로 가 봐요."]
const WINDBREAK_PIER := "sequel_windbreak_pier"
const WINDBREAK_PIER_TITLE := "바람막이 잔교"
const WINDBREAK_BOX := Rect2(793, 191, 286, 211)
const WINDBREAK_PIER_ARRIVAL := ["수로항법사 이나", "배는 떠났어요. 접안 밧줄 옆에 선장이 남긴 방수 문서함이 있어요."]
const WINDBREAK_PIER_ORDER := ["보급선 항로 변경 지시서", "‘달염전 01 주소 대조 불가. 백염 관문으로 우회할 것.\n보급품은 관문에서 확인을 마칠 때까지 선상에 둔다.’"]
const WINDBREAK_PIER_RESULT := ["수로항법사 이나", "마을에서 기다리던 보급품은 아직 배에 실려 있어요.\n백염 관문에서 선장과 이야기를 나눠 봐요."]
const WHITE_GATE := "sequel_white_gate"
const WHITE_GATE_TITLE := "백염 관문"
const WHITE_GATE_DANU := Rect2(709, 31, 470, 429)
const WHITE_GATE_ARRIVAL := ["보급선장 단우", "이 배는 달염전행이에요. 잔교에서 항로 변경 지시서를 찾으셨나요?"]
const WHITE_GATE_CAPTAIN := ["보급선장 단우", "맞아요. 짐은 모두 배에 있어요. 그런데 관문의 쇠사슬이 뱃길을 막고 있어요.\n봉쇄가 시작된 뒤 제어실의 불이 계속 들어와 있어요."]
const WHITE_GATE_RESULT := ["보급선장 단우", "흰 돌계단 위가 제어실이에요. 거기서 쇠사슬을 올릴 수 있어요.\n저는 그동안 배를 돌려놓고 기다릴게요."]
const WHITE_CONTROL := "sequel_white_control"
const WHITE_CONTROL_OPEN := "sequel_white_control_open"
const WHITE_CONTROL_TITLE := "백염 관문 제어실"
const WHITE_CONTROL_BELL := Rect2(181, 110, 222, 343)
const WHITE_CONTROL_WINCH := Rect2(836, 137, 382, 323)
const WHITE_CONTROL_RESULT := ["수로항법사 이나", "쇠사슬이 올라갔어요. 단우의 배가 움직이기 시작했어요.\n보급품을 기다리는 달염전으로 길을 안내해요."]
const SALT_SUPPLY := "sequel_salt_supply"
const SALT_SUPPLY_ARRIVAL := "sequel_salt_supply_arrival"
const SALT_SUPPLY_TITLE := "달염전행 보급선"
const SALT_SUPPLY_ZONES := [Rect2(75, 230, 358, 230), Rect2(899, 228, 294, 232)]
const SALT_SUPPLY_ROUTES := [
	["SaltSupplyLantern", "등불 항로", "마을 등불이 보이는 지름길입니다. 큰 물결이 배를 흔들 수 있어요."],
	["SaltSupplyCliff", "절벽 안쪽", "절벽이 물결을 막아 줍니다. 좁은 수로로 우회해야 해요."],
]
const SALT_SUPPLY_LINES := {
	"lantern": "큰 물결이 있었지만 등불을 따라 달염전에 바로 닿았어요.",
	"cliff": "절벽 안쪽으로 돌아오니 흔들림이 덜했어요. 달염전에 도착했습니다.",
}
const SALT_CARGO := "sequel_salt_cargo"
const SALT_CARGO_ESCORT := "sequel_salt_cargo_escort"
const SALT_CARGO_ESCORT_TITLE := "달염전 보급 수레 호위"
const SALT_CARGO_COMPLETE := "sequel_salt_cargo_complete"
const SALT_CARGO_TITLE := "달염전의 보급품 인수"
const SALT_CARGO_ZONES := [Rect2(166, 244, 356, 220), Rect2(735, 245, 436, 219)]
const SALT_CARGO_ITEMS := [
	["SaltCargoGrain", "식량", "식량은 마을 창고로 옮깁니다. 이제 주민들이 저녁을 지을 수 있어요."],
	["SaltCargoMaterials", "수리 자재", "수리 자재는 염전 작업장으로 옮깁니다. 내일 물길부터 고칠 수 있어요."],
]
const SALT_CARGO_RESULT := ["염전지기 소담", "식량도 자재도 잘 받았어요. 달염전에 보급이 다시 들어왔어요.\n이번에는 우리 마을 이름을 제대로 적어 둘 수 있겠죠?"]
const SALT_MAP := "sequel_salt_map"
const SALT_MAP_TITLE := "달염전의 항로 지도"
const SALT_MAP_VILLAGE := Rect2(151, 135, 484, 322)
const SALT_MAP_BERTH := Rect2(649, 139, 503, 318)
const SALT_MAP_LABEL := Rect2(393, 145, 224, 48)
const SALT_MAP_RESULT := ["염전지기 소담", "달염전 01. 마을 이름을 다시 적었어요.\n이제 보급선을 타고 오는 사람들도 우리 집을 찾을 수 있겠어요."]
const SALT_POST := "sequel_salt_post"
const SALT_POST_SENT_ART := "sequel_salt_post_sent"
const SALT_POST_TITLE := "달염전에서 보내는 첫 편지"
const SALT_POST_LETTER := Rect2(104, 239, 295, 170)
const SALT_POST_BOX := Rect2(902, 82, 294, 376)
const SALT_POST_RESULT := ["염전지기 소담", "달염전 이름을 적어 보낸 첫 편지예요.\n이제 썰물마다 우편배가 올 거예요. 다음에는 제가 답장을 기다릴 차례네요."]
const COASTAL_RECEIPT := "sequel_coastal_receipt"
const COASTAL_RECEIPT_TITLE := "해안 우편소의 수신대"
const COASTAL_RECEIPT_ZONES := [Rect2(92, 286, 359, 183), Rect2(509, 236, 678, 233)]
const COASTAL_RECEIPT_DOCUMENTS := [
	["CoastalReceiptMail", "도착 편지", "달염전 01에서 온 은빛 편지. 해안 우편소에 배달 완료됐습니다."],
	["CoastalReceiptNotice", "해도 통지", "오늘 새벽 공식 해도에도 달염전 01은 없습니다. 발행처는 서쪽 해도탑입니다."],
]
const COASTAL_RECEIPT_RESULT := ["레온", "편지는 달염전에서 여기까지 왔는데 해도에는 여전히 그곳이 없어요.\n서쪽 해도탑에서 새벽마다 어떤 지도가 내려오는지 확인해요."]
const WEST_CHART := "sequel_west_chart"
const WEST_CHART_TITLE := "서쪽 해도탑"
const WEST_CHART_PRESS := Rect2(83, 38, 500, 423)
const WEST_CHART_PROOF := Rect2(671, 192, 515, 172)
const WEST_CHART_COPY := Rect2(752, 234, 349, 88)
const WEST_CHART_PRINT_COPY := "새벽 발행본\n달염전 표기 없음"
const WEST_CHART_RESULT := ["수로항법사 이나", "탑은 예전 동판으로 새 해도를 찍고 있어요. 달염전이 빠진 채로요.\n원판 교체실에서 어느 동판이 쓰이는지 확인해요."]
const CHART_PLATE := "sequel_chart_plate"
const CHART_PLATE_TITLE := "원판 교체실"
const CHART_PLATE_OLD := Rect2(140, 188, 440, 275)
const CHART_PLATE_NEW := Rect2(707, 188, 450, 275)
const CHART_PLATE_PRINT_COPY := "개정 발행본\n달염전 01"
const CHART_PLATE_RESULT := ["수로항법사 이나", "새 해도에 달염전 01이 찍혔어요.\n바다에 나간 배에도 이 해도를 보내야 해요."]
const CHART_DISPATCH := "sequel_chart_dispatch"
const CHART_DISPATCH_TITLE := "해도 발송 부두"
const CHART_DISPATCH_FISH := Rect2(189, 108, 327, 285)
const CHART_DISPATCH_PILOT := Rect2(695, 22, 486, 363)
const CHART_DISPATCH_RESULT := ["수로항법사 이나", "안내선에 개정 해도를 넘겼어요.\n선원이 그러는데, 서쪽 암초 쪽 부표가 밤새 사라졌대요."]
const WEST_REEF := "sequel_west_reef"
const WEST_REEF_TITLE := "서쪽 암초"
const WEST_REEF_CLUES := [
	["WestReefChain", "잘린 쇠사슬", "절단면이 반듯합니다. 누군가 쇠사슬을 잘랐어요.", Rect2(118, 238, 363, 181)],
	["WestReefScrapes", "끌린 자국", "두 줄의 자국이 해식 동굴 안으로 이어집니다.", Rect2(728, 263, 406, 165)],
]
const WEST_REEF_RESULT := ["수로항법사 이나", "누군가 쇠사슬을 자르고 부표를 해식 동굴로 끌고 갔어요.\n물이 차기 전에 입구부터 확인해요."]
const WEST_CAVE := "sequel_west_cave"
const WEST_CAVE_LOOKOUT := "sequel_west_cave_lookout"
const WEST_CAVE_TITLE := "해식 동굴 입구"
const WEST_CAVE_TARGETS := [
	["WestCaveGauge", "조수 눈금", Rect2(192, 116, 157, 301)],
	["WestCaveLow", "낮은 길", Rect2(470, 282, 351, 183)],
	["WestCaveLedge", "위쪽 발판", Rect2(829, 143, 383, 213)],
]
const WEST_CAVE_RESULT := ["수로항법사 이나", "건너편 바위에 푸른 불빛이 보여요. 우리가 찾던 부표예요.\n여기선 손이 닿지 않아요. 물길을 건널 방법을 찾아야 해요."]
const WEST_BUOY_HOIST := "sequel_west_buoy_hoist"
const WEST_BUOY_LANDED := "sequel_west_buoy_landed"
const WEST_BUOY_GUARD := "sequel_west_buoy_guard"
const WEST_BUOY_GUARD_TITLE := "해식 동굴 부표 방어"
const WEST_BUOY_TITLE := "해식 동굴 회수대"
const WEST_BUOY_LINE := Rect2(70, 304, 289, 132)
const WEST_BUOY_WINCH := Rect2(869, 171, 397, 271)
const WEST_BUOY_RESULT := ["수로항법사 이나", "부표를 끌어 올렸어요. 그런데 몸통의 봉인 고리가 뜯겨 있어요.\n누군가 안에 든 걸 꺼내려고 여기까지 옮긴 걸까요?"]
const WEST_BUOY_GUARD_BRIEF := ["수로항법사 이나", "부표의 봉인 고리가 뜯겨 있어요. 회수국이 다시 가져가려는 모양이에요.\n부표를 놓치면 남은 흔적도 사라져요. 회수관부터 막아요."]
const WEST_SEAL := "sequel_west_seal"
const WEST_SEAL_TITLE := "부표 봉인 대조"
const WEST_SEAL_TARGETS := [
	["WestSealSocket", "봉인 자리", Rect2(76, 165, 479, 268)],
	["WestSealAnchor", "닻 표찰", Rect2(679, 224, 247, 198)],
	["WestSealWaves", "쌍물결 표찰", Rect2(954, 224, 267, 198)],
]
const WEST_SEAL_RESULT := ["수로항법사 이나", "쌍물결은 서쪽 조수 관측소의 표식이에요.\n그곳의 수거 기록을 보면 부표에서 무엇을 꺼냈는지 알 수 있겠어요."]
const WEST_OBSERVATORY := "sequel_west_observatory"
const WEST_OBSERVATORY_TITLE := "서쪽 조수 관측소"
const WEST_OBSERVATORY_REPLAY := Rect2(88, 71, 494, 350)
const WEST_OBSERVATORY_LEDGER := Rect2(737, 212, 384, 199)
const WEST_OBSERVATORY_RESULT := ["수로항법사 이나", "부표 안에 있던 건 붉은 신호를 담은 기록통이에요.\n장부를 보니 오늘 밤, 폐쇄된 제3신호대로 보냈어요."]
const WEST_SIGNAL := "sequel_west_signal"
const WEST_SIGNAL_OPEN := "sequel_west_signal_open"
const WEST_SIGNAL_TITLE := "폐쇄된 제3신호대"
const WEST_SIGNAL_LOW := Rect2(173, 87, 255, 303)
const WEST_SIGNAL_HIGH := Rect2(1104, 130, 132, 253)
const WEST_SIGNAL_RESULT := ["수로항법사 이나", "안에서 걸쇠를 풀었어요. 누군가 우리 호출을 들었나 봐요.\n계단 위의 붉은 불빛이 장부에서 본 신호와 같아요."]
const WEST_KEEPER_ROOM := "sequel_west_keeper"
const WEST_KEEPER_TITLE := "제3신호대 당직실"
const MAREN := "신호지기 마렌"
const WEST_KEEPER_INTRO := ["수로항법사 이나", "저분이 우리에게 문을 열어 줬어요.\n관측소 장부 사본을 보여 주고 기록통을 물어봐요."]
const WEST_KEEPER_DIALOGUE := [
	[MAREN, "관측소에서 보냈군요. 문은 제가 열었습니다.\n마렌입니다. 폐쇄 전엔 여기서 신호를 올렸죠."],
	[MAREN, "지난밤 이 탑은 꺼져 있었어요.\n오늘 등은 암초로 가는 배를 멈추려고 켰습니다."],
	[MAREN, "수거된 기록통은 제가 받아 뒀습니다.\n열어 보면 어젯밤 신호가 어디서 왔는지 알 수 있겠죠."],
]
const WEST_KEEPER_RESULT := [MAREN, "어젯밤 붉은 신호는 이 탑에서 나가지 않았어요.\n제가 받은 기록통을 열어 발신처를 확인합시다."]
const WEST_CYLINDER := "sequel_west_cylinder"
const WEST_CYLINDER_TITLE := "붉은 신호의 발신처"
const WEST_CYLINDER_TARGETS := [
	["WestCylinderOpen", "기록통 열기", Rect2(99, 145, 417, 261)],
	["WestCylinderBeacon", "외등대", Rect2(581, 170, 288, 198)],
	["WestCylinderTwins", "쌍탑", Rect2(898, 202, 310, 178)],
]
const WEST_CYLINDER_STRIP := Rect2(145, 428, 286, 44)
const WEST_CYLINDER_CLUE := "불이 꺼진 두 탑"
const WEST_CYLINDER_RESULT := [MAREN, "검은 모래톱의 쌍탑에서 보낸 신호군요.\n두 탑은 오래전에 꺼졌는데, 누가 다시 켠 걸까요?"]
const WEST_SANDBAR := "sequel_west_sandbar"
const WEST_TWIN_GATE := "sequel_west_twin_gate"
const WEST_SANDBAR_TITLE := "검은 모래톱 해안"
const WEST_SANDBAR_SHOAL := Rect2(39, 280, 453, 188)
const WEST_SANDBAR_PIER := Rect2(887, 249, 362, 189)
const WEST_SANDBAR_RESULT := ["수로항법사 이나", "금속 발자국이 오른쪽 탑으로 이어져요.\n문 안의 수호기, 우리가 올 줄 알았던 걸까요?"]
const WEST_WARDEN := "sequel_west_warden"
const WEST_WARDEN_CLEAR := "sequel_west_warden_clear"
const WEST_WARDEN_TITLE := "쌍탑의 수호기"
const WEST_WARDEN_LENS := Rect2(169, 81, 365, 361)
const WEST_WARDEN_PASS := Rect2(652, 80, 550, 374)
const WEST_WARDEN_RESULT := ["수로항법사 이나", "붉은 빛이 끊기자 수호기가 우리를 지나가게 해 줬어요.\n렌즈에 닿던 빛은 위층에서 내려왔어요. 올라가 봐요."]
const WEST_TRANSMITTER := "sequel_west_transmitter"
const WEST_TRANSMITTER_OFF := "sequel_west_transmitter_off"
const WEST_TRANSMITTER_TITLE := "쌍탑 송신실"
const WEST_TRANSMITTER_GUIDE := Rect2(139, 96, 237, 281)
const WEST_TRANSMITTER_CIRCUIT := Rect2(943, 77, 265, 367)
const WEST_TRANSMITTER_RESULT := ["수로항법사 이나", "붉은 빛은 끊었는데 흰 돛의 배가 아직 모래톱으로 와요.\n여울에 닿기 전에 경고를 보내야 해요."]
const WEST_WARNING_GUARD := "sequel_west_warning_guard"
const WEST_WARNING_GUARD_TITLE := "쌍탑 망루 앞 전투"
const WEST_WARNING_GUARD_BRIEF := ["수로항법사 이나", "흰 돛의 배가 아직 모래톱으로 와요. 붉은 빛은 끊겼지만 망루 쪽 파수기는 움직이고 있어요.\n푸른 경고등을 켜려면 먼저 망루로 가는 길을 열어야 해요."]
const WEST_SHIP_WARNING := "sequel_west_ship_warning"
const WEST_SHIP_TURNED := "sequel_west_ship_turned"
const WEST_SHIP_WARNING_TITLE := "쌍탑의 경고 망루"
const WEST_SHIP_WARNING_LIGHT := Rect2(113, 61, 260, 353)
const WEST_SHIP_INBOUND_ZONE := Rect2(851, 151, 196, 195)
const WEST_SHIP_TURNED_ZONE := Rect2(646, 141, 285, 182)
const WEST_SHIP_WARNING_RESULT := ["수로항법사 이나", "배가 안전한 물길로 들어섰어요. 선미에 답신등도 켜졌고요.\n선장에게 왜 붉은 신호를 따라왔는지 물어봐요."]
const WEST_CAPTAIN_ROOM := "sequel_west_captain"
const WEST_CAPTAIN_TITLE := "흰 돛의 배 선실"
const SEON := "선장 세온"
const WEST_CAPTAIN_INTRO := ["수로항법사 이나", "배가 잔잔한 물길에 닻을 내렸어요.\n붉은 신호를 처음 봤을 때 무슨 일이 있었는지 물어봐요."]
const WEST_CAPTAIN_DIALOGUE := [
	[SEON, "경고등 덕분에 살았소. 난 이 배의 선장 세온이오.\n선창엔 달염전에 내려놓을 식량과 약이 실려 있소."],
	[SEON, "붉은 불빛의 박자가 달염전 도선 신호와 똑같았소.\n당연히 안내선이 부르는 줄 알았지."],
	[SEON, "그때 방위와 시각을 항해일지에 적어 뒀소.\n쌍탑의 기록과 맞춰 보면 언제 신호를 흉내 냈는지 알 거요."],
]
const WEST_CAPTAIN_RESULT := [SEON, "누군가 달염전의 도선 신호를 흉내 냈소.\n이 항해일지에 신호를 본 방위와 시각이 있소."]
const WEST_VOYAGE_LOG := "sequel_west_voyage_log"
const WEST_VOYAGE_LOG_TITLE := "세온의 항해일지"
const WEST_VOYAGE_LOG_BOOK := Rect2(110, 280, 490, 197)
const WEST_VOYAGE_LOG_CLOCK := Rect2(382, 148, 122, 135)
const WEST_VOYAGE_LOG_SOUTHWEST := Rect2(722, 295, 140, 146)
const WEST_VOYAGE_LOG_NORTHEAST := Rect2(988, 182, 128, 165)
const WEST_VOYAGE_LOG_RESULT := [SEON, "새벽 네 시에 북동쪽 중계 부표가 쌍탑의 빛을 반사했소.\n그곳에 가면 누가 신호를 돌렸는지 알 수 있겠소."]
const WEST_RELAY := "sequel_west_relay"
const WEST_RELAY_REVEALED := "sequel_west_relay_revealed"
const WEST_RELAY_TITLE := "북동 중계 부표"
const WEST_RELAY_LOCK := Rect2(392, 283, 282, 96)
const WEST_RELAY_REFLECTOR := Rect2(777, 44, 207, 228)
const WEST_RELAY_TAG := Rect2(822, 90, 125, 135)
const WEST_RELAY_RESULT := [SEON, "검은 닻 정비소의 표찰이오. 폐쇄된 뒤에도 누군가 이걸 손봤군.\n정비소에 가면 반사판을 돌린 이유를 알 수 있겠소."]
const BLACK_ANCHOR := "sequel_black_anchor"
const BLACK_ANCHOR_TITLE := "검은 닻 정비소"
const BLACK_ANCHOR_CLUES := [
	["BlackAnchorBench", "작업대", "작업대 기름이 아직 젖어 있어요. 방금 전까지 부품을 손봤나 봐요.", Rect2(108, 199, 497, 234)],
	["BlackAnchorCrate", "프리즘 상자", "중계 부표와 같은 프리즘입니다. 발송표에는 동쪽 작업 부두라고 적혀 있어요.", Rect2(734, 176, 446, 266)],
]
const BLACK_ANCHOR_LABEL := Rect2(862, 333, 157, 58)
const BLACK_ANCHOR_RESULT := ["수로항법사 이나", "정비소는 문을 닫은 뒤에도 쓰이고 있었어요.\n새 프리즘은 동쪽 작업 부두로 보낼 예정이었나 봐요."]
const EAST_WORK_PIER := "sequel_east_work_pier"
const EAST_WORK_PIER_UNCOVERED := "sequel_east_work_pier_uncovered"
const EAST_WORK_PIER_TITLE := "동쪽 작업 부두"
const EAST_WORK_PIER_ROPE := Rect2(43, 291, 352, 104)
const EAST_WORK_PIER_CRANE := Rect2(1068, 90, 151, 152)
const EAST_WORK_PIER_RESULT := ["수로항법사 이나", "배에 송신기가 달렸어요. 가운데 홈은 프리즘 자리예요.\n이 배라면 바다 어디서든 가짜 신호를 보낼 수 있어요."]
const EAST_RIG_DISPATCH := "sequel_east_rig_dispatch"
const EAST_RIG_DISPATCH_OPEN := "sequel_east_rig_dispatch_open"
const EAST_RIG_DISPATCH_TITLE := "선상 송신기의 출항표"
const EAST_RIG_DISPATCH_HATCH := Rect2(154, 235, 404, 211)
const EAST_RIG_DISPATCH_TABLE := Rect2(716, 175, 391, 190)
const EAST_RIG_DISPATCH_RESULT := ["수로항법사 이나", "출항은 오늘 해질녘, 목적지는 쌍물길 교차점이에요.\n그때 보급선과 우편선이 모두 그곳을 지나요."]
const TWIN_CHANNEL := "sequel_twin_channel"
const TWIN_CHANNEL_CLEAR := "sequel_twin_channel_clear"
const TWIN_CHANNEL_TITLE := "쌍물길 교차점"
const TWIN_CHANNEL_SHIPS := [
	["TwinChannelSupply", "보급선", Rect2(263, 110, 286, 327)],
	["TwinChannelMail", "우편선", Rect2(793, 208, 169, 222)],
]
const TWIN_CHANNEL_RESULT := ["수로항법사 이나", "두 배 모두 무사히 교차점을 벗어났어요.\n이제 가짜 신호를 보내려던 작업선을 찾아야 해요."]
const WORKBOAT_TAIL := "sequel_workboat_tail"
const WORKBOAT_TAIL_TITLE := "작업선 추적"
const WORKBOAT_TAIL_FISH := Rect2(176, 208, 236, 195)
const WORKBOAT_TAIL_TARGET := Rect2(748, 173, 335, 214)
const WORKBOAT_TAIL_RESULT := ["수로항법사 이나", "작업선이 폐선 조선소 쪽으로 향해요.\n저기라면 배를 숨기고 프리즘을 받을 수 있겠어요."]
const SHIPYARD_LOOKOUT := "sequel_shipyard_lookout"
const SHIPYARD_LOOKOUT_TITLE := "폐선 조선소"
const SHIPYARD_LOOKOUT_STAIRS := Rect2(213, 160, 220, 257)
const SHIPYARD_LOOKOUT_PIER := Rect2(809, 249, 438, 188)
const SHIPYARD_LOOKOUT_RESULT := ["수로항법사 이나", "작업선이 등불을 세 번 깜빡이자, 덮인 선거 안에서도 빛이 돌아왔어요.\n저 안에서 오늘 밤 넘길 프리즘을 기다리고 있겠군요."]
const DRYDOCK_LANTERN := "sequel_drydock_lantern"
const DRYDOCK_LANTERN_TITLE := "덮인 선거"
const DRYDOCK_ESCAPE := "sequel_drydock_escape"
const DRYDOCK_ESCAPE_TITLE := "폐선 조선소 철수로"
const DRYDOCK_LANTERN_TOUCH := Rect2(276, 133, 154, 203)
const DRYDOCK_FLASH_COUNT := 3
const DRYDOCK_LANTERN_RESULT := ["수로항법사 이나", "신호를 본 관리인이 배 쪽으로 갔어요. 그사이 프리즘 상자를 살폈죠.\n운반 표식은 ‘썰물 · 이중 수로’. 작업선이 다음에 갈 곳이에요."]
const DRYDOCK_ESCAPE_WARNING := ["수로항법사 이나", "운반 표식은 ‘썰물 · 이중 수로’예요.\n돌아온 순찰대가 출구를 막았어요. 작업선을 놓치기 전에 길을 열어요."]
const TIDAL_CHANNEL := "sequel_tidal_channel"
const TIDAL_CHANNEL_TITLE := "썰물의 이중 수로"
const TIDAL_CHANNEL_TOWPATH := "sequel_tidal_towpath"
const TIDAL_CHANNEL_REEF := Rect2(104, 173, 438, 295)
const TIDAL_CHANNEL_WAKE := Rect2(748, 173, 412, 295)
const TIDAL_CHANNEL_WAKE_HINT := "젖은 수위선 아래에 흰 물결이 남아 있어요. 배가 이 아치를 지났습니다."
const TIDAL_CHANNEL_RESULT := ["수로항법사 이나", "작업선이 여기 묶여 있어요. 갑판의 프리즘 틀은 아직 비어 있고요.\n견인로에 놓인 수레부터 살펴봐요. 육로로 옮겼을지도 몰라요."]
const TOWPATH_CART := "sequel_towpath_cart"
const TOWPATH_CART_TITLE := "견인로의 화물 수레"
const TOWPATH_CART_BED := Rect2(28, 156, 519, 218)
const TOWPATH_CART_TRACKS := Rect2(738, 264, 439, 205)
const TOWPATH_CART_RESULT := ["수로항법사 이나", "수레에 남은 청록색 가루가 프리즘 빛과 닮았어요.\n진흙에 난 자국은 세 종 문 안으로 이어져요. 그쪽을 살펴봐요."]
const THREE_BELL_GATE := "sequel_three_bell_gate"
const THREE_BELL_GATE_TITLE := "세 종 문"
const THREE_BELL_MANIFEST := "sequel_three_bell_manifest"
const THREE_BELL_NOTICE := Rect2(188, 305, 131, 165)
const THREE_BELL_BOUNDS := [Rect2(347, 140, 215, 190), Rect2(631, 120, 133, 165), Rect2(866, 144, 156, 186)]
const THREE_BELL_ORDER := [1, 0, 2]
const THREE_BELL_NAMES := ["낮은 종", "높은 종", "중간 종"]
const THREE_BELL_RESULT := ["수로항법사 이나", "장부에는 등대 유리라고 적혀 있지만, 상자에 든 건 프리즘이에요.\n등대 도장도 지워졌어요. 그 위에 종탑 문서고 인장이 찍혔네요."]
const BELL_ARCHIVE := "sequel_bell_archive"
const BELL_ARCHIVE_TITLE := "종탑 문서고"
const BELL_ARCHIVE_LIGHTHOUSE := Rect2(52, 246, 383, 226)
const BELL_ARCHIVE_SEAL := Rect2(445, 259, 466, 213)
const BELL_ARCHIVE_WAVE := Rect2(917, 254, 340, 218)
const BELL_ARCHIVE_MATCH_HINT := "하역 장부와 같은 종 인장이에요. 이 장부에 새 운반 명령이 적혀 있어요."
const BELL_ARCHIVE_RESULT := ["수로항법사 이나", "운반 시각은 자정. 프리즘은 중앙 종루의 신호기에 들어가요.\n종루 하나로 세 항로의 표지등을 바꿀 수 있어요. 먼저 가야 해요."]
const CENTRAL_TOWER := "sequel_central_tower"
const CENTRAL_TOWER_TITLE := "자정의 중앙 종루"
const CENTRAL_TOWER_SAFE_HARBOR := "sequel_central_tower_safe_harbor"
const CENTRAL_TOWER_LAMPS := Rect2(65, 250, 294, 219)
const CENTRAL_TOWER_PRISM := Rect2(821, 247, 405, 222)
const CENTRAL_TOWER_RESULT := ["수로항법사 이나", "프리즘을 빼냈어요. 세 항로의 표지등은 제자리를 비추고 있어요.\n저기, 배들이 불빛을 따라 항구로 들어오고 있어요."]
const MIDNIGHT_QUAY := "sequel_midnight_quay"
const MIDNIGHT_QUAY_PURSUIT := "sequel_midnight_quay_pursuit"
const MIDNIGHT_QUAY_PURSUIT_TITLE := "자정 부두 추격대"
const MIDNIGHT_QUAY_TITLE := "자정의 입항 부두"
const MIDNIGHT_QUAY_PRISM := Rect2(861, 145, 238, 259)
const MIDNIGHT_QUAY_ARRIVAL := [SEON, "내 보급선도, 뒤따르던 우편선도 무사히 들어왔소.\n저 우편 자루도 젖지 않았으니 아침이면 편지가 집집마다 도착할 거요."]
const MIDNIGHT_QUAY_RESULT := ["수로항법사 이나", "프리즘 옆면에 갈라진 왕관이 새겨져 있어요.\n장부의 인장은 바꿀 수 있어도, 유리에 새긴 문양은 남죠. 기록해 둘게요."]
const MIDNIGHT_QUAY_PURSUIT_BRIEF := ["수로항법사 이나", "갈라진 왕관을 기록했어요. 장부와 대조하려면 저쪽 주조소로 가야 해요.\n추격대가 부두로 들어왔어요. 이 기록을 빼앗기기 전에 길을 열어요."]
const HARIN := "주조공 하린"
const HARBOR_FOUNDRY := "sequel_harbor_foundry"
const HARBOR_FOUNDRY_TITLE := "항구 주조소"
const HARBOR_FOUNDRY_MOLD := Rect2(70, 121, 501, 312)
const HARBOR_FOUNDRY_LOG := Rect2(712, 139, 504, 303)
const HARBOR_FOUNDRY_MATCH := "프리즘과 같은 왕관이에요. 주조틀의 금까지 그대로 남았어요."
const HARBOR_FOUNDRY_ARRIVAL := [HARIN, "그 왕관은 내 주조틀에 새겼어요. 금이 가서 한동안 쓰지 않았죠.\n틀을 비교하면 그 프리즘이 어느 물량에 속했는지 알 수 있어요."]
const HARBOR_FOUNDRY_RESULT := [HARIN, "금이 간 주조틀로 찍은 마지막 물량이군요.\n장부에는 방파제 아래 세 번째 보관실로 보냈다고 적혀 있어요."]
const BREAKWATER_VAULT := "sequel_breakwater_vault"
const BREAKWATER_VAULT_TITLE := "방파제 아래 세 번째 보관실"
const BREAKWATER_DRAINED := "sequel_breakwater_drained"
const BREAKWATER_CHART_ROOM := "sequel_breakwater_chart_room"
const BREAKWATER_VALVE := Rect2(58, 140, 214, 220)
const BREAKWATER_DOOR := Rect2(889, 91, 344, 365)
const BREAKWATER_VAULT_RESULT := ["수로항법사 이나", "프리즘은 옛 해도의 불빛을 되살리려고 만든 거였어요.\n지금 쓰는 해도에서 사라진 어촌들이 여기에 남아 있어요."]
const VAULT_CHART := "sequel_vault_chart"
const VAULT_CHART_TITLE := "방파제 해도 대조"
const VAULT_CHART_HARBOR := Rect2(374, 253, 160, 54)
const VAULT_CHART_VILLAGE := Rect2(729, 324, 144, 54)
const VAULT_CHART_LOOKOUT := Rect2(996, 410, 145, 54)
const VAULT_CHART_PROMPT := "현행 해도에서 빠진 어촌을 옛 해도에서 고르세요."
const DAHAE := "우편지기 다혜"
const RILL_ISLAND := "sequel_rill_island"
const RILL_ISLAND_TITLE := "새벽의 잔물섬"
const RILL_ISLAND_MOORED := "sequel_rill_island_moored"
const RILL_ISLAND_OUTER_PIER := Rect2(12, 158, 313, 257)
const RILL_ISLAND_INNER_PIER := Rect2(739, 246, 499, 223)
const RILL_ISLAND_DOCK_HINT := "안쪽 선착장에는 등불과 밧줄이 준비돼 있어요. 여기라면 배를 댈 수 있어요."
const RILL_ISLAND_RESULT := [DAHAE, "오랜만에 섬 밖에서 배가 들어왔네요. 저는 우편을 맡는 다혜예요.\n뱃길이 해도에서 빠진 뒤로, 보내지 못한 편지가 쌓였어요."]
const RILL_POST := "sequel_rill_post"
const RILL_POST_TITLE := "잔물섬 우편실"
const RILL_POST_LETTERS := [
	["RillPostPineLetter", "소나무 봉투", Rect2(203, 288, 306, 179), "소나무 봉투 · 섬 언덕의 솔목집 앞으로 왔어요."],
	["RillPostLighthouseLetter", "등대 봉투", Rect2(833, 288, 319, 179), "등대 봉투 · 본토의 북등대 앞으로 보낼 편지예요."],
]
const RILL_POST_RESULT := [DAHAE, "솔목집 편지는 제가 가져갈게요. 북등대 편지는 본토로 보내 주세요.\n오래 닫아 뒀던 발송함을 이제 다시 열 수 있겠네요."]
const RILL_PINE_ROAD := "sequel_rill_pine_road"
const RILL_PINE_ROAD_TITLE := "잔물섬 솔목길"
const RILL_PINE_COTTAGE := "sequel_rill_pine_cottage"
const RILL_PINE_DELIVERY := [DAHAE, "솔목집 우편함에 편지를 넣었어요. 이 집엔 오래 기다린 소식이에요.\n북등대 편지는 아직 제 가방에 있어요. 그건 본토로 보내야죠."]
const RILL_DISPATCH := "sequel_rill_dispatch"
const RILL_DISPATCH_TITLE := "잔물섬 우편선 호위"
const RILL_MAIL_DEPARTURE := "sequel_rill_mail_departure"
const RILL_DISPATCH_RESULT := [DAHAE, "북등대 편지를 우편선에 실었어요. 선장에게 직접 북등대까지 부탁했죠.\n뱃길이 끊긴 뒤 처음으로 잔물섬에서 본토로 가는 편지예요."]
const NORTH_LIGHTHOUSE_BATTLE := "sequel_north_lighthouse_battle"
const NORTH_LIGHTHOUSE_TITLE := "북등대의 파동"
const NORTH_LIGHTHOUSE_DELIVERY_ROOM := "sequel_north_lighthouse_delivery"
const NORTH_LIGHTHOUSE_DELIVERY := [SORA, "다혜의 편지군요. 잔물섬에서 다시 소식이 올 줄은 몰랐어요.\n봉투를 받았으니 이번엔 제가 등불을 켜고 답장을 보내겠습니다."]
const NORTH_LIGHTHOUSE_REPLY := "sequel_north_lighthouse_reply"
const NORTH_LIGHTHOUSE_REPLY_TITLE := "북등대의 귀항 신호"
const NORTH_LIGHTHOUSE_BEAM := "sequel_north_lighthouse_beam"
const NORTH_REPLY_BEARINGS := [
	["NorthReplyShoal", "암초 물길", Rect2(132, 116, 231, 206), "파도가 암초에 부딪치고 있어요. 이쪽으로 우편선을 안내하면 위험해요."],
	["NorthReplyIsland", "잔물섬", Rect2(455, 104, 383, 241), "반달 모양 포구와 어촌집이 보여요. 잔물섬으로 향하는 물길입니다."],
	["NorthReplyOpenSea", "먼바다", Rect2(948, 116, 283, 218), "먼바다로는 섬의 포구를 찾을 수 없어요."],
]
const NORTH_REPLY_ISLAND := 1
const NORTH_LIGHTHOUSE_REPLY_RESULT := [SORA, "등불이 잔물섬 포구를 비추고 있어요. 답장을 실은 우편선도 떠났고요.\n이제 다혜도 우리가 편지를 받았다는 걸 알게 되겠죠."]
const RILL_RETURN := "sequel_rill_return"
const RILL_RETURN_TITLE := "잔물섬 귀항 전투"
const RILL_REPLY_ROOM := "sequel_rill_reply_room"
const RILL_REPLY_RECEIPT := [DAHAE, "소라가 편지에 옛 해도 조각을 넣어 보냈어요. 우리 섬 너머에 북쪽 포구가 있었대요.\n그런데 지도에서 지워지기 전날에도 그곳에 등불이 켜져 있었답니다."]
const NORTH_QUAY := "sequel_north_quay"
const NORTH_QUAY_TITLE := "북쪽 포구의 두 봉인"
const NORTH_QUAY_ARCHIVE := "sequel_north_quay_archive"
const NORTH_QUAY_LOG := ["수로항법사 이나", "세관의 항해 일지예요. 해도에서 이 포구가 지워진 뒤에도 배 세 척이 떠났어요.\n세 척 모두 같은 곳으로 갔는데, 목적지가 적힌 쪽만 뜯겨 있어요."]
const NORTH_ROUTE_CHART := "sequel_north_route_chart"
const NORTH_ROUTE_DECK := "sequel_north_route_deck"
const NORTH_ROUTE_TITLE := "등불문 항로"
const NORTH_ROUTE_NOTE := "일지 여백 · 나란한 두 바위를 지난 뒤, 양쪽에 등불이 걸린 돌문으로."
const NORTH_ROUTE_MARKS := [
	["NorthRouteRocks", "쌍바위", Rect2(139, 157, 306, 216)],
	["NorthRouteShoal", "여울", Rect2(484, 213, 313, 160)],
	["NorthRouteArch", "등불문", Rect2(846, 157, 306, 216)],
]
const NORTH_ROUTE_ORDER := ["쌍바위", "등불문"]
const NORTH_ROUTE_RESULT := ["수로항법사 이나", "세 척 모두 저 등불문을 지났어요. 해도의 표식과 같아요.\n물이 차오르면 쌍바위 사이로 배를 띄워요."]
const LANTERN_GATE := "sequel_lantern_gate"
const LANTERN_GATE_TITLE := "등불문의 방패병"
const LANTERN_GATE_MOORINGS := "sequel_lantern_gate_moorings"
const LANTERN_GATE_RESULT := ["수로항법사 이나", "빈 배가 세 척이에요. 모두 같은 등불 깃발을 달았어요.\n이건 피난선 표시예요. 사람들은 어디로 갔을까요?"]
const MOORING_CLUES := "sequel_mooring_clues"
const MOORING_CLUES_TITLE := "피난선에 남은 흔적"
const EUNSEO := "피난선 목수 은서"
const MOORING_CLUE_TARGETS := [
	["MooringBuckets", "빈 물통", Rect2(256, 246, 210, 182), "빈 물통 안쪽이 아직 젖어 있어요."],
	["MooringTracks", "젖은 발자국", Rect2(786, 147, 336, 254), "젖은 발자국이 돌계단 위 동굴 길로 이어져요."],
]
const MOORING_WITNESS := [EUNSEO, "피난민은 계단 위 조개턱 피난처에 있어요.\n방패병은 우리 배 세 척을 보고도 공격하지 않았어요."]
const SHELTER_ESCORT := "sequel_shelter_escort"
const SHELTER_ESCORT_TITLE := "조개턱 물 수레"
const SHELTER_CAMP := "sequel_shelter_camp"
const SHELTER_DELIVERY := [EUNSEO, "이제 사람들에게 물을 나눠 줄 수 있어요.\n저 안쪽에 뱃길이 지워진 날을 기억하는 분이 있어요."]
const SHELTER_SIGNAL_ROOM := "sequel_shelter_signal_room"
const SHELTER_SIGNAL_TITLE := "문겸의 증언"
const MUNGYEOM := "신호지기 문겸"
const SHELTER_SIGNAL_TESTIMONY := [
	[MUNGYEOM, "푸른 등불 깃발은 구조 신호요.\n등불문의 방패병은 그 신호를 알아보고 길을 내줬소."],
	["수로항법사 이나", "해도에서 뱃길이 지워진 날에도 배가 나갔군요.\n그날 배에 오른 사람들의 기록이 남아 있나요?"],
	[MUNGYEOM, "돌등 계단 위 신호실에 명부를 숨겼소.\n첫 배에 탔던 사람도 거기 적혀 있소."],
]
const SHELTER_SIGNAL_RECORD := [MUNGYEOM, "피난선 세 척의 명부는 돌등 계단 위 신호실에 있소.\n등불이 켜진 계단을 따라가시오."]
const SIGNAL_STAIRS := "sequel_signal_stairs"
const SIGNAL_STAIRS_TITLE := "돌등 계단의 파동"
const SIGNAL_STAIRS_LEDGER_ROOM := "sequel_signal_stairs_ledger_room"
const SIGNAL_STAIRS_LEDGER := ["수로항법사 이나", "두 번째와 세 번째 배는 이름이 남아 있어요.\n첫 배의 이름만 종이가 닳도록 긁어 지웠어요."]
const FIRST_BOAT_MARK_ART := "sequel_first_boat_sluice_mark"
const FIRST_BOAT_MARK_TITLE := "첫 배의 명부 조사"
const FIRST_BOAT_LAMP := Rect2(1094, 64, 155, 282)
const FIRST_BOAT_MARK_RESULT := ["수로항법사 이나", "갈대 수문의 도장이에요. 첫 배가 거기에 들렀어요.\n명부에서 지운 이름들의 흔적을 수문에서 찾아봐요."]
const REED_SLUICE := "sequel_reed_sluice"
const REED_SLUICE_TITLE := "갈대 수문의 표지등"
const REED_SLUICE_TOKEN_ROOM := "sequel_reed_sluice_token_room"
const REED_SLUICE_TOKEN := ["수로항법사 이나", "첫 배의 계류 상자에서 승선패를 찾았어요.\n이름 대신 물결 위에 왕관 문양이 새겨져 있어요."]
const CROWN_COMPARISON := "sequel_crown_comparison"
const CROWN_COMPARISON_TITLE := "왕관 승선패 대조"
const ROYAL_WATERWAY_VISTA := "sequel_royal_waterway_vista"
const ROYAL_WATERWAY := "sequel_royal_waterway"
const ROYAL_WATERWAY_TITLE := "왕실 수로의 역류"
const ROYAL_WATERWAY_LEDGER_ART := "sequel_royal_waterway_ledger"
const ROYAL_WATERWAY_LEDGER := ["수로항법사 이나", "첫 배에서 지워진 이름들이 이 승선 대장에 남아 있어요.\n출항 허가란에는 무명의 왕이 쓰던 인장이 찍혀 있고요."]
const ROYAL_DEPARTURE_ORDER := "sequel_royal_departure_order"
const ROYAL_DEPARTURE_ORDER_TITLE := "첫 배의 출항 기록"
const ROYAL_DEPARTURE_CLUES := [
	["DepartureSeal", "출항 인장", Rect2(153, 68, 437, 390), "왕의 인장은 첫 배의 출항 허가란에 찍혀 있어요."],
	["DepartureChart", "접안 지시서", Rect2(610, 80, 565, 373), "항로는 나란히 선 두 정자가 있는 나루에서 끝나요."],
]
const ROYAL_DEPARTURE_RESULT := ["수로항법사 이나", "첫 배는 무명의 왕이 쓰던 인장으로 출항 허가를 받았어요.\n쌍정자 나루에 도착 기록이 남아 있는지 확인해요."]
const TWIN_PAVILION_PIER := "sequel_twin_pavilion_pier"
const TWIN_PAVILION_TITLE := "쌍정자 나루"
const TWIN_PAVILION_GROUND := Rect2(92, 377, 1036, 212)
const TWIN_PAVILION_START := Vector2(245, 510)
const SERIN := "종지기 서린"
const TWIN_PAVILION_WITNESS := 2
const TWIN_PAVILION_RESIDENTS := [
	["", "종 정자", Vector2(398, 369), 118.0],
	["", "기록 정자", Vector2(911, 369), 92.0],
	["serin", SERIN, Vector2(651, 453), 104.0],
]
const TWIN_PAVILION_TIDE := ["수로항법사 이나", "첫 배가 출항한 날, 이 종은 첫 밀물에 울렸어요.\n종줄의 납패에 적힌 물때 번호는 17번이에요."]
const TWIN_PAVILION_LOOKUP := ["수로항법사 이나", "기록함은 날짜 대신 물때 번호로 나뉘어 있어요.\n먼저 종 정자에서 번호를 확인해요."]
const TWIN_PAVILION_LEDGER := ["수로항법사 이나", "17번 칸에 첫 배의 도착 기록이 있어요.\n승선 대장의 이름과 대조해 볼게요."]
const TWIN_PAVILION_ARRIVAL := ["수로항법사 이나", "첫 배는 승선 대장에 적힌 이들을 모두 이곳에 내려줬어요.\n마지막 줄엔 그날 사람들을 맞은 종지기의 이름이 있어요. ‘서린’."]
const SERIN_WAITING := [SERIN, "배를 찾으시나요? 기록 정자에서 어느 배인지 먼저 확인해 주세요."]
const SERIN_TESTIMONY := [
	[SERIN, "17번 기록이군요. 그 배가 닿던 날엔 제가 종을 울렸어요.\n승객은 나루에 내렸고, 저는 사람 수를 하나씩 확인했죠."],
	["수로항법사 이나", "승선 대장에 남은 이름은 이 기록과 일치해요.\n나루를 떠난 뒤에는 어디로 갔나요?"],
	[SERIN, "제가 검은돌 제방의 옛 통행문까지 안내했어요.\n사람들이 문을 지났는지는 제방의 통과대장을 봐야 알 수 있어요."],
]
const SERIN_TESTIMONY_SUMMARY := [SERIN, "첫 배의 승객들을 검은돌 제방의 옛 통행문까지 안내했어요.\n그 뒤의 행선지는 제방의 통과대장에서 확인할 수 있어요."]
const BLACKSTONE_DYKE := "sequel_blackstone_dyke"
const BLACKSTONE_DYKE_TITLE := "검은돌 제방"
const BLACKSTONE_PASSAGE_LEDGER := "sequel_blackstone_passage_ledger"
const BLACKSTONE_PASSAGE_RESULT := ["수로항법사 이나", "통과대장에는 승객 전원이 문을 지났다고 적혀 있어요.\n다음 행선지는 옛 역참이에요. 이곳을 지난 뒤에는 육로로 갔군요."]
const OLD_WAYSTATION := "sequel_old_waystation"
const OLD_WAYSTATION_TALLIES := "sequel_old_waystation_tallies"
const OLD_WAYSTATION_TITLE := "옛 역참"
const OLD_WAYSTATION_ARRIVAL := ["수로항법사 이나", "이송표가 세 장 남아 있어요. 제방의 통과대장에는 검은 매듭이 달려 있었죠.\n같은 매듭을 단 이송표를 찾아봐요."]
const OLD_WAYSTATION_MATCH := 1
const OLD_WAYSTATION_TAGS := [
	["WaystationFreight", "붉은 매듭", Rect2(144, 104, 270, 334), "바구니가 새겨진 짐 수레 표예요. 매듭도 붉은색이에요."],
	["WaystationPassengers", "검은 매듭", Rect2(470, 104, 265, 334), "덮개 달린 수레의 표예요. 통과대장의 검은 매듭과 같아요."],
	["WaystationHorses", "말굽 표식", Rect2(790, 104, 267, 334), "파란 매듭과 말굽이 새겨져 있어요. 말을 바꾼 기록이에요."],
]
const OLD_WAYSTATION_RESULT := ["수로항법사 이나", "승객들은 덮개 달린 수레에 나눠 타고 마른샘 관문으로 향했어요.\n관문을 지난 뒤 어디로 갔는지는 이 표에 적혀 있지 않아요."]
const DRYWELL_GATE := "sequel_drywell_gate"
const DRYWELL_GATE_TITLE := "마른샘 관문"
const DRYWELL_LEDGER := "sequel_drywell_ledger"
const DRYWELL_RESULT := ["수로항법사 이나", "수레는 관문을 지났어요. 마지막 호송 표식은 벼랑 봉화대를 가리켜요.\n그 아래에 도착을 알리라는 지시가 적혀 있어요."]
const CLIFF_BEACON := "sequel_cliff_beacon"
const CLIFF_BEACON_REPLY := "sequel_cliff_beacon_reply"
const CLIFF_BEACON_TITLE := "벼랑 봉화대"
const CLIFF_BEACON_PATTERN: Array[bool] = [true, false, false]
const CLIFF_BEACON_RESULT := ["수로항법사 이나", "협곡 건너 바위문 대피소에서 푸른 등불로 응답했어요.\n첫 배의 신호를 아직 알아보는 사람이 저기에 있어요."]
const ROCKGATE_SHELTER := "sequel_rockgate_shelter"
const ROCKGATE_SHELTER_TITLE := "바위문 대피소"
const ONJAE := "대피소지기 온재"
const ROCKGATE_SHELTER_GROUND := Rect2(99, 392, 1047, 173)
const ROCKGATE_SHELTER_FLOOR := [
	Vector2(152, 392), Vector2(1087, 402), Vector2(1146, 465),
	Vector2(1080, 561), Vector2(633, 565), Vector2(99, 501),
]
const ROCKGATE_SHELTER_START := Vector2(282, 522)
const ROCKGATE_SHELTER_RESIDENTS := [["onjae", ONJAE, Vector2(852, 453), 106.0]]
const ROCKGATE_WITNESS := [
	[ONJAE, "긴 빛 한 번, 짧은 빛 두 번. 그날과 같은 신호였어요.\n저도 첫 배에 탔습니다. 어머니 손을 꼭 쥐고 있었죠."],
	["수로항법사 이나", "피난선 명부에서 첫 배 사람들의 이름만 지워졌어요.\n그날 무슨 일이 있었나요?"],
	[ONJAE, "주소를 지우면 집으로 가는 길도 사라지던 때였어요.\n우리는 남은 가족을 지키려고, 이름을 주소와 따로 천에 썼어요."],
]
const ROCKGATE_WITNESS_RESULT := [ONJAE, "첫 배 승객의 이름 기록은 제가 지켜 왔어요.\n이 천을 펼치면, 그날 함께 건넌 사람들의 이름을 볼 수 있습니다."]
const ROCKGATE_CLOTH := "sequel_rockgate_name_cloth"
const ROCKGATE_CLOTH_OPEN := "sequel_rockgate_name_cloth_open"
const ROCKGATE_CLOTH_TITLE := "첫 배의 이름 천"
const ROCKGATE_CLOTH_FOLD := ["RockgateClothFold", "접힌 천", Rect2(390, 113, 518, 280)]
const ROCKGATE_CLOTH_KNOT := ["RockgateClothKnot", "반달 매듭", Rect2(838, 137, 166, 139)]
const ROCKGATE_CLOTH_RESULT := [ONJAE, "연희는 제 어머니예요. 이름이 제 옆에 있네요.\n반달 매듭이 있는 돌그늘 우편함에 가족에게 쓴 편지를 맡겼어요."]
const STONESHADE_MAIL := "sequel_stoneshade_mail"
const STONESHADE_MAIL_TITLE := "돌그늘 우편함"
const STONESHADE_LETTER := "sequel_stoneshade_letter"
const STONESHADE_LETTER_RESULT := ["수로항법사 이나", "연희가 온재에게 남긴 편지예요. ‘길이 끊겨도 네 이름을 부를게.’\n이 편지는 오래 기다렸어요. 온재에게 가져가요."]
const STONESHADE_DELIVERY := "sequel_onjae_delivery"
const STONESHADE_DELIVERY_LINES := [
	["레온", "온재 씨 앞으로 온 편지입니다. 돌그늘 우편함에서 찾았어요."],
	[ONJAE, "‘길이 끊겨도 네 이름을 부를게.’\n첫 배에 타기 전, 어머니가 제게 하신 말씀이에요."],
	[ONJAE, "이번에는 제가 답장을 쓸게요.\n보낸 사람 칸에 제 이름과 이 대피소의 주소를 함께 적겠습니다."],
]
const STONESHADE_DELIVERY_RESULT := [ONJAE, "제 이름으로 다시 편지를 쓸 수 있을 줄 몰랐어요.\n답장을 부탁해도 될까요? 다른 가족들에게도 소식을 전하고 싶어요."]
const ONJAE_REPLY_DRAFT := "sequel_onjae_reply_draft"
const ONJAE_REPLY_SEAL := "sequel_onjae_reply_seal"
const ONJAE_REPLY_TITLE := "온재의 답장"
const ONJAE_REPLY_MESSAGE := "어머니, 잘 지내고 있어요.\n제 소식을 다른 가족에게도 전해 주세요."
const ONJAE_RETURN_ADDRESS := "바위문 대피소"
const ONJAE_REPLY_FIELDS := [
	["OnjaeReplyName", "보낸 사람", Rect2(341, 302, 565, 55), "온재", "이름 적기"],
	["OnjaeReplyAddress", "돌아올 주소", Rect2(341, 371, 565, 55), ONJAE_RETURN_ADDRESS, "주소 적기"],
]
const ONJAE_REPLY_RESULT := [ONJAE, "어머니 연희에게 보내는 답장이에요.\n이번에는 제 이름과 주소가 함께 적혀 있어요. 이 편지를 맡아 주세요."]
const DAWN_REPLY_POST := "sequel_dawn_reply_post"
const DAWN_REPLY_POST_TITLE := "새벽 우편소"
const DAWN_REPLY_DISPATCH := "sequel_dawn_reply_dispatch"
const DAWN_REPLY_RESULT := ["수로항법사 이나", "온재의 답장을 새벽 우편소 발송함에 맡겼어요.\n연희가 답장을 보내면 온재의 이름과 주소를 따라 돌아올 거예요."]
const YEONHUI_HANDOFF := "sequel_yeonhui_handoff"
const YEONHUI := "나룻지기 연희"
const YEONHUI_HANDOFF_LINE := [YEONHUI, "온재, 바위문 대피소… 저 아이가 이번엔 주소를 썼네요.\n이제 내가 어디로 가면 되는지 알아요."]
const YEONHUI_RECEIPT_LINE := [YEONHUI, "첫 배에서 이름표를 떼라는 명령을 들었어요.\n나루의 출항일지에 그 명령을 내린 사람의 서명이 있어요."]
const FERRY_DEPARTURE_LOG := "sequel_ferry_departure_log"
const FERRY_DEPARTURE_LOG_TITLE := "물결나루 출항일지"
const FERRY_DEPARTURE_DOCUMENTS := [
	["FerryDeparturePermit", "왕실 출항 허가", "왕의 인장은 승선만 허가했어요. 이름표에 관한 지시는 별지를 확인하세요.", Rect2(157, 104, 477, 384)],
	["FerryDepartureNameOrder", "이름표 제거 지시", "‘이름표를 떼어 봉인창고로 보낼 것.’ 지시서에 수로감 서하의 서명이 있습니다.", Rect2(655, 104, 498, 384)],
]
const FERRY_SIGNATURE_RESULT := ["수로항법사 이나", "왕의 인장은 출항 허가에, 서하의 서명은 이름표 제거 지시에 있어요.\n떼어 낸 이름표는 물결나루의 봉인창고로 보냈대요."]
const NAME_VAULT := "sequel_name_vault"
const NAME_VAULT_TITLE := "물결나루 봉인창고"
const NAME_VAULT_TAGS := "sequel_name_vault_tags"
const NAME_VAULT_RESULT := ["수로항법사 이나", "첫 배 승객들의 이름표가 두 묶음으로 나뉘어 있어요.\n한 묶음엔 배 모양 표찰이 달렸어요. 누가 왜 나눠 두었을까요?"]
const NAME_TAG_ROUTE := "sequel_name_tag_route"
const NAME_TAG_ROUTE_TITLE := "이름표와 운송표 대조"
const NAME_TAG_ROUTE_CLUES := [
	["NameTagReverse", "배 표찰 뒷면", "표찰 뒷면에 배와 갈매기가 새겨져 있어요.", Rect2(155, 104, 360, 372)],
	["NameTagManifest", "운송표", "목적지는 갈매기 회항장. 운송표엔 배와 갈매기가 찍혀 있어요.", Rect2(550, 102, 604, 374)],
]
const NAME_TAG_ROUTE_MATCH := "두 표장이 같아요. 배 표찰 묶음을 갈매기 회항장으로 보낼 예정이었어요."
const NAME_TAG_ROUTE_RESULT := ["수로항법사 이나", "운송표에 배 표찰 묶음의 목적지가 적혀 있어요. 갈매기 회항장.\n이름표를 그곳에 보내려 한 이유는 회항장에서 찾아봐요."]
const GULL_YARD := "sequel_gull_yard"
const GULL_YARD_TITLE := "갈매기 회항장"
const GULL_RETURN_LEDGER := "sequel_gull_return_ledger"
const GULL_RETURN_LEDGER_RESULT := ["수로항법사 이나", "이름표를 돌려줄 담당자도 서하였어요. 그런데 처리란엔 ‘회항 보류’.\n누가 이 결정을 내렸는지는 뒷장에 남아 있을지도 몰라요."]
const GULL_HOLD_ORDER := "sequel_gull_hold_order"
const GULL_HOLD_ORDER_TITLE := "회항 대장 뒷장"
const GULL_HOLD_SEAL := Rect2(633, 273, 336, 188)
const GULL_HOLD_ORDER_TEXT := "서하 결재 · 이름표만 돌려주면 주민들이 끊긴 옛 물길로 향한다. 임시 물길부터 열 것.\n임시 항로도 보관처 · 물안개 수문 기록실"
const GULL_HOLD_ORDER_RESULT := ["수로항법사 이나", "회항을 보류한 사람도 서하였어요. 그는 안전한 임시 물길을 먼저 열려 했어요.\n물안개 수문 기록실에 임시 항로도가 남아 있는지 확인해요."]
const MIST_ARCHIVE := "sequel_mist_archive"
const MIST_ARCHIVE_TITLE := "물안개 수문 기록실"
const MIST_ARCHIVE_CHART := "sequel_mist_archive_chart"
const MIST_ARCHIVE_CHART_RESULT := ["수로항법사 이나", "서하는 막힌 옛 물길 대신 돌버들 선착장으로 길을 그렸어요.\n이 지도가 지금도 맞는지 선착장에서 확인해요."]
const STONE_WILLOW_HIGH := "sequel_stone_willow_high"
const STONE_WILLOW_LOW := "sequel_stone_willow_low"
const STONE_WILLOW_TITLE := "돌버들 선착장"
const STONE_WILLOW_MARKER := Rect2(815, 211, 218, 314)
const STONE_WILLOW_TIDE_RESULT := ["수로항법사 이나", "간조에 드러난 표식이 임시 물길의 입구를 가리켜요.\n물이 다시 차기 전에 저 표식을 따라 배를 띄울 수 있어요."]
const WILLOW_PASSAGE := "sequel_willow_passage"
const WILLOW_PASSAGE_BEND := "sequel_willow_passage_bend"
const WILLOW_MOORING := "sequel_willow_mooring"
const WILLOW_FORKS := [
	{
		"title": "임시 물길 입구",
		"hint": "선착장에서 본 버들과 물결 표식을 따라가세요.",
		"warning": "급류에선 배가 바위에 부딪혀요. 버들과 물결 표석이 있는 쪽으로 가세요.",
		"choices": [["WillowPassageMarker", "버들 표석 쪽", Rect2(125, 172, 480, 310)],
			["WillowPassageRapids", "급류 쪽", Rect2(718, 175, 467, 313)]],
		"safe_choice": 0,
	},
	{
		"title": "안개 굽이",
		"hint": "바위 너머에 두 갈래가 있어요. 흰 부표가 떠 있는 물길을 따라가세요.",
		"warning": "떠내려온 통나무가 물길을 막았어요. 흰 부표 쪽으로 돌아가세요.",
		"choices": [["WillowPassageDriftwood", "떠내려온 나무 쪽", Rect2(125, 171, 455, 313)],
			["WillowPassageBuoy", "흰 부표 쪽", Rect2(705, 168, 478, 320)]],
		"safe_choice": 1,
	},
]
const WILLOW_MOORING_ARRIVAL := ["수로항법사 이나", "임시 물길이 끊기지 않았어요. 이 계류장에 닻을 내릴게요.\n표지판에 누군가 배를 맞을 준비를 해 둔 흔적이 보여요."]
const WILLOW_MOORING_RESULT := ["수로항법사 이나", "계류장 표지판에 배가 오면 표시할 수 있는 빈 홈이 있어요.\n서하는 이곳에서 돌아오는 배를 기다렸던 걸까요?"]
const WILLOW_BOARD := "sequel_willow_signal_board"
const WILLOW_BOARD_FITTED := "sequel_willow_signal_board_fitted"
const WILLOW_BOARD_TITLE := "숨은 계류장의 표지판"
const WILLOW_BOARD_ITEMS := [
	["WillowBoardCrescentTag", "반달 이름표", Rect2(103, 214, 182, 297)],
	["WillowBoardBoatTag", "배 표찰", Rect2(965, 379, 240, 116)],
]
const WILLOW_BOARD_NOTCH := Rect2(475, 368, 338, 108)
const WILLOW_BOARD_SIGNAL := ["수로항법사 이나", "배 표찰이 꼭 맞아요. 홈 아래에 ‘첫 배가 돌아오면 종 세 번’이라고 적혀 있어요.\n서하는 이 계류장을 첫 배가 돌아올 곳으로 마련해 뒀어요."]
const WILLOW_BOARD_RESULT := ["수로항법사 이나", "첫 배가 돌아오면 종 세 번. 이게 귀환선을 맞이하는 신호예요.\n계류장을 지키던 사람이 있다면 종소리를 알아들을 거예요."]
const WILLOW_RETURN_BELL := "sequel_willow_return_bell"
const WILLOW_RETURN_BELL_TITLE := "숨은 계류장의 종"
const WILLOW_RETURN_BELL_TARGET := Rect2(240, 140, 430, 336)
const WILLOW_ARA_BOAT := "sequel_willow_ara_boat"
const WILLOW_ARA_ANSWER := ["나룻지기 아라", "서하 님 부탁으로 이 물길의 부표를 돌봐 왔어요.\n종 세 번은 처음 들어요. 첫 배의 이름표를 가져오셨나요?"]
const ARA_NAME_TAG_HANDOFF := "sequel_ara_name_tag_handoff"
const ARA_NAME_TAG_BUNDLES := Rect2(430, 267, 472, 243)
const ARA_NAME_TAG_FIRST := ["나룻지기 아라", "반달 묶음은 떠날 때 남긴 이름이에요.\n배 표찰 묶음은 돌아온 사람이 자기 손으로 걸 이름표였고요."]
const ARA_NAME_TAG_LAST := ["나룻지기 아라", "계류장 표지판의 빈 홈은 돌아올 사람들의 자리예요.\n우선 누가 돌아올 수 있는지, 서하 님이 남긴 귀환 명부를 찾아봐요."]
const RETURN_REGISTRY_VAULT := "sequel_return_registry_vault"
const RETURN_REGISTRY_VAULT_TITLE := "귀환 명부 보관실"
const RETURN_REGISTRY_LEDGER := "sequel_return_registry_ledger"
const RETURN_REGISTRY_RESULT := ["나룻지기 아라", "출항 칸에는 첫 배의 이름이 남아 있는데, 귀환 칸은 비어 있어요.\n그렇다면 이름표를 돌려줄 사람부터 찾아야겠어요."]
const RETURN_CANDIDATE := "sequel_return_candidate"
const RETURN_CANDIDATE_TITLE := "귀환 명부와 온 편지"
const RETURN_CANDIDATE_ENVELOPE := Rect2(812, 112, 438, 338)
const RETURN_CANDIDATE_RESULT := ["나룻지기 아라", "온재가 첫 배에 탔고, 지금 바위문 대피소에 있다는 걸 확인했어요.\n이름표를 가져가서 돌아올 뜻이 있는지 직접 물어봐요."]
const ONJAE_RETURN := "sequel_onjae_return"
const ONJAE_RETURN_INTRO := [ONJAE, "그 반달 매듭… 첫 배에서 놓고 온 이름표인가요?"]
const ONJAE_RETURN_LINES := [
	[ONJAE, "제 이름표네요. 어머니가 이 매듭을 묶어 주셨어요."],
	["레온", "돌아가고 싶으세요? 누구도 대신 답을 적지 않을 거예요."],
	[ONJAE, "갈게요. 어머니를 만나고 싶어요.\n다른 사람들에게도 제가 받은 것처럼 각자의 이름표를 돌려주세요."],
]
const ONJAE_RETURN_RESULT := [ONJAE, "첫 배가 계류장에 닿으면 종을 세 번 울려 주세요.\n제 이름표는 제가 직접 걸겠습니다."]
const ONJAE_MOORING := "sequel_onjae_mooring"
const ONJAE_MOORING_TITLE := "첫 배가 돌아온 계류장"
const ONJAE_MOORING_ARRIVAL := [ONJAE, "제 손으로 제 이름표를 걸겠습니다.\n어머니, 이제 제가 찾아갈게요."]
const ONJAE_MOORING_RESULT := ["나룻지기 아라", "귀환 칸의 첫 줄에 온재의 이름을 적었어요.\n나머지 자리는 돌아오겠다고 답한 분들을 위해 비워 둘게요."]
const YEONHUI_ESCORT := "sequel_yeonhui_escort"
const YEONHUI_ESCORT_TITLE := "버들둑 호위"
const YEONHUI_ESCORT_RESULT := [YEONHUI, "온재의 목소리예요. 물 건너에서도 저 목소리만은 알아들을 수 있어요.\n고마워요. 이제 제가 걸어갈게요."]
const WILLOW_REUNION := "sequel_willow_reunion"
const WILLOW_REUNION_TITLE := "돌버들 계류장의 재회"
const WILLOW_REUNION_LINES := [
	[YEONHUI, "온재야. 길이 끊겨도 네 이름을 부를게, 그렇게 약속했지."],
	[ONJAE, "편지를 다 읽었어요. 마지막 줄에서 어머니 목소리가 들리는 것 같았어요."],
	[YEONHUI, "그럼 우리도 여기서 기다리자. 아직 돌아오는 중인 사람들에게 먼저 말을 걸어 주자."],
]
const WILLOW_REUNION_RECORD := ["연희와 온재", "돌아올 길을 찾는 분은 이 계류장에서 이름을 불러 주세요.\n저희가 여기서 기다리겠습니다."]
const RETURN_INVITATION := "sequel_return_invitation"
const RETURN_INVITATION_TITLE := "돌그늘의 귀환 초대장"
const RETURN_INVITATION_CRESCENT := Rect2(210, 145, 323, 294)
const RETURN_INVITATION_CROWN := Rect2(758, 157, 283, 286)
const RETURN_INVITATION_PLACED := [ONJAE, "첫 배에 함께 탔던 소담에게 썼어요.\n돌아오고 싶은지, 답은 소담이 직접 적게 할게요."]
const RETURN_INVITATION_RESULT := ["연희와 온재", "돌그늘 우편함에 소담의 초대장을 넣었어요.\n다음 배가 닿을 때까지 여기서 답장을 기다릴게요."]
const SODAM_REPLY := "sequel_sodam_reply"
const SODAM_REPLY_TITLE := "달염전에서 온 답장"
const SODAM_REPLY_LETTER := Rect2(102, 145, 674, 321)
const SODAM_REPLY_TOKEN := Rect2(830, 128, 384, 341)
const SODAM_REPLY_CLUES := [
	"편지 · 소담은 보급배를 먼저 보내고 썰물에 건너오겠다고 했어요.",
	"버들 표찰 · 소담을 만날 곳은 돌버들 선착장이에요.",
]
const SODAM_REPLY_RESULT := ["염전지기 소담", "달염전 보급배가 먼저 지나가게 해 주세요.\n배를 보내고 물이 빠지면 돌버들 선착장으로 갈게요."]
const SODAM_SUPPLY_GATE := "sequel_sodam_supply_gate"
const SODAM_SUPPLY_GATE_TITLE := "달염전 보급 수문"
const SODAM_SUPPLY_PASSAGE := "sequel_sodam_supply_passage"
const SODAM_SUPPLY_RESULT := ["수로항법사 이나", "두 표지등 사이로 달염전 보급배가 지났어요.\n소담이 오기로 한 돌버들 선착장으로 갈 수 있겠어요."]
const SODAM_LANDING := "sequel_sodam_landing"
const SODAM_LANDING_LINES := [
	["염전지기 소담", "보급배가 나가는 걸 보고 출발했어요. 버들 표찰을 알아보셨군요."],
	["레온", "연희와 온재가 안쪽 계류장에 있어요. 함께 가실래요?"],
	["염전지기 소담", "네. 달염전도 계속 돌볼 거예요.\n오는 길마다 소금과 물을 챙겨 와서 기다리는 분들과 나눌게요."],
]
const SODAM_LANDING_RESULT := ["염전지기 소담", "먼저 연희와 온재에게 인사할게요.\n가져온 소금과 물은 다음에 돌아올 분들을 위해 남겨 두고요."]
const SODAM_SHELF := "sequel_sodam_shelf"
const SODAM_SHELF_STOCKED := "sequel_sodam_shelf_stocked"
const SODAM_SHELF_TITLE := "귀환자를 위한 선반"
const SODAM_SHELF_SALT := Rect2(205, 365, 390, 109)
const SODAM_SHELF_WATER := Rect2(685, 365, 434, 109)
const SODAM_SHELF_RESULT := ["염전지기 소담", "다음에 오는 분들이 쉬어 갈 수 있게 소금과 물을 두었어요.\n연희와 온재에게도 이 자리를 알려 둘게요."]
const WILLOW_SHELTER_SIGN := "sequel_willow_shelter_sign"
const WILLOW_SHELTER_SIGN_MOUNTED := "sequel_willow_shelter_sign_mounted"
const WILLOW_SHELTER_SIGN_TITLE := "계류장의 쉼터 표지"
const WILLOW_SHELTER_SIGN_DRY := Rect2(110, 100, 390, 395)
const WILLOW_SHELTER_SIGN_WET := Rect2(800, 220, 437, 277)
const WILLOW_SHELTER_SIGN_PLACED := ["나룻지기 아라", "쉼터 쪽으로 화살표를 고정했어요.\n배에서 내리자마자 보이는 자리예요."]
const WILLOW_SHELTER_SIGN_RESULT := ["나룻지기 아라", "종이 울리면 배를 맞고, 배에서 내린 분들은 화살표를 따라 쉬러 가면 돼요.\n쉼터에 소담이 둔 소금과 물이 기다리고 있어요."]
const WILLOW_GUEST := "sequel_willow_guest"
const WILLOW_GUEST_TITLE := "표지를 따라온 귀환자"
const WILLOW_GUEST_INTRO := ["귀환자 해솔", "배에서 내리니 나무 화살표가 보였어요. 따라왔더니 여기네요.\n물 한 잔 얻어도 될까요?"]
const WILLOW_GUEST_LINES := [
	["나룻지기 아라", "물부터 드세요. 소담이 남겨 둔 소금도 있어요.\n가는 길에 주먹밥을 싸 드릴게요."],
	["귀환자 해솔", "고마워요. 이제 장부에 해솔이라고 적어 주세요.\n다음 배에도 빈자리를 하나 남겨 주시겠어요? 저처럼 돌아올 사람이 있을지도 몰라요."],
]
const WILLOW_GUEST_RESULT := ["나룻지기 아라", "해솔 님의 이름을 적었어요. 다음 배에도 자리를 하나 비워 둘게요."]
const WILLOW_FERRY_SEAT := "sequel_willow_ferry_seat"
const WILLOW_FERRY_SEAT_TITLE := "다음 배의 한 자리"
const WILLOW_FERRY_SEAT_INTRO := ["나룻지기 아라", "소담의 보급품을 실으니 앉을 자리가 모자라네요.\n저 상자를 뱃머리 짐칸에 넣고 묶으면 자리가 나겠어요."]
const WILLOW_FERRY_SEAT_READY := ["나룻지기 아라", "이제 짐도 단단히 묶였고 승객 한 자리가 비었어요.\n돌아올 분을 위해 승선 장부에도 표시해 둘까요?"]
const WILLOW_FERRY_SEAT_RESULT := ["나룻지기 아라", "승선 장부에 ‘다음 귀환자 한 자리’라고 적었어요.\n건너편 선착장에도 알려야겠네요. 빈자리를 기다리는 사람이 있을 테니까요."]
const WILLOW_SEAT_SIGNAL := "sequel_willow_seat_signal"
const WILLOW_SEAT_SIGNAL_TITLE := "건너편의 두 등불"
const WILLOW_SEAT_SIGNAL_INTRO := ["나룻지기 아라", "종을 한 번 울리면 배에 자리가 있다는 뜻이에요.\n건너편 선착장에서 어떤 등불을 켜는지 봐 주세요."]
const WILLOW_SEAT_SIGNAL_REPLY := ["나룻지기 아라", "두 등불이 켜졌어요. 배에 자리가 있어도 수문길이 막혀\n사람들이 선착장까지 내려올 수 없다는 신호예요."]
const WILLOW_SEAT_SIGNAL_RESULT := ["나룻지기 아라", "건너편의 두 등불을 기록했어요.\n수문길이 열릴 때까지 그 자리는 비워 둘게요."]
const WILLOW_SLUICE_PATH := "sequel_willow_sluice_path"
const WILLOW_SLUICE_PATH_TITLE := "돌버들 수문길"
const WILLOW_SLUICE_PATH_RESULT := ["나룻지기 아라", "경비가 물러났어요. 이제 수문 안쪽 돌길을 따라 선착장까지 내려올 수 있어요.\n비워 둔 자리를 기다리는 분이 오면 바로 태울게요."]
const WILLOW_MIRU := "sequel_willow_miru"
const WILLOW_MIRU_TITLE := "빈자리에 앉은 미루"
const WILLOW_MIRU_BOARDING := ["귀환자 미루", "제 자리까지 남겨 주셨네요. 저는 미루예요.\n고향에선 배가 돌아오는 날 이 등불을 걸었어요. 우리 집에도 다시 걸고 싶어요."]
const WILLOW_MIRU_RESULT := ["나룻지기 아라", "미루 님을 승선 장부에 적었어요. 해솔 님이 부탁한 자리예요.\n배가 닿으면 미루 님이 그 등불을 걸고 싶다는 집까지 함께 가 볼까요?"]
const WILLOW_MIRU_HOME := "sequel_willow_miru_home"
const WILLOW_MIRU_HOME_GLOW := "sequel_willow_miru_home_glow"
const WILLOW_MIRU_HOME_TITLE := "미루의 처마에 켠 등불"
const WILLOW_MIRU_HOME_HOOK := Rect2(742, 105, 112, 116)
const WILLOW_MIRU_HOME_ARRIVAL := ["귀환자 미루", "아버지가 만든 처마 고리가 아직 있네요.\n어릴 땐 배가 늦는 날마다 저기에 등불을 걸었어요."]
const WILLOW_MIRU_HOME_PLACED := ["귀환자 미루", "문을 닫고 떠날 때만 해도 이 불빛을 다시 볼 줄은 몰랐어요.\n오늘은 늦게 오는 배가 봐도 좋게, 한동안 켜 둘게요."]
const WILLOW_MIRU_HOME_RESULT := ["귀환자 미루", "저도 누군가 남겨 둔 자리 덕에 돌아왔어요.\n늦게 오는 배에서도 이 등불이 보이면 좋겠어요."]
const WILLOW_NIGHT_GUIDE := "sequel_willow_night_guide"
const WILLOW_NIGHT_GUIDE_TITLE := "밤 배의 길잡이"
const WILLOW_NIGHT_GUIDE_TWIN := Rect2(230, 255, 146, 112)
const WILLOW_NIGHT_GUIDE_EAVE := Rect2(940, 178, 148, 140)
const WILLOW_NIGHT_GUIDE_FOUND := ["나룻지기 아라", "배에서도 미루의 처마등이 또렷하게 보여요.\n처마등이 오른쪽에 보이는 곳에서 속도를 줄이면 쌍등이 걸린 선착장에 댈 수 있어요."]
const WILLOW_NIGHT_GUIDE_RESULT := ["나룻지기 아라", "항로 장부에 미루의 처마등과 선착장의 쌍등을 함께 표시했어요.\n오늘 늦게 오는 배에도 이 길을 알려 줄게요."]
const WILLOW_NIGHT_DOCK := "sequel_willow_night_dock"
const WILLOW_NIGHT_DOCK_TITLE := "쌍등 아래 닿은 밤 배"
const WILLOW_NIGHT_DOCK_PIER := Rect2(146, 247, 344, 216)
const WILLOW_NIGHT_DOCK_ARRIVAL := ["밤 배의 손님", "해가 지면 늘 건너편에서 하룻밤을 더 기다렸어요.\n오늘은 저 집 불빛을 보고 왔어요. 이제 집까지 걸어갈 수 있겠네요."]
const WILLOW_NIGHT_DOCK_RESULT := ["나룻지기 아라", "밤 배가 쌍등 아래에 닿았어요. 내일도 늦게 오는 분이 길을 찾을 수 있게 불을 켜 둘게요."]
const WILLOW_YUDAM_HOME := "sequel_willow_yudam_home"
const WILLOW_YUDAM_HOME_TITLE := "밤길 끝의 열린 문"
const WILLOW_YUDAM_DOCK_STEPS := Rect2(622, 381, 359, 140)
const WILLOW_YUDAM_HOME_ARRIVAL := ["밤 배의 손님 유담", "쉼터 표지까지 오니 집으로 가는 길이 생각났어요.\n저기 문을 반쯤 열어 둔 건 제 동생이에요. 제가 올 때까지 기다리겠다고 했거든요."]
const WILLOW_YUDAM_HOME_RESULT := ["나룻지기 아라", "유담 님이 집에 닿았어요. 장부에 이름을 남겼습니다.\n오늘은 선착장뿐 아니라 집 앞까지 길이 이어졌네요."]
const WILLOW_HOMECOMING_LEDGER := "sequel_willow_homecoming_ledger"
const WILLOW_HOMECOMING_LEDGER_TITLE := "돌버들 귀환 장부"
const WILLOW_HOMECOMING_LEDGER_ENTRIES := [
	["쉼터와 표지", "소담은 소금과 물을 놓았고,\n해솔은 표지를 따라 쉼터에 닿았다."],
	["다음 배의 빈자리", "해솔이 한 자리를 남겨 달라 했고,\n미루는 그 자리에 앉아 돌아왔다."],
	["밤 항로", "미루의 처마등과 쌍등을 따라\n유담은 밤에도 집에 닿았다."],
]
const WILLOW_SAND_LETTER := "sequel_willow_sand_letter"
const WILLOW_SAND_LETTER_TITLE := "은모래 반송 편지"
const WILLOW_SAND_LETTER_TAG := Rect2(746, 180, 309, 239)
const WILLOW_SAND_LETTER_INTRO := ["나룻지기 아라", "밤 배가 반송된 편지도 싣고 왔어요. 주소가 물에 번졌네요.\n매듭에 달린 조개 표찰을 보면 행선지를 알 수 있을지도 몰라요."]
const WILLOW_SAND_LETTER_FOUND := ["나룻지기 아라", "은모래 마을 표찰이에요. 지난번에 답장을 보냈는데, 이 마을에 닿지 못했나 봐요.\n지금 쓰는 해도엔 마을로 들어가는 뱃길이 비어 있어요."]
const WILLOW_SAND_LETTER_RESULT := ["나룻지기 아라", "다음에 찾아갈 곳을 은모래로 적었어요. 먼저 옛 해도에서 마을에 닿는 물길을 찾아야겠네요."]
const WILLOW_SAND_CHART := "sequel_willow_sand_chart"
const WILLOW_SAND_CHART_TITLE := "은모래로 가는 옛 물길"
const WILLOW_SAND_CHART_ROCKS := Rect2(88, 81, 389, 278)
const WILLOW_SAND_CHART_CHANNEL := Rect2(635, 129, 565, 258)
const WILLOW_SAND_CHART_FOUND := ["수로항법사 이나", "모래톱 안쪽에 가느다란 물길이 그려져 있어요.\n옛 해도에는 썰물에 입구가 드러난다고 적혀 있네요. 그때 가서 확인해 봐요."]
const WILLOW_SAND_CHART_RESULT := ["수로항법사 이나", "은모래로 가는 옛 물길과 썰물에 확인할 위치를 표시했어요.\n물이 빠지면 모래톱 입구부터 살펴볼게요."]
const WILLOW_SAND_TIDE := "sequel_willow_sand_tide_low"
const WILLOW_SAND_TIDE_HIGH := "sequel_willow_sand_tide_high"
const WILLOW_SAND_TIDE_TITLE := "썰물에 드러난 조개 표석"
const WILLOW_SAND_TIDE_MARKER := Rect2(790, 187, 130, 151)
const WILLOW_SAND_TIDE_COVERED := ["수로항법사 이나", "해도에 표시한 지점이에요. 지금은 밀물이라 표식이 잠겼어요.\n배를 묶어 두고 물이 빠질 때까지 기다려요."]
const WILLOW_SAND_TIDE_EXPOSED := ["수로항법사 이나", "물이 빠지니 모래톱과 표석이 보이네요.\n표석에 새긴 무늬가 편지에 달린 조개와 같은지 봐 주세요."]
const WILLOW_SAND_TIDE_FOUND := ["수로항법사 이나", "같은 조개 무늬예요. 표석 옆으로 푸른 물길이 이어져요.\n다음에 이곳에 와도 찾을 수 있게 입구를 남겨 둘게요."]
const WILLOW_SAND_TIDE_RESULT := ["수로항법사 이나", "조개 표석이 드러나는 썰물 때 이 물길로 들어가면 은모래 쪽이에요.\n물때와 입구를 함께 기록했어요."]
const WILLOW_SAND_CROSSING := "sequel_willow_sand_crossing"
const WILLOW_SAND_CROSSING_TITLE := "은모래 모래톱 통과"
const WILLOW_SAND_CROSSING_CHANNEL := Rect2(848, 331, 185, 147)
const WILLOW_SAND_CROSSING_ARRIVAL := ["수로항법사 이나", "모래톱을 돌았어요. 안쪽으로 들어오니 파도가 잦아들었어요.\n저 앞에 나무 선착장이 보여요. 배를 댈 자리가 있겠어요."]
const WILLOW_SAND_CROSSING_RESULT := ["수로항법사 이나", "은모래 안쪽 물길까지 무사히 들어왔어요.\n다음에는 이 나무 선착장에 배를 대고 마을을 찾아봐요."]
const WILLOW_SAND_LANDING := "sequel_willow_sand_landing"
const WILLOW_SAND_LANDING_TITLE := "은모래의 우편지기 나경"
const WILLOW_SAND_LANDING_PIER := Rect2(889, 191, 382, 163)
const WILLOW_SAND_LANDING_ARRIVAL := ["우편지기 나경", "저는 은모래의 우편지기 나경이에요. 큰물에 입구 표지가 떠내려갔어요.\n그 뒤론 우편배가 길을 못 찾아 답장도 돌아가 버렸죠."]
const WILLOW_SAND_LANDING_RESULT := ["우편지기 나경", "마을 우편함에 그때 못 보낸 편지들이 남아 있어요.\n먼저 누구에게 가야 할 편지인지 함께 확인해 주실래요?"]
const WILLOW_SAND_MAILBOX := "sequel_willow_sand_mailbox"
const WILLOW_SAND_MAILBOX_TITLE := "은모래 우편함의 두 묶음"
const WILLOW_SAND_MAILBOX_FAMILY := Rect2(190, 283, 374, 170)
const WILLOW_SAND_MAILBOX_REQUEST := Rect2(668, 213, 471, 242)
const WILLOW_SAND_MAILBOX_FOUND := ["우편지기 나경", "잔물섬 우편실에 보낼 입구 표지 복구 요청이에요.\n다혜가 새 부표를 보내 주면 우편배가 들어와 안부 편지도 실어 갈 수 있어요."]
const WILLOW_SAND_MAILBOX_RESULT := ["우편지기 나경", "복구 요청을 잔물섬으로 보낼 우편에 넣었어요.\n새 부표가 올 때까지 나머지 편지는 여기서 지켜 둘게요."]
const WILLOW_SAND_DISPATCH := "sequel_willow_sand_dispatch"
const WILLOW_SAND_DISPATCH_TITLE := "잔물섬에 건넨 복구 요청"
const WILLOW_SAND_DISPATCH_INTRO := [DAHAE, "다시 오셨네요. 손에 든 편지는 어디서 온 건가요?"]
const WILLOW_SAND_DISPATCH_HANDOFF := [DAHAE, "나경의 조개 표찰이네요. 은모래 입구에 새 부표가 필요하군요.\n배 위에서 잘 보이게 칠하고, 물이 들고 나도 제자리에 있게 만들게요."]
const WILLOW_SAND_DISPATCH_RESULT := [DAHAE, "복구 요청을 받았어요. 부표를 다 만들면 잔물섬 배에 실어 보낼게요.\n나경에게도 준비 중이라고 전해 둘게요."]
const WILLOW_SAND_BUOY := "sequel_willow_sand_buoy"
const WILLOW_SAND_BUOY_TITLE := "은모래로 보낼 부표"
const WILLOW_SAND_BUOY_TAG := Rect2(240, 111, 214, 361)
const WILLOW_SAND_BUOY_ROPE := Rect2(716, 230, 415, 135)
const WILLOW_SAND_BUOY_RESULT := [DAHAE, "조개 표찰과 닻줄이 준비됐어요.\n배에 실어 은모래 입구의 물살이 약한 곳에 띄우면 돼요."]
const WILLOW_BUOY_ESCORT := "sequel_willow_sand_buoy_escort"
const WILLOW_BUOY_ESCORT_TITLE := "은모래 부표선 호위"
const WILLOW_BUOY_ESCORT_RESULT := ["수로항법사 이나", "부표선이 조개 표석까지 무사히 닿았어요.\n이제 닻줄을 매고 어느 쪽에 부표를 띄울지 살펴봐요."]
const WILLOW_SAND_MARKER := "sequel_willow_sand_marker"
const WILLOW_SAND_MARKER_TITLE := "은모래 입구의 새 부표"
const WILLOW_SAND_MARKER_CURRENT := Rect2(12, 187, 223, 111)
const WILLOW_SAND_MARKER_SHELTERED := Rect2(784, 313, 238, 161)
const WILLOW_SAND_MARKER_PLACED := ["수로항법사 이나", "닻줄을 매고 부표를 띄웠어요. 물길 한가운데도 비워 뒀어요.\n이제 표석이 잠겨도 배에서 조개 표찰이 보일 거예요."]
const WILLOW_SAND_MARKER_RESULT := ["수로항법사 이나", "은모래 입구에 새 부표를 띄운 위치를 장부에 남겼어요.\n이제 우편배에 이 표찰을 보고 들어오라고 전할 수 있겠어요."]
const WILLOW_SAND_MAIL_FERRY := "sequel_willow_sand_mail_ferry"
const WILLOW_SAND_MAIL_FERRY_DOCK := "sequel_willow_sand_mail_ferry_dock"
const WILLOW_SAND_MAIL_FERRY_TITLE := "조개 부표를 따라온 첫 우편배"
const WILLOW_SAND_MAIL_FERRY_STONE := Rect2(799, 235, 119, 70)
const WILLOW_SAND_MAIL_FERRY_BUOY := Rect2(920, 207, 116, 187)
const WILLOW_SAND_MAIL_FERRY_DOCKED := ["우편지기 나경", "밀물인데도 우편배가 조개 부표를 보고 들어왔어요.\n큰물 뒤로 우편배가 선착장에 닿은 건 오늘이 처음이에요."]
const WILLOW_SAND_MAIL_FERRY_RESULT := ["우편지기 나경", "첫 우편배가 닿은 걸 장부에 적었어요.\n이제 우편함에서 오래 기다린 안부 편지도 실어 보낼 수 있겠어요."]
const WILLOW_SAND_FAMILY_MAIL := "sequel_willow_sand_family_mail"
const WILLOW_SAND_FAMILY_MAIL_TITLE := "배에 오른 안부 편지"
const WILLOW_SAND_FAMILY_MAIL_BOARD := ["우편지기 나경", "안부 편지가 모두 배에 올랐어요.\n맨 위 편지는 바깥 마을의 아들에게 보내는 거예요. 어머니가 첫 장에 꽃을 말려 넣으셨죠."]
const WILLOW_SAND_FAMILY_MAIL_RESULT := ["우편지기 나경", "안부 편지를 실었다고 장부에 적었어요.\n뱃사공이 기다리고 있어요. 선착장으로 가서 출항을 도와줘요."]
const WILLOW_SAND_MAIL_DEPARTURE := "sequel_willow_sand_mail_departure"
const WILLOW_SAND_MAIL_DEPARTURE_TITLE := "은모래 첫 우편배 출항"
const WILLOW_SAND_MAIL_DEPARTURE_READY := ["우편지기 나경", "나룻배들이 물길을 비웠어요. 조개 부표도 잘 보여요.\n이제 뱃사공에게 출항 신호를 보내 주세요."]
const WILLOW_SAND_MAIL_DEPARTURE_SAIL := ["우편지기 나경", "배가 조개 부표를 지났어요. 이제 편지는 바깥 마을로 가요.\n다음에 배가 돌아올 땐 그 집의 답장도 실려 있겠죠?"]
const WILLOW_SAND_MAIL_DEPARTURE_RESULT := ["우편지기 나경", "첫 우편배가 떠났다고 장부에 적었어요.\n답장이 오면 어머니께 제가 제일 먼저 전해 드릴게요."]
const WILLOW_SAND_MAIL_REPLY := "sequel_willow_sand_mail_reply"
const WILLOW_SAND_MAIL_REPLY_TITLE := "은모래로 돌아온 첫 답장"
const WILLOW_SAND_MAIL_REPLY_ENVELOPE := Rect2(624, 302, 253, 145)
const WILLOW_SAND_MAIL_REPLY_ARRIVAL := ["우편지기 나경", "며칠 만에 우편배가 돌아왔어요. 그 편지에 담긴 꽃과 같은 꽃이 찍힌 봉투예요.\n겉봉에 우편실로 전할 말도 적혀 있어요."]
const WILLOW_SAND_MAIL_REPLY_READ := ["봉투에 적힌 글", "우편지기님, 어머니가 보내신 꽃을 보고 집 앞 돌담이 생각났어요.\n다음 배로 고향에 갈 거라고, 어머니께도 먼저 알려 주세요."]
const WILLOW_SAND_MAIL_REPLY_RESULT := ["우편지기 나경", "첫 답장이 돌아왔다고 장부에 적었어요.\n어머니께 이 답장과 아들이 돌아온다는 소식을 함께 전할게요."]
const WILLOW_SAND_REPLY_HANDOFF := "sequel_willow_sand_reply_handoff"
const WILLOW_SAND_REPLY_HANDOFF_TITLE := "돌담 앞에서 전한 첫 답장"
const WILLOW_SAND_REPLY_HANDOFF_ENVELOPE := Rect2(580, 257, 204, 119)
const WILLOW_SAND_REPLY_HANDOFF_READY := ["우편지기 나경", "아드님이 떠올렸다는 돌담이 여기예요.\n어르신, 바깥 마을에서 답장이 왔어요."]
const WILLOW_SAND_REPLY_HANDOFF_RECEIVED := ["어머니", "내가 보낸 꽃을 알아봤구나. 다음 배로 온다고?\n돌담 밑에만 앉아 있었는데, 오늘은 따뜻한 밥부터 지어야겠다."]
const WILLOW_SAND_REPLY_HANDOFF_RESULT := ["우편지기 나경", "어르신께 답장을 전했어요. 다음 배가 오는 날엔 선착장에 함께 가기로 했어요."]
const WILLOW_SAND_FAMILY_REUNION := "sequel_willow_sand_family_reunion"
const WILLOW_SAND_FAMILY_REUNION_TITLE := "은모래 선착장의 재회"
const WILLOW_SAND_FAMILY_REUNION_ARRIVAL := ["도겸", "어머니, 저 집에 왔어요. 배에서 돌담 위로 꽃 핀 게 보였어요.\n편지 속 꽃만 보고도 거기 앉아 계신 게 떠올랐는데, 오늘은 선착장까지 나오셨네요."]
const WILLOW_SAND_FAMILY_REUNION_RESULT := ["어머니", "네 뱃길이 열린 날엔 여기서 맞아 주고 싶었지.\n얘야, 밥 식겠다. 나경 씨도 같이 와요. 한 사람 더 먹을 만큼 해 뒀어요."]
const WILLOW_SAND_WEST_QUAY := "sequel_willow_sand_west_quay"
const WILLOW_SAND_WEST_QUAY_TITLE := "은모래 서쪽 나루"
const WILLOW_SAND_WEST_QUAY_RESULT := ["수로항법사 이나", "서쪽 나루를 되찾았어요. 안쪽 부두까지 우편배가 닿겠네요.\n밀물이 들기 전에, 여기 기다리던 배들에 먼저 신호를 보낼게요."]
const WILLOW_SAND_WEST_QUAY_SIGNAL := "sequel_willow_sand_west_quay_signal"
const WILLOW_SAND_WEST_QUAY_SIGNAL_LIT := "sequel_willow_sand_west_quay_signal_lit"
const WILLOW_SAND_WEST_QUAY_SIGNAL_TITLE := "서쪽 나루의 입항 신호"
const WILLOW_SAND_WEST_QUAY_SIGNAL_TARGET := Rect2(666, 14, 392, 459)
const WILLOW_SAND_WEST_QUAY_SIGNAL_READY := ["수로항법사 이나", "바깥 물길에 배 두 척이 기다려요.\n돌기둥 위 등불을 켜면 나루가 열렸다는 걸 뱃사공들이 알 수 있어요."]
const WILLOW_SAND_WEST_QUAY_SIGNAL_SEEN := ["수로항법사 이나", "두 배가 불빛을 보고 뱃머리를 돌렸어요.\n물길을 비워 둔 덕분에 한 척씩 여유 있게 들어오겠어요."]
const WILLOW_SAND_WEST_QUAY_SIGNAL_RESULT := ["수로항법사 이나", "입항 신호를 장부에 남겼어요.\n이제 첫 배가 안쪽 부두에 닿으면 어디서 왔는지 물어봐요."]
const WILLOW_SAND_INNER_BERTH := "sequel_willow_sand_inner_berth"
const WILLOW_SAND_INNER_BERTH_TITLE := "안쪽 부두에 닿은 첫 배"
const WILLOW_SAND_INNER_BERTH_TARGET := Rect2(622, 249, 251, 168)
const WILLOW_SAND_INNER_BERTH_READY := ["뱃사공 우석", "불빛을 보고 따라오니 안쪽 부두까지 닿았군요.\n저희가 지나온 곳을 보시겠어요? 배의 표찰에 새겨져 있어요."]
const WILLOW_SAND_INNER_BERTH_CLUE := ["뱃사공 우석", "이건 북쪽 항로의 쌍바위예요. 그 너머 등불문을 지나왔죠.\n그런데 오늘은 문의 한쪽 불이 꺼져, 뒤따라오던 배 한 척을 놓쳤어요."]
const WILLOW_SAND_INNER_BERTH_RESULT := ["수로항법사 이나", "기다리던 두 배 중 첫 배가 닿았어요. 북쪽 항로의 표찰도 장부에 옮겨 뒀어요.\n다음 배가 들어오는 동안 등불문 너머에서 놓친 배의 행방부터 알아봐요."]
const WILLOW_SAND_DARK_GATE := "sequel_willow_sand_dark_gate"
const WILLOW_SAND_DARK_GATE_TITLE := "북쪽 등불문의 끊어진 닻줄"
const WILLOW_SAND_DARK_GATE_DETAIL := "sequel_willow_sand_dark_gate_detail"
const WILLOW_SAND_DARK_GATE_LIT_TARGET := Rect2(170, 138, 165, 228)
const WILLOW_SAND_DARK_GATE_TARGET := Rect2(979, 143, 208, 365)
const WILLOW_SAND_DARK_GATE_FOUND := ["수로항법사 이나", "꺼진 등불 아래에 끊어진 닻줄이 걸려 있어요. 끝이 아직 젖어 있네요.\n우석이 놓친 배가 이 돌턱에 닿았다가, 물살에 더 안쪽으로 밀린 모양이에요."]
const WILLOW_SAND_DARK_GATE_RESULT := ["수로항법사 이나", "돌턱과 끊어진 닻줄의 위치를 해도에 표시했어요.\n이쪽 물살이 어디로 흐르는지 보면 배를 찾을 수 있겠어요."]
const WILLOW_SAND_MISSING_BOAT := "sequel_willow_sand_missing_boat"
const WILLOW_SAND_MISSING_BOAT_COVE := "sequel_willow_sand_missing_boat_cove"
const WILLOW_SAND_MISSING_BOAT_TITLE := "물살이 데려간 배"
const WILLOW_SAND_MISSING_BOAT_REEF := Rect2(22, 255, 446, 163)
const WILLOW_SAND_MISSING_BOAT_INLET := Rect2(739, 291, 439, 211)
const WILLOW_SAND_MISSING_BOAT_SEEN := ["수로항법사 이나", "저 배예요. 뱃머리의 푸른 닻줄이 등불문에서 본 것과 같아요.\n선원 두 사람이 바위 위에서 등불을 흔들고 있어요."]
const WILLOW_SAND_MISSING_BOAT_RESULT := ["수로항법사 이나", "배가 좌초한 바위턱을 해도에 표시했어요.\n물이 더 차기 전에 선원들을 건너편까지 데려와야 해요."]
const WILLOW_SAND_CREW_RESCUE := "sequel_willow_sand_crew_rescue"
const WILLOW_SAND_CREW_SAFE := "sequel_willow_sand_crew_safe"
const WILLOW_SAND_CREW_RESCUE_TITLE := "바위턱 구조 작전"
const WILLOW_SAND_CREW_RESCUE_RESULT := ["수로항법사 이나", "두 선원 모두 구조선에 올랐어요.\n짐은 물이 빠지면 가지러 와요. 지금은 사람부터 은모래로 데려갑시다."]
const WILLOW_SAND_CREW_HANDOFF := "sequel_willow_sand_crew_handoff"
const WILLOW_SAND_CREW_HANDOFF_TITLE := "은모래로 돌아온 선원들"
const WILLOW_SAND_CREW_HANDOFF_TARGET := Rect2(853, 319, 199, 125)
const WILLOW_SAND_CREW_HANDOFF_READY := ["우편지기 나경", "두 분 다 여기 계시네요. 젖은 옷은 말리고, 따뜻한 물부터 드세요.\n이제 선원 명부에 두 분이 무사히 돌아왔다고 적어 둘게요."]
const WILLOW_SAND_CREW_HANDOFF_CLUE := ["구조된 선원", "우리 배에 등불문 수리용 예비 유리 덮개와 등기름을 실었어요.\n바위에 부딪히기 전에 짐칸 윗선반에 올려 뒀습니다."]
const WILLOW_SAND_CREW_HANDOFF_RESULT := ["우편지기 나경", "두 사람 모두 은모래에 인계됐어요. 썰물에 좌초선으로 돌아가면\n그 짐으로 북쪽 등불문의 꺼진 등을 고칠 수 있겠어요."]
const WILLOW_SAND_REPAIR_CARGO := "sequel_willow_sand_repair_cargo"
const WILLOW_SAND_REPAIR_CARGO_TITLE := "썰물에 찾은 수리 물자"
const WILLOW_SAND_REPAIR_CARGO_GLASS := Rect2(212, 173, 405, 301)
const WILLOW_SAND_REPAIR_CARGO_OIL := Rect2(709, 169, 376, 301)
const WILLOW_SAND_REPAIR_CARGO_RESULT := ["수로항법사 이나", "유리 덮개와 등기름을 모두 챙겼어요. 수리 물자는 우리 배에 실어 뒀어요.\n밀물이 오기 전에 등불문으로 돌아가요."]
const WILLOW_SAND_GATE_REPAIR := "sequel_willow_sand_gate_repair"
const WILLOW_SAND_GATE_REPAIR_TITLE := "북쪽 등불문에 돌아온 불빛"
const WILLOW_SAND_GATE_REPAIR_TARGET := Rect2(970, 149, 120, 212)
const WILLOW_SAND_GATE_REPAIR_LIT := ["수로항법사 이나", "새 덮개가 바람을 막아 줘요. 이제 양쪽 등불이 다 보이네요.\n바깥에서도 이 두 불빛 사이로 길을 잡을 수 있겠어요."]
const WILLOW_SAND_GATE_REPAIR_RESULT := ["수로항법사 이나", "북쪽 등불문을 고쳤다고 해도에 적었어요.\n이번에는 배 위에서 양쪽 불빛이 얼마나 멀리 보이는지 확인해 봐요."]
const WILLOW_SAND_GATE_TRIAL := "sequel_willow_sand_gate_trial"
const WILLOW_SAND_GATE_TRIAL_TITLE := "두 등불 사이의 시험 항해"
const WILLOW_SAND_GATE_TRIAL_CHANNEL := Rect2(167, 182, 298, 227)
const WILLOW_SAND_GATE_TRIAL_REEF := Rect2(782, 284, 457, 161)
const WILLOW_SAND_GATE_TRIAL_CROSSED := ["수로항법사 이나", "등불 두 개를 보고 문을 무사히 지났어요. 배가 돌아 들어올 방향에서도\n두 불빛이 따로 보여요. 오른쪽으로 밀려도 암초와 헷갈리지 않겠어요."]
const WILLOW_SAND_GATE_TRIAL_RESULT := ["수로항법사 이나", "시험 항해를 마쳤어요. 두 등불을 보고 북쪽 물길을 지날 수 있다고 해도에 적었어요.\n은모래에 알리면 기다리던 배들도 항로를 다시 쓸 수 있어요."]
const WILLOW_SAND_NORTH_ROUTE_REPORT := ["뱃사공 우석", "북쪽으로 나가는 배들이 이곳에서 소식을 기다리고 있어요.\n시험 항해에서는 어떻던가요?"]
const WILLOW_SAND_NORTH_ROUTE_ACCEPTED := ["뱃사공 우석", "바깥 물길에서도 두 등불이 다 보였군요. 기다리던 뱃사공들에게 알리겠습니다.\n북쪽으로 갈 때는 암초 쪽을 피해 두 등불 사이로 지나라고 당부할게요."]
const WILLOW_SAND_NORTH_ROUTE_RESULT := ["뱃사공 우석", "북쪽 항로가 다시 열렸습니다. 다음 정기 우편배부터 이 물길을 써요.\n은모래에서 보낸 편지가 다시 제때 도착하겠어요."]
const WILLOW_SAND_REGULAR_POST_BOAT := Rect2(23, 140, 522, 297)
const WILLOW_SAND_REGULAR_POST_READY := ["우편지기 나경", "저 배는 북등대로 가는 첫 정기편이에요.\n등불문을 고쳤다는 소식과 은모래 주민들의 편지를 실었어요."]
const WILLOW_SAND_REGULAR_POST_SAILED := ["우편지기 나경", "편지를 실은 배가 북등대로 떠났어요.\n우석에게 알려준 대로 등불문 사이를 지날 거예요."]
const WILLOW_SAND_REGULAR_POST_RESULT := ["우편지기 나경", "북등대로 떠난 정기 우편배를 장부에 적었어요.\n배가 닿으면 북등대에서도 이 물길을 다시 쓸 수 있다는 소식을 듣겠죠."]
const WILLOW_SAND_REGULAR_POST_ENVELOPE := Rect2(274, 299, 185, 104)
const WILLOW_SAND_REGULAR_POST_ARRIVED := [SORA, "정기편이 북등대에 닿았어요. 은모래에서 온 편지라면 책상 위에 올려 두었어요.\n등불문을 지났다는 소식부터 확인해 볼까요?"]
const WILLOW_SAND_REGULAR_POST_READ := [SORA, "배에서 두 불빛을 모두 보았다고 적혀 있네요.\n이제 잔물섬뿐 아니라 은모래에서도 북등대로 곧장 편지를 보낼 수 있겠어요."]
const WILLOW_SAND_REGULAR_POST_RECEIPT := [SORA, "은모래 정기편이 도착했다고 수령 장부에 적었어요.\n다음 배편에는 여기서도 답장을 실어 보낼게요."]
const WILLOW_SAND_ROUNDTRIP_SENT := [SORA, "은모래행 우편배에 답장을 실었어요.\n두 등불 사이로 돌아가면, 나경 씨도 이 편지를 받겠죠."]
const WILLOW_SAND_ROUNDTRIP_ARRIVED := ["우편지기 나경", "북등대에 갔던 배가 무사히 돌아왔어요. 소라 씨의 답장도 받았고요.\n첫 편지를 보낸 날과 달리, 이제는 다음 배가 언제 오는지 알려 줄 수 있어요."]
const WILLOW_SAND_ROUNDTRIP_RESULT := ["우편지기 나경", "북등대행 정기편의 첫 왕복을 장부에 적었어요.\n다음 배에도 실을 편지가 벌써 모이고 있어요."]
const WILLOW_SAND_THIRD_LIGHT := [
	["우편지기 나경", "두 등불이 꺼진 다음에 세 번째 불빛이 보였어요.\n배에서 보낸 신호라면 물결을 따라 움직였을 텐데, 한 자리에서 깜박였어요."],
	["수로항법사 이나", "소라의 답장에도 같은 시각이 적혀 있어요. 북등대에서도 본 거예요.\n두 사람이 본 방향을 지도에서 겹쳐 보면 그 불빛이 어디서 왔는지 알 수 있어요."],
]
const WILLOW_SAND_THIRD_LIGHT_RECORD := ["수로항법사 이나", "두 방향이 만나는 곳은 지도에서 지워진 옛 접안장이에요.\n그곳에서 아직도 우편배를 기다리는 사람이 있을지도 몰라요."]
const WILLOW_OLD_LANDING := "sequel_willow_old_landing"
const WILLOW_OLD_LANDING_ARRIVAL := ["수로항법사 이나", "부두는 버려졌는데 등불 심지는 새것이에요.\n등불 기둥에 종이가 끼워져 있어요. 같이 살펴봐요."]
const WILLOW_OLD_LANDING_MARK := ["수로항법사 이나", "수취인 이름은 전부 긁혀 있어요. 그런데 출항 시각은 내일 새벽이에요.\n누군가 배가 오길 기다리고 있어요. 적힌 시각을 기록해요."]
const WILLOW_OLD_LANDING_RECORD := ["수로항법사 이나", "옛 접안장 · 다음 출항은 내일 새벽. 수취인 이름은 지워짐.\n배가 뜨기 전에 돌아오면 누가 등불을 켜는지 만날 수 있겠어요."]
const WILLOW_HAEON_DAWN := "sequel_willow_haeon_dawn"
const WILLOW_HAEON := "새벽 배달꾼 해율"
const WILLOW_HAEON_TESTIMONY := [
	[WILLOW_HAEON, "그 쪽지를 찾았군요. 내가 해율이에요. 등불도 내가 켰어요.\n편지를 맡긴 사람들이 돌아올 수 있게, 배가 다니던 시각마다 불을 밝혔죠."],
	[WILLOW_HAEON, "회수국 배가 오고 있어요. 장부에서 지워진 이름의 편지를 모조리 가져갈 거래요.\n이 묶음이라도 지켜야 해요. 주인들이 돌아오면 건네줄 수 있게요."],
]
const WILLOW_HAEON_RECORD := [WILLOW_HAEON, "이름이 지워졌다고 편지 주인까지 사라진 건 아니에요.\n배가 닿기 전에 저편 나무 길에서 기다려요. 그 길로 들어올 거예요."]
const WILLOW_HAEON_DEFENSE := "sequel_willow_haeon_defense"
const WILLOW_HAEON_DEFENSE_TITLE := "옛 접안장 방어전"
const WILLOW_HAEON_DEFENSE_RESULT := [WILLOW_HAEON, "등불을 보고 은모래 배가 들어왔어요. 편지는 모두 옮겼어요.\n그중 한 통에는 지워진 이름 대신 파란 다리의 난간 문양이 남아 있어요."]
const WILLOW_BRIDGE_EMBLEM := "sequel_willow_bridge_emblem"
const WILLOW_BRIDGE_EMBLEM_MATCH := 1
const WILLOW_BRIDGE_EMBLEMS := [
	["WillowBridgeMountain", "산봉우리", "봉투의 인장에는 날개와 갈라진 꼬리가 보여요. 산봉우리는 다른 문양이에요."],
	["WillowBridgeSwallow", "날아가는 제비", "펼친 날개와 갈라진 꼬리가 봉투 인장과 같아요. 이 난간을 기록하세요."],
	["WillowBridgeBell", "매달린 종", "종 아래에는 추 하나가 있어요. 봉투에 찍힌 두 갈래 꼬리와는 달라요."],
]
const WILLOW_BRIDGE_EMBLEM_RESULT := ["수로항법사 이나", "같은 제비 문양이에요. 이 돌 뒤에 작은 우편함이 숨어 있어요.\n봉투에 이름을 쓰지 않아도, 제비가 새겨진 난간에 두면 누군가 찾아갔겠죠."]
const WILLOW_BRIDGE_POSTBOX := "sequel_willow_bridge_postbox"
const WILLOW_BRIDGE_POSTBOX_LETTER := "‘이름이 사라져도 편지는 버리지 말아요. 물레가 멈춘 날에도 기다릴게요.’"
const WILLOW_BRIDGE_POSTBOX_TALLY := "나무 배달표에 물레가 새겨져 있어요. 뒤에는 ‘동쪽 수로, 마지막 물레방앗간’이라고 적혀 있어요."
const WILLOW_BRIDGE_POSTBOX_RESULT := ["수로항법사 이나", "난간을 주소 삼아 보낸 편지는 동쪽 물레방앗간으로 갔어요.\n편지 쓴 사람이 거기서 기다린다면, 해율이 지킨 봉투도 전해 줄 수 있겠어요."]
const WILLOW_MILL := "sequel_willow_east_mill"
const WILLOW_MILL_DRAINED := "sequel_willow_east_mill_drained"
const WILLOW_MILL_KEEPER := "방앗간지기 선재"
const WILLOW_MILL_LETTER := [
	[WILLOW_MILL_KEEPER, "밖에서 물소리가 잦아들길래 나와 봤어요. 파란 다리의 제비 인장… 그 편지가 여기까지 왔나요?"],
	[WILLOW_MILL_KEEPER, "해율이 맡아 준 봉투라면 제 동생이 보낸 거예요. 오래 기다렸어요. 제게 보여 주시겠어요?"],
]
const WILLOW_MILL_RESULT := [WILLOW_MILL_KEEPER, "동생이 상류 수문에서 기다리고 있대요. 회수국이 길을 잠가 돌아오지 못했군요.\n편지를 여기까지 가져와 줘서 고마워요. 이제 제가 찾으러 갈 차례예요."]
const WILLOW_UPSTREAM_GATE := "sequel_willow_upstream_gate"
const WILLOW_UPSTREAM_GATE_TITLE := "상류 수문 돌파"
const WILLOW_UPSTREAM_GATE_RESULT := ["수로항법사 이나", "두 표지등이 켜졌고 감시병도 물러났어요. 수문을 지나갈 수 있어요.\n선재 씨 동생은 없지만, 물때표에 오늘 새벽까지 적어 둔 기록이 남아 있어요."]
const WILLOW_HAJIN_CROSSING := "sequel_willow_hajin_crossing"
const WILLOW_TIDE_CHART := "밀물엔 디딤돌이 잠기고, 물돌이엔 문 아래에서 물살이 부딪힙니다.\n썰물엔 첫 돌부터 마지막 돌까지 드러납니다."
const WILLOW_HAJIN := "견습 수문지기 하진"
const WILLOW_HAJIN_MEETING := [
	[WILLOW_HAJIN, "제가 물때표에 남긴 돌길을 보고 오셨군요.\n건너편에서 어떤 배가 오나 지켜보고 있었어요."],
	["수로항법사 이나", "선재 씨가 편지를 받았어요. 여기서 기다린다고 전했어요.\n길이 열리는 대로 찾아오겠다고 했어요."],
	[WILLOW_HAJIN, "오빠가 받았다니 다행이에요. 저도 돌아갈게요.\n그 전에 말씀드릴 게 있어요. 회수국 배는 방앗간 아래의 옛 배수로로 들어갔어요."],
]
const WILLOW_HAJIN_RESULT := [WILLOW_HAJIN, "상류 수문을 지나온 배가 방앗간 아래 옛 배수로로 사라졌어요.\n제가 매일 물때를 적었으니, 배가 다시 나올 때 어디서 기다려야 할지 알아요."]
const WILLOW_OLD_DRAIN := "sequel_willow_old_drain"
const WILLOW_OLD_DRAIN_TITLE := "옛 배수로 추격전"
const WILLOW_OLD_DRAIN_RESULT := ["수로항법사 이나", "수호기가 멎었어요. 배는 아직 정박 중이고, 정박대에 화물표가 떨어져 있어요.\n회수한 편지가 어디로 실려 가는지 이 표에서 확인할 수 있겠어요."]
const WILLOW_CARGO_HOLD := "sequel_willow_cargo_hold"
const WILLOW_CARGO_HOLD_OPEN := "sequel_willow_cargo_hold_open"
const WILLOW_CARGO_MANIFEST := "‘행선지 무명 서고. 새벽 첫 종에 원본 폐기.’ 이 배에 실린 편지에도 같은 번호가 적혀 있습니다."
const WILLOW_CARGO_MANIFEST_RESULT := ["수로항법사 이나", "이 배는 이름이 지워진 편지들을 무명 서고로 가져가요. 새벽 첫 종이 울리면 원본을 없앤대요.\n먼저 들어갈 길을 찾으면, 편지부터 빼낼 수 있어요."]
const WILLOW_NAMELESS_ARCHIVE := "sequel_willow_nameless_archive"
const WILLOW_NAMELESS_ARCHIVE_TITLE := "무명 서고 구출전"
const WILLOW_NAMELESS_ARCHIVE_RESULT := ["수로항법사 이나", "종이 울리기 전에 편지를 빼냈어요. 원본에는 아직 발신인과 받는 이의 이름이 남아 있어요.\n해율에게 돌려줘요. 우리가 지켜 낸 편지부터 다시 배달해야죠."]
const WILLOW_ARCHIVE_LETTER_HANDOFF := [WILLOW_HAEON, "선재, 하진… 이 봉투에는 이름이 그대로 남아 있네요.\n이젠 누구에게 가는 편지인지 숨기지 않아도 돼요. 제가 돌려줄게요."]
const WILLOW_ARCHIVE_LETTER_RETURN := [WILLOW_HAEON, "두 사람에게 편지를 돌려줬어요. 제게도 답장을 한 통씩 맡겼고요.\n이제 등불을 켜면 이곳이 지도에 없어도 찾아오실 거예요."]
const WILLOW_ARCHIVE_SEONJAE_REPLY := [WILLOW_MILL_KEEPER, "하진아, 네가 적은 물때표 덕분에 길을 건넜다.\n물레는 다시 돌릴 수 있어. 오늘은 내가 저녁을 해 놓고 기다릴게."]
const WILLOW_ARCHIVE_HAJIN_REPLY := [WILLOW_HAJIN, "오빠, 방앗간으로 돌아가는 길을 찾았어.\n내 이름이 적힌 편지를 오랜만에 봤어. 이번엔 내가 직접 가져갈게."]
const CROWN_COMPARE_MATCH := 1
const CROWN_COMPARE_SEALS := [
	["CrownCracked", "갈라진 왕관", Rect2(178, 69, 287, 209), "갈라진 자국이 주조소의 왕관과 같아요. 승선패에는 물결이 새겨져 있어요."],
	["CrownWaves", "물결 왕관", Rect2(493, 69, 298, 209), "왕관 아래 물결 세 줄이 승선패의 문양과 일치해요."],
	["CrownFlower", "꽃잎 인장", Rect2(824, 69, 296, 209), "꽃잎 다섯 장이 보여요. 승선패의 왕관과 물결을 살펴보세요."],
]
const ROYAL_WATERWAY_RESULT := ["수로항법사 이나", "이 승선패는 왕실 수로를 지날 때 쓰던 표식이에요.\n첫 배가 왜 저곳을 향했는지 수로 안에서 확인해요."]
const BUREAU_IMPRESSION := ["수로항법사 이나", "‘사흘 뒤 발송’ 위로 ‘자정 이후, 자동 회수’가 겹쳐 찍혔어요.\n두 번째 인장은 중앙 조수탑에서 내려왔네요."]
const RYUJIN := "감찰관 류진"
const BUREAU_DOCUMENTS := [
	["BureauDraft", "보류 초안", "‘기한 없이 보류.’ 여백에 검토 중이라고 적혀 있고 결재 인장이 없습니다.", Rect2(70, 335, 340, 175)],
	["BureauSignedOrder", "결재 원본", "‘사흘간 보류. 기한 뒤 발송.’ 붉은 인장과 류진의 서명이 찍혀 있습니다.", Rect2(472, 283, 356, 224)],
]
const BUREAU_TESTIMONY := [
	[RYUJIN, "사흘만 보류하라고 내가 결재했네. 물길을 다시 확인하는 데 그 정도면 충분하다고 봤어."],
	["수로항법사 이나", "창고에서 찾은 지시서에는 발송 날짜가 없어요. 감찰관님의 인장만 같은 자리에 찍혀 있고요."],
	[RYUJIN, "인장이 내 것이라면 나도 확인할 책임이 있네. 이 열쇠로 인장실을 열게. 그날 밤 남은 압인 기록을 보자고."],
]
const YEONWOO := "기록지기 연우"
const FOURTH_WHARF_GROUND := Rect2(75, 386, 1120, 73)
const FOURTH_WHARF_RESIDENTS := [
	["", "푸른 발송함", Vector2(463, 382), 123.0],
	["yeonwoo", YEONWOO, Vector2(1012, 405), 105.0],
]
const FOURTH_WHARF_ENVELOPE := ["푸른 발송함", "반송된 봉투마다 글자 없는 빈 인장이 찍혀 있습니다. 해온에게 받은 봉투에도 같은 자국이 남아 있습니다."]
const FOURTH_WHARF_WITNESS := [
	[YEONWOO, "피난 중에도 편지를 받도록 제4부두를 임시 주소로 적었어요.\n옛 주소는 장부에 남겨 뒀고요."],
	["수로항법사 이나", "그런데 발송함의 봉투마다 글자 없는 인장이 찍혀 있네요. 왜 제자리로 돌아왔죠?"],
	[YEONWOO, "회수국이 그 인장을 찍으면 배달이 멈춰요. 주민들이 기다리던 편지는 전부 부두 뒤 봉인 창고에 들여보냈어요."],
]
const REFUGE_DAWN_GROUND := Rect2(157, 365, 996, 167)
const REFUGE_DAWN_RESIDENTS := [
	["sora", SORA, Vector2(469, 406), 104.0],
	["haeeon", HAEEON, Vector2(941, 405), 105.0],
]
const REFUGE_DAWN_TALKS := [
	[SORA, "마지막 배의 아이가 여기서 잠들었어. 깨면 제 이름으로 온 편지가 있냐고 물을 거야. 이번에는 있다고 답해 주고 싶어."],
	[HAEEON, "배에서 내린 사람들이 내 그물을 알아봤어요. 그런데 그중 한 분이 자기 집이 북쪽 수문 뒤로 옮겨졌다고 했어요. 이 봉투를 맡기고 갔고요."],
]
const REFUGE_HOMECOMING_LINES := [
	["레온", "세 척이 다 왔어. 마지막 배에도 우리가 보낸 편지가 있었구나."],
	["수로항법사 이나", "부두에 이름을 붙이고, 찾아오는 누구나 이 주소로 편지를 받게 해요. 오늘 배에서 내린 사람들부터요."],
	[HAEEON, "이 봉투에만 옛 주소가 지워지고 새 주소가 적혀 있어요. 우리가 열어 본 길 너머, 북쪽 수문입니다."],
]
const NERA := "네라"
const CHART_HARBOR_NAME := "물비늘 나루"
const VELLAN := "검표관 벨란"
const INA := {"id": "ina", "name": "이나", "role": "수로항법사", "hp": 105, "speed": 208,
	"damage": 12, "reach": 250, "rate": 1.0, "tint": "#a5e9d7", "skills": [
		{"name": "썰물 매듭", "kind": "freeze", "damage": 18, "reach": 360, "radius": 94, "cooldown": 6.0},
		{"name": "수로 표식", "kind": "mark", "damage": 19, "reach": 420, "radius": 36, "cooldown": 5.5},
		{"name": "해유리 장막", "kind": "guard", "damage": 22, "reach": 190, "radius": 130, "cooldown": 8.5},
	]}
const OPENING := [
	["우편장 마레", "두 마을을 잇는 첫 정기 우편이 돌아왔어요. 그런데 우리 우편소가 찍지 않은 접수인이 있어요."],
	["레온", "수신지는 일곱 번째 등불 아래. 건너편 나루의 등불은 여섯 개잖아요."],
	["수로항법사 이나", "일곱 번째는 제 고향에 있어요. 편지부터 살펴봐요. 오늘 썰물을 놓치면 길이 다시 잠겨요."],
]
const SEAL_CLUE := ["레온", "밀랍 인장에 오늘 날짜가 찍혀 있어. 거기서 누군가 아직 우편을 받고 있다는 뜻이야."]
const TIDE_CLUE := ["수로항법사 이나", "젖은 조수표에 다음 썰물 시간이 찍혀 있어요. 그때 옛 돌길이 잠깐 드러나요."]
const WARNING := ["수로항법사 이나", "등불귀뚜라미가 불을 끄고 검은 수문지기가 길을 막아요. 저 불 하나가 꺼지면 돌아오는 배도 길을 잃어요."]
const LIT_ARRIVAL := [LUMO, "아버지가 불빛을 보고 닻을 내렸어요.\n귀항선의 장부도 여기 가져왔고요."]
const BELL_ARRIVAL := [LUMO, "검표선이 따라붙어서 아버지가 장부를 외항 부표 밑에 숨겼대요. 파란 리본이 매인 부표예요."]
const HOMECOMING_REVEAL := ["수로항법사 이나", "검표관 벨란은 이 항구에 배가 드나든 적이 없다고 했어요. 그 장부의 날짜를 보여 주면 증명할 수 있어요."]
const LIT_LEAD := ["레온", "그럼 장부를 들고 벨란을 만나자. 이 항구의 이름이 바뀐 날부터 따져봐야겠어."]
const BELL_LEAD := ["레온", "먼저 외항 부표에서 장부를 찾자. 벨란이 장부보다 먼저 그 부표를 찾지 못하게."]
const BUOY_HINT := "루모의 단서 · 장부는 파란 리본이 묶인 부표 밑에 있습니다."
const BUOYS := [
	["RopeBuoy", "왼쪽 부표", "노란 부표에 밧줄이 감겨 있습니다.", "밧줄 고리뿐입니다. 파란 리본을 찾으세요."],
	["RibbonBuoy", "가운데 부표", "줄무늬 부표에 파란 리본이 매여 있습니다.", ""],
	["BellBuoy", "오른쪽 부표", "붉은 부표에 작은 종이 달려 있습니다.", "작은 종만 달려 있습니다. 파란 리본을 찾으세요."],
]
const CUSTOMS_DIRECT := [VELLAN, "귀항선에서 내린 장부군. 인장이 맞아.\n여기 배가 드나든다는 걸 나도 알고 있었네."]
const CUSTOMS_RECOVERED := [VELLAN, "외항 부표에 숨긴 장부군. 검표선도 따돌렸나.\n이 인장은 틀림없네."]
const CUSTOMS_REASON := [VELLAN, "작년엔 조수 시간을 모르고 들어온 배가 셋이나 뒤집혔어.\n새 항로를 막으면 같은 사고는 피할 줄 알았지."]
const CUSTOMS_NEXT := ["수로항법사 이나", "그럼 장부의 조수 기록을 해도에 옮겨요.\n배가 돌아올 길에 우리 항구 이름도 적어 주세요."]
const CHART_ROUTE_NOTE := "장부에는 표지등 두 곳이 함께 보이는 길로만\n귀항했다고 적혀 있습니다."
const CHART_TIDE_NOTE := "물이 오르기 시작해야 배가 뜹니다.\n물살이 거세지기 전에 출항해야 합니다."
const CHART_ROUTES := [
	["ReefPassage", "북쪽 암초길", "암초 때문에 표지등 하나가 가려집니다.", "해도의 위쪽에서 암초를 지나갑니다."],
	["MarkedChannel", "가운데 수로", "", "해도의 가운데 항로에 표지등 두 곳이 보입니다."],
	["WhirlPassage", "남쪽 소용돌이길", "소용돌이 쪽에는 표지등이 없습니다.", "해도의 아래쪽에서 소용돌이를 지나갑니다."],
]
const CHART_TIDES := [
	["LowTide", "썰물 끝", "썰물 끝에는 물 깊이가 부족합니다."],
	["RisingTide", "밀물 초입", ""],
	["FastTide", "밀물이 거셀 때", "깊이는 충분하지만 물살이 너무 거셉니다."],
]
const CHART_RECORDED := [
	[VELLAN, "가운데 수로, 밀물 초입. 첫 항로는 내가 확인하지.\n항구 이름은 " + CHART_HARBOR_NAME + ". 장부에 적힌 그대로야."],
	[LUMO, "이번엔 지도에도 우리 집이 있어요.\n다음 배가 오면 제가 두 번째 등불을 켤게요."],
]
const VOYAGE_OPENING := [
	["수로항법사 이나", "밀물이 막 오르기 시작했어요.\n장부에 적힌 가운데 수로로 들어갑니다."],
	[LUMO, "첫 불빛은 보여요.\n안개 너머 두 번째 표지등은 아직 어두워요."],
]
const BELL_SIGNAL := [LUMO, "종을 울렸더니 저쪽에서 바로 응답이 왔어요!\n이제 두 불빛 사이로 따라가요."]
const LIGHT_SIGNAL := ["수로항법사 이나", "닻을 내리고 기다리니 표지등 두 곳이 모두 보여요.\n이제 돌턱이 어디인지 알겠어요."]
const VOYAGE_ARRIVAL := ["레온", "물비늘 나루에 도착했어.\n이 편지는 돌아오는 첫 배에 실린 첫 우편이야."]
const LANDING_GROUND := Rect2(190, 312, 884, 267)
const LANDING_FLOOR := [Vector2(212, 330), Vector2(500, 312), Vector2(901, 325), Vector2(1060, 383),
	Vector2(1074, 492), Vector2(1018, 571), Vector2(219, 579), Vector2(190, 477)]
const LANDING_RESIDENTS := [["lumo", LUMO, Vector2(893, 436), 109.0]]
const FIRST_MAIL := [
	["레온", "물비늘 나루의 종지기 앞으로. 다시 열린 바닷길을 지나온 첫 우편이야."],
	[LUMO, "제 이름이 봉투에 적혀 있어요.\n내일 오는 배도 여기로 길을 찾을 수 있게, 저녁 종을 준비할게요."],
]
const EVENING_BELL := [
	[LUMO, "편지를 받아 보니 알겠어요. 바다 위에서도 누군가 기다려 주는 게 어떤 기분인지요."],
	[LUMO, "저 배가 등불을 짧게 두 번 깜빡였어요. 긴 종은 수로를 비우라는 뜻이고, 짧게 두 번 울리면 부두 위치를 알려 줘요."],
]
const EVENING_CLUE := "배의 등불이 짧게 두 번 깜빡였습니다.\n짧은 종 두 번은 부두 안내, 긴 종은 수로 통제입니다."
const EVENING_WRONG := "긴 종은 수로를 비우라는 신호예요. 배는 아직 부두를 찾고 있어요."
const EVENING_REVEAL := [
	[LUMO, "배가 불빛을 흔들어 답했어요. 저 배에서 가져온 반송지를 봐요. 제가 아는 집인데, 이름이 번졌어요."],
	["레온", "방금 해도에 이 나루 이름을 적었는데, 다른 집의 이름이 지워지고 있어. 잉크가 마르기 전에 찾아가자."],
]
const HOUSE_TITLE := "물잠긴 골목"
const HOUSE_HINT := "반송지에 남은 흔적을 골목의 집과 대조해 보세요."
const HOUSE_CLUES := [
	["문패", "빈 문패의 테두리를 문지르자 반송지에 묻은 것과 같은 붉은 밀랍이 묻어납니다."],
	["문틀", "키 자국 중 맨 위의 홈이 새것입니다. 문틈 사이로 따뜻한 불빛이 새어 나옵니다."],
]
const HOUSE_CLUE_TARGETS := [Rect2(350, 235, 120, 76), Rect2(683, 260, 64, 154)]
const HOUSE_TESTIMONY := [
	["미라", "저는 미라예요. 오늘 아침 이웃집 이름이 먼저 지워졌어요. 저녁에는 길을 아는 엄마도 그 집을 못 찾았어요."],
	["레온", "그럼 내가 네 이름과 이 집을 함께 적어 둘게. 이웃집에서 나온 마지막 편지도 어디로 갔는지 알아?"],
	["미라", "수로 기록소요. 주소를 읽을 수 없으면 거기로 보낸대요. 어둡기 전에 엄마도 그곳으로 갔어요."],
]
const ARCHIVE_TITLE := "수로 기록소"
const ARCHIVE_HINT := "이웃집 이름은 오늘 오전에 지워졌습니다.\n주소를 읽을 수 없는 편지는 주소 불명으로 회수됩니다."
const ARCHIVE_ENTRIES := [
	["저녁 · 주소 불명", "미라가 본 건 오늘 오전의 일이에요. 오전 회수 기록을 확인하세요."],
	["오전 · 주소 불명", ""],
	["오전 · 수신인 부재", "받는 사람이 없었지만 주소가 남아 있는 편지예요."],
]
const RECOVERED_LETTER := [
	["수로항법사 이나", "이 소인은 수문 점검로에서만 쓰는 거예요. 편지는 이름이 지워진 뒤에도 그 길을 지나왔어요."],
	["레온", "접수 장부에 메모가 있어. ‘미라에게. 내일은 옆집 문패도 찾아올게. 엄마가.’"],
	["수로항법사 이나", "점검로는 밀물에 잠겨요. 편지를 챙겨요. 미라 어머니가 남긴 길부터 확인해야 해요."],
]
const INSPECTION_TITLE := "수문 점검로"
const INSPECTION_GROUND := Rect2(35, 376, 1205, 120)
const INSPECTION_BANK := Rect2(35, 376, 389, 120)
const INSPECTION_START := Vector2(184, 453)
const INSPECTION_RESIDENTS := [
	["ina", "수로항법사 이나", Vector2(340, 407), 97.0],
	["", "우편 가방", Vector2(1040, 370), 22.0],
]
const INSPECTION_VALVE := [
	["수로항법사 이나", "왼쪽 수문에서 넘친 물이 점검로를 가로질러요. 이 손잡이를 돌리면 물이 아래 수로로 빠져요."],
]
const INSPECTION_BAG := [
	["레온", "이 우편 가방에도 아까 편지와 같은 소인이 찍혀 있어. 안에 배달 기록이 남았어."],
	["레온", "미라 어머니 네라는 잠기기 직전까지 여기서 배달했어. 마지막 행선지는 수문 아래 관측실이야."],
]
const OBSERVATORY_TITLE := "수문 아래 관측실"
const OPTICS_HINT := "거울을 돌려 빛을 두 거울과 수신 렌즈에 차례로 이으세요."
const OPTICS_FIRST := "빛이 벽으로 빠집니다. 첫 거울을 돌려 보세요."
const OPTICS_SECOND := "두 번째 거울까지 닿았습니다. 빛이 배수창으로 빠집니다."
const OPTICS_READY := "빛이 수신 렌즈에 닿았습니다. 이제 신호를 보낼 수 있습니다."
const OPTICS_SOURCE := Vector2(263, 276)
const OPTICS_MIRROR_ONE := Vector2(491, 263)
const OPTICS_MIRROR_TWO := Vector2(746, 263)
const OPTICS_RECEIVER := Vector2(1008, 200)
const OPTICS_WALL := Vector2(434, 172)
const OPTICS_DRAIN := Vector2(837, 282)
const NERA_REPLY := [
	[NERA, "거울 신호가 보여요. 우편 배달부 네라예요. 저 아래 관측실 건너편에 있어요."],
	["레온", "미라가 기다려요. 편지와 가방을 찾았습니다. 어디로 가면 만날 수 있죠?"],
	[NERA, "밀물이 계단을 덮었어요. 여기 유리창에 지워진 집 이름들이 떠올라요. 관측 기록을 챙길게요. 배수문을 열어 줄 수 있나요?"],
]
const RESCUE_TITLE := "관측실 배수실"
const RESCUE_GROUND := Rect2(40, 420, 1200, 103)
const RESCUE_BANK := Rect2(40, 420, 375, 103)
const RESCUE_START := Vector2(192, 488)
const RESCUE_RESIDENTS := [
	["", "배수문 손잡이", Vector2(342, 424), 104.0],
	["nera", NERA, Vector2(1100, 443), 100.0],
	["", "안전 계단", Vector2(141, 428), 94.0],
]
const RESCUE_VALVE := [
	["레온", "배수문 손잡이를 돌리면 넘친 물이 아래로 빠져. 네라가 기다리는 쪽까지 건널 수 있겠어."],
]
const RESCUE_MEETING := [
	[NERA, "관측 기록을 챙겼어요. 저쪽 계단으로 가면 물이 차오를 때도 안전해요. 레온 씨 뒤를 따라갈게요."],
]
const RESCUE_ARRIVAL := [
	[NERA, "여기까지 오니 살 것 같네요. 미라가 기다리고 있죠? 이 관측 기록을 꼭 함께 봐야 해요."],
	[NERA, "물에 잠긴 유리에 지워진 집 이름들이 비쳤어요. 떠오르는 이름을 전부 이 종이에 옮겼어요."],
	["레온", "그 기록을 들고 미라에게 돌아가요. 지도에서 지워진 집에서도 편지를 받을 수 있게 해야죠."],
]
const MIRA_REUNION := [
	["미라", "엄마! 문틀에 오늘 키를 또 표시했어. 엄마가 돌아오는 날을 잊기 싫어서."],
	[NERA, "잘했어, 미라. 엄마도 물에 비친 이름을 하나씩 적어 왔어. 우리 옆집 이름은 해온이었지?"],
	["미라", "응. 해온 아저씨는 파란 다리 아래에서 그물을 고쳐. 우리가 그 이름으로 다시 편지를 써도 돼?"],
	["레온", "그럼. 받는 사람은 해온, 주소에는 파란 다리 아래라고 적자. 편지를 어느 길에 맡길지는 우리가 고를 수 있어."],
]
const REPLY_CHOICES := {
	Progress.REPLY_UPPER: {
		"title": "종루 윗길",
		"preview": "루모가 등불을 켭니다. 돌아가는 길이지만 밀물에도 물에 잠기지 않습니다.",
		"receipt": [LUMO, "종루 윗길로 답장을 맡았어요. 제가 등불을 켜 둘게요. 저 불을 따라가면 파란 다리가 보여요."],
	},
	Progress.REPLY_LOWER: {
		"title": "수로 아랫길",
		"preview": "이나가 조수표를 확인합니다. 배로 빨리 가지만 물살이 잦아드는 때에만 건널 수 있습니다.",
		"receipt": ["수로항법사 이나", "수로 아랫길로 답장을 맡았어요. 조수표를 보고 물살이 잦아들 때 파란 다리 쪽으로 나갈게요."],
	},
}
const BLUE_BRIDGE_TITLE := "파란 다리 아래"
const BRIDGE_GROUND := Rect2(48, 420, 1184, 97)
const BRIDGE_UPPER_BANK := Rect2(48, 420, 420, 97)
const BRIDGE_LOWER_BANK := Rect2(950, 420, 282, 97)
const BRIDGE_UPPER_RESIDENTS := [
	["lumo", "루모의 등불", Vector2(330, 425), 101.0],
	["haeeon", HAEEON, Vector2(790, 443), 104.0],
	["", "다리 기둥", Vector2(934, 430), 94.0],
]
const BRIDGE_LOWER_RESIDENTS := [
	["ina", "이나의 조수표", Vector2(1151, 437), 101.0],
	BRIDGE_UPPER_RESIDENTS[1],
	BRIDGE_UPPER_RESIDENTS[2],
]
const BRIDGE_LANTERN := [
	[LUMO, "종루에서부터 켜 둔 마지막 등불이에요. 불빛 아래로 내려가면 그물을 손질하는 해온 아저씨가 보여요."],
]
const BRIDGE_TIDE := [
	["수로항법사 이나", "조수표대로예요. 물살이 한 번만 더 꺾이면 배가 닿을 수 있어요. 잠깐 여기서 기다려요."],
]
const BRIDGE_HANDOVER := [
	["레온", "해온 씨 앞으로 온 편지예요. 옆집 미라가 쓴 답장을 가져왔습니다."],
	[HAEEON, "내 이름이 적혔군요. 읽어도 될까요?"],
]
const BRIDGE_REPLY := [
	[HAEEON, "‘해온 아저씨께. 아저씨가 고쳐 준 그물로 오늘도 물고기를 잡았어요.’ 내 이름을 기억해 줬군요."],
	[HAEEON, "내 집이 사라진 날, 다리 기둥 아래에 오래된 우편함이 하나 드러났어요. 다른 집 편지도 거기 모여 있을지 몰라요."],
]
const PILLAR_TITLE := "다리 기둥 아래의 우편함"
const PILLAR_INSCRIPTION := "“물결을 건너, 등불을 따라, 문패 앞에 닿는다.”"
const PILLAR_SEQUENCE := ["물결", "등불", "문패"]
const PILLAR_MARKS := ["등불", "문패", "물결"]
const PILLAR_MARK_CENTERS := [Vector2(546, 371), Vector2(633, 369), Vector2(450, 371)]
const PILLAR_MAIL := [
	[HAEEON, "봉투가 이만큼이나 있었군요. 주소는 번졌는데 발신인의 이름은 남았어요. 집이 지워지기 전에 써 둔 편지들이에요."],
	["수로항법사 이나", "장부에 날짜가 있어요. 이 주소들이 지워진 날이 검표탑에서 물길을 다시 등록한 날과 같아요."],
	["레온", "편지와 장부를 함께 가져가자. 집이 있던 자리를 찾으려면, 주소를 지운 기록부터 확인해야 해."],
]
const CUSTOMS_LEDGER_TITLE := "검표탑 원장실"
const CUSTOMS_PROOF_LETTERS := [
	["파란 다리 · 물결", "물결"],
	["물잠긴 골목 · 등불", "등불"],
]
const CUSTOMS_PROOF_ROWS := [
	["등불 · 정기 점검", "등불", false],
	["물결 · 재등록", "물결", true],
	["등불 · 재등록", "등불", true],
]
const CUSTOMS_PROOF_VERDICT := [
	[VELLAN, "두 인장 모두 내 재등록 기록이군. 물길을 일괄 등록하면서 예비 항로를 닫았어. 그 항로에 매인 집 주소까지 끊어질 줄은 몰랐네."],
	["레온", "편지에는 이름이 남아 있어요. 예전 항로와 다시 연결할 방법을 찾아야 합니다."],
	[VELLAN, "옛 표지실에 등록 전의 좌표가 남아 있을 거야. 여기 열쇠를 가져가. 내가 닫은 방이야. 열리는 데까지 함께 가겠네."],
]
const CUSTOMS_GALLERY_GUARD_WARNING := [VELLAN, "옛 표지실 열쇠를 받게. 회랑 수호기가 길을 막고 있어.\n수호기를 멈추면 표지실을 열 수 있네. 함께 가겠네."]
const OLD_BEACON_TITLE := "옛 표지실"
const OLD_BEACON_RESTORED := [
	["수로항법사 이나", "파란 다리와 물잠긴 골목, 두 집 모두에 빛이 닿았어요. 예전 좌표가 다시 주소로 기록되고 있어요."],
	[VELLAN, "이번에는 두 주소를 따로 기록할 걸세. 조수가 바뀌어도 지도에서 지워지지 않게 하겠네."],
	["레온", "첫 두 집이 돌아왔어. 이제 편지에 이름이 남아 있는 외곽의 집들도 찾아가자."],
]
