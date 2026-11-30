# 잊혀진 왕국의 길 성능 최적화 프롬프트

Godot 프로젝트를 실행하고 터치 지연, 화면 전환 지연, 저장 순간의 프레임 정지를 찾아 순서대로 줄여라. 변경 전후에 같은 빌드 방식, 저장 지점, 해상도, 전투 속도, 입력 순서로 측정하라.

1. **기준 측정.** 타이틀 첫 표시, 타이틀에서 마을 진입, 마을에서 숲 전투 진입, 우편항에서 마지막 나루 재도전, 전투 중 드래그·스킬, 첫 승리 저장, 장비 강화와 앱 백그라운드 복귀를 각각 기록한다. 최초 로드와 재진입을 나눠 최소 5회 측정한다. 터치부터 변화가 보인 프레임까지의 시간, 전환 메인 스레드 시간, 저장 소요 시간, 프레임 p95와 최대값, 최대 메모리를 비교한다. 목표는 60 FPS 기기에서 프레임 16.7ms이며 30 FPS 기기에서는 33.3ms를 기준으로 삼는다. 평균 FPS와 화면 전환 시간은 별도로 적는다.
2. **화면 전환.** 첫 진입을 막는 배경과 스프라이트 디코딩을 측정한다. 플레이 흐름상 다음 화면이 명확하면 현재 화면을 보는 동안 해당 리소스를 한 묶음씩 준비한다. 준비 작업에서 씬 트리, 입력, 음악 재생, 저장을 건드리지 않는다. 빠르게 연속 전환할 때 전환 순서를 지키고 아직 준비되지 않은 화면은 일반 로드 경로로 진입하게 한다. 캐시 개수와 메모리를 제한한다.
3. **터치와 전투 HUD.** 누름부터 이동·조준·선택의 첫 피드백까지 측정한다. 같은 프레임에 같은 컨트롤을 여러 상태로 바꾸거나 동일한 배치를 계산하는 경로부터 줄인다. 누름·끌기·뗌 순서, 두 번째 손가락, 시스템 뒤로 가기 및 HUD 경계를 기존 전투 테스트로 검증한다.
4. **저장.** 이미 성공한 거래를 화면 진입에서 반복하는 경로를 찾는다. 첫 저장 실패 시 재시도와 안내를 유지한다. 저장 형식, 기존 체크포인트 복구, 임시 파일 교체와 장비·강화 결제의 성공 조건을 유지한다. 저장 호출을 스레드로 옮기는 작업은 실기기에서 쓰기 병목을 확인한 뒤 별도로 검토한다.
5. **재검증.** Godot headless 검사, 렌더링 검수, Android 패키지 설치를 각각 수행한다. 실기기에서는 프레임 시간, 메모리, 발열과 저장 중 앱 중단을 확인한다. 측정 조건, 수정 파일, 변경 전후 결과, 재현 절차와 미검증 항목을 보고한다.

새 메뉴나 옵션의 체감 효과가 작으면 현재 동선의 지연을 없애는 데 시간을 쓴다. 먼저 큰 지연의 원인을 줄이고, 효과가 재현되는 변경을 유지한다.

Android 가상 기기에서는 같은 APK와 해상도, 전투 속도에서 `adb shell dumpsys SurfaceFlinger --list`로 앱의 `SurfaceView … (BLAST)` 이름을 확인한다. `adb shell dumpsys SurfaceFlinger --latency '<레이어 이름>'`에서 주기 헤더를 제외하고 두 번째 열의 유효한 실제 표시 시각을 사용한다. 연속 시각의 차이를 ms로 변환해 p50, p95, 최댓값과 표본 길이를 기록한다. 전투 중 `adb shell dumpsys meminfo org.forgottenkingdom.path`의 `TOTAL PSS`는 별도 시점 값으로 남긴다. 소프트웨어 렌더링 가상 기기와 실물 기기 결과는 같은 수치로 해석하지 않는다.

숲 배경 셰이더 비교는 `UI.backdrop()`에서 `BackdropGrade.FOREST`일 때만 셰이더를 연결하기 전에 텍스처를 반환하는 임시 APK를 사용한다. 기존 APK와 번갈아 기본 → 실험 → 실험 → 기본 순서로 같은 가상 기기에서 실행한다. 매번 숲 체크포인트를 복원하고 75% 속도에서 도입 대사 유지와 대사 세 줄 뒤 첫 교전의 제시 간격을 별도로 적는다. 전장 색도 함께 비교하고, 임시 APK와 원본을 구분해 작업 종료 시 원본 APK 및 저장을 복원한다.

Windows에서 전환 코드 자체를 확인하려면 별도 프로세스에서 다섯 번 실행한다. 이 도구는 초반 전환의 메인 스레드 실행 시간과 고정 전투 상태의 HUD 갱신 시간을 마이크로초 단위로 출력한다.

이동 표식 진단은 프레임마다 표식 명령 64개를 생성해 타이머 오차를 줄인다. 처음 10개 표본을 버리고 이후 120개에서 표식 하나당 비용을 계산한다. 전투 HUD 진단은 숲·밀물 회랑·마지막 나루·공허의 문에서 수치가 고정된 상태와 체력·보호막이 바뀌는 상태를 각각 측정한다. 밀물 회랑과 마지막 나루에서는 가까운 점등 경로에 공격 예고를 둔 표본도 추가한다. 두 진단은 CPU 시간을 재므로 가상 기기의 제시 간격과 별도로 비교한다.

