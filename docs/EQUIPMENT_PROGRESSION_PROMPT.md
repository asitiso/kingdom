# 바람이 닿는 주소 · 장비와 아이템 제작 프롬프트

## 구현 목표

플레이어가 한 전투를 끝낸 뒤 **지금 얻은 장비를 어느 동료에게 줄지, 다음 전투에 어떤 조합을 들고 갈지, 한정된 강화 재료를 어디에 쓸지** 결정할 이유를 만든다. 1차 판에서는 레온과 도란이 같은 부적을 써도 역할이 달라지는지 확인한다. 확장 전체에서 검증한 설계만 다른 동료에게 넓힌다.

### 등급·업그레이드·강화 규칙

| 체계 | 플레이어가 고르는 것 | 화면에서 보일 정보 |
|---|---|---|
| 등급 | **일반**은 역할별 지급 장비, **정련**은 강화 또는 성장 경로가 있는 제작 장비, **희귀**는 상황별 고유 효과가 있는 장비, **유물**은 이름 있는 보스 보상 | 등급 이름과 배지 모양, 능력치, 발동 조건. 희귀 이상의 장비도 상황에 따라 기존 장비와 교체할 이유가 있어야 한다 |
| 업그레이드 | 지정 장비의 제작 경로 중 한 가지 효과를 연다. 첫 실험은 같은 검의 공격형과 보호형 | 현재 → 변경 등급, 현재 → 변경 효과, 유지되는 강화 수치, 해금 조건을 함께 보여 준다 |
| 강화 | 같은 장비에서 기본 수치만 +0부터 +3까지 올린다. 비용은 순서대로 강화석 1·2·3개, 성공 확률은 100% | 강화 전후 수치, 소비량, 잔여량, 다음 단계의 비용을 한 화면에서 확인한다 |
| 장비 조합 | 무기 1개와 공유 부적 1개를 맞춘다. 고유 효과는 장착한 해당 동료에 적용한다 | 발동 행동과 효과를 문장으로 표시한다. 조건을 만족한 조합을 비교 화면에서 바로 읽을 수 있게 한다 |

부적은 여러 동료에게 돌아가며 활용할 수 있게 하고, 한 개를 두 동료가 동시에 착용할 수 없게 한다. 이미 장착한 부적을 옮길 때는 현재 착용자와 바뀔 결과를 한 번 보여 준다. 업그레이드 선택은 항구에서 무료로 바꿀 수 있으며 같은 장비의 강화 단계도 유지된다. 장비 간 강화 이전과 무작위 옵션 변경은 1차 범위에서 제외한다. 장비와 보상은 고정 ID를 쓰며 같은 고유 장비를 여러 개 지급하지 않는다.

### 첫 검증용 장비 6종

수치는 **밸런스 초안**이다. 무기의 공격 증가는 일반 공격에, 기술 효과는 아래에 명시한 기술에만 적용한다. 현 프로젝트에서 기술의 `damage` 필드가 보호막·회복 값에도 쓰이므로 모든 기술에 한꺼번에 공격 보정을 적용하지 않는다.

| 장비 | 등급·대상 | 고유 효과와 쓰임 |
|---|---|---|
| 배달 검 | 일반 · 레온 | 지급 무기. 기존 레온 수치를 그대로 쓰는 비교 기준 |
| 근위 방패 | 일반 · 도란 | 지급 무기. 기존 도란 수치를 그대로 쓰는 비교 기준 |
| 제방검 | 정련 · 레온 | 일반 공격 +2, 강화당 +1. 첫 구간에서 선지급되며 제방 승리 뒤 한 번의 제작 해금으로 아래 희귀 경로 둘을 연다 |
| 수호 방패 | 정련 · 도란 | **백금 방벽** 보호막 +4, 강화당 +2. 제방 승리 보상. 시작 장비를 포함한 다른 수치를 보존한다 |
| 틈새 부적 | 희귀 · 공용 | 지정된 돌진 경로를 피한 착용자의 4초 내 첫 지정 기술 피해 +3. 레온은 **푸른 돌진**, 도란은 **방패 밀치기**에 발동한다. 제방 승리 뒤 지급. 기술 기본 피해의 12% 이내에서 반응 1회에 한 번만 소모한다 |
| 수문 인장 | 유물 · 공용 | 착용자가 공격을 끊으면 가장 체력이 낮은 생존 아군에게 보호막 8을 부여한다. 전투당 2회. 마지막 나루 첫 승리 보상이며 **전투 다시 하기**와 구별되는 무보상 재도전에서 확인할 수 있다 |

일반 지급 장비는 성장이 붙지 않는 기준 장비로 쓴다. 첫 출시 판에서는 제방검과 수호 방패만 강화한다. 부적의 역할은 고유 효과로 구분한다. 수문 인장은 보스 승리 뒤 효과를 확인할 수 있도록 확장 내 무보상 재도전 진입점을 함께 검수한다.

| 제방검 업그레이드 | 효과 | 전투 선택 |
|---|---|---|
| **맞바람 제방검** | 달음꾼의 제동과 같은 노출 상태의 적에게 **푸른 돌진** 피해 +4 | 회피로 열린 짧은 반격 기회를 공격에 쓴다 |
| **되받이 제방검** | **푸른 결의** 보호막 +8 | 다음 위험을 대비해 같은 조작 흐름을 방어에 쓴다 |

공격형과 틈새 부적이 동시에 발동하면 합산 증가량은 해당 기술 기본 피해의 20% 이하로 제한한다. 상한의 소수점 이하는 버린다. 예를 들어 푸른 돌진의 기본 피해 33에 검 +4와 부적 최대 +3이 함께 적용되면 최종 증가량은 +6이다. 전투 화면에 실제 발동 효과와 수치를 표시하고 장비 설명에서도 같은 조건을 보여 준다. 합동기, 보호막, 회복, 발동 효과로 인한 추가 효과에는 이 공격 보정을 재적용하지 않는다. 기존의 표식·보스 장막·피해 판정이 정상 동작하는지도 비교한다.

### 보상과 소모품

