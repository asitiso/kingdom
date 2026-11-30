# 잊혀진 왕국의 길 · 대규모 업데이트 제작 프롬프트

## 제안 범위

**가제 ‘바람이 닿는 주소’**를 3막 8장과 에필로그 이후에 열리는 후일담 확장으로 제안한다. 레온이 배달하러 간 건너편 마을에는 지도에 주소가 적혀 있지만, 물때마다 건널 수 있는 길이 달라져 답장이 돌아오지 않는다. 마을 양쪽의 주민에게 이름을 확인하고 표지등을 연결하며 마지막 답장을 전한다. 본편에서 봉인한 공허의 문과 아렌의 결말은 세계관의 전제로 삼는다.

| 순서 | 플레이 구간 | 플레이어가 하는 일 | 제작 부담 |
|---|---|---|---|
| 1. 답장이 돌아오는 항구 | 바람장 우편항, 바람막이 제방 | 배달 도중 끊긴 길을 건너고 돌진하는 적을 피한 뒤 남은 적을 처리한다 | 전장 1장과 일반 적 1종을 먼저 완성해 전체 제작 기준을 잡는다 |
| 2. 물때가 바꾸는 주소 | 밀물 회랑, 수문 전망대 | 두 표지등 중 하나를 먼저 확보하고, 공격을 중단할지 안전 지대로 이동할지 고른다 | 시각 상태가 다른 지형과 원거리 적이 필요하다. 기존 경고·중단·상호작용을 재사용한다 |
| 3. 두 마을의 답장 | 건너편 우편소, 마지막 나루 | 표지등을 순서대로 점등하며 수문 수호기를 상대하고, 마지막 편지를 직접 전달한다 | 보스 모션과 연출 비용이 가장 크다. 시네마틱은 입구·결말에 집중한다 |

전체 목표는 **탐험 거점 2곳, 전투 4개, 일반 적 3종, 보스 1종, 주요 삽화 2장**이다. 전투는 제방, 밀물 회랑, 수문 전망대, 마지막 나루에 배치한다. 3개 구간은 이 초안의 범위이며 플레이 시간은 실측 후 정한다. 선택형 배달 의뢰 2개는 본편 경로가 안정된 뒤, 거점과 연출을 재사용해 별도 전투나 메뉴 없이 만들 수 있을 때 추가한다.

| 설계 | 플레이어가 느끼는 차이 | 구현·유지 부담 |
|---|---|---|
| 클리어 후 이어지는 배달 | 기존 엔딩을 마친 저장에서 다음 목적지를 곧바로 찾는다 | 기존 이어하기·장 선택 패턴을 활용하고 저장 호환성을 검사한다 |
| 표지등과 수문 | 어디로 이동하고 어느 공격을 끊을지 화면을 보고 결정한다 | 기존 이동·중단·안전 지대에 장면별 상태만 더한다. 피해량이나 반복 횟수로 분량을 채우지 않는다 |
| 적 4종의 서로 다른 역할 | 돌진, 원거리 압박, 보호, 보스의 순서가 달라 우선 대상을 바꾼다 | 역할마다 독립 모션 세트가 필요하다. 보스 이외에는 첫 시그니처 공격 하나씩부터 완성한다 |
| 장비와 아이템 조합 | 첫 보상에서 회피 후 반격과 보호막 중심 조합을 비교하고, 한정 재료의 강화 대상을 고른다 | 첫 범위는 레온·도란, 무기·부적 2슬롯, 강화석 1종. 기존 보상과 거점 화면에 연결한다. [장비 제작 프롬프트](EQUIPMENT_PROGRESSION_PROMPT.md) |

## Codex에 붙여넣는 마스터 프롬프트

