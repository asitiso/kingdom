extends SceneTree

const Game = preload("res://scripts/game.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const STEP := 1.0 / 60.0

var game: Game
var failures := 0
var fixture := "user://opening-story-%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = fixture
	game.settings_path = fixture + "-settings"
	root.add_child(game)
	await process_frame
	game.silence()
	game.tracks.clear()
	await check_license_notices()
	await check_main_path()
	check_out_of_order()
	check_city_wayfinding()
	check_bell_wayfinding()
	check_legacy_and_replay()
	for path in [game.save_path, game.settings_path]:
		DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("Opening story checks: ", failures, " failure(s)")
	quit(int(failures != 0))

func check_license_notices() -> void:
	var opener := game.hud.get_node_or_null("LicenseNoticesButton") as Button
	expect(opener != null, "the title offers a visible license notice entry")
	if opener == null:
		return
	var saved := FileAccess.get_file_as_bytes(fixture)
	tap(opener.get_global_rect().get_center())
	var panel := game.modal.get_node_or_null("LicenseNotices") if is_instance_valid(game.modal) else null
	var notice := panel.get_node_or_null("NoticeScroll/Margin/NoticeBody") as Label if panel != null else null
	expect(notice != null and notice.text.contains("NEXON") and notice.text.contains("Godot Engine")
		and notice.text.contains("Apache-2.0") and notice.text.contains(Engine.get_license_text().strip_edges()),
		"the notice includes the bundled font, current engine, and component licenses")
	var llvm_license := FileAccess.get_file_as_string("res://assets/notices/LLVM-libcxx-LICENSE.txt").strip_edges()
	expect(notice != null and notice.text.contains("Android 배포판")
		and notice.text.contains("AndroidX") and notice.text.contains("Kotlin") and notice.text.contains("libc++_shared.so")
		and llvm_license.contains("LLVM Exceptions") and notice.text.ends_with(llvm_license),
		"the notice covers the Android runtime and its LLVM exceptions")
	var back := root.gui_get_focus_owner() as Button
	expect(back != null and back.text == "뒤로", "the notice opens with its Back control focused")
	if panel != null:
		await process_frame
		var scroll := panel.get_node("NoticeScroll") as ScrollContainer
		var center := root.get_final_transform() * scroll.get_global_rect().get_center()
		var wheel := InputEventMouseButton.new()
		wheel.position = center
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		Input.parse_input_event(wheel)
		Input.flush_buffered_events()
		expect(scroll.scroll_vertical > 0, "the notice scrolls to reveal more of its text")
	game.last_system_back_ms = -Game.SYSTEM_BACK_REPEAT_MS
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	expect(game.modal == null and root.gui_get_focus_owner() == opener and FileAccess.get_file_as_bytes(fixture) == saved,
		"Android Back restores the title without writing progress")

func check_main_path() -> void:
	game.go("village")
	var village := game.village
	expect(game.village_next.size.y >= 72.0, "the opening objective button is tall enough for a small landscape screen")
	var action_at := game.village_next.get_global_rect().get_center()
	finger(action_at, true)
	tap(Vector2(284, 220), 1)
	finger(action_at, false)
	expect(village.resident == 0 and game.village_next.text == "이동 중 · 멈추기" and game.village_next.has_focus(),
		"releasing a held start action cannot stop a new nameplate walk")
	finger(action_at, true)
	var ground := Vector2(475, 520)
	tap(ground, 1)
	finger(action_at, false)
	expect(village.resident == -1 and village.goal.is_equal_approx(ground) and game.village_next.text == "우편장에게 가기",
		"releasing a held stop action cannot replace a new ground order")
	tap(Vector2(284, 220))
	expect(village.resident == 0 and village.move_destination() == village.meeting_point(0),
		"tapping the upper part of Bram's nameplate walks to his conversation spot")
	expect(game.village_next.text == "이동 중 · 멈추기", "the opening action shows movement from a resident nameplate")
	var before_stop := village.hero.at
	tap(game.village_next.get_global_rect().get_center())
	expect(village.resident == -1 and village.goal == before_stop and game.village_next.text == "우편장에게 가기"
		and game.modal == null, "one tap stops the walk and restores the goal button without opening the letter")
	approach(game.village_next.get_global_rect().get_center())
	var letter_open := game.stage == "village" and is_instance_valid(game.modal) and game.modal.has_node("OpeningLetterArt")
	expect(letter_open and game.story_lines.size() == 3,
		"the first meeting with Bram immediately opens the letter illustration and its dialogue")
	if not letter_open:
		return
	var stood_at := village.hero.at
	tap(Vector2(638, 303))
	expect(game.story_index == 0, "tapping the letter illustration leaves the current line open")
	tap(game.story_copy.get_global_rect().get_center())
	expect(game.story_index == 1 and root.gui_get_focus_owner() == game.story_next,
		"tapping the dialogue body advances a line and preserves the Next focus")
	expect(Checkpoint.progress(fixture).get("opening_step", -1) == 0,
		"interrupting an unfinished letter can replay the whole conversation")
	advance(1)
	tap(game.story_copy.get_global_rect().get_center())
	expect(game.story_index == 2 and is_instance_valid(game.modal)
		and Checkpoint.progress(fixture).get("opening_step", -1) == 0,
		"tapping the final line does not dismiss the letter or advance the checkpoint")
	advance(1)
	expect(game.village == village and village.hero.at == stood_at and game.village_next.text.contains("오르")
		and village.objective_resident == 2,
		"finishing the letter returns to the same spot and points the player to Orr")
	expect(Checkpoint.progress(fixture).get("opening_step", -1) == 1, "reading the letter saves the next village objective")
	game.go("title")
	expect(game.hud.get_node("CheckpointPreview/Detail").text.contains("편지"), "the continue preview names the letter checkpoint")
	tap(root.gui_get_focus_owner().get_global_rect().get_center())
	expect(game.stage == "village" and game.village.visited[0] and game.village_next.text.contains("오르"),
		"Continue resumes after the letter")
	approach(game.village_next.get_global_rect().get_center())
	advance(1)
	expect(not game.village.visited[1] and game.village_next.text.begins_with("숲길로") and game.village.objective_resident == -1,
		"Orr unlocks the forest without requiring Mira's side conversation")
	expect(Checkpoint.progress(fixture).get("opening_step", -1) == 2, "finishing Orr's clue saves the forest departure")
	game.go("title")
	tap(root.gui_get_focus_owner().get_global_rect().get_center())
	expect(game.village_next.text.begins_with("숲길로") and game.village.visited[2], "Continue keeps the forest ready after Orr")
	tap(game.village_next.get_global_rect().get_center())
	var deadline := Time.get_ticks_msec() + 4000
	while is_instance_valid(game.modal) and game.modal.name == Game.BATTLE_PREPARATION_MODAL and Time.get_ticks_msec() < deadline:
		await process_frame
	expect(game.stage == "forest" and Checkpoint.read(fixture) == "forest", "the forest still has its normal battle checkpoint")
	advance(3)
	expect(game.modal == null and is_instance_valid(game.arena), "the regular forest introduction leads to live combat")

func check_out_of_order() -> void:
	game.go("village")
	approach(Vector2(980, 417))
	advance(1)
	expect(game.stage == "village" and game.village_next.text.contains("우편장"),
		"reading Orr first keeps Bram and the letter as the main objective")
	approach(Vector2(671, 340))
	advance(1)
	expect(game.village.visited[1] and game.village_next.text.contains("우편장"),
		"Mira's optional conversation leaves the current main task available")
	approach(game.village_next.get_global_rect().get_center())
	if game.story_lines.size() != 3:
		expect(false, "reading side conversations never replaces the letter")
		return
	advance(3)
	expect(game.village_next.text.begins_with("숲길로") and game.village.visited[1],
		"an Orr clue already read in this visit does not need to be repeated after the letter")

func check_city_wayfinding() -> void:
	game.go("fog_city", false)
	expect(game.village.objective_resident == 0 and game.objective.text.contains("로웬")
		and game.village_next.size.y >= 72.0, "the city identifies Rowen and gives its next action a large touch target")
	var upper_nameplate := Vector2(325, 222)
	tap(upper_nameplate)
	expect(game.village.resident == 0 and game.village.move_destination() == game.village.meeting_point(0),
		"the upper part of Rowen's visible nameplate opens a walk to him")
	expect(game.village_next.text == "이동 중 · 멈추기", "the city action detects a walk started from the nameplate")
	var saved := FileAccess.get_file_as_bytes(fixture)
	tap(game.village_next.get_global_rect().get_center())
	expect(game.village.resident == -1 and game.village.move_destination() == Vector2.INF
		and game.village_next.text == "등불지기 만나기" and FileAccess.get_file_as_bytes(fixture) == saved,
		"stopping short in the city restores the action without recording a testimony")
	approach(upper_nameplate)
	if not is_instance_valid(game.modal):
		return
	advance(1)
	expect(game.village.objective_resident == 1 and game.objective.text.contains("미렌"),
		"reading Rowen transfers the objective to Miren")
	game.go("title")
	tap(root.gui_get_focus_owner().get_global_rect().get_center())
	expect(game.village.objective_resident == 1 and game.village.visited[0] and game.modal == null,
		"Continue restores the marked next resident and skips the repeated arrival")
	approach(game.village_next.get_global_rect().get_center())
	advance(1)
	expect(game.village.objective_resident == 2 and game.village_next.text.contains("세라"),
		"both testimonies mark Sera as the next resident")
	approach(game.village_next.get_global_rect().get_center())
	advance(3)
	expect(game.village.objective_resident == -1 and game.village_next.text.begins_with("운하로"),
		"finishing Sera clears the resident marker and offers the canal")

func check_bell_wayfinding() -> void:
	game.go("city_return", false)
	expect(game.village.objective_resident == 0 and game.village_next.size.y >= 72.0,
		"the ledger return identifies Rowen and has a large primary touch target")
	tap(Vector2(376, 238))
	expect(game.village.resident == 0 and game.village.move_destination() == game.village.meeting_point(0),
		"Rowen's upper nameplate is a valid way to approach for delivery")
	tap(game.village_next.get_global_rect().get_center())
	expect(game.village.resident == -1 and game.village_next.text == "장부 건네기",
		"the ledger delivery can stop and resume from the same action")
	approach(game.village_next.get_global_rect().get_center())
	advance(3)
	expect(game.village.objective_resident == -1 and Checkpoint.progress(fixture).city_notes.has("returned"),
		"completing the delivery saves progress and clears the resident marker")
	approach(Vector2(506, 358))
	expect(game.story_title.text == "니아", "speaking to Nia after the delivery keeps Nia as the speaker")
	advance(1)
	tap(game.village_next.get_global_rect().get_center())
	expect(game.stage == "bell_trail" and game.village.resident_plates.size() == 3
		and game.village.objective_resident == -1 and game.village_next.size.y >= 72.0,
		"the passage has three readable plaque targets without highlighting the solution")
	var before := FileAccess.get_file_as_bytes(fixture)
	tap(Vector2(347, 220))
	expect(game.village_next.text == "장부 단서 읽기", "walking to a plaque does not replace the independent hint action")
	for _frame in 180:
		game.village._process(STEP)
	expect(game.modal == null and game.objective.text.begins_with("이 문양은")
		and FileAccess.get_file_as_bytes(fixture) == before, "the upper wrong plaque label gives a reversible mismatch")
	approach(Vector2(659, 220))
	if not is_instance_valid(game.modal):
		expect(false, "touching the upper correct plaque label opens its dialogue")
		return
	advance(2)
	expect(Checkpoint.progress(fixture).city_notes.has("crest") and game.village_next.text.begins_with("종탑 안으로"),
		"reading the matching plaque saves the tower entrance")

func check_legacy_and_replay() -> void:
	var old := ConfigFile.new()
	old.set_value("progress", "stage", "village")
	old.save(fixture)
	game.go("title")
	tap(root.gui_get_focus_owner().get_global_rect().get_center())
	expect(game.stage == "village" and game.village_next.text.contains("우편장"),
		"a legacy village checkpoint without an opening step remains playable")
	Checkpoint.save(fixture, "epilogue")
	var saved := FileAccess.get_file_as_bytes(fixture)
	game._start_replay("village")
	approach(game.village_next.get_global_rect().get_center())
	if game.story_lines.size() != 3:
		expect(false, "chapter replay opens the same three-line letter")
		return
	advance(3)
	expect(game.village_next.text.contains("오르") and FileAccess.get_file_as_bytes(fixture) == saved,
		"chapter replay can read the letter without rewriting the completed campaign save")

func approach(point: Vector2) -> void:
	tap(point)
	for _frame in 300:
		if is_instance_valid(game.modal):
			break
		game.village._process(STEP)

func advance(count: int) -> void:
	for _line in count:
		tap(game.story_next.get_global_rect().get_center())

func tap(point: Vector2, index := 0) -> void:
	for pressed in [true, false]:
		finger(point, pressed, index)

func finger(point: Vector2, pressed: bool, index := 0) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = root.get_final_transform() * point
	touch.pressed = pressed
	Input.parse_input_event(touch)
	Input.flush_buffered_events()

func expect(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failures += 1