```powershell
godot --headless --path . --script tools/measure_performance.gd
godot --headless --max-fps 240 --path . --script tools/measure_performance.gd -- --movement-marker-draw
godot --headless --path . --script tools/measure_performance.gd -- --battle-hud-active
godot --headless --path . --script tools/measure_performance.gd -- --new-journey --fast-new-journey --verify-walking-assets
godot --headless --path . --script tools/measure_performance.gd -- --new-journey --fast-new-journey --verify-new-journey-cancel --verify-walking-assets
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --new-journey --fast-new-journey --verify-walking-assets
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --new-journey --verify-walking-assets
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-trail --fast-continue --verify-walking-assets
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-trail --verify-walking-assets
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-trail --trail-from-victory --verify-walking-assets
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-exploration --verify-exploration-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-exploration --fast-continue --verify-exploration-preparation
godot --headless --path . --script tools/measure_performance.gd -- --continue-trail --fast-continue --verify-exploration-continue-modal
godot --headless --path . --script tools/measure_performance.gd -- --continue-exploration --fast-continue --verify-exploration-continue-modal
godot --headless --path . --script tools/measure_performance.gd -- --continue-trail --fast-continue --verify-exploration-continue-cancel
godot --headless --path . --script tools/measure_performance.gd -- --continue-exploration --fast-continue --verify-exploration-continue-cancel
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=void_opening --fast-continue
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=new_road --fast-continue
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=epilogue --fast-continue
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=epilogue --fast-continue --verify-cinematic-continue-cancel
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=coastal_delivery
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=coastal_delivery --fast-continue
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=coastal_delivery --fast-continue --verify-cinematic-continue-cancel
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=coastal_delivery --fast-continue --finish-coastal-reply
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=coastal_delivery --fast-continue --finish-coastal-reply --verify-reply-return-cancel
godot --headless --path . --script tools/measure_performance.gd -- --continue-cinematic=coastal_delivery --fast-continue --finish-coastal-reply --verify-reply-return-save-failure
godot --headless --path . --script tools/measure_performance.gd -- --coastal-result-return --verify-result-return
godot --headless --path . --script tools/measure_performance.gd -- --coastal-result-return --result-defeat --result-workshop --verify-result-return
godot --headless --path . --script tools/measure_performance.gd -- --coastal-result-return --result-defeat --result-workshop --verify-result-return --verify-result-return-save-failure
godot --headless --path . --script tools/measure_performance.gd -- --continue-harbor --fast-continue
godot --headless --path . --script tools/measure_performance.gd -- --continue-harbor --fast-continue --verify-harbor-continue-cancel
godot --headless --path . --script tools/measure_performance.gd -- --continue-harbor
godot --headless --path . --script tools/measure_performance.gd -- --harbor-departure=tide_corridor
godot --headless --path . --script tools/measure_performance.gd -- --harbor-departure=last_ferry --verify-harbor-departure-cancel
godot --headless --path . --script tools/measure_performance.gd -- --harbor-departure=last_ferry --verify-harbor-departure-save-failure
godot --headless --path . --script tools/measure_performance.gd -- --harbor-departure=tide_corridor --verify-harbor-departure-ready
godot --headless --path . --script tools/measure_performance.gd -- --direct-workshop-departure
godot --headless --path . --script tools/measure_performance.gd -- --direct-workshop-departure --verify-direct-workshop-cancel
godot --headless --path . --script tools/measure_performance.gd -- --direct-workshop-departure --verify-direct-workshop-save-failure
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --city-to-canal --verify-canal-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --city-to-canal --canal-route-known --verify-canal-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --city-to-canal --canal-route-known --fast-canal
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --passage-to-tower --verify-tower-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --passage-to-tower --fast-tower
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --chapter-to-fortress --verify-fortress-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --chapter-to-fortress --fast-fortress
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --fortress-to-escort --verify-escort-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --fortress-to-escort --fast-escort
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --chapel-route --verify-chapel-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --chapel-route --to-nave --verify-chapel-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --chapel-route --fast-chapel
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --chapel-route --to-nave --fast-chapel
godot --headless --path . --script tools/measure_performance.gd -- --observatory-route --verify-observatory-preparation
godot --headless --path . --script tools/measure_performance.gd -- --observatory-route --to-chart --verify-observatory-preparation
godot --headless --path . --script tools/measure_performance.gd -- --observatory-route --to-platform --verify-observatory-preparation
godot --headless --path . --script tools/measure_performance.gd -- --observatory-route --to-platform --fast-platform
godot --headless --path . --script tools/measure_performance.gd -- --observatory-route --to-platform --fast-platform --verify-platform-preparation
godot --headless --path . --script tools/measure_performance.gd -- --observatory-route --to-platform --fast-platform --verify-platform-cancel
godot --headless --path . --script tools/measure_performance.gd -- --archive-route --verify-archive-preparation
godot --headless --path . --script tools/measure_performance.gd -- --archive-route --to-throne --verify-archive-preparation
godot --headless --path . --script tools/measure_performance.gd -- --archive-route --to-trial --verify-archive-preparation
godot --headless --path . --script tools/measure_performance.gd -- --waystation-route --verify-waystation-preparation
godot --headless --path . --script tools/measure_performance.gd -- --waystation-route --to-letter --verify-waystation-preparation
godot --headless --path . --script tools/measure_performance.gd -- --waystation-route --to-crossing --verify-waystation-preparation
godot --headless --path . --script tools/measure_performance.gd -- --reunion-to-capital --verify-capital-preparation
godot --headless --path . --script tools/measure_performance.gd -- --reunion-to-capital --fast-capital
godot --headless --path . --script tools/measure_performance.gd -- --city-route --verify-city-preparation
godot --headless --path . --script tools/measure_performance.gd -- --city-route --to-return --verify-city-preparation
godot --headless --path . --script tools/measure_performance.gd -- --city-route --to-passage --verify-city-preparation
godot --headless --path . --script tools/measure_performance.gd -- --quick-exploration-battle=canal --verify-exploration-battle-preparation
godot --headless --path . --script tools/measure_performance.gd -- --quick-exploration-battle=bell_tower --verify-exploration-battle-cancel
godot --headless --path . --script tools/measure_performance.gd -- --quick-exploration-battle=escort_bridge --verify-exploration-battle-cancel
godot --headless --path . --script tools/measure_performance.gd -- --quick-exploration-battle=memory_nave --verify-exploration-battle-cancel
godot --headless --path . --script tools/measure_performance.gd -- --quick-exploration-battle=forest --verify-exploration-battle-cancel
godot --headless --path . --script tools/measure_performance.gd -- --quick-exploration-battle=boss --verify-exploration-battle-cancel
godot --headless --path . --script tools/measure_performance.gd -- --quick-cinematic-battle=war_memory --verify-cinematic-battle-cancel
godot --headless --path . --script tools/measure_performance.gd -- --quick-cinematic-battle=reunion_crossing --verify-cinematic-battle-cancel
godot --headless --path . --script tools/measure_performance.gd -- --defeat-retry-save
godot --headless --path . --script tools/measure_performance.gd -- --defeat-retry-save --verify-unmodified-retry
godot --headless --path . --script tools/measure_performance.gd -- --defeat-retry-save --verify-retry-repair
godot --headless --path . --script tools/measure_performance.gd -- --defeat-retry-save --retry-last-ferry --verify-retry-pose-reuse
godot --headless --path . --script tools/measure_performance.gd -- --defeat-retry-save --retry-last-ferry --verify-retry-pose-reuse --verify-unmodified-retry
godot --headless --path . --script tools/measure_performance.gd -- --dialogue-portrait-turns
godot --headless --path . --script tools/measure_performance.gd -- --dialogue-portrait-turns --verify-dialogue-portrait-lifetime
godot --headless --path . --script tools/measure_performance.gd -- --exploration-idle-draw
godot --headless --path . --script tools/measure_performance.gd -- --exploration-idle-draw --verify-exploration-redraw
godot --headless --path . --script tools/measure_performance.gd -- --trail-idle-draw
godot --headless --path . --script tools/measure_performance.gd -- --trail-idle-draw --verify-trail-redraw
godot --headless --path . --script tools/measure_performance.gd -- --ambience-draw
godot --headless --path . --script tools/measure_performance.gd -- --ambience-draw --verify-ambience-budget
godot --headless --path . --script tools/measure_performance.gd -- --lookout-stable-readout
godot --headless --path . --script tools/measure_performance.gd -- --lookout-stable-readout --verify-lookout-readout
godot --headless --path . --script tools/measure_performance.gd -- --retarget-scene-art --verify-scene-art-retention
godot --headless --path . --script tools/measure_performance.gd -- --opening-letter
godot --headless --path . --script tools/measure_performance.gd -- --battle-targeting
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --battle-hud-idle --verify-idle-battle-hud
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --battle-hud-active
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --battle-aim-draw --verify-aim-layout
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --battle-audio --verify-lazy-audio
godot --headless --path . --script tools/measure_performance.gd -- --battle-waves
godot --headless --path . --script tools/measure_performance.gd -- --battle-waves --boss-only
godot --headless --path . --script tools/measure_performance.gd -- --coastal-menus
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --coastal-menus
godot --headless --path . --script tools/measure_performance.gd -- --coastal-menus --verify-coastal-menu-preparation
godot --headless --path . --script tools/measure_performance.gd -- --coastal-menus --verify-coastal-menu-preparation --verify-workshop-icon-preparation
godot --headless --path . --script tools/measure_performance.gd -- --coastal-retry
godot --headless --path . --script tools/measure_performance.gd -- --coastal-retry --verify-coastal-retry-party
godot --headless --path . --script tools/measure_performance.gd -- --coastal-record-retry=windbreak_dyke
godot --headless --path . --script tools/measure_performance.gd -- --coastal-record-retry=windbreak_dyke --read-coastal-records --hold-coastal-record-retry --verify-held-record-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --coastal-workshop-retry --verify-workshop-retry-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --coastal-workshop-retry --verify-workshop-retry-save-failure
godot --headless --path . --script tools/measure_performance.gd -- --final-chapter
godot --headless --path . --script tools/measure_performance.gd -- --final-chapter --formation=royal
godot --headless --path . --script tools/measure_performance.gd -- --final-chapter --formation=shadow
godot --headless --path . --script tools/measure_performance.gd -- --final-chapter --formation=shadow --fast-opening --final-origin=capital
godot --headless --path . --script tools/measure_performance.gd -- --final-chapter --formation=shadow --fast-opening --final-origin=title
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --final-chapter --formation=shadow --fast-opening --verify-final-story-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --final-chapter --formation=shadow --fast-opening --verify-final-story-cancel
godot --headless --path . --script tools/measure_performance.gd -- --ending-flow
godot --headless --path . --script tools/measure_performance.gd -- --first-coastal-trip
godot --headless --path . --script tools/measure_performance.gd -- --coastal-next
godot --headless --path . --script tools/measure_performance.gd -- --coastal-next --tide-clear
godot --headless --path . --script tools/measure_performance.gd -- --coastal-delivery
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --recent-replay=forest --verify-recent-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --recent-replay=bell_tower --verify-recent-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --recent-replay=void_gate --verify-recent-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --replay-picker --verify-replay-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --replay-picker --fast-replay --verify-responsive-replay
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --replay-picker --fast-replay --verify-replay-cancel
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --replay-result --verify-result-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --replay-result --verify-result-preparation --verify-result-cancel
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --final-rematch --verify-final-rematch-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --final-rematch --fast-opening --verify-final-rematch-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-final-battle --verify-continue-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-final-battle --fast-continue --verify-continue-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-final-battle --fast-continue --verify-continue-cancel
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-coastal-battle --verify-continue-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-coastal-battle --fast-continue --verify-continue-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-coastal-battle --fast-continue --verify-continue-cancel
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-story-battle --verify-continue-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-story-battle --fast-continue --verify-continue-preparation
godot --resolution 800x450 --path . --script tools/measure_performance.gd -- --continue-story-battle --fast-continue --verify-continue-cancel
```