| 진행 | 고정 지급 | 선택이 생기는 시점 |
|---|---|---|
| 첫 제방 출전 전 | 제방검과 강화석 2개 | +1 후 아껴 둘지, 처음부터 +0으로 전투할지 고른다 |
| 제방 첫 승리 | 강화석 2개, 수호 방패, 틈새 부적과 검의 두 경로 | 레온 집중 또는 도란 보호 조합을 처음 비교한다 |
| 밀물 회랑 첫 승리 | 강화석 2개 | 한 장비를 +3으로 올리거나 두 장비에 +2씩 분배할 수 있다 |
| 수문 전망대 첫 승리 | 강화석 2개 | 한쪽에 집중한 플레이어도 다른 장비에 보강할 여유가 생긴다 |
| 마지막 나루 첫 승리 | 수문 인장 | 중단 위주의 구성에 쓰고 확장 재도전에서 시험한다 |

보스 전까지 총 8개를 받을 수 있다. +3 한 점에 6개, +2 두 점에 6개, +3 한 점과 +1 한 점에 7개가 든다. 재료는 배정 선택에 쓰이고, 패배한 전투의 재시도와 주요 이야기 진행에는 비용이 없다. 우선 신규 플레이어가 +0 장비로도 모든 필수 전투에서 의도된 대응으로 이길 수 있는지 검증한다.

소모품은 장비 선택이 정착한 뒤에 넣는다. 첫 후보는 출전 전에 고르는 **응급 붕대**와 **장막 기름**이다. 붕대는 조작 중인 동료를 최대 HP의 18%만큼 회복하고, 기름은 같은 동료에게 보호막 20을 부여한다. 둘 중 하나만 전투마다 한 번 쓸 수 있는 보급품으로 준비하며 재시도 때 다시 채운다. 최대 체력에서 붕대를 쓰거나 현재 보호막이 20 이상인 상태에서 기름을 쓰면 소모하지 않는다. 이 조작에 걸리는 시간과 추가 HUD 점유를 실측한다. 기존 기술과 역할이 겹치거나 조준을 방해하면 지급 방식과 버튼 배치를 재검토한다.

## Codex에 붙여넣는 순차 제작 프롬프트

### 1. 데이터와 저장 계약

> [확장팩 제작 프롬프트](CONTENT_EXPANSION_PROMPT.md), [아트 바이블](ART_BIBLE.md), [검수 기록](QA_REPORT.md)과 현재 Godot 코드를 확인하라. `data/party.json`, `scripts/unit.gd`, `scripts/arena.gd`, `scripts/checkpoint.gd`, `scripts/game.gd`에서 능력치·기술·기존 저장과 보상 진입점을 확인하라. 첫 구현은 표의 장비 6종, 레온과 도란, 강화석 한 종류, 제방검 업그레이드 두 갈래로 제한하라. 고정 장비 ID와 효과 ID로 카탈로그를 정의하고 등급, 강화 수치, 업그레이드 갈래를 독립적으로 표현하라.
>
> 저장 항목은 획득 장비 ID, 장착한 장비 ID, 각 장비의 강화 단계와 업그레이드 경로, 남은 강화석, 이미 지급한 최초 보상 ID다. 화면에 표시하는 이름이나 최종 능력치를 저장 값으로 쓰지 마라. 구버전이나 일부 값이 빠진 저장에서 확장에 도달할 때 고정 초기값을 한 번만 부여하고, 미등록 아이템·중복 장비·범위 밖 값은 안전한 기본값으로 복원하라. 구버전 본편을 이어하면 기존 진행 및 편성이 열려야 한다.
>
> 기존 체크포인트의 임시 파일·원자적 교체와 이어하기 복구 동작을 사용하라. 첫 승리 보상과 다음 장면을 같은 저장 쓰기에서 확정하라. 강화는 비용 차감·단계 증가가 같이 성공해야 하며, 실패한 경우 화면과 보유 재료를 원복하고 재시도할 수 있게 하라. 같은 보상 화면으로 재진입하거나 완료 버튼을 연속해서 눌러도 중복 차감과 지급이 없어야 한다. 장·전투 다시 하기에서 본편 보상과 강화 상태를 쓰지 마라.

### 2. 첫 아이콘과 모바일 장비 화면

> ImageGen으로 제방검, 수호 방패, 틈새 부적의 고품질 원본을 각각 제작하라. 다음 에셋 프롬프트를 사용하고 결과를 먼저 장비 비교 화면에 올려라. `art_source/`에 원본과 제작 이력을 보관하고, 적용용 투명 PNG는 같은 캔버스와 중심점으로 추출하라. 프로젝트의 메이플스토리 Bold·Light, 짙은 보라·금·크림 테마를 사용하라. 등급별 테두리와 글자는 Godot에서 그린다. 아이콘 생성 이미지 안에는 텍스트와 테두리를 넣지 마라.
>
> **보상 → 비교 → 장착**을 같은 화면에서 해결하라. 전투 결과의 새 장비 카드를 누르면 비교가 열린다. 슬롯별로 현재 장비와 새 장비, 수치 변화, 발동 행동, 적용 대상을 표시하고 **장착**으로 저장한다. 결과에서 장비 장착 완료까지 두 번 이하의 터치를 목표로 한다. **나중에**를 눌러도 획득은 유지한다. 강화는 우편항 작업대의 기존 동선에서 장비를 비교하는 화면에 이어 붙이며 **강화** 버튼에 비용을 쓴다. 장비를 바꿀 때 도란과 레온의 현재 장착 정보를 한 화면에서 확인할 수 있게 한다.
>
> 선택 상태, 등급, 장착자, 재료 부족을 구분해 문자와 도형으로도 표현하라. 프로젝트의 화면 비율과 안전 영역, 뒤로가기, 키보드 포커스 복귀를 재사용하라. 1280×720, 800×450 게임 영역과 가로 20:9 창에서 이름·발동 문구가 잘리지 않는지 캡처하고, 터치 버튼 높이는 실기에서 약 48dp를 목표로 확인하라. 스크롤, 버튼 연타와 바깥 터치로 의도치 않게 장비가 바뀌지 않는지 검사하라.

### 3. 실제 전투에 연결