> 현재 Godot 프로젝트 ‘잊혀진 왕국의 길’에 이 문서의 후일담 확장을 순차 제작하라. v1.119.0의 3막 8장, 에필로그, 기존 이어하기와 Android 조작을 출발점으로 삼아 실제 파일과 실행 결과로 상태를 확인하라. 버전이 올라갔다면 현재 파일의 상태를 우선한다.
>
> 먼저 [아트 바이블](ART_BIBLE.md), [에셋 목록](ASSET_MANIFEST.md), [스토리 바이블](STORY_BIBLE.md), [검수 기록](QA_REPORT.md), [실행 화면 평가](FINAL_REVIEW.md)를 읽고, 현재 빌드에서 마을·숲길·보스 장면을 실행해 비교 화면을 남겨라. 첨부 스토리보드는 세계관과 의상 참고, 첨부 전술 화면은 색·높낮이·도트 비례 참고로 사용하라. 전투는 현재 프로젝트의 실시간 터치 전투를 사용하고 UI는 Godot에서 조립하라.
>
> **첫 제작은 제방 전장 1장, 일반 적 ‘제방 달음꾼’ 1종, 돌진 이펙트 1세트다.** 이미지 생성 도구로 제작해서 기존 파티·HUD와 함께 Godot의 실제 전투 화면에 올려라. 정지 화면과 돌진 전후의 짧은 녹화로 색, 경계, 발 접점, 예고와 피해 시점을 평가하라. 이 장면을 실제 크기로 검수해 통과한 다음에 거점, 추가 전장, 적, 삽화를 제작하라. 첫 합성에서 보이는 문제는 이후 에셋에 복제되기 전에 해당 원본을 고치고 다시 실행하라.
>
> 첫 제방에서는 적이 멈춰 몸을 낮추고 돌진 방향을 잠근 뒤 붉은 직선 예고를 띄운다. 플레이어가 빈 지면을 한 번 눌러 피할 수 있어야 한다. 돌진이 끝나면 적이 제동하며 생긴 틈을 공격한다. 후속 전투의 원거리 적은 멀리서 표지등 근처를 압박하고, 방패 적은 뒤의 적을 보호한다. 마지막 수문 수호기는 표지등 점등과 패턴 대응을 연계한다. 예고와 대처를 배우기 전에 패턴을 겹치지 마라. 체력과 피해량은 무입력·일반 대응·숙련 대응을 비교한 뒤 조절하라.
>
> 탐험에서는 주민 이름표와 하단 목적지 버튼, 전투에서는 적 탭·자동 접근·파티 전환·스킬 탭/드래그·위험 예고를 기존과 같은 방식으로 사용하라. 주요 목표는 현재 HUD에서 하나씩 강조하고, 바닥 이동과 목표 터치가 겹치는 위치를 실행해서 확인하라. 각 구간에서 지금 필요한 행동을 실제 터치 횟수와 이동 거리로 비교하라.
>
> 제방 전투에서 실제 돌진·회피를 검증한 뒤 [장비와 아이템 제작 프롬프트](EQUIPMENT_PROGRESSION_PROMPT.md)를 따라 첫 보상과 우편항 작업대를 연결하라. 첫 장비 비교에서 공격형과 수호형이 각각 이점을 보여야 한다. 보상 화면에서 장착하고 작업대에서 보유 장비를 관리할 수 있게 하라. 필수 전투는 강화하지 않고도 의도된 회피·중단으로 해결할 수 있게 조정하라.
>
> 구버전의 본편 진행 중 저장과 클리어 저장을 각각 읽어라. 엔딩 완료 뒤에도 **에필로그 다시 보기**, **장 다시 하기**, **전투 다시 하기**가 기존대로 동작하게 하라. 확장 진입 시 즉시 시작 위치를 복원할 수 있게 하고, 첫 진입·전투 승리·종료·재실행·이어하기를 차례로 검사하라. 기존에 사용 중인 체크포인트 필드와 완료 해금 조건부터 확인해 기존 저장을 안전하게 읽는 방식을 선택하라.
>
> 각 구간은 **이미지 제작 → 인게임 합성 → 조작과 전투 → 저장·회귀 검증 → 다음 구간** 순으로 진행하라. P0·P1과 해당 장면의 시각 미달을 우선 수정한 뒤 같은 입력과 화면 크기로 전후를 비교하라. 도구 실패나 에셋 누락으로 통과하지 못한 경우에는 원인, 남은 원본 사양, 재현 화면을 남겨라. 화면을 직접 본 항목, 코드만 검사한 항목, 실기 확인이 남은 항목을 검사 기록에 명기하라.