편지 열기와 숲 전투 진입은 서로 다른 프로세스에서 측정한다. 두 경로가 같은 초상화를 사용하므로 순서대로 실행하면 첫 로드 비용을 구분하기 어렵다.

새 여정은 실제 타이틀의 **여정 시작** 버튼을 실행한다. `--fast-new-journey`는 타이틀 준비 코드가 끝나자마자 실행하고, 기본 조건은 0.7초 기다린다. 음악을 켠 상태에서 첫 저장을 포함한 마을 진입 코드 시간을 기록한다. 검증 옵션은 앞뒤 걷기·대기 이미지와 공격·피격 이미지의 로딩 여부를 확인한다.

첫 여정에서 `--fast-new-journey`는 타이틀이 준비된 직후 **여정 시작**을 누른다. 버튼 처리(`_dispatch`)와 첫 체크포인트를 쓰고 마을에 진입하기까지(`_enter`)를 구분한다. 취소 검사는 시스템 뒤로 가기 후 버튼 포커스가 돌아오고 저장과 임시 저장이 모두 없는지 확인한 뒤 다시 시작한다. 기본 조건은 준비를 위해 0.7초 기다린 후 한 번에 진입하는지 확인한다.

숲길 조사는 발자국 단서 하나를 확보한 저장을 이어한다. 기본 조건은 타이틀에서 0.7초 머무르고, `--fast-continue`는 두 프로세스 프레임 뒤 이어하기를 실행한다. `--trail-from-victory`는 숲 전투 승리를 재현하고 실제 결과 버튼으로 진입한다. 저장 내용, 네 동료와 걷기 이미지를 확인한다.