> 제방에서 돌진 예고와 타격 영역을 연결하고, 같은 위치에서 회피 직전과 회피 후의 장비 발동을 재현하라. 기존 파티 사전 데이터를 깊은 복사한 전투용 값으로 준비하고 본편과 기존 연습 데이터에는 보정을 공유하지 마라. 공격과 보호막·회복의 적용 경로를 분리해 장비 효과가 지정 기술에만 붙게 하라. 예고 중 안에서 밖으로 이동해 실제 판정 시 안전한 착용자에게 틈새 부적의 4초 기회를 부여하라. 연속 회피는 지속 시간을 갱신하고 횟수를 쌓지 않는다. 공격이 중단되면 해당 회피 발동 후보를 취소하라. 전투당 임시 상태는 저장하지 않고 전투 중에 장비를 갈아 끼울 수 있는 입력은 열지 마라.
>
> 같은 전투를 **+0 지급 장비**, **맞바람과 틈새 부적**, **되받이와 수호 방패**로 실행하라. 구성이 달라지면 한쪽은 반격 피해가, 다른 쪽은 막은 피해나 생존 여유가 늘었다는 것을 사용자가 게임 화면에서 확인할 수 있어야 한다. 공격형 수치를 올려 필수 회피나 중단을 생략할 수 있게 되면 보정을 조절하라. 장비 설명과 실제 피해·보호 수치가 맞는지 확인한 뒤 다음 전투와 보상에 확대하라.

### 4. 회귀 검증과 다음 수정

> 기존 저장 이어하기, 신규 확장 진입, 첫 승리 보상, 장비 장착, 무료 경로 변경, 강화 및 재료 부족, 앱 재실행, 파일 쓰기 오류, 읽을 수 있는 임시 저장 복구를 검사하라. 같은 부적의 이중 장착, 장비가 없을 때의 해제, 기술별 수치와 합산 상한, 패배·강제 종료 뒤 보상 중복, 연습 중 본편 저장 변경을 재현해 확인하라.
>
> 첫 사용자 화면에서 장비가 주는 차이를 설명 없이 찾을 수 있는지 비교하라. 첫 보상으로 장착하는 데 든 시간과 터치, 강화 비용을 잘못 이해한 횟수, 두 구성 중 바꾸고 싶은 상황, 어느 공격에서 장비가 발동했는지 기록하라. 최초 버전의 그림과 검수 결과를 남겨 한 번에 한 문제를 수정하라. 아이콘 실루엣과 비교 흐름, 발동 피드백, 재료와 수치 순으로 반복 검수한 뒤 두 번째 지역으로 진행하라.

## 첫 아이콘 생성 프롬프트

아래 공통 문장에 각 아이콘의 형태를 하나씩 붙인다. 제방 스크린샷은 빛과 색감 참고로, [아트 바이블](ART_BIBLE.md)의 픽셀 밀도와 가독성은 적용 기준으로 쓴다.

> One original production inventory item icon for the Korean fantasy action RPG Forgotten Kingdom's Road. Square canvas, centered single object, clean true transparency, generous 12% padding on all sides. Strongly recognizable silhouette at 40 to 64 pixels, sharp colored contours and hand-placed pixel clusters, warm gold sunlight from upper left and cool muted violet shadows. Clearly communicate material with two or three value groups. Match the warm limestone and coastal teal of the supplied game's dyke screen. Full item inside the canvas. Exclude frame, UI, letters, numbers, glow and ground shadow.

| 아이템 | 덧붙이는 이미지 지시 |
|---|---|
| 제방검 | Short single-edged sea patrol blade laid diagonally upward, cream steel with a blunt bronze wave-shaped guard, blue cloth on a compact grip. The blade and guard must read separately. |
| 수호 방패 | Broad squat shield made from pale limestone-colored enamel over aged oak, sea-bronze outer shape, single raised vertical rib and blue leather on its edge. Front three-quarter view, clearly broader than it is tall. |
| 틈새 부적 | Small sea-glass charm cut into a hooked wind crescent, suspended from a short bronze loop. Deep teal center with a single cream highlight and a recognizable negative-space opening. |

적용 후보는 128×128 투명 PNG로 통일한다. Godot에서 40px와 64px로 표시해 3개 실루엣과 알파 경계를 확인한다. 업그레이드 두 경로는 제방검 아이콘을 공유하고 **맞바람**과 **되받이**의 글자 배지로 구분한다. 이 표현으로 역할이 잘 읽히면 두 갈래에 별도 그림을 만드는 비용을 줄일 수 있다.

## 1차 구현 기록

`scripts/equipment.gd`에 장비 6종, 일반·정련·희귀·유물 등급, 레온과 도란의 무기·부적, 제방검 두 경로, 확정 강화 +3, 고정 보상을 구현했다. 이어하기는 장비 항목이 없는 기존 저장도 계속 읽는다. 최초 보상과 다음 지점은 체크포인트 하나로 저장한다. 강화 쓰기가 성공한 뒤에만 강화석과 단계가 바뀐다. 보상 재실행, 공유 부적 이전, 잘못된 저장 값, 쓰기 차단 후 재시도, 임시 저장 복구를 Windows Godot 검사로 확인했다.

ImageGen에서 제방 실행 화면을 팔레트 참고로 제방검·수호 방패·틈새 부적 원본을 만들었다. 투명 가장자리의 잔여 픽셀을 제거하고 128×128 캔버스 중앙에 맞췄다. Windows 렌더링에서 보라·크림 배경과 실제 40px·64px 슬롯으로 확인했다. 두 크기에서 검·방패·부적의 실루엣과 부적 고리의 투명 구멍이 구분된다. [아이콘 비교 화면](screenshots/coastal-expansion/equipment-icons-800.png)

아이콘을 다시 렌더링하려면 `godot --audio-driver Dummy --path . --resolution 800x450 --script res://tools/preview_coastal_expansion.gd -- --equipment-icons`를 실행한다. 장비 기능은 데이터와 저장 검증 단계다. 실제 보상 화면과 작업대, 전투 수치, Android 터치 검증은 제방 전투 경로에 연결한 이후 진행한다.

## 전리품 비교와 작업대 구현