## 첫 이미지부터 쓰는 공통 사양

| 요소 | 제작 기준 | 실행 화면 통과 기준 |
|---|---|---|
| 배경 | 16:9, 고정 쿼터뷰. 원본은 생성 도구가 지원하는 높은 해상도에서 만들고 게임 적용본은 1280×720. 화면 왼쪽 위의 따뜻한 햇빛과 청보라 그늘, 크림빛 석회암을 유지한다 | HUD 합성 상태에서 이동 가능한 둑길과 물·벽의 경계가 보인다. 중앙에서 아군 윤곽과 붉은 예고가 바닥 무늬에 묻히지 않는다 |
| 도트 캐릭터 | 진짜 픽셀 클러스터가 읽히는 2.5~3등신. 투명 PNG와 별도 엔진 그림자. 현재 영웅 원본 152px와 화면 높이 약 99~112px를 비교 기준으로 사용한다. 달음꾼의 초기 목표는 적용 화면에서 100~115px | 800×450 게임 영역에서도 체형과 머리 장식, 장비로 적 역할을 구분할 수 있다. 발 위치가 움직임과 일치하고 프레임 전환에서 크기가 튀지 않는다 |
| 모션 | 앞·뒤 쿼터뷰 방향별 대기 4장, 보행 6장, 공격 5~7장, 피격 2~3장을 목표로 한다. 시트에 동일한 캔버스·발 기준점을 쓰고 각 자세는 개별 원화로 제작한다 | 한 프레임씩 넘겨 준비·접촉·복귀가 구분된다. 실제 피해와 접촉 자세가 같은 시점에 발생하며 돌진 직후 발 미끄러짐이 보이지 않는다 |
| 초상과 삽화 | 기존의 회화풍 얼굴 크롭과 의상 자료를 함께 사용한다. 초상 원본은 정방형, 적용본은 512px 기준. 삽화는 16:9에 대화 상자가 들어갈 여백을 둔다 | 레온의 파란 망토·갈색 머리 등 고유 표지가 도트와 일치한다. 대화창이 눈, 편지와 전달하는 손을 가리지 않는다 |
| 이펙트와 HUD | 짙은 보라·금·크림 테마와 메이플스토리 Bold/Light. 공격 예고는 엔진이 피해 범위와 같은 좌표로 그린다. 이미지로 만드는 바람 잔상과 먼지는 투명 PNG로 분리한다 | 붉은 예고, 파란 조준, 금색 안전 지대가 테두리의 모양으로도 구분된다. 잔상이 발·이름표·위험 범위를 가리지 않는다 |

원본·선정본·편집본·런타임 파일의 연결을 [에셋 목록](ASSET_MANIFEST.md)에 남긴다. 생성 도구에 제공한 참고 이미지, 생성 프롬프트, 사용 이력과 필요한 권리 증빙을 기록한다. 기존의 `art_source/`와 `assets/backdrops/`, `assets/sprites/`, `assets/effects/`, `assets/portraits/` 구조를 따른다. RGB 테두리 번짐과 알파 구멍을 실제 엔진의 확대·축소에서 확인한다.

## 이미지 생성기에 붙여넣는 순서

### 1. 바람막이 제방 · 전투 배경

> Original production background for a Korean fantasy tactical action RPG, 16:9 landscape, locked elevated three-quarter camera matching the supplied Godot forest screenshot. A broad cream limestone sea dyke, built by a small coastal kingdom, forms one continuous combat surface at the center and lower middle. Weathered teal sea and foam beyond the upper and right edges, a small wind vane and carved floodgate in the upper distance, pale clouds and distant red roof silhouettes. Warm diffused amber light from upper left, cool indigo-violet shadows, restrained texture in the play area, rich clustered painterly pixel detail on the shore and distant masonry. Keep the bottom HUD strip visually quiet. The navigable ground must read as a single level, with water and vertical edges obvious. Export the environment only. No characters, effects, symbols, text, grids, interface, or combat markers. Use references for camera, scale and light only.