안개 도시와 숲길의 빠른 이어하기는 버튼 콜백 반환(`_dispatch`)과 탐색 지역 진입(`_enter`)을 구분한다. `--verify-exploration-continue-modal`은 이미지 준비 중 타이틀 위에 안내가 열리는지 확인한다. `--verify-exploration-continue-cancel`은 시스템 뒤로 가기 후 타이틀, 버튼 포커스, 저장 파일이 유지되고 다시 이어할 수 있는지 검사한다. 취소 검사의 진입 시간에는 검사 대기가 들어가므로 속도 비교에는 기본 빠른 이어하기 결과를 사용한다.

최종장 장면 이어하기는 `--continue-cinematic`으로 저장 위치를 골라 첫 대사와 초상화, 기습 편성, 발자국 단서, 저장 파일 바이트를 확인한다. `--fast-continue` 없이 실행하면 준비된 장면이 버튼에서 바로 열리는지 확인한다. 준비 취소 검사는 세 장면에서 공통으로 사용할 수 있으며, 취소 후 다시 누른 시점부터 진입 시간을 기록한다.

우편항 이어하기는 제방을 완료하고 레온이 제방검 +1을 장착한 저장으로 실행한다. 타이틀 두 프레임 뒤 누르거나 0.7초 기다린 조건에서 버튼 처리와 우편항 진입을 기록한다. 준비 취소 후 같은 버튼으로 돌아오는지, 재진입 후 밀물 회랑 출전 버튼, 장비 상태, 저장 파일이 유지되는지 확인한다.

우편항 전장 출전은 전장별 선행 보상과 제방검 +1을 갖춘 저장으로 실행한다. 기본 조건은 우편항이 열린 뒤 두 프레임 뒤에 해당 전장 버튼을 누르고, 버튼 처리와 목적지 체크포인트 저장을 포함한 전장 진입을 측정한다. 취소 검사는 시스템 뒤로 가기 후 우편항 저장 바이트와 버튼 포커스를 검사한다. 저장 실패 검사는 임시 파일 경로에 쓰기를 막아 우편항 저장 보존과 재시도 성공을 확인한다. 준비 완료 검사는 0.9초 기다린 후 버튼 콜백에서 바로 진입하는지 확인한다.

작업대 직접 출전은 다른 전장이 준비 대상인 우편항에서 마지막 나루 재도전용 작업대를 만든다. 제방검 **강화하고 장착** 직후 **같은 전투 다시**를 누르고 버튼 처리와 목적지 진입을 기록한다. 취소 및 저장 실패 검사는 원래 작업대, 출전 버튼 포커스, 이미 저장된 강화·장착·재료를 확인한 뒤 다시 출전한다. 기록 화면을 경유하는 `--coastal-workshop-retry` 검사는 기록 준비와 기존 출전 경로도 검증한다.

탐색 지역 이어하기는 로웬의 단서를 확인한 안개 도시 저장을 사용한다. 타이틀에서 0.7초 기다리거나 두 프로세스 프레임만 기다린 뒤 음악을 켠 채 도시 진입 코드를 측정한다. 레온의 걷기 이미지와 지역 주민 이미지, 기존 단서 및 체크포인트 보존을 확인한다.

운하 진입 측정은 두 단서가 있는 안개 도시에서 세라에게 이동하고, 대화를 0.7초 표시한 뒤 끝내고 **운하로**를 누른다. `--canal-route-known`은 세라와 대화를 마친 상태로 도시를 열고 0.7초 대기한다. `--fast-canal`은 이 대기 시간을 두 프로세스 프레임으로 줄인다. 운하 진입 코드에는 첫 전투 체크포인트 저장이 포함된다. 준비 검사는 대기 조건에서 운하 배경이 캐시에 있는지 확인한다. 측정은 실제 버튼을 실행하고 운하 전장, 도입 대사, 음악, 체크포인트를 검사한다.