`scripts/equipment_screen.gd`에서 전리품과 작업대가 장비 비교 화면을 공유한다. 전리품에서 수호 방패를 누르면 착용 가능한 도란과 현재 근위 방패를 표시한다. 두 번째 입력인 **장착**은 기존 체크포인트에 장착 결과를 저장한다. **나중에**를 눌러도 획득한 장비는 보관된다. 공유 부적을 옮길 때는 기존 착용자와 새 착용자를 한 버튼에 표시한다.

작업대에서는 현재 장비와 선택 장비, 강화석 잔량, 다음 강화 비용과 보너스 차이를 표시한다. 첫 승리 이후 제방검의 두 경로를 선택할 수 있다. 저장 실패를 재현해 원래 착용자가 유지되는 것과 같은 버튼으로 재시도할 수 있는 것을 확인했다. [전리품 비교 화면](screenshots/coastal-expansion/equipment-reward-800.png) · [작업대](screenshots/coastal-expansion/equipment-workshop-800.png)

Godot에서 기존 UI, 실제 버튼 입력과 검수용 저장을 사용했다. `godot --path . --resolution 1000x450 --script res://tools/preview_coastal_expansion.gd -- --equipment-workshop`으로 두 화면을 직접 열 수 있다. 뒤로 돌아가면 검수 화면 왼쪽에 **전리품**, **우편항 작업대**가 나온다. `--capture`를 붙이면 수호 방패 선택과 장착의 두 입력을 실행하고 캡처를 남긴다. 본편에서 제방 승리 뒤 전리품을 여는 경로, 장비의 전투 효과, Android 터치 검증은 남아 있다.

## 첫 전투 연결