전장 초안에 현재 파티와 보스 체력표가 표시되는 상황을 합성한다. 복잡한 돌 문양은 바깥으로 옮기고, 물과 길의 경계가 터치했을 때 기대하는 위치와 일치하도록 배경을 한 번 더 검수한다.

### 2. 제방 달음꾼 · 대표 자세

> Transparent sprite for an original coastal fantasy foe called the Dyke Runner. Make it a stocky, bipedal marsh creature with a hunched ochre hood shaped like a blunt wedge, short sturdy legs and a rectangular sea-green shoulder guard. Give it a compact forward-leaning silhouette for a charge, a clearly visible face and two fully visible feet. Three-quarter front view, 2.5–3-head-tall proportions, deliberately placed pixel clusters, colored dark contours, warm upper-left highlight and cool violet shadow. Keep the standing feet readable at gameplay scale on pale stone. One centered full-body idle pose on a clean transparent canvas. No ground shadow, floating effects, lettering, frame or scenery. Match the supplied game sprites for camera angle and pixel density.

같은 전장에 영웅과 나란히 세워 크기를 결정한다. 모자나 갑옷이 아군 장비와 혼동되면 대표 자세부터 고쳐 기준 이미지로 삼는다.

### 3. 제방 달음꾼 · 돌진 모션

> Use the accepted Dyke Runner idle sprite as the character reference. Produce one transparent sheet for a single facing direction, six evenly spaced full-body frames on one baseline. Left to right show neutral, weight dropping, heel lifting into the launch, committed low shoulder impact, foot visibly braking, and recovered stance. Keep the hood outline, face, armor placement, camera pitch, pixel scale and body mass consistent. Feet and costume must stay entirely inside each cell. Separate the cells with clear transparent spacing. No motion blur, letters, floor, shadow or effects. The impact pose must read on its own as a still frame.

앞 방향을 추출하고 Godot에서 재생해 자세를 확정한 뒤 뒤 방향을 별도 생성한다. 나머지 대기·보행·피격도 확정된 디자인을 참조해 모션별로 제작한다. 타격 프레임의 번호와 피해 발생 시점을 에셋 목록에 기록한다.

### 4. 제방 돌진 · 접촉 이펙트

> Production VFX for the accepted Dyke Runner, transparent background, four separate frames on an evenly spaced sheet. Small warm limestone dust and two or three distinct stone grit clusters pushed away from one low ground contact, then quickly separating and fading. Pixel clusters match the game sprites, with muted pale gold lit edges and cooler shadow fragments. Readable on both pale limestone and a dark ground shadow. Leave the center low and sparse so the contact foot is visible. No opaque background, smoke sheet, rings, UI, words, red danger shapes or wide beam.

접촉 직전에 붉은 직선 예고가 선명한지 확인하고, 접촉 이후의 먼지는 HUD와 동료 실루엣을 가리지 않게 수명을 조정한다.

### 5. 후속 구간 · 주요 이미지

첫 제방 장면이 통과하면 아래 항목을 **이미지 한 종류씩** 생성한다. 각 요청에 공통 사양과 앞서 검수된 그림을 첨부한다.

| 생성 대상 | 이미지 프롬프트 핵심 |
|---|---|
| 바람장 우편항·건너편 우편소 | 같은 해안 건축의 두 마을. 우편항은 붉은 기와와 바람개비, 우편소는 라벤더 안개와 낮은 창의 등불. 지붕 대신 주민이 설 길과 열린 출입구가 먼저 읽히도록 구성 |
| 밀물 회랑·수문 전망대·마지막 나루 | 회랑은 담과 물 사이의 열린 석로, 전망대는 두 표지등이 떨어져 있는 넓은 정면, 마지막 나루는 좌우 주민의 불빛이 보이는 수문 앞. 전장마다 중앙 지면 대비를 낮추고 경계의 깊이를 일정하게 유지 |
| 원거리 적·방패 적·수문 수호기 | 원거리는 긴 황동 관과 높은 실루엣, 방패 적은 나무와 황동의 넓은 문짝 방패, 수문 수호기는 청동 수문틀과 서로 다른 높이의 기계 팔. 각 적을 별도 투명 원본으로 생성하며 보스의 화면 목표 높이는 암석 거인 약 185px부터 비교 |
| 도입 삽화·마지막 배달 삽화 | 도입은 레온이 오래된 편지와 물에 잠긴 길을 번갈아 보는 순간, 결말은 두 주민이 각자 쓴 답장을 작은 나루에서 건네는 순간. 두 그림에 같은 제비 인장과 따뜻한 옆광을 사용하고 아래쪽에 대화 영역 확보 |