기억 종탑 진입 측정은 회랑에서 가운데 석판까지 걸어가고 대화를 0.7초 표시한 뒤 끝내고 **종탑 안으로**를 누른다. `--fast-tower`는 정답 단서가 있는 회랑을 연 뒤 두 프로세스 프레임 만에 진입한다. 준비 검사는 석판 대화 중 기록지기 스프라이트가 캐시에 있는지 확인한다. 측정에는 첫 종탑 체크포인트 저장이 포함되며 대화 전후의 저장, 기록지기, 도입 대사와 음악을 확인한다.

옛 근위대 성채 진입은 2장 마무리 대사에서 0.7초 또는 `--fast-fortress`로 두 프로세스 프레임을 기다린 뒤 대사를 넘기고 **옛 성채로**를 누른다. 대사 중 근위대 기치 이미지가 준비되는지 확인한다. 성채 음악, 카인에게 가는 목표와 기존 단서가 남은 첫 성채 체크포인트를 검증한다.

피난대 호위 진입은 성채에서 **카인 만나기**를 눌러 이동하고 대사를 0.7초 표시한 뒤 끝내고 **피난대 호위**를 누른다. `--fast-escort`는 카인 합류 상태의 성채를 연 뒤 두 프로세스 프레임 만에 진입한다. 준비 검사는 대화 중 수레 이미지가 캐시에 있는지 확인한다. 합류 전후 저장과 호위 전장의 카인, 수레, 도입 대사, 음악, 새 체크포인트를 검증한다.

성가당 경로는 3장 마무리 대사를 0.7초 표시하고 넘긴 뒤 **아래 성가당으로**를 누른다. `--to-nave`는 별도 실행에서 성가당부터 시작해 **유나 만나기**로 이동하고, 대사를 0.7초 표시한 뒤 마친 다음 **예배실로**를 누른다. `--fast-chapel`은 두 프로세스 프레임만 대기하며, 예배실 측정에서는 유나가 이미 합류한 상태를 사용한다. 준비 검사는 대사 중 목적지 배경이 캐시에 있는지 확인한다. 각 경로에서 체크포인트와 음악을 검증하며, 예배실에서는 유나가 전투 파티에 합류했는지도 확인한다.

천문대 경로는 4장 마무리 대사 뒤 **천문대로**, `--to-chart`는 천문대에서 티오와 대화한 뒤 **나침반 맞추기**, `--to-platform`은 관측실에서 오답 하나와 정답 세 개를 입력한 뒤 **봉화로**를 누른다. 각 측정은 화면 출력 없이 별도 프로세스에서 실행하며 대사나 성도에 0.7초 머문다. `--fast-platform`은 세 별을 이미 맞춘 상태에서 두 프레임 뒤 출발한다. 목적지 배경 준비 여부, 오답 시 저장 보존, 세 별과 티오가 전투에 이어지는지 확인한다.

봉화대 측정은 버튼 콜백 반환과 전장 진입 확인까지의 시간을 별도로 기록한다. `--verify-platform-preparation`은 준비 안내가 표시되는 동안 기존 저장이 유지되는지 확인한다. `--verify-platform-cancel`은 시스템 뒤로 가기 후 자동으로 출전하지 않고 세 별과 **봉화로** 버튼 포커스가 유지되는지 확인한다.

공동 기록소 경로는 5장 마무리에서 **공동 기록소로**, `--to-throne`은 두 번째 기록에 접근해 읽은 뒤 **왕좌의 홀로**, `--to-trial`은 무명의 왕과 대화한 뒤 **전쟁의 기억으로**를 누른다. 조건마다 별도 헤드리스 프로세스에서 대사를 0.7초 표시한다. 배경 준비와 두 기록의 저장 및 세 별 유지 여부를 검증한다.

역참 경로는 6장 마무리에서 **작은 역참으로**, `--to-letter`는 역참에서 편지에 접근하고 편지 대사의 **기록 듣기**를, `--to-crossing`은 어머니의 기록을 들은 뒤 **강 건너 불빛으로**를 누른다. 조건마다 별도 헤드리스 프로세스에서 대사를 0.7초 표시한다. 배경 준비, 대사 중 체크포인트 유지, 공동 기록소의 두 기록 보존을 검증한다.

수도 진입은 7장 마무리 대사에서 0.7초 또는 `--fast-capital`로 두 프로세스 프레임을 기다린 뒤 대사를 넘기고 **잊혀진 수도로**를 누른다. 대사 중 수도 봉화 이미지가 준비되는지 확인한다. 수도 음악, 봉화 조사 목표, 기존 기록이 남은 체크포인트와 최종전 준비 시작을 확인한다.

초반 도시 경로는 첫 봉화에서 **안개 도시로**, `--to-return`은 운하 승리 후 장부 대사에서 **장부 돌려주기**, `--to-passage`는 로웬에게 장부를 건넨 뒤 **종탑 회랑으로**를 누른다. 조건마다 별도 헤드리스 프로세스에서 대사를 0.7초 표시한다. 목적지의 주민 또는 석판 이미지 준비, 대화 중 저장 유지, 장부 전달과 기존 단서를 검증한다.

탐색에서 즉시 출발하는 측정은 각 전투가 열려 있는 탐색 화면을 띄우고 두 프로세스 프레임 뒤 출발한다. 버튼 콜백 시간과 전장 진입 확인까지의 시간을 따로 기록한다. 취소 검사는 준비 안내, 변경 전 저장 유지, 시스템 뒤로 가기, 탐색과 버튼 포커스 복구, 다시 출발한 뒤 새 체크포인트까지 검증한다. 유적에서는 발자국과 표지석 준비 기록 및 보호막 24가 보스전에 적용되는지도 확인한다. 성능 비교에서는 검증 옵션을 빼고 새 프로세스로 다섯 번 실행한다.

