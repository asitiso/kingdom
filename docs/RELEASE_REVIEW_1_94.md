# 잊혀진 왕국의 길 배포 전 재검수 · v1.94.0

**시각 품질 84.7/100 · 그래픽 목표 85점까지 0.3점 · 배포 승인 보류.** v1.90.0의 83.8점에서 0.9점 올랐다. Android 실기와 신규 플레이어 검증은 대기 중이다. [v1.90.0 검수](RELEASE_REVIEW_1_90.md)

Godot 4.7.2 Compatibility의 Windows 실행에서 800×450 게임 영역을 재촬영했다. 직전 검수와 같은 10개 화면 묶음과 배점을 적용했다. 화면별 적용 배점을 100점으로 환산한 뒤 반올림 전 수치의 산술 평균을 사용했다. 전투 중 가림과 회피는 동작 표본도 함께 봤다.

| 실행 화면 | 인물 10 | 배경 10 | 통일 15 | 모션 10 | 효과 10 | UI 10 | 가독 10 | 색감 10 | 연출 10 | 인상 5 | v1.90.0 | v1.94.0 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [타이틀](screenshots/release-review-1.94/title.png) | — | 9 | 13 | — | — | 8 | 9 | 9 | 8 | 5 | 87.1 | 87.1 |
| [황혼의 마을](screenshots/release-review-1.94/village.png) | 7 | 9 | 13 | 7 | — | 9 | 9 | 9 | 8 | 4 | 80.0 | 83.3 |
| [숲 탐험과 조사](screenshots/release-review-1.94/trail.png) | 7 | 9 | 12 | 7 | — | 9 | 9 | 9 | 8 | 4 | 82.2 | 82.2 |
| [숲길 일반 전투](screenshots/release-review-1.94/forest.png) | 8 | 9 | 11 | 9 | 8 | 8 | 9 | 9 | 7 | 4 | 82.0 | 82.0 |
| [암석 거인](screenshots/release-review-1.94/boss.png) | 8 | 9 | 12 | 9 | 8 | 8 | 9 | 9 | 9 | 4 | 84.0 | 85.0 |
| [빙결·서리 분쇄](screenshots/release-review-1.94/forest-opening-frost.png) · [여덟의 합동기](screenshots/release-review-1.94/void_gate-combo.png) | 8 | 9 | 12 | 9 | 9 | 8 | 9 | 9 | 8 | 5 | 86.0 | 86.0 |
| [동료 기술 정보](screenshots/release-review-1.94/void_gate-companion-skills-20x9.png) | 8 | — | 12 | — | — | 9 | 9 | 8 | 8 | 4 | 82.9 | 82.9 |
| [첫 편지](screenshots/release-review-1.94/letter.png) · [무명의 왕](screenshots/release-review-1.94/sealed_throne.png) | 9 | 9 | 13 | — | — | 8 | 8 | 9 | 8 | 5 | 86.3 | 86.3 |
| [종탑 결과](screenshots/result-finish/bell_tower-victory-exit-20x9.png) | — | 8 | 13 | — | — | 9 | 9 | 8 | 9 | 4 | 81.4 | 85.7 |
| [배달 에필로그](screenshots/release-review-1.94/epilogue.png) | 9 | 9 | 13 | — | — | 8 | 8 | 9 | 8 | 5 | 86.3 | 86.3 |

마을에서는 브람과 오르 이름표에 현재 목표를 표시하고 터치 영역을 맞췄다. 거인전에서는 근접 동료가 다른 쪽으로 피하면서 무입력 표본의 가림이 줄었다. 일부 장면에서는 여전히 두 인물의 상반신이 겹쳐 보인다. 종탑 결과는 전장 일부를 제목 뒤에 사용하고, 저장 상태를 별도 띠에 배치해 전투에서 다음 행동으로 이어지는 인상이 개선됐다. [마을 전후](screenshots/village-residents/comparison.png) · [거인전 전후](screenshots/boss-escape/comparison.png) · [결과 전후](screenshots/result-finish/comparison.png)

Windows 스모크 978개, 별도 회귀 269개와 공허의 문 렌더링 기준 3개를 통과했다. 결과에서 이어하기, 저장 실패 후 재저장, 연습 기록, 편성 변경 및 키보드 포커스 복귀를 확인했다. 1084×609에서도 종탑 승리와 공허의 문 연습 패배를 확인했다. Android 디버그 APK v1.94.0, 코드 105의 v2·v3·v4 서명을 검증했다. [실행 검수 기록](QA_REPORT.md)

남은 시각 우선순위는 숲길 일반전의 전장과 인물 분리다. 밝은 풀이 체력표와 달리 장비의 밝은 가장자리, 조준 표시와 비슷한 밝기를 보인다. 기존 배경의 지면 위주로 밝기를 조절하면 재사용할 에셋이 그대로 있어 수정·유지 부담이 낮고, 첫 전투부터 대상과 조준 범위를 구분하는 데 도움이 되는지 같은 프레임에서 확인할 수 있다. 첫 편지는 질문을 남기며 전투 이후에는 진행 버튼이 명확하다. 계속 플레이할 의향은 신규 플레이어 표본으로 확인해야 한다.