## 통과 조건과 기록

1. **첫 장면 시각 검사**. 실제 Godot 정지 화면에서 배경 20점, 도트와 배경의 통일성 25점, 인물·적 식별성 15점, 모션과 타격 20점, 이펙트·HUD 가독성 20점으로 평가한다. 내부 목표는 85/100 이상이며 어느 항목도 배점의 80% 미만이면 다음 장면 제작에 들어가기 전에 해당 항목을 수정한다. 채점마다 화면과 실제 문제를 붙인다.
2. **첫 장면 조작 검사**. 1280×720과 800×450 게임 영역에서 이동, 적 지정, 동료 전환, 기술 입력, 돌진 회피, 돌진 후 반격을 재현한다. 가로 20:9 화면에서도 레터박스와 HUD 경계, 바닥 이동·오브젝트 선택 경합을 확인한다. 실기에서 확인한 안전 영역과 가상 기기에서 확인한 항목을 구분한다.
3. **확장 전후 회귀**. 구버전의 본편 진행 저장, 에필로그 완료 저장, 손상된 정식 저장과 유효한 임시 저장을 각각 준비한다. 본편 이어하기, 확장 해금, 전투 승리 뒤 다음 위치 저장, 앱 종료 후 이어하기, 연습 모드가 본편 저장에 미치는 영향을 검증한다.
4. **실행 비용 기록**. 현재 빌드와 확장 빌드를 같은 장비, 해상도, 측정 구간으로 실행해 로딩 시간·프레임 시간·최대 메모리를 비교한다. 다수 적과 이펙트가 겹치는 보스 구간을 포함하고, 확인하지 못한 기종은 기록에 남긴다.
5. **완료 기록**. 구간별로 플레이 가능한 범위, 승인한 원본, 실행 캡처, 점수와 주요 결함, 수정 전후, 회귀 통과 수, 남은 실기 및 신규 플레이어 검증을 남긴다. 신규 플레이어에게는 다음 목적지를 찾는 시간과 잘못 터치한 횟수를 관찰하고, 추가 구간을 계속 플레이하고 싶은 이유를 묻는다.

## 1차 제작 기록

ImageGen으로 제방 전장, 제방 달음꾼의 대표 자세와 앞쪽 돌진 프레임, 석회암 접촉 효과를 만들었다. 제방은 [본편 숲길 실행 화면](screenshots/final-review/forest.png)의 카메라와 도트 밀도를 참고했다. 모션 시트는 신규 달음꾼 대표 원본을 기준으로 제작했다. 원본 4장과 Godot에서 추출한 배경 1장, 돌진 자세 6장, 효과 4장은 `art_source/coastal_expansion/`에 보관한다.

Windows Godot 4.7.2의 기존 파티·HUD·유닛 렌더러 위에 검수용 시퀀스를 올렸다. 1084×609와 가로 20:9 창의 800×450 게임 영역을 캡처했다. 붉은 경로의 진행 방향을 작은 해상도에서도 읽을 수 있도록 안쪽에 화살표를 추가했다. 접촉 화면은 레온이 경로에서 벗어난 상태를 배치해 달음꾼의 발과 먼지를 확인했다. [전장과 대기](screenshots/coastal-expansion/dyke-1084-idle.png) · [800×450 돌진 예고](screenshots/coastal-expansion/dyke-800-brace.png) · [800×450 접촉](screenshots/coastal-expansion/dyke-800-contact.png)

