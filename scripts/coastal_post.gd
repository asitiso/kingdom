extends RefCounted

const RESIDENT_IDS := ["coastal_mare", "coastal_toren"]
const RESIDENTS := [
	["coastal_mare", "우편장 마레", Vector2(620, 396), 98.0],
	["coastal_toren", "나루지기 토렌", Vector2(907, 464), 103.0],
]
const GROUND := Rect2(215, 342, 872, 229)
const FLOOR := [
	Vector2(256, 368), Vector2(545, 345), Vector2(876, 351), Vector2(1037, 384),
	Vector2(1080, 489), Vector2(1032, 567), Vector2(273, 567), Vector2(219, 492),
]
const DIALOGUE := [
	["우편장 마레", "오늘 장부엔 두 마을의 이름을 나란히 적었어요. 편지가 오면 이름을 불러 줄 사람이 두 곳에 있는 셈이죠."],
	["나루지기 토렌", "서로의 표지등이 보이면 배를 띄울 거예요. 다음 답장을 기다리는 동안엔 나루의 젖은 계단부터 닦아 둬야죠."],
]
const PORTRAIT_REGIONS := [Rect2(801, 105, 218, 218), Rect2(318, 19, 219, 219)]