대사 직후 전투에 출발하는 측정은 왕좌의 홀 또는 어머니의 기록이 표시되고 두 프로세스 프레임 뒤 대사를 넘겨 전투로 향한다. 버튼 콜백 시간과 전장 진입 확인까지의 시간을 따로 기록한다. 취소 검사는 저장 유지, 출발 확인창과 포커스 복구, 재출발 후 기록소의 두 단서 유지 여부를 검증한다.

재도전 저장 측정은 기습 편성 최종전의 패배 화면에서 **다시 도전**을 누른다. 콜백과 체크포인트 처리 시간을 따로 기록한다. `--verify-unmodified-retry`는 임시 파일 경로가 막혀 있는 상태에서 일치하는 체크포인트로 재도전할 수 있는지 확인한다. `--verify-retry-repair`는 디스크에 다른 편성이 있을 때 현재 편성을 다시 저장하는지 확인한다.

대화 초상화 측정은 7장 마무리에서 세라와 카인의 대사를 **이전**과 **다음**으로 20회 왕복한다. 버튼 처리의 p50과 p95를 기록한다. 검증 옵션은 직전 초상화가 유지되고 그보다 오래된 이미지와 대화 종료 후의 참조가 해제되는지 확인한다.

탐색 대기는 공동 기록소에서 화면이 안정된 뒤 120프레임 동안 탐색 요소의 다시 그리기 호출을 센다. 검증 옵션은 이동과 정지, 기록을 읽은 뒤 목표 변경, 읽음 표시 단독 변경, 천문대의 움직이는 표식 갱신을 확인한다.

숲길 대기 측정은 네 동료가 멈춘 뒤 120프레임 동안 다시 그리기 호출을 센다. 검증 옵션은 발자국에 접근한 뒤 조사 대기 표식이 움직이고, 리안으로 전환하면 조사와 저장이 완료되며 동료가 멈춘 뒤 불필요한 호출이 사라지는지 확인한다.

빛 입자 측정은 숲 전투의 조준점을 매 프레임 옮기면서 입자 레이어를 1/60초씩 120회 갱신한다. 입자 그리기 호출과 누적 함수 실행 시간, 별도 전장 그리기 호출을 기록한다. 검증 옵션은 입자 갱신 감소, 원래 시간 흐름과 조준 갱신 유지를 확인한다.

수문 전망대 측정은 정면 방호 상태를 고정하고 120프레임 동안 HUD를 갱신해 상단 문구의 다시 그리기 호출과 HUD 함수 시간을 기록한다. 검증 옵션은 후방 공격, 방호 해제, 수압사수 이탈 상태의 표시를 확인한다.

준비 대상 전환 측정은 최종전 리소스 여덟 개를 요청한 직후 목적지를 마을로 바꾼다. 준비가 끝난 뒤 목록에 남은 최종전 전용 리소스 수를 기록한다. 검증 옵션은 공허의 문 배경이 캐시에서 해제되고 두 장면에 공통인 레온 이미지가 유지되는지 확인한다.

최근 전투 측정은 임시 에필로그 저장으로 타이틀에 들어간 뒤 0.8초 후 **최근 전투 다시**를 누른다. 전장 생성 코드의 실행 시간, 본편 저장이 그대로인지, 최종전에서 기록한 기습 편성이 적용되는지를 확인한다. `--verify-recent-preparation`은 타이틀의 준비 목록에 선택한 전장과 세라의 스프라이트가 포함되는지 확인한다. 수정 전 시간만 측정할 때는 이 옵션을 빼고 실행한다.

목록에서 다시 출전하는 검사는 타이틀과 전투 탭에서 각각 0.7초와 0.55초 기다린다. `--fast-replay`는 각 구간을 두 프로세스 프레임으로 줄인다. 버튼 콜백이 반환될 때까지의 시간, 로딩 중 가장 긴 프로세스 프레임 간격, 전장 진입을 확인하기까지의 시간을 출력한다. `--verify-replay-cancel`은 준비 중에 뒤로 가서 목록과 포커스가 복구되고 저장과 설정이 유지되는지 확인한다.

전투 결과 측정은 숲 승리를 재현해 일반 결과 화면을 기다린다. 같은 전투를 즉시 재시작한 뒤 다시 승리하고, 전투 목록에서 종탑을 고른다. 재시작·목록·종탑 선택·종탑 진입 시간을 기록한다. 취소 검사에서는 준비 안내와 목록에서 각각 뒤로 가서 기존 전투 결과와 기록이 유지되는지 확인한다.

타이틀 최종전 재도전 측정은 임시 에필로그 저장에서 타이틀에 0.7초 머문 뒤 **최종전 다시 도전**을 연다. 편성 화면을 0.55초 본 뒤 기습 편성으로 출전한다. `--fast-opening`을 붙이면 편성 화면에서 두 프로세스 프레임만 기다린다. 편성 화면 열기와 출전 코드 실행 시간을 분리해 기록하고 기습 편성과 본편 저장 보존을 확인한다.

최종전 이어하기는 기습 편성으로 공허의 문에 저장한 임시 파일을 사용한다. 타이틀에서 0.7초를 기다리거나 `--fast-continue`로 두 프로세스 프레임만 기다린 뒤 **이어하기**를 실행한다. 버튼 콜백 반환과 실제 전장 진입 확인을 분리해 측정한다. 취소 검사는 타이틀과 버튼 포커스가 복구되고 저장 내용이 그대로인지 확인한다.

해안 이어하기는 같은 절차를 마지막 나루 저장으로 실행한다. 저장 읽기 시간도 분리해 출력하고 레온의 제방검 +1 공격력, 강화석 일곱 개, 선택한 장막 기름이 전투에 복원되는지 확인한다.

본편 전투 이어하기는 기억 종탑 저장에서 같은 절차를 음악을 켠 상태로 실행한다. 세라가 포함된 파티와 종탑 음악의 재생 상태를 확인한다.