| 평가 항목 | 1차 화면 확인 |
|---|---|
| 배경과 이동 표면 | 석조 수문과 바다로 해안 지역이 구분된다. 시각적 경계와 실제 이동 경계의 일치는 장면 구현 후 검사한다 |
| 도트와 배경의 통일성 | 해안 석재 위의 동료와 달음꾼이 각각 읽힌다. 넓은 돌바닥의 반복 무늬가 작은 화면에서 도드라지는지 추가 확인한다 |
| 인물과 적의 식별성 | 황토색 후드와 청록 어깨판이 달음꾼을 구분한다. 달음꾼의 뒤쪽 자세와 여러 적이 겹치는 장면은 제작 대기 |
| 모션과 타격 | 준비, 출발, 접촉, 제동을 6개 앞쪽 자세로 확인했다. 확정 평가는 실제 돌진 이동과 피해 시점을 연결한 뒤 진행한다 |
| 이펙트와 HUD | 800×450에서도 붉은 경로와 방향 표시가 보인다. 접촉 먼지의 마지막 프레임은 밝은 돌과 대비가 낮아 실제 재생 중 지속 시간을 확인한다 |

다시 렌더링하려면 프로젝트 루트에서 `godot --audio-driver Dummy --path . --resolution 1000x450 --script res://tools/preview_coastal_expansion.gd`를 실행한다. 화면 안의 돌진, 회피와 먼지 타이밍은 검수용으로 연출했다. 본편 진입, 실제 피해 판정, Android 터치와 85점 통과 판정은 첫 전투 구현 후 확인한다.

## 첫 플레이 구간 실행 기록

본편 에필로그의 **새 배달을 떠나기**에서 바람장 우편항으로 이동한다. 신규 우편항 원화를 배경으로 작업대에서 시작 장비를 확인하고, **제방으로**를 누르면 기존 전투 조작으로 달음꾼과 싸운다. 첫 승리의 수호 방패·틈새 부적·강화석과 우편항 진행 지점을 한 번에 저장한다. 전리품 화면에서 장착하고 재도전하면 해당 장비 효과를 시험할 수 있다. 제방 재도전은 최초 보상을 다시 지급하지 않는다. [우편항 실행 화면](screenshots/coastal-expansion/live-harbor-800.png) · [돌진 예고](screenshots/coastal-expansion/live-dyke-warning-800.png) · [첫 승리 보상](screenshots/coastal-expansion/live-dyke-reward-800.png)

Windows Godot에서 경로 안에 있으면 한 번 피격되고 바깥으로 이동하면 피하는 것을 확인했다. 달음꾼의 돌진 직후와 중단 직후에 어깨 갑옷의 방어가 풀린다. 기본 장비의 고정 스텝 표본에서 무입력은 12.6초에 승리해 레온 HP 18, 회피·반격 입력은 11.8초에 승리해 HP 54가 남았다. 무입력으로도 이길 수 있으므로 조작 재미에 대한 실기·신규 플레이어 확인이 남아 있다.

테스트에서 출전 저장 실패는 우편항을 유지했고, 승리 저장이 막혔을 때는 제방 시작 저장과 기존 보유량을 보존했다. 재시도 후 보상을 장착하고 이어하기에서 우편항과 장착 상태를 복원했다. 이 기록은 확장 첫 구간에 해당한다.

## 밀물 회랑 실행 기록

제방 첫 승리 후 우편항의 **밀물 회랑으로**가 열린다. 회랑 배경은 제방과 같은 밝은 석재를 쓰되, 아치 아래의 청보라 그늘과 물의 반사광을 중심으로 다시 제작했다. 위쪽과 아래쪽 감시병이 각 표지등에 수압탄을 예고한다. 플레이어는 표지등을 직접 누르거나 하단 바로가기로 이동할 수 있다. 가까운 표지등에 예고가 있고 다른 쪽에 없으면 바로가기가 **예고 없는 쪽으로** 바뀐다.