에필로그에서 우편항과 제방에 진입하고 첫 승리 시 전리품을 연다. 확장 전투에는 장비 효과를 적용한 능력치 사본을 전달한다. 도란의 수호 방패를 장착한 채 제방에 재출전하면 백금 방벽이 38에서 42로 바뀌고, 본편의 기본 값은 38로 유지된다. 레온의 맞바람 제방검과 틈새 부적을 함께 장착해 회피·반격하면 실제 푸른 돌진 피해가 상한에 맞춰 33에서 39가 된다. Windows Godot에서 두 수치와 함께 저장 실패 후 재시도, 보상 중복 방지, 이어하기를 확인했다. [첫 전투 실행 기록](CONTENT_EXPANSION_PROMPT.md#첫-플레이-구간-실행-기록)

## 마지막 보상 적용

마지막 나루의 첫 승리에서 수문 인장을 획득하고, 답장을 전한 후 우편항에서 장착한다. 재도전에서 레온의 푸른 돌진으로 밀물 파동을 세 번 끊었을 때 첫 두 번만 체력이 가장 낮은 에다에게 보호막 8이 적용됐다. 재도전 승리는 같은 유물을 다시 지급하지 않는다. [수문 인장 장착](screenshots/coastal-expansion/live-ferry-relic-800.png)

### 작업대 첫 화면과 단일 전리품

> 작업대를 열면 현재 인물의 장착 무기와 부적, 두 아이템의 효과를 나란히 표시한다. 보유 장비를 누르면 같은 부위의 현재 장비와 비교한다. 전리품이 한 개면 바로 비교를 열되 장착은 플레이어가 확정한다. 여러 전리품은 항목을 직접 고르고, 단일 전리품을 보기만 하고 닫을 때는 장비 저장을 쓰지 않는다. 강화한 제방검의 이름과 등급도 같은 너비의 목록 행 안에 표시한다.

Windows 800×450에서 도란의 수호 방패와 틈새 부적을 나란히 표시하고, 수문 인장 전리품을 선택하는 추가 입력 없이 장착 버튼을 누를 수 있는 화면을 확인했다. [작업대](screenshots/coastal-expansion/workshop-loadout-800-after.png) · [수문 인장 비교](screenshots/coastal-expansion/workshop-reward-800-after.png)

### 제방검 경로 비교

> 같은 작업대 화면에서 두 경로의 발동 조건과 수치를 적용 전에 보여 준다. 강화석이 드는 강화와 무료 경로 변경을 구분하고 현재 경로를 표시한다. 경로 버튼은 한 번 눌러 바꿀 수 있어야 한다. 저장을 마치기 전에는 적용 표시를 옮기지 않는다. 저장 실패 뒤 재시도, 강화 단계와 강화석 잔량 보존, 앱 재실행 후 현재 경로 표시를 확인한다.

### 강화석 잔량 안내

> 강화 버튼에 다음 단계, 비용, 적용 후 잔량을 표시한다. 잔량이 부족하면 비용과 모자라는 개수를 표시하고 버튼을 비활성화한다. 최대 단계에 도달하면 현재 상한을 표시한다. 기존 비용표와 저장을 사용하며, 비활성 버튼을 눌렀을 때 저장이 쓰이지 않는지 확인한다.

### 장비 비교 중 동료 전환

> 장비를 비교하는 중에도 동료 탭을 사용할 수 있게 한다. 전용 무기를 들여다보는 중 다른 동료를 탭하면 그 동료의 장착 현황을 표시한다. 공용 부적은 선택 상태를 유지하고 새로 선택한 동료의 기술을 기준으로 효과를 보여 준다. 비교와 탭 전환은 장착 확인 전까지 저장 파일을 쓰지 않는다.

### 장비 목록의 착용자 표시

> 장비 이름 아래에 등급과 현재 착용자를 표시한다. 공용 부적을 옮기거나 해제하면 저장 성공 후 같은 자리에서 표시를 갱신한다. 저장 실패 시 이전 착용자를 계속 표시한다. 제목이 긴 강화 장비도 목록의 고정된 터치 영역 안에 이름, 등급, 착용자가 모두 들어가는지 확인한다.

### 전투 중 수문 인장 발동 안내

> 수문 인장이 실제로 보호막을 늘린 순간, 기존 전투 안내에 받은 동료, 증가량, 남은 횟수를 표시한다. 마지막 발동은 소진으로 표시한다. 이미 충분한 보호막이 있거나 발동을 모두 소진한 상태에서 공격을 끊으면 기존 중단 안내를 표시한다. 이전 보호막이 있는 경우에는 늘어난 양을 표시하고 보호막 수치와 남은 횟수가 일치하는지 확인한다.

> 전투 중에는 착용자의 카드에 인장 아이콘과 남은 횟수를 표시한다. 다른 동료를 조작하거나 안내 문구가 사라져도 확인할 수 있어야 한다. 착용자가 이탈하면 표시를 숨기고, 새 전투에 들어가면 최대 횟수로 시작하는지 확인한다.

### 제방의 장비 반격 안내

> 틈새 부적을 착용한 동료가 달음꾼의 돌진을 피하면 4초 안에 쓸 기술 이름을 알린다. 반격할 때는 발동한 장비와 방어 계산 전 위력 증가량을 표시한다. 두 효과가 겹치면 기존 상한을 적용한 값을 표시하고, 틈새 부적을 소모한 다음 공격에는 사용한 효과만 표시하는지 확인한다.

### 방어 장비의 전투 안내

> 되받이 제방검 또는 수호 방패로 보호막이 더 높아졌을 때 전투 안내에 장비 이름과 실제 추가량을 표시한다. 여러 동료가 효과를 받으면 효과를 받은 인원과 대상 중 최대 추가량을 표시한다. 기존 보호막이 더 높은 동료는 집계에서 제외한다. 저장 형식과 기술의 최종 보호막 수치를 유지한다.

### 틈새 부적의 반격 시간

> 틈새 부적 착용자의 돌진 기술을 즉시 사용할 수 있는 동안 버튼에서 남은 실시간과 줄어드는 막대를 표시한다. 전투 속도가 바뀌면 시간을 다시 계산한다. 조준과 재사용 대기 안내를 우선하며 다른 동료에게 전환하거나 반격을 소모하면 해당 표시를 숨긴다.

### 출전 전 장착 현황

> 우편항 출전 화면에서 레온과 도란의 무기와 부적을 확인할 수 있게 한다. 작업대와 같은 장비 이름을 쓰고 강화 단계와 제방검 경로를 함께 표시한다. 저장이 성공했을 때만 장착 현황을 갱신한다. 장착 정보를 보기 위해 작업대를 열었다 닫는 조작을 줄이되 출전과 주민 안내의 버튼 위치는 유지한다.

### 해안 전투 재도전 결과

> 이미 클리어한 해안 전투에서 이기면 이번 전투의 승리 시점과 생존 인원을 보여 준다. 같은 전투 재출전, 우편항 복귀, 작업대 열기를 결과 화면에서 바로 고를 수 있게 한다. 첫 승리 보상과 이야기 흐름은 기존대로 처리한다. 재도전에 실패하거나 저장이 막혔을 때 기존 저장을 보존한다.

> 장비를 바꾼 뒤 효과를 확인할 수 있도록 같은 전투의 직전 재도전 승리 시간, 이번 기록과의 시간 차이, 직전 생존 인원을 결과 화면에 함께 표시한다. 기록은 전투별로 저장하고 앱을 다시 실행해도 불러온다. 첫 기록에는 현재 결과만 표시하고, 승리 후 진행 상황이 저장된 시점에만 비교 기록을 갱신한다.

> 재도전 결과에서 연 작업대에서는 장비를 교체하거나 강화한 뒤 **같은 전투 다시**를 눌러 바로 출전할 수 있게 한다. 출전 저장에 실패하면 이전 저장을 보존하고, 오류 안내를 닫으면 작업대의 재출전 버튼으로 초점을 돌려준다. 우편항에서 직접 연 작업대에는 기존 메뉴를 표시한다.

> 해안 전투에서 패배하면 결과 화면의 **작업대**로 장비 교체와 강화를 바로 열 수 있게 한다. 우편항 저장을 마친 뒤 작업대를 표시하고, 여기서 **같은 전투 다시**를 누르면 바뀐 장비로 출전한다. 우편항 저장이 실패하면 기존 전투 체크포인트를 보존하고, 안내를 닫으면 패배 화면의 작업대 버튼으로 초점을 돌려준다.

> 작업대와 전리품 장비 비교에서 무기 교체에 따른 일반 공격 또는 보호막의 증감을 표시한다. 기존 부적이나 검의 강화 경로 효과가 빠지면 현재 장비 카드에 해제를 표시하고 그 효과 설명도 함께 보여 준다. 장비를 둘러보는 동안에는 장착 상태를 저장하지 않는다. 표시 수치는 전투에 적용되는 장비 계산을 사용한다.

> 작업대에서 강화 가능한 무기를 고르면 다음 강화의 정확한 일반 공격 또는 백금 방벽 보호막 수치와 남은 단계의 강화석 비용, +3까지의 합계를 두 줄로 보여 준다. 이미 완료한 단계는 합계에서 빼고, 재료가 부족한 경우에도 필요한 비용을 확인할 수 있게 한다. 강화 버튼에는 한 번 누를 때 실제로 드는 비용과 남은 재료를 표시한다.

### 출전 전 첫 승리 보상 안내

> 우편항 하단의 출전 안내에서 다음 해안 전투의 첫 승리 보상을 바로 보여 준다. 장비 이름과 강화석 수량은 실제 지급 데이터에서 읽는다. 작업대와 출전 버튼은 한 번의 터치로 열고, 해안 전투 네 곳의 첫 승리 보상을 모두 받은 뒤에는 주민 이야기 안내를 표시한다.

> 제방 첫 승리의 전리품 화면에는 **밀물 회랑으로**를 표시한다. 밀물 회랑·수문 전망대의 첫 승리 결과와 거기서 연 작업대에는 다음 목적지 이름을 표시한다. 출전 저장에 실패하면 보상과 장착 상태를 보존하고 결과 화면 또는 작업대의 출전 버튼으로 돌아간다. 마지막 나루 첫 승리는 답장 전달 이야기로 이어진다.

> 제방 첫 승리의 전리품에서 **작업대로**를 눌러 우편항 메뉴를 거치지 않고 방금 받은 강화석을 쓸 수 있게 한다. 작업대에서 **전리품으로**와 **밀물 회랑으로**를 모두 제공한다. 두 화면을 오가는 동안 저장을 쓰지 않고, 장착과 강화 결과는 각각의 확정 입력으로만 저장한다.

> 전리품에서 비교 중인 장비와 동료를 작업대에 그대로 열어 재선택을 줄인다. 공용 부적에 선택한 착용 후보도 유지한다. 작업대에서 다른 장비를 보거나 강화한 뒤 전리품으로 돌아오면 처음 보던 비교를 복원하고, 비교 수치와 장착 정보는 최신 저장 상태에서 다시 읽는다.

> 무기 비교 카드에는 현재 장비와 선택 장비를 사용했을 때의 일반 공격 위력 또는 백금 방벽 보호막 총량을 표시한다. 교체 증감과 특수 효과도 확인할 수 있게 한다. 강화 비용 위에는 다음 강화가 바꿀 총량을 표시한다. 기본 수치와 보정은 전투 데이터 및 장비 계산에서 읽고, 일반 공격 위력에는 상대 방어를 적용하지 않는다.

> 제방검의 맞바람과 되받이를 고르는 버튼에 조건과 실제 기술 수치를 표시한다. 레온이 틈새 부적을 착용했다면 제방의 빈틈과 회피 반격이 겹친 경우의 위력도 보여 준다. 상한은 미리 보기와 전투가 같은 계산을 사용한다. 경로를 무료로 바꾸는 동작과 강화 단계는 유지한다.

> 틈새 부적 비교에 레온과 도란의 제방 회피 반격 위력을 함께 표시한다. 공용 부적을 이전할 때 기존 착용자의 어느 효과가 해제되는지와 슬롯이 비는 것을 표시한다. 현재 장비 카드에는 새 착용자가 교체로 잃는 부적을 계속 표시한다. 탭 전환과 미리 보기는 저장하지 않는다.

> 작업대에서 착용자가 있는 부적을 비교할 때 두 슬롯이 차 있다면 **두 부적 교환**을 함께 제공한다. 버튼은 현재 부적이 돌아갈 동료와 이름을 표시한다. 교환을 확정하면 두 슬롯을 한 번에 저장하며, 실패하면 두 착용자를 모두 유지한다. 기존의 한 방향 이전은 별도 버튼으로 제공한다.

> 작업대에서 강화 가능한 미장착 무기를 비교하면 **강화 후 장착**으로 다음 한 단계와 장착을 함께 확정할 수 있다. 버튼에 단계와 비용, 대상, 남을 강화석을 표시한다. 강화석 차감과 단계 상승, 착용 변경은 한 체크포인트로 저장한다. 저장 실패 시 셋을 모두 유지하고, 성공하면 같은 버튼을 다시 눌러 추가 강화할 수 없도록 숨긴다. 기존 강화와 장착 버튼도 제공한다.

> 해안 전투 패배 화면에서 작업대를 열면 마지막으로 직접 선택한 레온 또는 도란의 장비를 바로 보여 준다. 전투 중 쓰러져 생존 동료로 자동 교대하더라도 마지막 직접 선택은 유지한다. 착용 중인 강화 가능 무기를 먼저 보여 주고, 기본 무기를 착용했다면 보유한 강화 가능 무기와 비교한다. 아직 무기를 얻지 못했다면 장착 현황을 표시한다. 선택 상태는 저장에 영향을 주지 않고 같은 전투 재출전을 유지한다.

> 해안 전투 패배 화면과 거기서 연 작업대에서 같은 전투에 재출전하면, 마지막으로 직접 선택한 동료를 다시 조작할 수 있게 한다. 작업대에서 다른 동료의 장비를 살펴봐도 재출전 대상은 그대로 유지한다. 출전 저장 재시도에도 같은 동료를 복원하고 캐릭터 선택은 체크포인트에 추가하지 않는다.

> 바람장 우편항의 장착 현황을 동료별 바로가기로 만든다. 레온이나 도란의 장비 버튼을 누르면 작업대에서 해당 동료의 장착 무기와 부적을 함께 표시한다. 동료 탭을 다시 고르는 입력을 줄이고, 돌아갈 때 포커스를 원래 버튼으로 복원한다. 장비를 보는 동안 저장은 쓰지 않는다.

> 같은 해안 전투의 재도전 승리 기록에 장착 무기와 부적을 함께 남긴다. 직전 기록과 달라진 부위만 이전 이름에서 현재 이름으로 보여 주며, 업그레이드 경로와 강화 단계도 이름에 포함한다. 기존 기록에 장비 정보가 없으면 시간과 생존 인원만 비교한다. 시간 차이와 장비 변경을 함께 보여 주되 장비가 시간 차이의 원인이라고 판단하지 않는다.

> 해안 재도전 승리 결과에 이번 전투에서 실제 적용된 장비 특수 효과와 횟수를 표시한다. 여러 아군에게 추가 보호막을 준 한 번의 시전은 한 번으로 센다. 기존 보호막이 충분해 추가 보호막이 생기지 않았거나 인장 사용 횟수가 소진된 경우는 집계하지 않는다. 상시 능력치 보정과 발동 효과를 구분한다.

> 재도전 승리 기록에 효과별 발동 횟수를 함께 남기고 **직전→이번** 순서로 비교한다. 한쪽 전투에서 발동하지 않았으면 0회로 표시한다. 이전 기록에 집계 정보가 없으면 이번 발동 횟수만 보여 주며, 정보가 없는 기록을 0회로 취급하지 않는다.

> 우편항의 **재도전 기록**을 열면 네 해안 전투의 최근 재도전 승리 기록을 한 화면에서 확인한다. 시간, 생존 인원, 사용 장비와 특수 효과 발동 횟수를 기록에 있는 경우에 표시한다. 구버전 기록과 아직 기록이 없는 전투를 구분한다. 열고 닫는 동안 진행이나 설정 파일을 쓰지 않는다.

> 첫 승리를 완료한 전투의 기록 카드에서 **다시 도전**을 제공한다. 최근 재도전 기록이 없어도 첫 승리를 마쳤다면 바로 출전할 수 있다. 출전 저장이 실패하면 기록 화면으로 돌아와 같은 버튼을 사용할 수 있게 한다. 기록 내용이 진행 조건을 바꾸지 않도록 한다.

> 각 기록 카드의 제목에는 해당 전장의 기존 배경을 가로로 잘라 사용한다. 전장 그림과 제목, 버튼이 겹쳐도 읽히도록 그라데이션을 적용한다. 시간과 장비 기록은 단색 영역에 두고 그림이 버튼 터치를 가로채지 않도록 한다.

> 해안 재도전 기록에서 **작업대로**를 제공한다. 작업대의 **기록으로**를 누르면 원래 화면과 버튼 포커스를 복원한다. 장착과 강화는 현재 장비에 적용하고, 지난 승리의 기록은 다음 승리까지 유지한다.

> 재도전 기록 상단에 현재 출전 장비를 표시한다. 장비가 저장된 과거 기록에는 현재와 같은지 또는 다른 부위 수를 표시한다. 작업대에서 장착을 바꾸고 기록으로 돌아오면 현재 장비와 차이 수를 다시 계산한다. 예전 기록에 장비 정보가 없으면 차이 수를 표시하지 않는다.

> 마지막 나루의 점등 바로가기는 현재 예고가 타격할 시각에 이동 중인 동료의 위치를 계산한다. 가까운 길이 맞고 다른 길이 안전하면 다른 표지등을 택한다. 남은 모든 길이 위험하면 바로가기에 **공격을 피한 뒤 점등**을 표시하고 비활성화한다. 밀물 회랑과 직접 지형 터치의 조작을 유지한다.
> 모든 점등 경로가 막히고 조작 중인 동료가 타격 시간 안에 위험 범위에서 나갈 수 있으면, 점등 자리에 **밀물 파동 피하기** 또는 **수문 강타 피하기**를 표시한다. 한 번 누르면 안전 지점으로 이동한다. 이후 점등은 플레이어가 선택한다.

### 해안 출전 보급품

> 우편항에서 응급 붕대 또는 장막 기름 한 종을 선택한다. 설정에 선택을 보관하고 처음에는 붕대를 준비한다. 해안 전투에 들어갈 때 한 회분을 지급한다. 조작 중인 동료에게 붕대는 최대 체력의 18%를 반올림해 회복시키고, 기름은 기존 보호막이 20 미만일 때 보호막을 20으로 올린다. 체력이 가득하거나 보호막이 충분하면 사용을 차감하지 않는다. 사용 성공 후 HUD에 실제 효과와 사용 완료를 표시하되 피격 예고와 조준 버튼에 겹치지 않게 한다. [보급품 선택](screenshots/android-16k/coastal-supply-choice-1.150.png) · [사용 후 전투](screenshots/android-16k/coastal-supply-oil-used-1.150.png)

> 보급품 버튼에 현재 대상과 사용하면 실제로 늘어나는 체력 또는 보호막을 표시한다. 회복량은 부족한 체력을 넘지 않고, 기름은 현재 보호막에서 20까지의 차이만 표시한다. 효과가 없을 때는 **체력 가득** 또는 **보호막 충분**을 표시하고 1회분을 보존한다.

> 응급 붕대가 남아 있고 조작 중인 동료의 체력이 가득하면, 생존 동료 중 체력이 절반 이하이며 체력 비율이 가장 낮은 동료의 이름과 예상 회복량을 표시한다. 플레이어가 동료를 직접 고르고 사용한다. 이탈한 동료는 교대 안내에 포함하지 않는다.

> 제방에서 조작 중인 동료가 어깨 돌진의 경로 안에 있으면 **돌진 피하기**를 표시한다. 누르면 실제 이동으로 가까운 경로 밖까지 피하고, 돌진이 지나가면 이전에 지정한 적에게 공격을 재개한다. 피격이나 새 명령은 공격 재개를 취소한다. 조준 중에는 회피 버튼을 숨긴다.

> 제방 달음꾼의 빈틈이 열리면 전투 경고 영역에 남은 시간과 줄어드는 막대를 표시한다. 75% 속도에서는 현재 속도에 맞춘 실제 남은 초를 보여 주고, 빈틈이 닫히면 패널을 즉시 숨긴다.

> 수문 전망대에서 안쪽 수압사수의 방호가 조작 중인 동료에게 적용되면 **방패 뒤로**를 표시한다. 방패병 뒤의 두 후보 중 현재 공격 예고가 없는 가까운 지점에 이동 명령을 내린다. 이동 표식은 기존 전투 UI를 쓰고, 도착 후 안쪽 사수를 공격할지는 플레이어가 결정한다.

> 후방 후보를 고를 때 목적지와 현재 예고된 공격의 타격 시점에 지나갈 위치를 함께 검사한다. 가까운 경로가 위험하면 반대 후보를 시도하고, 두 후보가 막히면 회피하거나 바깥 사수를 노리라는 안내를 표시한다. 이동을 시작한 뒤 새로 생긴 공격 예고에는 플레이어가 대응한다.

> 수압탄이 조작 중인 동료를 위협하면 후방 이동 버튼 자리에 **수압탄 피하기**를 표시한다. 타격 전 도달할 수 있고 다른 예고에도 노출되지 않는 회피 위치가 있을 때만 표시한다. 이미 안전한 지점으로 이동 중이면 추가 입력을 요구하지 않는다. 두 수압탄이 겹치는 경우와 피할 시간이 부족한 경우를 각각 검수한다.

> 피해 판정 순간의 조작 캐릭터 위치를 예측한다. 현재 공격 범위 밖이어도 예정된 이동이 수압탄과 같은 시각에 겹치면 **수압탄 피하기**를 먼저 표시한다. 지금 위치가 안전하면 한 번의 터치로 그 자리에서 멈춘다. 같은 이동 경로를 두고 수압탄이 일찍 떨어질 때와 이동 중 떨어질 때를 비교한다.

> 현재 범위 밖에서 이동 경로가 위험하면 기존 상단 경고창에 **경로 위험**, 충돌까지 남은 시간, 사수 이름을 표시한다. 상단의 **적 지정**은 경고에 표시된 사수에게 연결한다. 누르는 중 예고가 끝나거나 대상이 바뀌면 지정을 취소하고, 회피하여 경로가 안전해지면 경고를 숨긴다.

### 보급품 아이콘 제작

내장 ImageGen으로 원본을 제작했다. 실제 버튼에 적용할 아이콘은 128×128 투명 PNG로 정리했다. 검수 그림은 `godot --path . --resolution 800x450 --script res://tools/preview_coastal_expansion.gd -- --supply-icons`로 다시 렌더링할 수 있다. [40px·64px 비교 화면](screenshots/coastal-expansion/supply-icons-800.png)

**응급 붕대**

> Use case: stylized-concept. One original production pixel-art inventory icon for a warm golden coastal fantasy RPG, a compact emergency bandage. One ivory linen roll angled in clear three-quarter view, with a short folded tail secured by one dark red cloth tie. Large clustered ivory, cream and gray-blue planes with warm light from upper left, dark plum contour, and an unmistakable compact silhouette at a 30px UI slot. Centered with generous margin. True transparent background, single object, crisp sprite clusters, no letters, cross symbols, label, panel, particles, drop shadow, or border.

**장막 기름**

> Use case: stylized-concept. One original production pixel-art inventory icon for a warm golden coastal fantasy RPG, a vial of warding oil. One squat wide teal glass bottle with luminous amber oil visible through the lower half, large cork, and simple bronze neck band. Low rounded shoulder and thicker glass base, three-quarter view, upper-left golden light, cool shadows and dark plum contour. Strong simple silhouette and two color groups that remain distinct at a 30px UI slot. Centered with generous margin. True transparent background, single object, crisp sprite clusters, no letters, emblem, panel, particles, drop shadow, or border.

### 제방검 경로 아이콘 제작

기본 제방검을 레퍼런스로 내장 ImageGen에서 각 경로의 투명 아이콘을 만들었다. 원본은 `art_source/coastal_expansion/equipment/`에 저장하고 게임용 128×128 PNG는 `assets/ui/equipment/`에 적용했다. 경로 선택 버튼과 장비 목록에 표시하며, 경로 저장 성공 후 목록 아이콘을 바꾼다.

> 전리품과 작업대의 비교 카드에도 각 장비의 아이콘을 표시한다. 제방검 카드는 목록과 같은 경로 아이콘을 사용한다. 슬롯이 비었거나 아직 선택한 장비가 없으면 아이콘을 숨긴다. 교체 시 해제되는 효과와 수치가 아이콘과 겹치지 않는지 확인한다.

**공통 프롬프트**

> Use case: stylized-concept. Asset type: one production transparent inventory icon for the original Korean pixel-art mobile RPG 잊혀진 왕국의 길. The supplied original sword is the base weapon and art-direction reference. Preserve its diagonal orientation (hilt lower left, blade tip upper right), three-quarter blade view and compact inventory readability. Actual transparent RGBA background. One isolated complete sword, clean dark plum outline, hand-placed pixel clusters and restrained upper-left highlights. Strong colored mass readable at 42 pixels, generous transparent margin, centered square; no text, UI, shadows outside the silhouette, background, particles, additional objects or blades.

**맞바람 제방검**

> Upgrade illustration for 맞바람 제방검, an agile coastal dueling saber. Design a long, narrow swept blade with a bright sea-glass teal spine and ivory steel cutting edge, a distinctive swept-back wave-shaped bronze quillon and blue-black leather grip. Integrate the teal into the steel silhouette. Warm gold balance from the existing asset. Lean elegant silhouette.

**되받이 제방검**

> Upgrade illustration for 되받이 제방검, a stout counterguard sword. Design a visibly broader, straight tapered deep-amethyst steel blade with broad silver edges, a broad distinctive angular gold crossguard and a small inset ember-red enamel rivet. Full leather grip, rose-bronze accents. Physical materials, dark violet and gold blocks, very different chunky silhouette from a narrow saber.

### 기본 장비 아이콘 제작

내장 ImageGen의 투명 배경 생성으로 원본 두 장을 제작했다. 기존 장비와 같은 128×128 투명 PNG로 정리했다. 검수용 아이콘을 다시 렌더링하려면 `godot --path . --resolution 800x450 --script res://tools/preview_coastal_expansion.gd -- --starter-equipment-icons`를 실행한다. [40px·64px 비교 화면](screenshots/coastal-expansion/starter-equipment-icons-800.png)

**배달 검**

> Use case: stylized-concept. Produce one original transparent pixel-art inventory icon for the Korean fantasy RPG 잊혀진 왕국의 길. Subject: 배달 검, ordinary young courier's arming sword, short straight double-edged steel, uniform tapered silver-blue blade, worn brown leather grip and small muted brass crossguard, no jewels or magic. Diagonal from bottom left hilt to upper right tip at a 45-degree angle, slight three-quarter bevel view, centered and fills 80% of the square, silhouette substantial enough at 42x42. Fine hand-placed pixel-cluster shading and restrained dark plum outline like a polished classic isometric sprite RPG inventory. Upper-left warm highlights and cool charcoal shadows; modest utility gear distinct from a gold-trimmed curved premium saber. Render with large crisp organized pixel clusters, one isolated intact object, actual transparent background, no shadows outside, sparkles, frames, tiles, letters, text, floor, or other objects.

**근위 방패**

> Use case: stylized-concept. Produce one original transparent pixel-art inventory icon for the Korean fantasy RPG 잊혀진 왕국의 길. Subject: 근위 방패, ordinary royal guard's blue-painted wooden kite shield, broad clipped top corners converging to a prominent pointed base, dark walnut edge, muted steel rim with a few large rivets, aged blue painted face carrying one small simple brass diamond boss. Slight three-quarter view where a narrow right edge of wood is visible, centered and fills 80% of square, silhouette substantial enough at 42x42. Fine hand-placed pixel-cluster shading and restrained dark plum outline like a polished classic isometric sprite RPG inventory, upper-left warm highlights and cool shadows. Distinct from an ornate cream-and-gold heater shield with turquoise filigree. Render with large crisp organized pixel clusters, one isolated intact object, actual transparent background, no shadows outside, sparkles, frames, tiles, letters, text, floor, or other objects.