증원 측정은 숲과 암석 거인전을 각각 별도 프로세스로 실행한다. 두 전투가 고블린 스프라이트를 공유해서 같은 프로세스에서는 먼저 실행한 전투가 다음 결과에 영향을 줄 수 있다. 대상 판정 측정은 입력 처리 코드의 일부인 체력표와 적 검색에 걸리는 시간만 출력한다.

대상 판정은 각 전장의 고정된 전투 상태에서 적 이름표 중앙과 이름표 영역 아래쪽을 각각 1,500번 조회한다. `target`은 이름표 위치, `foreground`는 영역 아래쪽이다. Windows에서 같은 조건으로 5회 실행해 각 p50과 p95의 중앙값을 비교한다. 이름표와 실제 적을 터치할 때의 동작은 `tests/battle_plates.gd`로 검증한다.

정지 화면 측정은 공허의 문 기습 편성에서 일시정지, 전투 재개, 도움말, 결과 화면 각각의 게임 처리 루프를 120번 호출한다. HUD 전체 갱신 횟수와 그 코드의 누적 실행 시간을 기록한다. 검증 옵션은 정지 화면에서 안내 문구가 만료될 때 한 번 갱신되고 재개 후에는 프레임마다 갱신되는지도 확인한다.

전투 중 HUD 측정은 숲, 마지막 나루, 공허의 문에서 같은 상태와 한 동료의 체력·보호막이 바뀌는 상태를 각각 1,500번 갱신한다. HUD 전체 함수의 p50과 p95를 비교한다. 별도 검사에서 카드의 체력·보호막 표시, 최대 체력과 폭 변화에 따른 막대 길이, 이탈과 복귀 상태를 확인한다.

전장 그리기 측정은 숲 전투의 유닛 위치를 고정한 뒤 조준하지 않을 때와 조준점을 움직일 때 각 90프레임을 그린다. Godot의 전장 그리기 함수가 CPU에서 실행되는 시간의 p50과 p95를 비교한다. 렌더링이 켜진 상태에서 실행한다.

오디오 측정은 음악을 켠 상태에서 타이틀 초기화, 기억 종탑 첫 진입과 재진입, 종 경고 효과음 첫 호출의 코드 실행 시간을 기록한다. 검증 옵션은 타이틀에서 종 효과음을 미리 읽지 않는지, 전투에서 효과음이 재생되는지, 이미 시작된 배경음악 로딩 요청을 재생 코드가 이어받는지 확인한다.

우편항 측정은 해안 보상을 받은 임시 저장으로 들어가 0.55초 머문 뒤 작업대를 열고 제방검을 비교한다. 강화·장착을 저장한 뒤 재도전 기록을 처음 여는 시간을 출력한다. `--verify-workshop-icon-preparation`은 아이콘이 작업대를 열기 전에 준비됐는지, 보유 장비가 모두 아이콘과 함께 표시되는지, 작업대를 열었을 때 저장이 유지되는지, 닫았을 때 버튼 포커스가 돌아오는지 확인한다. `--verify-coastal-menu-preparation`은 기록 배너 네 장의 준비, 기록을 닫은 뒤 저장과 포커스 유지, 우편소 진입 시 강화된 제방검 유지를 확인한다. 전장 원본이 바뀌면 기록 배너를 아래 명령으로 다시 만들고 Godot에서 가져온다.

`--continue-cinematic=coastal_delivery`는 마지막 나루 보상과 제방검 +1이 포함된 답장 장면의 체크포인트를 연다. 기본 대기는 0.7초이고, `--fast-continue`는 두 프레임 뒤에 버튼을 누른다. 콜백이 반환되는 시간과 첫 대사가 준비되는 시간을 따로 출력한다. 취소 검사는 타이틀과 버튼 포커스, 체크포인트 바이트가 유지되고 재진입 시 레온의 첫 대사와 장비가 복원되는지 확인한다.

`--finish-coastal-reply`는 이어하기 직후 답장을 빠르게 넘겨 마지막 버튼 처리와 우편항 진입 시간을 기록한다. 여기에 `--wait-coastal-reply`를 추가하면 답장 장면에서 0.65초 머문 뒤 안내 없이 바로 복귀하는지 검사한다. 복귀 취소 검사는 마지막 대사와 포커스가 유지되는지 확인한다. 저장 실패 검사에서는 기존 체크포인트와 장비가 유지되는지 확인하고 재시도한다.

`--coastal-result-return`은 해안 보상, 제방검 +1과 토렌 방문 기록을 가진 마지막 나루 재도전 결과를 재현한다. 결과가 나온 뒤 우편항으로 돌아가거나 작업대를 열 때의 시간을 기록한다. 저장 실패 검사는 패배 상태에서만 사용한다. 오류 안내를 닫으면 같은 결과 화면과 버튼 포커스가 복구되고, 다시 누르면 장비와 방문 기록을 유지한 채 우편항으로 이동하는지 확인한다.

`--retry-last-ferry`는 제방검 +1과 토렌 방문 기록을 갖고 마지막 나루에서 조작 캐릭터를 바꾼 뒤 패배 결과를 재현한다. 재시작 코드 전체와 체크포인트 처리 시간을 출력한다. 동작 이미지 재사용, 새 유닛의 체력 및 표지등 초기화, 체크포인트 바이트 유지를 함께 검사한다.

재도전 측정은 모든 해안 전장 클리어, 제방검 +1과 토렌 방문 기록이 있는 임시 저장을 사용한다. 우편항에서 0.7초 뒤 기록을 열고 마지막 나루의 **다시 도전**을 누른다. 버튼 처리, 전투 진입, 체크포인트 쓰기, 결과에서 **같은 전투 다시**를 누른 시간을 출력한다. `--verify-coastal-retry-party`는 기록을 열기 전에 네 동료의 전투 이미지가 준비됐는지 확인한다.