표지등이 켜지면 같은 쪽 감시병의 방어가 풀리고, 상단의 점등 수가 바뀐다. Windows에서 20 피해 시험을 적용했을 때 점등 전 감시병은 7, 점등한 쪽은 20 피해를 받았다. 모든 감시병을 물리친 경우에도 아직 꺼진 표지등으로 이동할 수 있다. 기본 장비에서 이동과 기술을 사용한 고정 스텝 표본은 7.8초에 승리했다. [수압탄 예고](screenshots/coastal-expansion/live-tide-warning-800.png) · [아래쪽 점등](screenshots/coastal-expansion/live-tide-first-lamp-800.png)

첫 승리의 강화석 2개와 우편항 체크포인트를 함께 저장한다. 시작 지급부터 모아 둔 강화석 6개로 제방검만 +3으로 올리거나 제방검과 수호 방패를 각각 +2로 올릴 수 있다. 회랑 반복 보상과 이전 제방 저장을 검사했다. [회랑 첫 보상](screenshots/coastal-expansion/live-tide-reward-800.png)

## 수문 전망대 실행 기록

밀물 회랑의 첫 승리 뒤 우편항에서 **수문 전망대로**를 선택한다. 노을이 드는 절벽과 수문을 전장 배경으로 제작했다. 새 수문 방패병에는 대기·준비·밀치기 접촉·복귀 자세를 적용했다. 뒤에 있는 **안쪽 수압사수**는 정면 방호를 받고, **바깥 수압사수**는 바로 공격할 수 있다. 방패 뒤로 돌아서면 안쪽 사수도 정상 피해를 받고, 방패병을 얼리거나 밀치기 뒤의 빈틈을 노리면 방호가 잠시 풀린다. [정면 방호](screenshots/coastal-expansion/live-lookout-cover-800.png) · [빙결 후 방호 해제](screenshots/coastal-expansion/live-lookout-open-800.png)

처음 배치에서는 바깥 사수의 이름표가 안쪽 사수의 발 위치와 겹쳤다. 사수를 옆으로 옮겨 직접 선택할 때 대상이 바뀌는 문제를 수정했다. Windows Godot에서 같은 20 피해가 정면의 안쪽 사수에게는 7, 뒤에서 공격하면 20으로 적용됐다. 리안의 실제 후방 화살은 33 피해였고 에다의 서리 매듭은 상단 방호 표시와 안내를 바로 변경했다. 기본 장비로 시작해 먼저 바깥 사수를 지정한 고정 스텝 표본도 승리했다.

첫 승리는 강화석 2개와 우편항 체크포인트를 함께 저장한다. 기존 세 구간의 보상을 모으면 강화석은 총 8개다. 전망대 재도전의 중복 보상 방지와 이어하기를 검사했다. [전망대 첫 보상](screenshots/coastal-expansion/live-lookout-reward-800.png)

## 마지막 나루와 두 마을의 답장

전망대를 클리어하면 마지막 나루로 출전한다. 바닥의 표지등 두 곳을 밝혀 수문 수호기의 방어를 낮춘다. 수호기는 원형 강타와 가로로 길게 예고되는 밀물 파동을 번갈아 사용한다. 파동에서 벗어나거나 레온의 푸른 돌진과 도란의 방패 밀치기로 중단할 수 있다. Windows에서 같은 20 피해가 두 표지등이 꺼졌을 때는 5, 점등 후에는 20 적용되는 것을 확인했다. 기본 장비로 처음 시작한 자동 입력 표본은 점등·회피·기술 사용으로 19.7초에 승리했다. [밀물 파동](screenshots/coastal-expansion/live-ferry-surge-800.png)

첫 승리의 **수문 인장**과 **두 마을의 답장** 체크포인트는 한 번에 저장된다. 레온의 마지막 대화에서 **답장 전하기**를 누르면 우편항으로 돌아온다. 저장에 실패하면 답장 장면에서 이어갈 수 있고 인장도 획득 상태로 남는다. 우편항에서 인장을 장착하면 마지막 나루 재도전에서 장착자의 중단으로 체력이 가장 낮은 생존 동료에게 보호막을 최대 8까지 씌운다. 실제로 보호막이 오른 경우를 기준으로 전투당 두 번 발동한다. [두 마을의 답장](screenshots/coastal-expansion/live-ferry-delivery-800.png) · [수문 인장 장착](screenshots/coastal-expansion/live-ferry-relic-800.png)

