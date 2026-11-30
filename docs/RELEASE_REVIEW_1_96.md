# 잊혀진 왕국의 길 배포 전 재검수 · v1.96.0

**판정 B · Windows 검수 범위에서 조건부 합격. 시각 품질 85.2/100으로 목표 85점에 도달했다. 최종 승인 보류 — Android 검증 미완료.** v1.94.0의 전체 평가 84.7점에서 0.5점 올랐다. [직전 전체 평가](RELEASE_REVIEW_1_94.md)

Godot 4.7.2 Compatibility에서 800×450 게임 영역을 재촬영했다. 같은 10개 화면 묶음과 배점을 사용했다. 각 화면의 적용 배점만 100점으로 환산한 뒤 반올림 전 점수를 산술 평균했다. 화면 평가와 자동 입력 결과는 Windows 기준이다.

| 실행 화면 | 인물 10 | 배경 10 | 통일 15 | 모션 10 | 효과 10 | UI 10 | 가독 10 | 색감 10 | 연출 10 | 인상 5 | v1.94.0 | v1.96.0 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [타이틀](screenshots/release-review-1.96/title.png) | — | 9 | 13 | — | — | 8 | 9 | 9 | 8 | 5 | 87.1 | 87.1 |
| [황혼의 마을](screenshots/release-review-1.96/village.png) | 7 | 9 | 13 | 7 | — | 9 | 9 | 9 | 8 | 4 | 83.3 | 83.3 |
| [숲 탐험과 조사](screenshots/release-review-1.96/trail.png) | 7 | 9 | 12 | 7 | — | 9 | 9 | 9 | 8 | 4 | 82.2 | 82.2 |
| [숲길 일반 전투](screenshots/release-review-1.96/forest.png) | 8 | 9 | 12 | 9 | 8 | 9 | 10 | 9 | 7 | 4 | 82.0 | 85.0 |
| [암석 거인](screenshots/opening-battle-cues/boss.png) | 8 | 9 | 12 | 9 | 8 | 9 | 9 | 9 | 9 | 4 | 85.0 | 86.0 |
| [빙결·서리 분쇄](screenshots/opening-battle-cues/forest-opening-frost.png) · [여덟의 합동기](screenshots/release-review-1.96/void_gate-combo.png) | 8 | 9 | 12 | 9 | 9 | 8 | 10 | 9 | 8 | 5 | 86.0 | 87.0 |
| [동료 기술 정보](screenshots/release-review-1.96/void_gate-companion-skills-20x9.png) | 8 | — | 12 | — | — | 9 | 9 | 8 | 8 | 4 | 82.9 | 82.9 |
| [첫 편지](screenshots/release-review-1.96/letter.png) · [무명의 왕](screenshots/release-review-1.96/sealed_throne.png) | 9 | 9 | 13 | — | — | 8 | 8 | 9 | 8 | 5 | 86.3 | 86.3 |
| [종탑 결과](screenshots/release-review-1.96/bell_tower-victory-exit-20x9.png) | — | 8 | 13 | — | — | 9 | 9 | 8 | 9 | 4 | 85.7 | 85.7 |
| [배달 에필로그](screenshots/release-review-1.96/epilogue.png) | 9 | 9 | 13 | — | — | 8 | 8 | 9 | 8 | 5 | 86.3 | 86.3 |

숲길에서는 밝은 지면과 인물, 조준선이 더 잘 분리됐다. 빙결을 준비할 때와 연계할 때 한 줄로 다음 행동을 안내한다. 암석 거인의 바위 강타 회피와 지원군 안내도 같은 스타일이며, 지원군 지정 버튼과 겹치지 않았다. 숲 탐험과 동료 정보는 여전히 상대적으로 점수가 낮았다. 탐험 중 네 사람이 같은 방향으로 걸을 때 일부 실루엣이 겹치며, 동료 정보의 넓은 패널은 정보 확인 중 화면 대부분을 덮는다. [지면과 조준 전후](screenshots/forest-readability/comparison.png) · [안내 전후](screenshots/opening-battle-cues/comparison.png) · [지원군 버튼과 안내](screenshots/opening-battle-cues/armor.png)

Windows 스모크 978개, 별도 회귀 273개와 렌더링 기준 6개를 통과했다. Android 디버그 APK v1.96.0, 코드 107의 v2·v3·v4 서명을 검증했다. 실제 Android 설치, 터치, 노치, 백그라운드 복귀와 장시간 성능은 기기 연결이 필요하다. 에셋의 배포 증빙과 출시 서명은 별도 승인 항목이다. [실행 검수 기록](QA_REPORT.md)

첫 편지에 담긴 의문과 숲길의 첫 빙결은 다음 장면으로 이어질 계기를 제공한다. 처음 보는 사람이 그 계기를 스스로 발견하고 이야기를 계속 읽는지는 신규 플레이어 표본에서 확인해야 한다.