`--coastal-record-retry=windbreak_dyke`는 같은 저장에서 제방을 선택한다. `--read-coastal-records`는 기록을 0.65초 동안 열어 두며, `--hold-coastal-record-retry`는 0.08초 동안 버튼을 누른 상태를 재현한다. 손을 떼기 전에는 체크포인트가 유지되는지 확인하고, 손을 뗀 시점부터 전장 진입까지의 시간을 출력한다. `--verify-held-record-preparation`은 손을 떼기 전에 전장 리소스가 준비됐는지 검사한다.

작업대 경유 재도전은 직전 전장이 제방인 임시 저장을 사용한다. 우편항에서 0.7초 뒤 기록과 작업대를 열고 제방검을 +1로 강화·장착한다. 작업대에서 0.45초 머문 뒤 기록으로 돌아가 마지막 나루의 **다시 도전**을 0.08초 눌렀다가 뗀다. 버튼을 떼기 전 저장이 유지되는지 확인하고, 손을 뗀 시점부터 진입 코드 실행 시간을 기록한다. 저장 실패 검사는 출전 임시 파일을 쓸 수 없게 만든 뒤 정상화하고, 같은 장비와 강화석으로 재시도한다.

최종장 측정은 공허의 문 도입에서 0.7초 뒤 편성 화면을 열고 기본 편성을 선택한다. 전투 시작 후 0.55초 뒤 핵의 장막 조건을 재현해 합동기 버튼을 누른다. 세 동작의 코드 실행 시간을 각각 출력한다.

수호·기습 편성의 첫 출전은 각 명령을 별도 프로세스에서 실행해 비교한다. `--fast-opening`을 붙이면 도입 시작 직후 대사를 빠르게 넘겨, 준비 중인 리소스를 사용하면서 발생할 수 있는 오류를 검사한다.

본편 최종장 측정은 이미지를 불러오는 동안 출전 버튼 콜백이 반환되기까지의 시간과 실제 전장 전환이 완료되기까지의 시간을 구분한다. `--verify-final-story-preparation`은 준비 안내가 먼저 표시되며 그 시점에는 체크포인트가 유지되는지 확인한다. `--verify-final-story-cancel`은 준비 중 뒤로 가서 같은 편성 카드의 포커스, 기존 편성과 체크포인트가 유지되는지 확인한다.

`--final-origin=capital`은 수도에서 0.7초 머문 뒤 봉화 대사를 실행한다. `--final-origin=title`은 최종장 도입 저장을 만든 뒤 타이틀에 0.7초 머물고 이어하기를 실행한다. 두 경로 모두 도입으로 들어가는 시간과 바로 대사를 넘긴 뒤 출전하는 시간을 구분해 출력한다.

엔딩 측정은 최종전 승리를 재현하고 승리 화면이 나타난 뒤 **기억의 길 잇기**를 누른다. 무명의 왕 초상화가 나오는 대사, 에필로그 진입, 마지막 대사의 작별 배경을 각각 측정한다.

첫 해안 출전은 에필로그에서 0.7초 머문 뒤 대사를 넘기고 **새 배달을 떠나기**를 누른다. 우편항 진입 후 두 프레임을 기다리고 제방으로 출전한다. 우편항 진입, 제방 출전, 체크포인트 별도 쓰기의 코드 실행 시간을 출력한다.

해안 첫 승리 이후 출전은 제방 또는 밀물 회랑의 승리를 재현한다. 0.9초 뒤 보상 화면에서 다음 전장 버튼을 눌러 출전 코드의 시간과 저장 지점을 확인한다. `--tide-clear`는 밀물 회랑에서 수문 전망대로 가는 경로를 선택한다.

답장과 우편소 측정은 마지막 나루 첫 승리를 재현해 답장 장면의 화면 생성 시간을 기록한다. 대사를 진행하고 우편항으로 돌아와 전리품을 닫는다. 두 프레임 뒤에 건너편 우편소로 출발하고 마레의 첫 대사를 열어 입장과 대화 시간을 각각 기록한다.

우편소 왕복 측정은 해안 전장을 모두 클리어하고 토렌 방문과 제방검 +1 장착을 저장한 상태에서 시작한다. 버튼 처리와 저장을 포함한 목적지 진입 시간을 따로 기록한다. 기본은 현재 장소에 들어온 뒤 두 프레임을 기다린다. 대기 인자로 0.65초를 준 경우 준비 안내 없이 바로 이동하는지 확인할 수 있다.

```powershell
godot --headless --path . --script tools/measure_performance.gd -- --post-travel
godot --headless --path . --script tools/measure_performance.gd -- --post-travel --post-return
godot --headless --path . --script tools/measure_performance.gd -- --post-travel --verify-post-travel-cancel
godot --headless --path . --script tools/measure_performance.gd -- --post-travel --wait-post-travel --verify-post-travel-ready
```

마지막 두 명령에 `--post-return`을 더하면 우편항 복귀 경로를 검사한다. 취소 검사는 시스템 뒤로 가기 전후 화면, 버튼 포커스, 저장 바이트를 대조하고 다시 이동한다.

다시 하기 측정은 완료한 임시 저장을 사용한다. 타이틀에서 0.7초 뒤 장 목록과 전투 목록을 연속으로 열고, 전투 목록에서 0.55초 뒤 숲 전투를 선택한다. `--fast-replay`는 두 대기 구간을 각각 두 프레임으로 줄인다.

```powershell
godot --path . --resolution 800x450 --script tools/measure_performance.gd -- --replay-picker
godot --path . --resolution 800x450 --script tools/measure_performance.gd -- --replay-picker --fast-replay
```

```powershell
godot --headless --path . --script tools/prepare_art.gd -- --coastal-record-banners
godot --headless --path . --editor --import --quit
```