## 건너편 우편소 실행 기록

마지막 답장을 전하면 바람장 우편항에 **건너편 우편소로**가 열린다. 새 광장을 걸으며 우편장 마레와 나루지기 토렌을 어느 순서로든 만날 수 있다. 이름표나 인물을 누르면 해당 주민에게 걸어가고, 하단 버튼은 남은 대화로 이동한다. 대화가 저장되면 이름표에 확인 표시가 붙으며, 이어하기 이후에도 대화 진행과 남은 목표가 복원된다. 우편항으로 돌아가도 방문 기록과 장착한 수문 인장이 유지된다. [광장](screenshots/coastal-expansion/live-post-office-800.png) · [마레의 이야기](screenshots/coastal-expansion/live-post-dialogue-800.png) · [두 주민 방문 완료](screenshots/coastal-expansion/live-post-completed-800.png)

우편소 입구에서 난간까지 광장 안쪽을 이동할 수 있다. 두 주민의 비율은 레온과 비슷하게 맞췄고, 장부와 밧줄로 각각의 역할을 구분했다. 대화 초상은 답장 삽화에서 가져왔다. Windows에서 광장 이동과 이동 경계, 두 주민의 개별 대화, 저장 실패 후 재시도와 이어하기를 확인했다.

### 제방 전투의 회피와 반격

> 무입력과 회피·반격을 기본 장비로 비교하면서 승리 시간과 레온의 생존을 기록한다. 적이 방어할 때와 빈틈이 열렸을 때 같은 공격의 피해를 비교한다. 적 이름표에서 두 상태를 읽을 수 있게 하고, 돌진 예고와 이름표 터치가 그대로 동작하는지 확인한다.

### 수문 전망대의 방호 상태

> 안쪽 사수의 이름표와 전투 안내를 현재 조작하는 동료의 위치에 맞춘다. 정면 방호, 후방 공격, 방호 해제를 실제 피해 판정과 같은 조건으로 표시한다. 동료 전환과 빙결로 표시가 즉시 바뀌는지 확인한다. 기본 장비 표본에서 무입력과 바깥 사수 우선 공격·회피의 승리 시간을 기록한다.

### 밀물 회랑의 점등과 공격 대상

> 두 감시병의 이름표에 방어 상태를 표시한다. 표지등을 밝히면 같은 쪽 감시병의 표시만 바꾸고 전투 안내에 그 이름을 표시한다. 남은 표지등으로 이동하는 버튼을 유지하고, 감시병이 먼저 쓰러진 경우에는 남은 점등을 안내한다. 무입력 표본과 점등·공격을 한 기본 장비 표본을 비교한다.

### 마지막 나루의 점등과 방어

> 수호기 상태창에 점등 개수와 현재 받는 피해 비율을 함께 표시한다. 두 수치는 피해 계산과 같은 상태를 읽어야 한다. 같은 위력의 공격을 점등 0·1·2개에서 각각 검증하고, 상태창을 눌러 수호기를 지정하는 동작이 유지되는지 확인한다.

> 밀물 파동을 끊을 수 있는 기술이 준비됐고 수호기가 사거리 안이면 기술 버튼에 ‘파동 중단’을 표시한다. 일반 강타, 사거리 밖, 재사용 대기, 조준 상태를 검증한다. 효과가 있는 돌진·빙결인지 실제 기술과 비교하고 발동 직후 기존 대기 표시가 돌아오는지 확인한다.

> 현재 조작하지 않는 동료까지 확인할 수 있도록, 파동을 끊을 수 있는 동료의 기존 기술 번호에 민트색과 ‘!’를 사용한다. 해당 카드를 터치해 전환한 뒤 기술을 사용하면 두 표시가 함께 갱신되는지 확인한다. 빙결로 파동을 끊으면 기존 경고를 중단 성공 안내로 바꾼다.
