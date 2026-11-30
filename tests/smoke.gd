extends SceneTree

const Game = preload("res://scripts/game.gd")
const Arena = preload("res://scripts/arena.gd")
const BellAttack = preload("res://scripts/bell_attack.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Unit = preload("res://scripts/unit.gd")
const EscortWagon = preload("res://scripts/escort_wagon.gd")
const TEMP_SAVE := "user://smoke-checkpoint.cfg"
const TEMP_AUDIO := "user://smoke-audio.cfg"

var game: Game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.remove_absolute(TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_AUDIO)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = TEMP_SAVE
	game.settings_path = TEMP_AUDIO
	root.add_child(game)
	await process_frame
	var args := OS.get_cmdline_user_args()
	if "--encounter-density" in args or "--escort-war-density" in args or "--tower-lookout-density" in args or "--final-density" in args:
		if "--final-density" in args:
			check_final_density("--verify-encounter-density" in args)
		elif "--escort-war-density" in args:
			check_escort_war_density("--verify-encounter-density" in args)
		elif "--tower-lookout-density" in args:
			check_tower_lookout_density("--verify-encounter-density" in args)
		else:
			check_encounter_density()
		game.silence()
		game.queue_free()
		await create_timer(0.2).timeout
		DirAccess.remove_absolute(TEMP_SAVE)
		quit(0 if failures == 0 else 1)
		return
	expect(game.stage == "title", "launch opens title")
	expect(not game.hud.has_node("CheckpointPreview"), "a new player sees no checkpoint card")
	expect(not game.hud.has_node("StoryRecapButton"), "a new player sees no story recap")
	var start_focus := root.gui_get_focus_owner() as Button
	expect(start_focus != null and start_focus.text.begins_with("여정 시작"), "the cold title starts with a keyboard focus")
	expect(game.chapter_replay_button == null, "new players do not see the chapter replay menu")
	click(Vector2(198, 500))
	await wait_for_battle_preparation()
	expect(game.stage == "village", "start button enters village")
	if game.village == null:
		quit(1)
		return
	touch(Vector2(1068, 536))
	expect(game.village.goal.distance_to(Vector2(1068, 536)) < 2.0, "touch on the floor sets a movement goal")
	click(game.village_next.get_global_rect().get_center())
	for step in 145:
		if game.modal != null:
			break
		game.village._process(1.0 / 60.0)
	expect(game.stage == "village" and game.modal != null and game.modal.has_node("OpeningLetterArt"),
		"the first visit to Bram immediately opens the letter illustration")
	if game.modal == null:
		quit(1)
		return
	expect(not game.modal.has_node("SkipDialogue"), "first-play story keeps the original reading flow")
	var first_line := game.story_copy.text
	var letter_save := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var previous := game.modal.get_node_or_null("PreviousDialogue") as Button
	expect(previous != null and previous.disabled, "previous dialogue is disabled on the first line")
	if previous != null:
		await advance()
		expect(game.story_title.text == "레온" and game.story_photo.texture != null and game.story_counter.text == "2 / 3",
			"advancing the letter shows the next speaker and line number")
		platform_touch(previous.get_global_rect().get_center())
		expect(game.story_title.text == "우편장 브람" and game.story_copy.text == first_line and game.story_photo.texture == null
			and game.story_counter.text == "1 / 3" and previous.disabled and root.gui_get_focus_owner() == game.story_next,
			"touching Previous restores the first speaker, line and portrait with usable keyboard focus")
		expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == letter_save, "rereading dialogue does not write the checkpoint")
	await advance(3)
	expect(game.stage == "village" and game.village_next.text.contains("오르"),
		"the letter returns to Bram's place and points to Orr's path clue")
	click(game.village_next.get_global_rect().get_center())
	for step in 230:
		if game.modal != null:
			break
		game.village._process(1.0 / 60.0)
	expect(game.modal != null and not game.modal.has_node("AutoDialogue"), "Orr's single-line clue omits auto advance")
	await advance()
	expect(not game.village.visited[1] and game.village_next.text.begins_with("숲길로"),
		"Orr's clue opens the forest while Mira remains optional")
	click(game.village_next.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "forest", "departing the village opens the forest")
	if game.arena == null:
		quit(1)
		return
	await advance(3)
	game.arena.set_process(false)
	expect(Checkpoint.read(TEMP_SAVE) == "forest", "forest checkpoint is readable after second save")
	expect(game.arena.heroes.size() == 4 and game.arena.foes.size() == 3, "four-person party and first enemy group")
	expect(game.arena.heroes.all(func(unit: Unit) -> bool: return not unit.front_art.has(null) and not unit.rear_art.has(null)), "each hero has all front and rear walk, attack, and hit assets")
	expect(game.arena.foes.all(func(unit: Unit) -> bool: return unit.front_art[Unit.Pose.HIT] != null), "enemies have individual front recoil sprites")
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "stage", "boss")
	legacy.save(TEMP_SAVE + ".legacy")
	var snapshot := Checkpoint.progress(TEMP_SAVE + ".legacy")
	expect(snapshot.stage == "boss" and snapshot.prepared.is_empty() and not snapshot.chapel_ready
		and snapshot.star_progress == -1 and snapshot.archive_records.is_empty() and snapshot.final_party == "standard",
		"older saves restore with defaults for investigation and recruitment")
	DirAccess.remove_absolute(TEMP_SAVE + ".legacy")

	click_button(game.hud, "일시정지")
	expect(game.modal != null and not game.arena.is_processing(), "pause freezes the encounter")
	click_button(game.modal, "계속하기")
	expect(game.modal == null and game.arena.is_processing(), "resume unfreezes the encounter")
	game.arena.set_process(false)
	var first_foe := game.arena.foes[0]
	touch(first_foe.at - Vector2(0, 30))
	expect(game.arena.order_target == first_foe, "enemy tap locks a target")
	check_clustered_plates()
	click(game.party_buttons[2].get_global_rect().get_center())
	expect(game.arena.focus == 2, "portrait swaps active hero")
	expect(game.skill_icons[0].texture.resource_path.ends_with("/freeze.png")
		and game.skill_buttons[0].accessibility_name == "서리 매듭", "the selected companion shows the correct skill icon and accessible name")
	var spell := game.skill_buttons[0].get_global_rect().get_center()
	press_at(spell, true)
	await create_timer(0.50).timeout
	press_at(spell, false)
	expect(game.arena.range_slot == 0, "holding skill opens aim preview")
	await process_frame
	click(game.cancel_aim.get_global_rect().get_center())
	expect(game.arena.range_slot == -1, "aim can be canceled with an on-screen button")

	var before := game.arena.heroes[2].at
	click(Vector2(530, 423))
	for step in 47:
		game.arena.step(1.0 / 60.0)
	expect(game.arena.heroes[2].at.distance_to(before) > 10.0, "tap navigation moves the active ally")
	var close_foe := closest_from(game.arena.heroes[2].at)
	click(close_foe.at - Vector2(0, 34))
	click(spell)
	await process_frame
	expect(game.arena.heroes[2].cooldowns[0] > 0.0 and close_foe.frozen > 0.0, "short press casts a skill and starts its cooldown")
	expect(game.skill_tags[0].text.ends_with("초 남음") and game.skill_gauges[0].visible, "skill cooldown remains readable without opening a tooltip")
	expect(not game.combo_button.disabled, "freeze enables the combo button")
	click(game.combo_button.get_global_rect().get_center())
	expect(game.arena.linked, "combo resolves through the HUD")

	var forest_seconds := play_battle(70.0)
	expect(game.arena.won and game.arena.wave == 2, "both forest waves are clearable")
	if not game.arena.won:
		quit(1)
		return
	await create_timer(0.85).timeout
	click_button(game.modal, "숲길 조사")
	expect(game.stage == "trail", "forest victory reaches the investigation")
	if game.stage != "trail":
		quit(1)
		return
	await inspect_trail()
	click(game.trail_next.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "boss", "prepared party reaches the ruins")
	await advance(2)
	game.arena.set_process(false)
	var boss := game.arena.foes[0]
	expect(game.arena.heroes.all(func(unit: Unit) -> bool: return unit.shield == 24), "Doran's preparation gives all heroes a starting shield")
	expect(game.arena.boss_armor_multiplier() == 0.45, "Edda's preparation weakens the boss armor")
	var previous_hero_hp := game.arena.heroes[0].hp
	game.arena.heroes[0].hurt(24)
	expect(game.arena.heroes[0].hp == previous_hero_hp, "starting shield absorbs the first hit")
	boss.warning = 0.3
	boss.warning_at = game.arena.heroes[0].at
	boss.warning_radius = 100.0
	boss.warning_total = 1.7
	boss.warning_power = 20
	var initial_hp := game.arena.heroes[0].hp
	for step in 24:
		game.arena.step(1.0 / 60.0)
	expect(game.arena.heroes[0].hp < initial_hp, "a resolved danger marker damages heroes who stand inside it")
	expect(game.arena.heroes[0].pose_kind() == Unit.Pose.HIT and game.arena.heroes[0].current_pose().resource_path.ends_with("_hit.png"), "a damaging hit shows the active hero's recoil sprite")
	var boss_seconds := play_battle(105.0)
	expect(game.arena.won and boss.attacks > 0 and game.arena.boss_phase == 2, "boss can be defeated through both phases")
	expect(game.arena.foes[2].max_hp == 57, "Rian's scouting weakens the support archer")
	if not game.arena.won:
		quit(1)
		return
	await create_timer(0.85).timeout
	click_button(game.modal, "봉화로")
	expect(game.stage == "beacon", "victory reaches the beacon")
	await advance(4)
	click_button(game.modal, "타이틀로")
	expect(game.stage == "title" and Checkpoint.read(TEMP_SAVE) == "beacon", "title retains the final checkpoint")
	click_button(game.hud, "이어하기")
	expect(game.stage == "beacon", "continue opens the saved scene")
	await advance(4)
	click_button(game.modal, "안개 도시로")
	expect(game.stage == "fog_city", "beacon checkpoint can continue into chapter two")
	if game.stage != "fog_city":
		game.silence()
		await create_timer(0.2).timeout
		quit(1)
		return
	await check_city()
	await check_bell()
	await check_fortress()
	await check_chapel()
	await check_observatory()
	await check_archive()
	await check_reunion()
	await check_finale()
	await check_chapter_replay()
	game.go("boss", false)
	for unit in game.arena.heroes:
		unit.hp = 0
	game.arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	click_button(game.modal, "다시 도전")
	expect(game.stage == "boss" and game.arena.heroes[0].hp == game.arena.heroes[0].max_hp, "retry restores the party")
	expect(game.arena.preparations.size() == 3 and game.arena.heroes[0].shield == 24, "retry preserves the investigation benefits")
	await check_pair_combos()
	await check_final_formations()
	await check_audio_settings()
	await check_battle_help()
	await check_companion_skills()
	await check_combo_guide()
	await check_checkpoint_preview()
	check_battle_restart()
	await check_battle_speed()
	await check_battle_speed_shortcut()
	await check_story_recap()
	await check_paused_story_recap()
	await check_story_autoplay()
	await check_impact_warning()
	await check_warning_target_shortcut()
	await check_warning_attack_aim()
	await check_boss_target_shortcut()
	await check_boss_attack_aim_shortcut()
	await check_boss_attack_aim_drag()
	await check_battle_background_pause()
	await check_pause_title_exit()
	await check_system_back()
	await check_party_skill_readiness()
	await check_skill_effect_preview()
	await check_short_press_range_aim()
	await check_quick_heal_target()
	await check_quick_interrupt_target()
	await check_support_card_aim()
	await check_support_card_drag()
	await check_interrupt_preview()
	await check_skill_button_drag()
	await check_mobile_controls()
	await check_secondary_skill_drag()
	await check_party_impact_badges()
	await check_move_destination_marker()
	await check_battle_ground_drag()
	await check_exploration_destination()
	await check_nearest_trail_clue()
	await check_trail_assist_in_transit()
	await check_pause_checkpoint_preview()
	await check_battle_help_shortcut()
	await check_escort_blocker_display()
	await check_wagon_impact_warning()
	await check_war_opening_countdown()
	await check_bell_refuge_shortcut()
	await check_canal_seal_shortcut()
	await check_hymn_route_shortcut()
	await check_battle_replay_picker()
	await check_battle_defeat_cause()
	await check_battle_victory_exit()
	game.silence()
	await create_timer(0.2).timeout
	DirAccess.remove_absolute(TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_AUDIO)
	print("Combat simulations: forest %.1fs from first cast, boss %.1fs" % [forest_seconds, boss_seconds])
	print("Smoke checks: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)

func check_story_recap() -> void:
	var recap_save := TEMP_SAVE + ".recap"
	game.save_path = recap_save
	var cases := {"beacon": 0, "fog_city": 1, "chapter_six_end": 5, "river_waystation": 6,
		"void_gate": 7, "new_road": 7, "epilogue": 8}
	for area in cases:
		var unlocked: int = cases[area]
		var old_save := ConfigFile.new()
		old_save.set_value("progress", "stage", area)
		old_save.save(recap_save)
		var saved := FileAccess.get_file_as_bytes(recap_save)
		game.go("title")
		var opener := game.hud.get_node_or_null("StoryRecapButton") as Button
		expect((opener != null) == (unlocked > 0), "%s title offers recap only after a finished chapter" % area)
		if opener == null:
			continue
		platform_touch(opener.get_global_rect().get_center())
		var panel := game.modal.get_node_or_null("StoryRecap") if game.modal != null else null
		expect(panel != null and panel.has_node("Chapter%d" % unlocked)
			and not panel.has_node("Chapter%d" % (unlocked + 1)), "%s recap stops at the chapter boundary" % area)
		if panel == null:
			continue
		var chapter := panel.get_node("RecapChapter") as Label
		var summary := panel.get_node("RecapText") as Label
		expect(root.gui_get_focus_owner() == panel.get_node("Chapter%d" % unlocked)
			and not summary.text.is_empty() and not game.hud.visible, "%s recap opens on the latest readable chapter" % area)
		if area == "river_waystation":
			var chapter_two := panel.get_node("Chapter2") as Button
			platform_touch(chapter_two.get_global_rect().get_center())
			expect(chapter.text.contains("기억을 훔치는 사람들") and summary.text.contains("니아"),
				"touch selects an earlier chapter and updates the recap")
			press_key(KEY_DOWN)
			press_key(KEY_ENTER)
			expect(chapter.text.contains("무너진 왕실 근위대") and summary.text.contains("카인"),
				"keyboard can select and read another chapter")
			var stayed_inside := true
			for step_index in unlocked + 1:
				press_key(KEY_TAB)
				var focus := root.gui_get_focus_owner()
				stayed_inside = stayed_inside and focus != null and focus.get_parent() == panel
			expect(stayed_inside, "keyboard focus stays inside the recap")
		if area == "epilogue":
			expect(summary.text.contains("아렌") and not summary.text.contains("니아"),
				"the final recap stops before the epilogue dialogue")
		if area == "chapter_six_end":
			click_button(panel, "뒤로")
		else:
			press_key(KEY_ESCAPE)
		expect(game.modal == null and game.hud.visible and root.gui_get_focus_owner() == opener
			and FileAccess.get_file_as_bytes(recap_save) == saved,
			"%s closing the recap restores focus and preserves the older save" % area)
		if area == "river_waystation":
			click_button(game.hud, "이어하기")
			await wait_for_battle_preparation()
			expect(game.stage == area and FileAccess.get_file_as_bytes(recap_save) == saved,
				"continue still opens the same place after reading recaps without rewriting the save")
			await create_timer(0.08).timeout
	DirAccess.remove_absolute(recap_save)
	game.save_path = TEMP_SAVE
	game.go("title")

func check_paused_story_recap() -> void:
	game.go("forest", false)
	press_key(KEY_ESCAPE)
	expect(game.modal != null and not game.modal.has_node("StoryRecapButton"),
		"chapter one pause does not offer a recap")
	game.go("fog_city", false)
	var town := game.village
	click_button(game.hud, "등불지기 만나기")
	var position_before := town.hero.at
	var destination := town.goal
	press_key(KEY_ESCAPE)
	var paused := game.modal
	var opener := paused.get_node_or_null("StoryRecapButton") as Button if paused != null else null
	expect(opener != null, "chapter two offers a recap in exploration pause")
	if opener != null:
		var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
		platform_touch(opener.get_global_rect().get_center())
		var panel := game.modal.get_node_or_null("StoryRecap") if game.modal != null else null
		expect(panel != null and panel.has_node("Chapter1") and not panel.has_node("Chapter2") and not paused.visible,
			"touch opens only the completed chapter from exploration pause")
		if panel != null:
			await create_timer(0.15).timeout
			expect(game.village == town and town.hero.at == position_before and town.goal == destination
				and not town.is_processing(), "reading the recap leaves the pending walk frozen")
			click_button(panel, "뒤로")
			expect(game.modal == paused and root.gui_get_focus_owner() == opener and not town.is_processing(),
				"recap back returns focus to exploration pause")
			click_button(game.modal, "계속하기")
			expect(game.modal == null and game.village == town and town.is_processing() and town.goal == destination
				and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "exploration resumes its pending walk and preserves the save")
	game.go("memory_nave", false)
	var battle := game.arena
	battle.combo_wait = 4.0
	press_key(KEY_ESCAPE)
	paused = game.modal
	opener = paused.get_node_or_null("StoryRecapButton") as Button if paused != null else null
	expect(opener != null and paused.has_node("BattleHelpButton"), "battle pause offers both the story recap and battle help")
	if opener != null:
		for index in 8:
			if root.gui_get_focus_owner() == opener:
				break
			press_key(KEY_TAB)
		press_key(KEY_ENTER)
		var panel := game.modal.get_node_or_null("StoryRecap") if game.modal != null else null
		expect(panel != null and root.gui_get_focus_owner() == panel.get_node_or_null("Chapter3")
			and not panel.has_node("Chapter4"), "keyboard opens the latest completed chapter from battle pause")
		if panel != null:
			await create_timer(0.15).timeout
			press_key(KEY_ESCAPE)
			expect(game.modal == paused and root.gui_get_focus_owner() == opener and game.arena == battle
				and not battle.is_processing() and battle.combo_wait == 4.0, "recap Escape restores the same battle pause and cooldown")
			click_button(game.modal, "계속하기")
			expect(game.modal == null and battle.is_processing(), "the same battle resumes from pause after the recap")
	game.go("epilogue", false)
	var ending_save := FileAccess.get_file_as_bytes(TEMP_SAVE)
	game.go("title")
	click_button(game.hud, "장 다시 하기")
	var entry := game.modal.get_node("ChapterReplay/fortress_gate") as Button
	click(entry.get_global_rect().get_center())
	press_key(KEY_ESCAPE)
	paused = game.modal
	opener = paused.get_node_or_null("StoryRecapButton") as Button if paused != null else null
	expect(opener != null and game.replay_mode, "chapter replay offers a recap from pause")
	if opener != null:
		platform_touch(opener.get_global_rect().get_center())
		var panel := game.modal.get_node_or_null("StoryRecap") if game.modal != null else null
		expect(panel != null and panel.has_node("Chapter2") and not panel.has_node("Chapter3")
			and FileAccess.get_file_as_bytes(TEMP_SAVE) == ending_save,
			"chapter replay uses the active chapter boundary and preserves the ending save")
		press_key(KEY_ESCAPE)
	game.go("title")

func check_story_autoplay() -> void:
	game.go("forest")
	var battle := game.arena
	var intro := game.modal
	var automatic := intro.get_node_or_null("AutoDialogue") as Button
	var timer := intro.get_node_or_null("DialogueAutoTimer") as Timer
	expect(automatic != null and timer != null and not automatic.button_pressed and timer.is_stopped(),
		"a new multi-line dialogue offers automatic advance and starts in manual mode")
	if automatic == null or timer == null:
		return
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	platform_touch(automatic.get_global_rect().get_center())
	var first_duration := timer.wait_time
	expect(automatic.button_pressed and not timer.is_stopped() and first_duration >= 2.8,
		"touch enables auto advance with time to read the first line")
	timer.start(0.05)
	await create_timer(0.14).timeout
	expect(game.story_index == 1 and game.story_title.text == "에다" and game.story_counter.text == "2 / 3"
		and automatic.button_pressed and timer.wait_time > first_duration and not battle.is_processing(),
		"the timer renders the next speaker and allows more time for a longer line while combat stays paused")
	click_button(intro, "‹  이전")
	expect(game.story_index == 0 and not automatic.button_pressed and timer.is_stopped(),
		"going back switches to manual mode so the earlier line stays on screen")
	press_key(KEY_TAB)
	press_key(KEY_ENTER)
	expect(root.gui_get_focus_owner() == automatic and automatic.button_pressed, "keyboard can enable auto advance")
	var auto_point := automatic.get_global_rect().get_center()
	press_at(auto_point, true)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	press_at(auto_point, false)
	expect(game.story_index == 0 and not automatic.button_pressed and timer.is_stopped(),
		"leaving the app stops playback even if an Auto press is released afterwards")
	press_key(KEY_ENTER)
	timer.start(0.05)
	click(game.story_next.get_global_rect().get_center())
	expect(game.story_index == 1 and automatic.button_pressed and timer.time_left > 2.0,
		"manually advancing restarts the reading time for the newly displayed line")
	timer.start(0.05)
	for index in 2:
		var button := game.story_next if index == 0 else game.story_previous
		var down := InputEventScreenTouch.new()
		down.index = index
		down.position = button.get_global_rect().get_center()
		down.pressed = true
		root.push_input(down, true)
	for index in [1, 0]:
		var outside := Vector2(650, 410)
		var drag := InputEventScreenDrag.new()
		drag.index = index
		drag.position = outside
		root.push_input(drag, true)
		var up := InputEventScreenTouch.new()
		up.index = index
		up.position = outside
		root.push_input(up, true)
		if index == 1:
			await create_timer(0.14).timeout
			expect(game.story_index == 1 and game.modal == intro, "releasing a second finger cannot turn a held Next into Continue")
	automatic.grab_focus()
	await create_timer(0.14).timeout
	expect(game.story_index == 2 and game.story_counter.text == "3 / 3" and game.modal == intro
		and not automatic.visible and timer.is_stopped() and root.gui_get_focus_owner() == game.story_next
		and not battle.is_processing() and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"the final line stops automatically with Continue focused and battle and save untouched")
	press_key(KEY_ENTER)
	expect(game.modal == null and game.arena == battle and battle.is_processing(), "Continue starts the same battle")
	game.go("epilogue", false)
	var ending_save := FileAccess.get_file_as_bytes(TEMP_SAVE)
	game.go("title")
	click_button(game.hud, "장 다시 하기")
	click((game.modal.get_node("ChapterReplay/fortress_gate") as Button).get_global_rect().get_center())
	game.go("void_gate")
	battle = game.arena
	automatic = game.modal.get_node("AutoDialogue") as Button
	var skip := game.modal.get_node("SkipDialogue") as Button
	expect(not automatic.button_pressed and skip.visible, "replay starts in manual mode and offers both auto advance and skip")
	platform_touch(automatic.get_global_rect().get_center())
	platform_touch(skip.get_global_rect().get_center())
	await process_frame
	expect(game.modal == null and game.arena == battle and battle.is_processing()
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == ending_save, "replay skip exits once with the existing ending save while auto was active")
	game.go("title")

func check_impact_warning() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	var risk := game.hud.get_node_or_null("ImpactWarning") as Panel
	expect(risk != null and not risk.visible, "impact warning starts hidden without a threat")
	if risk == null:
		return
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var copy := risk.get_node("ImpactWarningText") as Label
	var source := risk.get_node_or_null("Source") as Label
	var lead := battle.heroes[0]
	lead.at = Vector2(600, 420)
	var first := battle.foes[0]
	first.warning = 1.5
	first.warning_at = lead.at
	first.warning_radius = 100.0
	var second := battle.foes[1]
	second.warning = 0.6
	second.warning_radius = 110.0
	second.warning_at = lead.at + Vector2(0, 78)
	battle.simulation_speed = 0.75
	game._refresh_battle()
	expect(risk.visible and copy.text == "레온 · 피격 위험 · 2.0초" and game.objective.text.begins_with("적을 누르면"),
		"the warning uses the ellipse at the selected hero and keeps the regular objective visible")
	expect(source != null and source.text == first.info.name, "only an attacker whose warning covers the hero supplies the source label")
	var first_position := first.at
	first.at = Vector2(635, 278)
	var first_plate := battle.health_plates().filter(func(plate: Dictionary) -> bool: return plate.unit == first)
	expect(first_plate.size() == 1 and not risk.get_global_rect().intersects(first_plate[0].rect),
		"the source nameplate stays visible when the attacker stands near the top of the field")
	if first_plate.size() == 1:
		click(first_plate[0].rect.get_center())
	expect(battle.order_target == first, "the relocated nameplate still selects the warned attacker")
	first.at = first_position
	second.warning_at = lead.at + Vector2(100, 0)
	game._refresh_battle()
	expect(copy.text.ends_with("0.8초"), "overlapping attacks show the one due first at the current battle speed")
	expect(source != null and source.text == second.info.name, "the earlier attack's name and countdown are displayed together")
	second.warning = 0.01
	game._refresh_battle()
	expect(copy.text.ends_with("0.1초"), "an active threat never displays zero seconds before impact")
	second.warning = 0.0
	game._refresh_battle()
	expect(risk.visible and copy.text.ends_with("2.0초"), "interrupting the earliest attack reveals the remaining danger")
	expect(source != null and source.text == first.info.name, "interrupting the earliest attacker restores the next attacker name")
	battle.heroes[1].at = Vector2(950, 435)
	click(game.party_buttons[1].get_global_rect().get_center())
	game._refresh_battle()
	expect(battle.focus == 1 and not risk.visible, "switching to a safe teammate hides the old warning")
	first.warning_at = battle.heroes[1].at
	game._refresh_battle()
	expect(risk.visible and copy.text.begins_with("리안") and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"the warning follows the newly controlled teammate without touching the save")
	battle.resolved = true
	game._refresh_battle()
	expect(not risk.visible, "resolved encounters no longer show a warning")
	await create_timer(0.12).timeout
	game.go("war_memory", false)
	battle = game.arena
	battle.set_process(false)
	risk = game.hud.get_node("ImpactWarning") as Panel
	source = risk.get_node_or_null("Source") as Label
	first = battle.foes[0]
	var half := Arena.WAR_FIELD.size.x * 0.5
	first.warning_lane = Rect2(Arena.WAR_FIELD.position, Vector2(half, Arena.WAR_FIELD.size.y))
	first.warning = 0.9
	lead = battle.heroes[battle.focus]
	lead.at = first.warning_lane.get_center()
	game._refresh_battle()
	expect(risk.visible, "the half-field attack warns the team member on the dangerous side")
	expect(source != null and source.text == "%s · 전쟁의 파동" % first.info.name, "the half-field attack adds its mechanic name to the source")
	lead.at.x = Arena.WAR_FIELD.get_center().x
	game._refresh_battle()
	expect(not risk.visible, "the exact dividing line is safe when the left half is threatened")
	await create_timer(0.12).timeout
	game.go("bell_tower", false)
	battle = game.arena
	battle.set_process(false)
	risk = game.hud.get_node("ImpactWarning") as Panel
	copy = risk.get_node("ImpactWarningText") as Label
	source = risk.get_node_or_null("Source") as Label
	lead = battle.heroes[battle.focus]
	lead.at = Vector2(640, 445)
	first = battle.foes[0]
	first.warning = 0.8
	first.warning_at = lead.at
	first.warning_radius = 65.0
	battle.bell.wait = 1.0
	game._refresh_battle()
	expect(risk.visible and copy.text.ends_with("0.8초"), "the keeper's ordinary attack is shown when it will land before the bell")
	expect(source != null and source.text == first.info.name, "the keeper's ordinary attack shows the keeper without the bell name")
	battle.bell.wait = 0.01
	game._refresh_battle()
	expect(not risk.visible, "the keeper's attack is hidden when the bell will replace it first")
	battle.step(1.0 / 60.0)
	game._refresh_battle()
	expect(first.warning == 0.0 and risk.visible and copy.text.ends_with("3.1초") and game.bell_cast_panel.visible,
		"the bell warning identifies an endangered teammate while preserving the interrupt display")
	expect(source != null and source.text == "%s · 망각의 종" % first.info.name, "an active bell instead uses the named spell and keeper")
	battle.bell.charge_left = 2.01
	game._refresh_battle()
	expect(copy.text.ends_with("2.1초") and game.bell_cast_label.text.contains("2.1초"),
		"both displays use the same countdown for the bell")
	second = battle.foes[1]
	second.warning_at = lead.at
	second.warning_radius = 32.0
	second.warning = 0.5
	game._refresh_battle()
	expect(source != null and source.text == second.info.name and copy.text.ends_with("0.5초"),
		"an ordinary strike shows its source instead of the slower bell")
	second.warning = 0.0
	lead.at = BellAttack.LIGHTS[0]
	game._refresh_battle()
	expect(not risk.visible and game.bell_cast_panel.visible, "a bright light prevents the bell warning but the cast remains visible")
	second = battle.foes[1]
	second.warning_at = lead.at
	second.warning_radius = 32.0
	second.warning = 0.8
	game._refresh_battle()
	expect(risk.visible and copy.text.ends_with("0.8초"), "another attack remains dangerous inside the light")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_warning_target_shortcut() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	var button := game.impact_warning.get_node_or_null("TargetEnemy") as Button
	expect(button != null, "the warning has a shortcut to its attack source")
	if button == null:
		return
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var lead := battle.heroes[0]
	lead.at = Vector2(558, 428)
	var first := battle.foes[0]
	var second := battle.foes[1]
	first.warning = 1.3
	first.warning_at = lead.at
	first.warning_radius = 90.0
	second.warning = 0.6
	second.warning_at = lead.at
	second.warning_radius = 80.0
	var floor := Vector2(482, 490)
	battle.order(floor)
	game._refresh_battle()
	var point := button.get_global_rect().get_center()
	var second_hp := second.hp
	platform_touch(point)
	expect(battle.order_target == second and battle.move_destination() == Vector2.INF and second.hp == second_hp,
		"touch selects the exact earlier attacker through the ordinary attack order")
	battle.order(floor)
	press_at(point, true)
	second.warning = 0.0
	game._refresh_battle()
	press_at(point, false)
	expect(battle.order_target == null and battle.move_destination() == floor,
		"an interrupted warning does not retarget to a different attacker on release")
	press_at(point, true)
	second.warning = 0.4
	game._refresh_battle()
	second.warning = 0.0
	game._refresh_battle()
	press_at(point, false)
	expect(battle.order_target == null and battle.move_destination() == floor,
		"a held press is canceled even if the original attacker becomes the warning again")
	button.grab_focus()
	press_key(KEY_ENTER)
	expect(battle.order_target == first, "a fresh keyboard action selects the newly displayed attacker")
	battle.order(floor)
	platform_finger(point, true)
	game._pause()
	expect(button.focus_mode == Control.FOCUS_NONE and not battle.is_processing(), "pause suspends the warning shortcut's keyboard focus")
	game._resume()
	battle.set_process(false)
	platform_finger(point, false)
	expect(battle.order_target == null and battle.move_destination() == floor, "a press held through pause cannot select an attacker after resume")
	battle.preview(2)
	var cooldown := lead.cooldowns[2]
	platform_touch(point)
	expect(button.disabled and battle.range_slot == 2 and lead.cooldowns[2] == cooldown and battle.move_destination() == floor,
		"support aim disables the shortcut and pressing it neither casts nor changes the current order")
	battle.range_slot = -1
	press_at(point, true)
	first.warning = 0.0
	press_at(point, false)
	game._refresh_battle()
	expect(not game.impact_warning.visible and battle.order_target == null and battle.move_destination() == floor
		and FileAccess.get_file_as_bytes(game.save_path) == saved, "an expired warning preserves the order and checkpoint even before a redraw")
	game.go("escort_bridge", false)
	battle = game.arena
	battle.set_process(false)
	var wagon_source := battle.foes[0]
	var ally_source := battle.foes[1]
	lead = battle.heroes[battle.focus]
	lead.at = battle.escort.at + Vector2(165, 0)
	wagon_source.warning = 1.2
	wagon_source.warning_at = battle.escort.at
	wagon_source.warning_radius = 75.0
	ally_source.warning = 0.7
	ally_source.warning_at = lead.at
	ally_source.warning_radius = 82.0
	battle.follow_wagon()
	game._refresh_battle()
	var wagon_button := game.wagon_impact_warning.get_node_or_null("TargetEnemy") as Button
	button = game.impact_warning.get_node_or_null("TargetEnemy") as Button
	expect(wagon_button != null and button != null and wagon_button.is_visible_in_tree() and button.is_visible_in_tree(),
		"both the wagon and companion warning expose their own shortcuts")
	if wagon_button != null and button != null:
		click(wagon_button.get_global_rect().get_center())
		expect(battle.order_target == wagon_source and not battle.escort_follow, "the wagon shortcut selects the foe threatening the wagon")
		click(button.get_global_rect().get_center())
		expect(battle.order_target == ally_source, "the companion shortcut selects its own distinct attacker")
		press_at(wagon_button.get_global_rect().get_center(), true)
		battle.select(0)
		press_at(wagon_button.get_global_rect().get_center(), false)
		expect(battle.order_target == ally_source, "changing the controlled companion cancels a pending target selection")
	await process_frame

func check_warning_attack_aim() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	battle.select(2)
	var edda := battle.heroes[battle.focus]
	edda.at = Vector2(472, 430)
	var first := battle.foes[0]
	var second := battle.foes[1]
	first.at = Vector2(731, 363)
	second.at = Vector2(623, 523)
	for foe in [first, second]:
		foe.warning_total = 1.8
		foe.warning_at = edda.at
		foe.warning_radius = 72.0
	first.warning = 0.55
	second.warning = 0.95
	battle.order_attack(second)
	battle.preview(0)
	game._refresh_battle()
	var button := game.impact_warning.get_node("TargetEnemy") as Button
	var point := button.get_global_rect().get_center()
	expect(not button.disabled and button.text == "기술 사용" and game.impact_warning_source.text == first.info.name
		and game.objective.text.contains("피격 경고"), "attack aim exposes a cast action on the displayed warning")
	press_at(point, true)
	first.warning = 0.0
	game._refresh_battle()
	press_at(point, false)
	expect(battle.range_slot == 0 and edda.cooldowns[0] == 0.0 and second.warning == 0.95,
		"a warning that changes while pressed cannot cast on the replacement enemy")
	first.warning = 0.55
	game._refresh_battle()
	platform_touch(point)
	expect(battle.range_slot == -1 and edda.cooldowns[0] > 0.0 and battle.order_target == first
		and first.frozen > 0.0 and second.warning == 0.95, "touch casts at the warning enemy instead of the previous attack target")
	edda.cooldowns[0] = 0.0
	first.frozen = 0.0
	first.warning = 0.55
	first.at = Vector2(1054, 376)
	battle.order_attack(second)
	battle.preview(0)
	game._refresh_battle()
	button.grab_focus()
	press_key(KEY_ENTER)
	expect(button.text == "사거리 밖" and battle.range_slot == 0 and edda.cooldowns[0] == 0.0
		and battle.order_target == second and game.cue_text.contains("사거리 밖"), "a distant threat keeps the skill ready")
	press_at(point, true)
	first.warning = 0.0
	press_at(point, false)
	expect(battle.range_slot == 0 and edda.cooldowns[0] == 0.0 and second.warning == 0.95,
		"an expired warning cannot redirect the cast before the next redraw")
	game.go("escort_bridge", false)
	battle = game.arena
	battle.set_process(false)
	battle.select(2)
	edda = battle.heroes[battle.focus]
	edda.at = Vector2(484, 512)
	battle.escort.at = Vector2(488, 379)
	var wagon_threat := battle.foes[0]
	var ally_threat := battle.foes[1]
	wagon_threat.at = Vector2(703, 361)
	ally_threat.at = Vector2(608, 518)
	wagon_threat.warning_at = battle.escort.at
	ally_threat.warning_at = edda.at
	for foe in battle.foes:
		foe.warning_total = 1.6
		foe.warning_radius = 62.0
	wagon_threat.warning = 1.1
	ally_threat.warning = 0.65
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	battle.preview(0)
	game._refresh_battle()
	var wagon_button := game.wagon_impact_warning.get_node("TargetEnemy") as Button
	button = game.impact_warning.get_node("TargetEnemy") as Button
	expect(wagon_button.visible and button.visible and wagon_button.text == "기술 사용" and button.text == "기술 사용",
		"separate wagon and companion warnings each show a cast action")
	platform_touch(wagon_button.get_global_rect().get_center())
	expect(wagon_threat.frozen > 0.0 and ally_threat.warning == 0.65 and battle.order_target == wagon_threat
		and FileAccess.get_file_as_bytes(game.save_path) == saved, "the wagon warning casts at its own attacker and preserves the save")
	await process_frame

func check_battle_background_pause() -> void:
	game.go("title")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(game.modal == null, "leaving the title leaves its menu in place")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	game.go("bell_tower", false)
	var battle := game.arena
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	battle.bell.charge_left = 1.8
	battle.combo_wait = 3.0
	battle.preview(0)
	game._refresh_battle()
	var cancel_point := game.cancel_aim.get_global_rect().get_center()
	press_at(cancel_point, true)
	var clock := battle.clock
	var position := battle.heroes[battle.focus].at
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var paused := game.modal
	var resume := root.gui_get_focus_owner() as Button
	expect(paused != null and paused.has_node("BackgroundPauseNotice") and resume != null and resume.text == "계속하기",
		"leaving an active battle opens the existing pause menu with Continue focused")
	press_at(cancel_point, false)
	if paused == null or resume == null:
		game.go("title")
		return
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await create_timer(0.14).timeout
	expect(game.modal == paused and game.arena == battle and not battle.is_processing()
		and battle.clock == clock and battle.combo_wait == 3.0 and battle.bell.charge_left == 1.8
		and battle.heroes[battle.focus].at == position and battle.range_slot == 0,
		"returning leaves the same battle clock, attack, position, and selected skill frozen")
	var resume_point := resume.get_global_rect().get_center()
	press_at(resume_point, true)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	press_at(resume_point, false)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(game.modal == paused and not battle.is_processing(), "a button held when leaving cannot resume the battle on release")
	platform_touch(resume_point)
	await create_timer(0.12).timeout
	expect(game.modal == null and game.arena == battle and battle.is_processing() and battle.clock > clock
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "a fresh Continue resumes the same battle without rewriting the checkpoint")
	game.battle_pause_button.grab_focus()
	var held_aim := InputEventScreenTouch.new()
	held_aim.index = 3
	held_aim.position = cancel_point
	held_aim.pressed = true
	root.push_input(held_aim, true)
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	press_key(KEY_ENTER)
	held_aim.pressed = false
	root.push_input(held_aim, true)
	expect(game.modal == null and battle.range_slot == 0, "an old HUD touch stays canceled after a separate Continue input")
	click_button(game.hud, "일시정지")
	click_button(game.modal, "전투 도움말")
	var help := game.modal
	var skills := help.get_node("BattleHelp/CompanionSkillsButton") as Button
	var skills_point := skills.get_global_rect().get_center()
	press_at(skills_point, true)
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	press_at(skills_point, false)
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	expect(game.modal == help and help.has_node("BattleHelp") and not battle.is_processing(),
		"a held nested help button cannot change the help screen on return")
	game.go("forest")
	battle = game.arena
	await advance(2)
	var intro := game.modal
	var next_point := game.story_next.get_global_rect().get_center()
	press_at(next_point, true)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	press_at(next_point, false)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(game.modal == intro and not battle.is_processing(), "leaving a battle introduction cannot complete its last line")
	game.go("void_gate", false)
	battle = game.arena
	var core := battle.foes[0]
	core.hp = floori(core.max_hp * 0.5)
	game._refresh_battle()
	click(game.final_combo_button.get_global_rect().get_center())
	var cutin := game.modal
	clock = battle.clock
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	expect(cutin != null and game.modal == cutin and not battle.is_processing(), "leaving during the final combination preserves its cut-in")
	await create_timer(1.40).timeout
	expect(game.modal != null and game.modal.has_node("BackgroundPauseNotice") and battle.final_combo_used
		and not battle.is_processing() and battle.clock == clock,
		"the final combination ends at the pause menu before combat advances")
	game.go("title")
	await create_timer(0.12).timeout

func check_pause_title_exit() -> void:
	var exit_save := TEMP_SAVE + ".title-exit"
	game.save_path = exit_save
	game.go("village", false)
	click_button(game.hud, "일시정지")
	click_button(game.modal, "타이틀로")
	expect(game.stage == "title" and game.modal == null, "ordinary exploration can return to the title directly")
	await create_timer(0.1).timeout
	game.go("boss", false)
	var saved := FileAccess.get_file_as_bytes(exit_save)
	var battle := game.arena
	battle.heroes[0].hp -= 19
	battle.combo_wait = 2.0
	battle.preview(1)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var paused := game.modal
	var opener_button := paused.get_node_or_null("SecondaryAction") as Button
	var opener_point := opener_button.get_global_rect().get_center() if opener_button != null else Vector2(525, 437)
	var default_back := quit_on_go_back
	platform_touch(opener_point)
	var confirm := game.modal
	var back := root.gui_get_focus_owner() as Button
	expect(game.stage == "boss" and confirm != null and confirm != paused and not paused.visible
		and back != null and back.text == "돌아가기", "leaving an active battle opens confirmation with cancel focused")
	if game.stage != "boss" or confirm == null or confirm == paused:
		DirAccess.remove_absolute(exit_save)
		game.save_path = TEMP_SAVE
		return
	platform_touch(opener_point)
	expect(game.stage == "boss" and game.modal == confirm, "a second tap at the pause button cannot confirm leaving")
	if game.stage != "boss" or game.modal != confirm:
		DirAccess.remove_absolute(exit_save)
		game.save_path = TEMP_SAVE
		return
	var message := confirm.get_node("DialogBody") as Label
	expect(message.text.contains("고대의 석조 유적") and message.text.contains("처음부터"),
		"battle exit names the saved encounter and explains that it restarts")
	press_key(KEY_TAB)
	var exit_action := root.gui_get_focus_owner() as Button
	expect(exit_action != null and exit_action.text == "타이틀로" and exit_action.get_parent() == confirm,
		"keyboard can reach the title action while focus stays in the confirmation")
	press_key(KEY_ESCAPE)
	var opener := root.gui_get_focus_owner() as Button
	expect(game.modal == paused and paused.has_node("BackgroundPauseNotice") and opener != null and opener.text == "타이틀로"
		and game.arena == battle and not battle.is_processing() and battle.heroes[0].hp == battle.heroes[0].max_hp - 19
		and battle.range_slot == 1 and battle.combo_wait == 2.0, "Escape restores automatic pause and the same battle state")
	platform_touch(opener.get_global_rect().get_center())
	var cancel := root.gui_get_focus_owner() as Button
	platform_touch(cancel.get_global_rect().get_center())
	expect(game.modal == paused and root.gui_get_focus_owner() == opener and FileAccess.get_file_as_bytes(exit_save) == saved,
		"touch cancel restores the exit button and leaves the checkpoint alone")
	press_key(KEY_ENTER)
	expect(not quit_on_go_back, "Android Back can dismiss the confirmation without quitting the game")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	expect(game.modal == paused and root.gui_get_focus_owner() == opener and not quit_on_go_back,
		"duplicate Android Back requests restore the pause and do not dismiss it")
	press_key(KEY_ENTER)
	press_key(KEY_TAB)
	press_key(KEY_ENTER)
	expect(game.stage == "title" and game.modal == null and quit_on_go_back == default_back
		and FileAccess.get_file_as_bytes(exit_save) == saved,
		"confirm returns to the title without changing the battle checkpoint")
	await create_timer(0.1).timeout
	click_button(game.hud, "이어하기")
	expect(game.stage == "boss" and game.arena != battle and game.arena.heroes[0].hp == game.arena.heroes[0].max_hp,
		"Continue opens the encounter from its start as described")
	await create_timer(0.1).timeout
	game.go("bell_tower", false)
	Checkpoint.save(exit_save, "fog_city")
	click_button(game.hud, "일시정지")
	click_button(game.modal, "타이틀로")
	message = game.modal.get_node("DialogBody") as Label
	expect(message.text.contains("안개 도시") and not message.text.contains("기억 종탑"),
		"exit reflects the actual older checkpoint when it differs from the active encounter")
	press_key(KEY_ESCAPE)
	DirAccess.remove_absolute(exit_save)
	click_button(game.modal, "타이틀로")
	message = game.modal.get_node("DialogBody") as Label
	expect(message.text.contains("저장 지점이 없습니다"), "exit explains when there is no checkpoint to continue")
	await create_timer(0.1).timeout
	Checkpoint.save(exit_save, "epilogue")
	saved = FileAccess.get_file_as_bytes(exit_save)
	game.go("title")
	click_button(game.hud, "장 다시 하기")
	var chapter := game.modal.get_node("ChapterReplay/fortress_gate") as Button
	click(chapter.get_global_rect().get_center())
	var town := game.village
	click_button(game.hud, "일시정지")
	paused = game.modal
	click_button(paused, "타이틀로")
	message = game.modal.get_node("DialogBody") as Label
	expect(game.replay_mode and message.text.contains("다시 하기") and message.text.contains("기존 저장"),
		"replay exploration asks before losing the replay session")
	press_key(KEY_ESCAPE)
	expect(game.modal == paused and game.village == town and not town.is_processing(), "cancel keeps replay exploration at the same pause")
	click_button(paused, "타이틀로")
	click_button(game.modal, "타이틀로")
	expect(game.stage == "title" and not game.replay_mode and FileAccess.get_file_as_bytes(exit_save) == saved,
		"confirmed replay exit retains the existing epilogue checkpoint")
	await create_timer(0.12).timeout
	DirAccess.remove_absolute(exit_save)
	game.save_path = TEMP_SAVE

func check_system_back() -> void:
	game.go("bell_tower", false)
	var battle := game.arena
	battle.set_process(false)
	battle.bell.charge_left = 1.8
	battle.preview(0)
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	expect(not quit_on_go_back, "Android Back is managed by the game instead of automatic exit")
	await system_back(true)
	expect(game.modal == null and battle.range_slot == -1, "a repeated Back cancels aim without also opening pause")
	if battle.range_slot >= 0:
		game.go("title")
		await create_timer(0.12).timeout
		return
	await system_back()
	var paused := game.modal
	var help_button := paused.get_node_or_null("BattleHelpButton") as Button if paused != null else null
	expect(help_button != null and not battle.is_processing(), "Back opens normal battle pause when there is no aim")
	if help_button == null:
		return
	click(help_button.get_global_rect().get_center())
	var help := game.modal
	var guide_button := help.get_node("BattleHelp/ComboGuideButton") as Button
	click(guide_button.get_global_rect().get_center())
	await system_back(true)
	expect(game.modal == help and root.gui_get_focus_owner() == guide_button and not battle.is_processing(),
		"duplicate Back notifications pop only the combo guide")
	await system_back()
	expect(game.modal == paused and root.gui_get_focus_owner() == help_button and battle.bell.charge_left == 1.8,
		"Back from help restores the same pause screen and frozen charge time")
	click_button(paused, "전투 다시 시작")
	await system_back()
	var focus := root.gui_get_focus_owner() as Button
	expect(game.modal == paused and focus != null and focus.text == "전투 다시 시작" and game.arena == battle,
		"Back cancels restart just like the visible return button")
	await system_back()
	expect(game.modal == null and game.arena == battle and battle.is_processing()
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "Back from pause resumes the same encounter and checkpoint")
	game.go("forest")
	battle = game.arena
	var intro := game.modal
	var automatic := intro.get_node("AutoDialogue") as Button
	automatic.button_pressed = true
	await system_back()
	expect(game.modal == intro and game.story_index == 0 and not automatic.button_pressed and not battle.is_processing(),
		"Back at the first line stops playback without starting the encounter")
	await advance()
	await system_back()
	expect(game.modal == intro and game.story_index == 0, "Back rereads the previous dialogue line")
	game.go("void_gate", false)
	battle = game.arena
	var core := battle.foes[0]
	core.hp = floori(core.max_hp * 0.5)
	game._refresh_battle()
	click(game.final_combo_button.get_global_rect().get_center())
	var cutin := game.modal
	await system_back()
	expect(cutin != null and game.modal == cutin and not battle.is_processing(), "Back leaves the final combination cut-in in place")
	await create_timer(1.35).timeout
	battle.resolved = true
	game._final_defeat()
	var defeat := game.modal
	await system_back()
	expect(game.modal == defeat and not battle.is_processing(), "Back leaves the battle result awaiting an explicit choice")
	game.go("epilogue", false)
	await create_timer(0.12).timeout
	game.go("title")
	var recap := game.hud.get_node("StoryRecapButton") as Button
	click(recap.get_global_rect().get_center())
	await system_back()
	expect(game.stage == "title" and game.modal == null and game.hud.visible and root.gui_get_focus_owner() == recap,
		"Back from the title recap returns to its button without quitting")
	click_button(game.hud, "최종전 다시 도전")
	await system_back()
	expect(game.stage == "title" and game.modal == null and is_instance_valid(game.chapter_replay_button),
		"Back from final party selection returns to the title without deploying")
	await create_timer(0.12).timeout

func system_back(repeated := false) -> void:
	while Time.get_ticks_msec() - game.last_system_back_ms < Game.SYSTEM_BACK_REPEAT_MS:
		await process_frame
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if repeated:
		await process_frame
		game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame

func check_party_skill_readiness() -> void:
	game.go("trail", false)
	expect(not game.party_buttons[0].has_node("SkillReadiness"), "trail cards continue to show investigation roles")
	await create_timer(0.12).timeout
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var edda := battle.heroes[2]
	edda.cooldowns[1] = 1.0
	game._refresh_battle()
	var card := game.party_buttons[2]
	var row := card.get_node_or_null("SkillReadiness") as Control
	expect(row != null and row.visible, "combat shows readiness before switching to a teammate")
	if row == null:
		game.go("title")
		return
	var first := row.get_node("Skill1/Text") as Label
	var second := row.get_node("Skill2/Text") as Label
	var third := row.get_node("Skill3/Text") as Label
	expect(battle.focus == 1 and first.text == "1" and second.text == "–" and third.text == "3",
		"an unselected teammate shows the prepared slots in skill button order")
	expect(card.accessibility_name.contains("서리 매듭") and not card.accessibility_name.contains("잔불 폭발"),
		"the card announces ready skill names without announcing a cooling skill as ready")
	platform_touch(second.get_global_rect().get_center())
	game._refresh_battle()
	expect(battle.focus == 2 and not game.skill_buttons[0].disabled and game.skill_buttons[1].disabled,
		"touching a status marker selects the same teammate and agrees with actionable skills")
	edda.mute_left = 1.0
	game._refresh_battle()
	var muted := row.get_node("Silenced") as Label
	expect(muted.visible and muted.text == "침묵" and not first.is_visible_in_tree() and game.skill_buttons[0].disabled,
		"silence displays a text status and blocks all displayed skills")
	var plate := first.get_parent() as Panel
	expect(first.get_combined_minimum_size().y <= plate.size.y and muted.get_combined_minimum_size().y <= row.size.y
		and not row.get_rect().intersects(game.party_stripes[2].get_rect()), "the readiness text fits clear of the selection stripe")
	battle._restore_from_hymn(edda, 10)
	game._refresh_battle()
	expect(not muted.visible and first.is_visible_in_tree() and first.text == "1" and second.text == "–",
		"clearing silence restores the actual cooldown state")
	edda.tick(1.01)
	game._refresh_battle()
	expect(second.text == "2" and not game.skill_buttons[1].disabled, "the marker becomes ready when its cooldown expires")
	edda.hurt(edda.hp)
	game._refresh_battle()
	expect(not row.visible and card.disabled and game.skill_buttons[0].disabled, "an incapacitated teammate has no ready skills")
	edda.revive(edda.at, 40)
	game._refresh_battle()
	expect(row.visible and not card.disabled and first.text == "1", "revival restores the current skill markers")
	battle.resolved = true
	game._refresh_battle()
	expect(not row.visible and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "battle completion hides readiness without saving UI state")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_skill_effect_preview() -> void:
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var yuna := battle.heroes_by_id["yuna"]
	var ally := battle.heroes_by_id["leon"]
	yuna.at = Vector2(400, 420)
	ally.at = Vector2(590, 445)
	battle.heroes[2].at = Vector2(325, 480)
	battle.heroes[3].at = Vector2(290, 460)
	ally.hp = 55
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var start := Vector2(440, 430)
	var destination := Vector2(496, 431)
	battle.preview(0)
	game._refresh_battle()
	var finger := InputEventScreenTouch.new()
	finger.position = start
	finger.pressed = true
	root.push_input(finger, true)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and ally.hp == 55,
		"starting an aimed touch previews instead of spending the skill")
	if battle.range_slot < 0:
		game.go("title")
		await create_timer(0.12).timeout
		return
	expect(battle.get("aim_cursor") == start, "the first touch sets the displayed effect center")
	game._refresh_battle()
	expect(game.objective.text == "기억의 노래 · 동료 1명 · 손을 떼어 사용",
		"the held preview names the skill and counts the teammates in range")
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = destination
	root.push_input(drag, true)
	expect(battle.get("aim_cursor") == start, "a different finger cannot move the pending preview")
	drag.index = 0
	root.push_input(drag, true)
	var target: Dictionary = battle.call("_skill_aim", yuna, yuna.info.skills[0], destination)
	expect(battle.get("aim_cursor") == destination and target.targets.has(ally) and yuna.cooldowns[0] == 0.0,
		"dragging previews the living teammates who will get the hymn")
	game._refresh_battle()
	expect(game.objective.text == "기억의 노래 · 동료 2명 · 손을 떼어 사용",
		"dragging the hymn updates the count before release")
	drag.position = Vector2(750, 440)
	root.push_input(drag, true)
	game._refresh_battle()
	expect(game.objective.text == "사거리 밖입니다. 더 가까운 위치를 고르세요." and yuna.cooldowns[0] == 0.0,
		"the held preview explains the range error before spending the skill")
	drag.position = Vector2(450, 300)
	root.push_input(drag, true)
	game._refresh_battle()
	expect(game.objective.text == "이동할 수 있는 바닥을 고르세요.",
		"the held preview distinguishes a position outside the battlefield")
	drag.position = Vector2(625, 350)
	root.push_input(drag, true)
	game._refresh_battle()
	expect(game.objective.text == "기억의 노래 · 설치 가능 · 손을 떼어 사용",
		"an empty but valid hymn keeps its own placement feedback")
	finger.position = destination
	finger.pressed = false
	root.push_input(finger, true)
	expect(battle.hymn_at == destination and ally.hp == 65 and battle.range_slot == -1,
		"releasing commits the chosen hymn location and heals the previewed teammate once")
	yuna.cooldowns[0] = 0.0
	battle.preview(0)
	game._refresh_battle()
	platform_touch(destination)
	expect(battle.range_slot == -1 and ally.hp == 75, "platform touch and its mouse emulation complete a single cast")
	yuna.cooldowns[0] = 0.0
	battle.preview(0)
	game._refresh_battle()
	var pause_point := game.battle_pause_button.get_global_rect().get_center()
	press_at(start, true)
	press_at(pause_point, false)
	expect(game.modal == null and battle.range_slot == 0 and battle.get("aim_cursor") == Vector2.INF
		and yuna.cooldowns[0] == 0.0, "a drag released over the pause button casts nothing and opens no menu")
	touch(Vector2(750, 440))
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and game.cue_text.contains("사거리 밖"),
		"releasing beyond skill distance keeps the aim and gives the normal range error")
	touch(destination)
	game._refresh_battle()
	expect(yuna.cooldowns[0] > 0.0 and not game.objective.text.contains("사거리 밖"),
		"a successful retry clears the previous cast error from the HUD")
	yuna.cooldowns[0] = 0.0
	battle.preview(0)
	game._refresh_battle()
	finger.position = start
	finger.pressed = true
	root.push_input(finger, true)
	finger.pressed = false
	finger.canceled = true
	root.push_input(finger, true)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0, "a canceled touch never casts")
	finger.canceled = false
	finger.pressed = true
	root.push_input(finger, true)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	click_button(game.modal, "계속하기")
	finger.pressed = false
	root.push_input(finger, true)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and battle.get("aim_cursor") == Vector2.INF,
		"a touch interrupted by pause cannot cast after resuming")
	battle.set_process(false)
	var guard_target := battle.heroes[3]
	guard_target.at = Vector2(450, 515)
	battle.preview(1)
	game._refresh_battle()
	press_at(start, true)
	press_at(Vector2(450, 570), false)
	expect(yuna.cooldowns[1] == 0.0 and guard_target.shield == 0, "releasing over the objective text cannot cast a support skill")
	battle.preview(0)
	game._refresh_battle()
	battle.range_slot = -1
	click(Vector2(490, 475))
	expect(battle.goal_active and battle.goal == Vector2(490, 475), "ordinary movement works as soon as the battle dismisses aim")
	battle.select(2)
	var edda := battle.heroes[battle.focus]
	edda.at = Vector2(570, 425)
	battle.foes[0].at = Vector2(900, 520)
	var foe := battle.foes[1]
	foe.at = Vector2(720, 425)
	foe.warning = 0.0
	battle.foes[2].at = Vector2(1035, 497)
	var before := foe.hp
	battle.preview(0)
	game._refresh_battle()
	var plate_point := Vector2.ZERO
	for plate in battle.health_plates():
		if plate.unit == foe:
			plate_point = plate.rect.get_center()
			break
	var hover := InputEventMouseMotion.new()
	hover.position = Vector2(480, 470)
	root.push_input(hover, true)
	game._refresh_battle()
	expect(game.objective.text == "효과 범위 안에 적이 없습니다." and edda.cooldowns[0] == 0.0,
		"an in-range attack preview explains when its area contains no enemy")
	hover.position = plate_point
	root.push_input(hover, true)
	expect(battle.get("aim_cursor") == plate_point and foe.hp == before, "mouse hover previews without a button press")
	game._refresh_battle()
	expect(game.objective.text == "서리 매듭 · 적 1명 · 공격 중단 0명 · 손을 떼어 사용",
		"the attack preview at the snapped position counts an idle enemy only as a damage target")
	press_at(plate_point, true)
	target = battle.call("_skill_aim", edda, edda.info.skills[0], plate_point)
	expect(target.center == foe.at and target.targets.has(foe) and foe.hp == before,
		"attack preview snaps from an enemy health plate to the same impact center used by casting")
	battle.cue.emit("붉은 원에서 벗어나세요.")
	press_at(plate_point, false)
	expect(foe.hp < before and foe.frozen > 0.0 and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"releasing the mouse uses the previewed attack without storing aim state")
	game._refresh_battle()
	expect(game.objective.text == "붉은 원에서 벗어나세요.", "a successful cast preserves unrelated battle notices")
	await create_timer(0.12).timeout
	game.go("void_gate", false)
	battle = game.arena
	battle.set_process(false)
	var core := battle.boss_unit()
	core.at = Vector2(838, 429)
	battle.heroes[battle.focus].at = Vector2(254, 445)
	battle._deal(core, core.max_hp)
	battle.preview(0)
	press_at(core.at, true)
	game._refresh_battle()
	expect(game.objective.text.begins_with("사거리 밖") and not game.final_combo_button.disabled,
		"live aim feedback remains visible while the final combo is ready")
	press_key(KEY_ESCAPE)
	press_at(core.at, false)
	game._refresh_battle()
	expect(game.objective.text.contains("여덟의 합동기") and game.objective.text.contains("피해를 막습니다"),
		"canceling aim restores the final combo prompt")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_skill_button_drag() -> void:
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var yuna := battle.heroes[battle.focus]
	var ally := battle.heroes_by_id["leon"]
	yuna.at = Vector2(420, 405)
	ally.at = Vector2(575, 451)
	battle.heroes[2].at = Vector2(310, 470)
	battle.heroes[3].at = Vector2(365, 505)
	ally.hp = 50
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var spell := game.skill_buttons[0].get_global_rect().get_center()
	var destination := Vector2(544, 448)
	platform_finger(spell, true)
	game.held_at -= 500
	game._process(0.0)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0, "holding the mobile skill button begins aiming")
	platform_finger(destination, true, 1)
	platform_drag(destination, 1)
	platform_finger(destination, false, 1)
	expect(battle.aim_cursor == Vector2.INF and yuna.cooldowns[0] == 0.0,
		"a second finger cannot take over the held skill")
	var other_spell := game.skill_buttons[1].get_global_rect().get_center()
	platform_finger(other_spell, true, 1)
	platform_finger(other_spell, false, 1)
	expect(battle.range_slot == 0 and yuna.cooldowns[1] == 0.0,
		"a second finger on a skill button cannot replace or use the held skill")
	platform_drag(destination)
	game._refresh_battle()
	expect(battle.aim_cursor.is_equal_approx(destination) and game.objective.text.contains("동료 1명")
		and yuna.cooldowns[0] == 0.0, "the finger that held the skill can drag its preview onto the field")
	platform_finger(destination, false)
	expect(battle.range_slot == -1 and battle.hymn_at.is_equal_approx(destination) and ally.hp == 60
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "one continuous touch casts at the previewed position exactly once")

	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(spell, true)
	game.held_at -= 500
	game._process(0.0)
	platform_drag(destination)
	platform_finger(destination, false, 0, true)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and battle.aim_cursor == Vector2.INF,
		"canceling the button drag spends no skill and retains two-step aiming")

	platform_finger(spell, true)
	game.held_at -= 500
	game._process(0.0)
	var pause_point := game.battle_pause_button.get_global_rect().get_center()
	platform_drag(pause_point)
	platform_finger(pause_point, false)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and game.modal == null,
		"releasing a button drag over another HUD button neither casts nor presses the new button")

	platform_finger(spell, true)
	game.held_at -= 500
	game._process(0.0)
	platform_drag(destination)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	click_button(game.modal, "계속하기")
	battle.set_process(false)
	platform_finger(destination, false)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and battle.aim_cursor == Vector2.INF,
		"a skill-button drag interrupted by backgrounding cannot cast on its late release")

	press_at(spell, true)
	var motion := InputEventMouseMotion.new()
	motion.position = destination
	motion.global_position = destination
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	game.held_at -= 500
	game._process(0.0)
	expect(battle.aim_cursor.is_equal_approx(destination) and yuna.cooldowns[0] == 0.0,
		"with a mouse the preview uses the current drag position when the hold threshold is reached")
	press_at(destination, false)
	expect(battle.range_slot == -1 and battle.hymn_at.is_equal_approx(destination) and ally.hp == 70,
		"the mouse can also use the skill with one continuous drag")

	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(spell, true)
	game.held_at -= 500
	game._process(0.0)
	platform_finger(spell, false)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0,
		"letting go on the skill button keeps the existing two-step aim")
	touch(destination)
	expect(battle.range_slot == -1 and ally.hp == 80, "a later battlefield tap still casts the queued skill")
	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_touch(spell)
	expect(battle.range_slot == -1 and battle.hymn_at == yuna.at and yuna.cooldowns[0] > 0.0,
		"a short tap on the same button still casts at the default target")

	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	press_at(spell, true)
	var foreign_release := InputEventMouseButton.new()
	foreign_release.button_index = MOUSE_BUTTON_LEFT
	foreign_release.position = spell
	foreign_release.global_position = spell
	foreign_release.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(foreign_release, true)
	expect(game.held_slot == 0 and yuna.cooldowns[0] == 0.0,
		"a release from a different mouse stream cannot end or quick-cast the owner's hold")
	game.held_at -= 500
	press_at(destination, false)
	expect(battle.range_slot == -1 and battle.hymn_at.is_equal_approx(destination) and yuna.cooldowns[0] > 0.0,
		"releasing after the hold threshold works before the next frame updates")

	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(spell, true)
	battle.select(2)
	game.held_at -= 500
	game._process(0.0)
	platform_drag(destination)
	platform_finger(destination, false)
	expect(battle.range_slot == -1 and battle.heroes[2].cooldowns[0] == 0.0,
		"a new controlled companion cannot inherit a hold that started on a different skill")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_mobile_controls() -> void:
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var yuna := battle.heroes_by_id["yuna"]
	yuna.at = Vector2(420, 405)
	var spell := game.skill_buttons[0].get_global_rect().get_center()
	var destination := Vector2(530, 450)
	platform_finger(spell, true)
	platform_drag(destination)
	expect(battle.range_slot == 0 and battle.aim_cursor.is_equal_approx(destination)
		and yuna.cooldowns[0] == 0.0, "dragging a skill before the hold threshold starts the preview")
	platform_finger(destination, false)
	expect(battle.range_slot == -1 and battle.hymn_at.is_equal_approx(destination)
		and yuna.cooldowns[0] > 0.0, "a fast touch drag commits the preview exactly where released")
	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(spell, true)
	platform_finger(destination, false)
	expect(battle.range_slot == -1 and battle.hymn_at.is_equal_approx(destination)
		and yuna.cooldowns[0] > 0.0, "a fast release works even if the platform coalesces the drag motions")
	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(spell, true)
	platform_drag(spell + Vector2(6, -7))
	platform_finger(spell + Vector2(6, -7), false)
	expect(battle.range_slot == -1 and battle.hymn_at.is_equal_approx(yuna.at)
		and yuna.cooldowns[0] > 0.0, "small finger drift still quick casts")
	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	var picker := game.hud.get_node_or_null("AimPicker") as Button
	expect(picker != null and picker.size.y >= 64.0, "combat offers an easy-to-reach tap aiming button")
	if picker != null:
		var point := picker.get_global_rect().get_center()
		platform_touch(point)
		platform_touch(point)
		platform_touch(spell)
		expect(battle.range_slot == -1 and yuna.cooldowns[0] > 0.0, "tapping the picker twice restores immediate casting")
		yuna.cooldowns[0] = 0.0
		game._refresh_battle()
		platform_touch(point)
		platform_touch(spell)
		expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and game.cancel_aim.visible and not picker.visible,
			"tap aiming chooses a skill without holding or spending it")
		var off_field := Vector2(20, 710)
		platform_finger(off_field, true)
		platform_finger(destination, true, 1)
		platform_finger(destination, false, 1)
		platform_finger(off_field, false)
		expect(battle.hymn_at.is_equal_approx(destination) and battle.range_slot == -1 and picker.visible,
			"a second finger can cast a tap-aimed skill and reset to quick cast")
	platform_touch(game.battle_pause_button.get_global_rect().get_center())
	var resume := root.gui_get_focus_owner() as Button
	var restart := game.modal.get_node_or_null("BattleRestartButton") as Button
	expect(resume != null and resume.text == "계속하기" and resume.size.x >= 600 and resume.size.y >= 64,
		"pause focuses the large primary resume button")
	expect(restart != null and resume != null and restart.position.y > resume.get_rect().end.y,
		"pause places the restart action away from the main action and encounter tools")
	game.go("letter", false)
	expect(game.story_next.size.y >= 64.0 and game.story_previous.size.y >= 64.0
		and not game.story_next.get_rect().intersects(game.story_previous.get_rect()), "dialogue controls have separate larger touch targets")
	game.go("title", false)
	await process_frame

func check_boss_target_shortcut() -> void:
	game.go("bell_tower", false)
	var battle := game.arena
	battle.set_process(false)
	var keeper := battle.boss_unit()
	var guard := battle.foes[1]
	keeper.at = Vector2(810, 423)
	guard.at = Vector2(814, 426)
	var shortcut := game.hud.get_node_or_null("BossTarget") as Button
	expect(shortcut != null and not shortcut.disabled, "a living boss has a target shortcut in its fixed health plate")
	if shortcut == null:
		return
	var status := shortcut.get_node("TargetStatus") as Label
	var at := shortcut.get_global_rect().get_center()
	var floor := Vector2(544, 486)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	battle.order(floor)
	platform_touch(at)
	game._refresh_battle()
	expect(battle.order_target == keeper and battle.move_destination() == Vector2.INF and status.text == "지정됨",
		"tapping the full plate targets the boss even when an add overlaps it")
	battle.order_attack(guard)
	game._refresh_battle()
	expect(status.text == "적 지정", "changing targets clears the plate's selected state")
	shortcut.grab_focus()
	press_key(KEY_ENTER)
	expect(battle.order_target == keeper, "keyboard activation uses the same attack order")
	battle.order_attack(guard)
	press_at(at, true)
	battle.select(2)
	press_at(at, false)
	expect(battle.order_target == guard, "a stale press cannot select the boss after control moves to another companion")
	battle.preview(2)
	var caster := battle.heroes[battle.focus]
	platform_touch(at)
	expect(shortcut.disabled and battle.range_slot == 2 and caster.cooldowns[2] == 0.0 and battle.order_target == guard,
		"during support aim the plate neither retargets nor casts")
	press_key(KEY_ESCAPE)
	expect(not shortcut.disabled, "leaving aim restores the plate's attack shortcut")
	press_at(at, true)
	press_key(KEY_ESCAPE)
	expect(game.modal != null and shortcut.focus_mode == Control.FOCUS_NONE, "pause keeps the boss shortcut out of modal navigation")
	if game.modal != null:
		click_button(game.modal, "계속하기")
	battle.set_process(false)
	press_at(at, false)
	expect(battle.order_target == guard, "releasing a pre-pause press leaves the earlier target")
	keeper.hp = 0
	game._refresh_battle()
	platform_touch(at)
	expect(shortcut.disabled and battle.order_target == guard and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"a defeated boss cannot be targeted and the shortcut leaves the campaign save alone")
	game.go("forest", false)
	expect(not game.hud.has_node("BossTarget"), "ordinary battles keep their original HUD without a boss plate")
	await process_frame

func check_boss_attack_aim_shortcut() -> void:
	game.go("bell_tower", false)
	var battle := game.arena
	battle.set_process(false)
	battle.select(2)
	var edda := battle.heroes[battle.focus]
	var keeper := battle.boss_unit()
	var guard := battle.foes[1]
	edda.at = Vector2(515, 429)
	keeper.at = Vector2(790, 406)
	guard.at = Vector2(817, 492)
	battle.order_attack(guard)
	var shortcut := game.hud.get_node("BossTarget") as Button
	var status := shortcut.get_node("TargetStatus") as Label
	var at := shortcut.get_global_rect().get_center()
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	expect(battle._hit_enemy(keeper.at) == guard, "the overlapping enemy is in front of the boss for normal battle taps")
	press_at(at, true)
	battle.preview(0)
	press_at(at, false)
	game._refresh_battle()
	expect(not shortcut.disabled and status.text == "기술 사용" and game.objective.text.contains("보스 체력표")
		and edda.cooldowns[0] == 0.0 and battle.order_target == guard,
		"attack aim describes the boss shortcut and ignores a press begun before aiming")
	var ground := Vector2(732, 433)
	press_at(ground, true)
	press_at(at, false)
	expect(battle.range_slot == 0 and edda.cooldowns[0] == 0.0, "dragging from the battlefield onto the shortcut does not cast")
	battle.bell.wait = 0.0
	battle._step_bell(0.01)
	platform_touch(at)
	expect(battle.order_target == keeper and keeper.frozen > 0.0 and guard.frozen == 0.0 and battle.bell.charge_left == 0.0
		and battle.range_slot == -1 and edda.cooldowns[0] > 0.0, "an aimed touch interrupts the boss at its exact position")
	edda.cooldowns[0] = 0.0
	keeper.at = Vector2(1068, 406)
	battle.order_attack(guard)
	battle.preview(0)
	game._refresh_battle()
	shortcut.grab_focus()
	press_key(KEY_ENTER)
	expect(status.text == "사거리 밖" and battle.range_slot == 0 and edda.cooldowns[0] == 0.0
		and battle.order_target == guard and game.cue_text.contains("사거리 밖"), "an out-of-range keyboard attempt leaves the skill ready")
	press_at(at, true)
	press_key(KEY_ESCAPE)
	press_at(at, false)
	expect(battle.range_slot == -1 and battle.order_target == guard and edda.cooldowns[0] == 0.0
		and FileAccess.get_file_as_bytes(game.save_path) == saved, "canceling the aim rejects a pending cast without selecting the boss")
	await process_frame

func check_boss_attack_aim_drag() -> void:
	game.go("bell_tower", false)
	var battle := game.arena
	battle.set_process(false)
	battle.select(2)
	var edda := battle.heroes[battle.focus]
	var keeper := battle.boss_unit()
	var guard := battle.foes[1]
	edda.at = Vector2(515, 429)
	keeper.at = Vector2(790, 406)
	guard.at = Vector2(817, 492)
	battle.order_attack(guard)
	battle.bell.wait = 0.0
	battle._step_bell(0.01)
	var shortcut := game.hud.get_node("BossTarget") as Button
	var plate := shortcut.get_global_rect().get_center()
	var spell := game.skill_buttons[0].get_global_rect().get_center()
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	platform_finger(spell, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(plate)
	game._refresh_battle()
	expect(battle._hit_enemy(keeper.at) == guard and battle.aim_cursor.is_equal_approx(keeper.at)
		and game.objective.text.contains("공격 중단 1명") and edda.cooldowns[0] == 0.0,
		"dragging to the boss health plate previews its exact spell and interruption without spending the skill")
	var floor := Vector2(635, 415)
	platform_drag(floor)
	expect(battle.aim_enemy == null and battle.aim_cursor.is_equal_approx(floor),
		"leaving the health plate restores battlefield aim and drops the exact boss selection")
	platform_drag(plate)
	keeper.at = Vector2(802, 399)
	game._refresh_battle()
	expect(battle.aim_cursor.is_equal_approx(keeper.at) and game.objective.text.contains("공격 중단 1명"),
		"the boss preview follows the current position while the finger holds still")
	platform_finger(plate, false)
	expect(battle.order_target == keeper and keeper.frozen > 0.0 and guard.frozen == 0.0 and battle.bell.charge_left == 0.0
		and battle.range_slot == -1 and edda.cooldowns[0] > 0.0, "releasing the skill drag casts once at the boss through an overlapping enemy")
	edda.cooldowns[0] = 0.0
	keeper.at = Vector2(1072, 412)
	battle.order_attack(guard)
	game._refresh_battle()
	platform_finger(spell, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(plate)
	game._refresh_battle()
	expect(game.objective.text.contains("사거리 밖"), "dragging to an out-of-range boss previews the range error")
	platform_finger(plate, false)
	expect(battle.range_slot == 0 and edda.cooldowns[0] == 0.0 and battle.order_target == guard,
		"releasing on an out-of-range boss keeps aim and the old order")
	keeper.at = Vector2(790, 406)
	platform_finger(spell, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(plate)
	press_key(KEY_ESCAPE)
	platform_finger(plate, false)
	expect(battle.range_slot == -1 and edda.cooldowns[0] == 0.0 and battle.order_target == guard
		and FileAccess.get_file_as_bytes(game.save_path) == saved, "a drag canceled before release cannot cast or select the boss")
	var support := game.skill_buttons[2].get_global_rect().get_center()
	platform_finger(support, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(plate)
	platform_finger(plate, false)
	expect(battle.range_slot == 2 and edda.cooldowns[2] == 0.0 and battle.order_target == guard,
		"a support skill released on the boss health plate stays in aim")
	battle.range_slot = -1
	press_at(spell, true)
	var motion := InputEventMouseMotion.new()
	motion.position = plate
	motion.global_position = plate
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	game.held_at -= 500
	game._arm_skill_hold()
	press_at(plate, false)
	expect(battle.range_slot == -1 and battle.order_target == keeper and edda.cooldowns[0] > 0.0,
		"mouse drag can also cast on the boss from its health plate")
	edda.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(spell, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(plate)
	keeper.hp = 0
	game._refresh_battle()
	platform_finger(plate, false)
	expect(battle.range_slot == 0 and battle.aim_enemy == null and edda.cooldowns[0] == 0.0,
		"a boss defeated while dragging cannot consume the held skill")
	await process_frame

func check_short_press_range_aim() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	battle.select(2)
	var edda := battle.heroes_by_id["edda"]
	var nearby := battle.foes[0]
	var distant := battle.foes[1]
	edda.at = Vector2(470, 454)
	nearby.at = Vector2(664, 407)
	distant.at = Vector2(990, 367)
	battle.order_attack(distant)
	game._refresh_battle()
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var original_hp := distant.hp
	platform_touch(game.skill_buttons[0].get_global_rect().get_center())
	game._refresh_battle()
	expect(battle.range_slot == 0 and game.aim_surface.visible and game.cancel_aim.visible
		and game.objective.text.contains("사거리 밖") and game.skill_tags[0].text == "조준 중",
		"a short touch on an out-of-range target opens aim and labels the selected skill")
	expect(battle.order_target == distant and distant.hp == original_hp and edda.cooldowns[0] == 0.0,
		"opening aim preserves the previous attack order and spends no skill")
	if battle.range_slot == 0:
		touch(distant.at)
		expect(battle.range_slot == 0 and distant.hp == original_hp and edda.cooldowns[0] == 0.0,
			"an aimed release beyond reach leaves the skill ready")
		platform_touch(nearby.at)
		expect(battle.range_slot == -1 and nearby.frozen > 0.0 and edda.cooldowns[0] > 0.0
			and distant.frozen == 0.0 and not game.cue_is_cast_error, "touching a reachable target completes the redirected cast once")
	battle.order_attack(nearby)
	click(game.skill_buttons[1].get_global_rect().get_center())
	expect(battle.range_slot == -1 and edda.cooldowns[1] > 0.0, "a short click with a reachable target still casts immediately")
	edda.cooldowns[0] = 0.0
	edda.cooldowns[1] = 0.0
	game._refresh_battle()
	var hp_before_switch := nearby.hp
	platform_touch(game.aim_picker.get_global_rect().get_center())
	platform_touch(game.skill_buttons[0].get_global_rect().get_center())
	platform_touch(game.skill_buttons[1].get_global_rect().get_center())
	expect(battle.range_slot == 1 and edda.cooldowns[0] == 0.0 and edda.cooldowns[1] == 0.0
		and nearby.hp == hp_before_switch and battle.order_target == nearby,
		"touching another skill while aiming changes the preview without spending a skill")
	press_key(KEY_1)
	expect(battle.range_slot == 0 and edda.cooldowns[0] == 0.0 and nearby.hp == hp_before_switch,
		"number keys switch an active aim without firing")
	if battle.range_slot == 0:
		platform_touch(nearby.at)
		expect(battle.range_slot == -1 and edda.cooldowns[0] > 0.0 and edda.cooldowns[1] == 0.0,
			"tapping the target spends only the newly aimed skill")
	if battle.range_slot >= 0:
		press_key(KEY_ESCAPE)
	edda.cooldowns[1] = 0.0
	battle.order_attack(distant)
	press_key(KEY_2)
	expect(battle.range_slot == 1 and edda.cooldowns[1] == 0.0, "the numbered keyboard shortcut opens the same aim on a range miss")
	if battle.range_slot == 1:
		press_key(KEY_ESCAPE)
		expect(game.modal == null and battle.range_slot == -1 and battle.order_target == distant,
			"Escape cancels the aim and keeps the previous target")
	edda.cooldowns[1] = 2.0
	press_key(KEY_2)
	expect(battle.range_slot == -1 and edda.cooldowns[1] == 2.0, "a skill on cooldown cannot open the fallback aim")
	edda.cooldowns[1] = 0.0
	for foe in battle.foes:
		foe.hp = 0
	press_key(KEY_2)
	expect(battle.range_slot == -1 and game.cue_text.contains("스킬을 쓸 적이 필요합니다")
		and FileAccess.get_file_as_bytes(game.save_path) == saved, "a missing enemy keeps the normal message and the original save")
	await process_frame

func check_quick_heal_target() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	var doran := battle.heroes_by_id["doran"]
	var leon := battle.heroes_by_id["leon"]
	var rian := battle.heroes_by_id["rian"]
	var edda := battle.heroes_by_id["edda"]
	battle.select(3)
	doran.at = Vector2(440, 458)
	leon.at = Vector2(648, 458)
	rian.at = Vector2(718, 475)
	edda.at = Vector2(215, 383)
	doran.hp = 140
	leon.hp = 29
	rian.hp = 69
	edda.hp = 4
	var enemy := battle.foes[0]
	battle.order_attack(enemy)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game._refresh_battle()
	var skill_at := game.skill_buttons[1].get_global_rect().get_center()
	platform_touch(skill_at)
	expect(leon.hp == 71 and rian.hp == rian.max_hp and doran.hp == 140 and edda.hp == 4,
		"quick healing centers on the most injured reachable ally and heals others inside that area")
	expect(doran.cooldowns[1] > 0.0 and battle.order_target == enemy,
		"quick healing consumes one use and keeps the attack order")
	var recoveries := battle.effects.filter(func(effect: Dictionary) -> bool:
		return effect.kind == "number" and effect.copy.begins_with("+")).map(func(effect: Dictionary) -> String: return effect.copy)
	expect(recoveries == ["+42", "+25"], "healing shows the actual recoveries including a partial heal capped by full health")
	doran.cooldowns[1] = 0.0
	doran.hp = doran.max_hp - 1
	leon.hp = leon.max_hp
	rian.hp = rian.max_hp
	edda.hp = 0
	press_key(KEY_2)
	expect(doran.hp == doran.max_hp and doran.cooldowns[1] > 0.0, "the numbered shortcut can still heal Doran himself")
	doran.cooldowns[1] = 0.0
	press_key(KEY_2)
	expect(doran.cooldowns[1] == 0.0 and battle.range_slot == -1 and game.cue_text.contains("회복이 필요한 동료"),
		"with full-health or incapacitated allies quick healing does not spend cooldown")
	edda.hp = 7
	edda.at = Vector2(192, 449)
	press_key(KEY_2)
	expect(edda.hp == 49 and doran.cooldowns[1] > 0.0 and battle.range_slot == -1,
		"the quick heal uses the edge of its effect to reach the distant ally")
	doran.cooldowns[1] = 0.0
	edda.at = Vector2(40, 449)
	press_key(KEY_2)
	expect(edda.hp == 49 and doran.cooldowns[1] == 0.0 and battle.range_slot == -1
		and game.cue_text.contains("더 가까이"), "a heal that cannot reach leaves movement available and preserves cooldown")
	doran.cooldowns[1] = 0.0
	doran.hp = 140
	leon.hp = 10
	battle.preview(1)
	platform_touch(Vector2(456, 458))
	expect(doran.hp == doran.max_hp and leon.hp == 10 and battle.order_target == enemy
		and FileAccess.get_file_as_bytes(game.save_path) == saved, "manual aim honors the chosen area and leaves the checkpoint alone")
	doran.cooldowns[1] = 0.0
	doran.hp = floori(doran.max_hp * 0.5)
	leon.hp = floori(leon.max_hp * 0.5)
	edda.hp = edda.max_hp
	press_key(KEY_2)
	expect(doran.hp == 120 and leon.hp == 63, "equal health fractions favor the closer reachable recipient")
	await process_frame

func check_quick_interrupt_target() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	battle.select(2)
	var edda := battle.heroes[battle.focus]
	var idle := battle.foes[0]
	var fast := battle.foes[1]
	var slow := battle.foes[2]
	edda.at = Vector2(472, 430)
	idle.at = Vector2(533, 432)
	fast.at = Vector2(770, 345)
	slow.at = Vector2(665, 540)
	for attacker in [fast, slow]:
		attacker.warning_total = 2.0
		attacker.warning_at = edda.at
		attacker.warning_radius = 72.0
	fast.warning = 0.4
	slow.warning = 1.2
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var frost := game.skill_buttons[0].get_global_rect().get_center()
	platform_touch(frost)
	expect(battle.order_target == fast and fast.warning == 0.0 and fast.frozen > 0.0
		and slow.warning == 1.2 and idle.frozen == 0.0, "quick frost chooses the earliest reachable warning over a nearer idle enemy")
	edda.cooldowns[0] = 0.0
	battle.order_target = null
	fast.frozen = 0.0
	fast.at = Vector2(1068, 345)
	fast.warning = 0.3
	press_key(KEY_1)
	expect(battle.order_target == slow and slow.warning == 0.0 and fast.warning == 0.3,
		"the numbered shortcut skips an earlier warning that is beyond range")
	edda.cooldowns[0] = 0.0
	fast.at = Vector2(770, 345)
	battle.order_attack(idle)
	platform_touch(frost)
	expect(battle.order_target == idle and idle.frozen > 0.0 and fast.warning == 0.3,
		"a player-selected enemy takes priority over an enemy preparing an attack")
	edda.cooldowns[0] = 0.0
	battle.order_target = null
	fast.warning = 0.0
	press_key(KEY_1)
	expect(battle.order_target == idle and edda.cooldowns[0] > 0.0 and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"without a warning quick frost still hits the nearest enemy")
	game.go("bell_tower", false)
	battle = game.arena
	battle.set_process(false)
	battle.select(2)
	battle.heroes[battle.focus].at = Vector2(451, 431)
	var keeper := battle.foes[0]
	keeper.at = Vector2(738, 385)
	battle.foes[1].at = Vector2(531, 441)
	battle.bell.wait = 0.0
	battle._step_bell(0.01)
	press_key(KEY_1)
	expect(battle.order_target == keeper and battle.bell.charge_left == 0.0 and interrupted_units(battle) == [keeper],
		"quick frost can target the active bell cast even without an ordinary warning")
	game.go("beacon_platform", false)
	battle = game.arena
	battle.set_process(false)
	var tio := battle.heroes_by_id["tio"]
	var guardian := battle.foes[0]
	var guard := battle.foes[1]
	tio.at = Vector2(470, 433)
	guardian.at = Vector2(744, 420)
	guardian.attacks = 1
	guard.at = Vector2(540, 489)
	for attacker in [guardian, guard]:
		attacker.warning_total = 1.6
		attacker.warning_at = tio.at
		attacker.warning_radius = 72.0
	guardian.warning = 0.5
	guard.warning = 1.0
	platform_touch(game.skill_buttons[0].get_global_rect().get_center())
	expect(battle.order_target == guardian and guardian.warning == 0.0 and guard.warning == 1.0,
		"quick device activation chooses the earlier warning instead of the nearer enemy")
	tio.cooldowns[0] = 0.0
	battle.order_target = null
	guardian.warning = 1.0
	platform_touch(game.skill_buttons[0].get_global_rect().get_center())
	expect(battle.order_target == guard and guard.warning == 0.0 and guardian.warning == 1.0,
		"quick device activation prefers the closer enemy when warnings are equally urgent")
	tio.cooldowns[0] = 0.0
	battle.order_target = null
	guardian.attacks = 2
	var before := guard.hp
	battle.preview(0)
	platform_touch(guard.at)
	expect(guard.hp < before and guardian.warning == 1.0 and battle.range_slot == -1,
		"directly aimed device placement follows the chosen point even during a starfall")
	await process_frame

func check_support_card_aim() -> void:
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var yuna := battle.heroes_by_id["yuna"]
	var leon := battle.heroes[0]
	var edda := battle.heroes[2]
	yuna.at = Vector2(447, 443)
	leon.at = Vector2(640, 458)
	edda.at = Vector2(924, 460)
	leon.hp = 52
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var leon_card := game.party_buttons[0]
	var edda_card := game.party_buttons[2]
	var leon_at := leon_card.get_global_rect().get_center()
	var edda_at := edda_card.get_global_rect().get_center()
	battle.preview(0)
	game._refresh_battle()
	var mark := leon_card.get_node_or_null("SupportTarget") as Control
	var distant := edda_card.get_node_or_null("SupportTarget") as Control
	expect(mark != null and mark.visible and distant != null and not distant.visible and game.objective.text.contains("동료 카드"),
		"support aim highlights reachable allies and explains the card action")
	platform_touch(edda_at)
	expect(battle.focus == 1 and battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and game.cue_text.contains("사거리 밖"),
		"an out-of-range card keeps aim and provides range feedback instead of switching")
	battle.select(1)
	battle.preview(0)
	platform_touch(leon_at)
	expect(battle.hymn_at.is_equal_approx(leon.at) and leon.hp == 62 and yuna.cooldowns[0] > 0.0
		and battle.focus == 1 and battle.range_slot == -1 and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"one tap on a reachable card places the hymn at its ally without switching or saving")
	yuna.cooldowns[0] = 0.0
	battle.select(1)
	press_at(leon_at, true)
	battle.preview(0)
	press_at(leon_at, false)
	expect(battle.focus == 0 and battle.range_slot == -1 and yuna.cooldowns[0] == 0.0,
		"a card held before entering aim still changes companions")
	battle.select(1)
	battle.preview(0)
	press_at(leon_at, true)
	press_key(KEY_ESCAPE)
	press_at(leon_at, false)
	expect(battle.focus == 1 and battle.range_slot == -1 and yuna.cooldowns[0] == 0.0,
		"canceling aim clears a pending support-card press")
	game.go("forest", false)
	battle = game.arena
	battle.set_process(false)
	battle.select(3)
	var doran := battle.heroes[battle.focus]
	doran.at = Vector2(440, 450)
	leon = battle.heroes[0]
	leon.at = Vector2(610, 409)
	leon.hp = 21
	var enemy := battle.foes[0]
	enemy.at = Vector2(655, 512)
	battle.order_attack(enemy)
	battle.preview(1)
	platform_touch(game.party_buttons[0].get_global_rect().get_center())
	expect(leon.hp == 63 and doran.cooldowns[1] > 0.0 and battle.focus == 3 and battle.order_target == enemy,
		"a recovery card targets the ally's location through overlapping enemies")
	doran.cooldowns[1] = 0.0
	battle.select(3)
	battle.preview(1)
	battle.aim_cursor = Vector2(610, 419)
	expect(battle.aim_feedback().contains("레온 체력 +42") and battle.cast(1, battle.aim_cursor) and leon.hp == 105,
		"ground aim and recovery use the chosen position even inside an enemy sprite")
	battle.select(3)
	battle.preview(2)
	game.party_buttons[0].grab_focus()
	press_key(KEY_ENTER)
	expect(leon.shield == 38 and doran.cooldowns[2] > 0.0 and battle.focus == 3,
		"keyboard activation of a card can place an aimed shield on an ally")
	await process_frame

func check_support_card_drag() -> void:
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var yuna := battle.heroes_by_id["yuna"]
	var leon := battle.heroes[0]
	var edda := battle.heroes[2]
	yuna.at = Vector2(447, 443)
	leon.at = Vector2(627, 451)
	edda.at = Vector2(921, 460)
	leon.hp = 52
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var skill_at := game.skill_buttons[0].get_global_rect().get_center()
	var leon_card := game.party_buttons[0].get_global_rect().get_center()
	var edda_card := game.party_buttons[2].get_global_rect().get_center()
	platform_finger(skill_at, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(leon_card)
	game._refresh_battle()
	expect(battle.aim_cursor.is_equal_approx(leon.at) and game.objective.text.contains("손을 떼어 사용")
		and yuna.cooldowns[0] == 0.0 and leon.hp == 52, "dragging the hymn button onto a card previews that ally's area")
	leon.at += Vector2(22, -8)
	game._refresh_battle()
	expect(battle.aim_cursor.is_equal_approx(leon.at), "the card preview follows the ally while the finger holds still")
	platform_finger(leon_card, false)
	expect(battle.hymn_at.is_equal_approx(leon.at) and battle.focus == 1 and battle.range_slot == -1
		and yuna.cooldowns[0] > 0.0 and leon.hp == 62 and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"releasing the same touch casts once at the current ally position")
	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(skill_at, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(edda_card)
	game._refresh_battle()
	expect(game.objective.text.contains("사거리 밖"), "hovering a distant card gives the range error before release")
	platform_finger(edda_card, false)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and battle.focus == 1,
		"releasing a distant card keeps the pending aim and the caster")
	platform_finger(skill_at, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(leon_card)
	platform_finger(leon_card, false, 0, true)
	expect(battle.range_slot == 0 and yuna.cooldowns[0] == 0.0 and leon.hp == 62,
		"canceling the finger over a support card spends nothing")
	press_at(skill_at, true)
	var motion := InputEventMouseMotion.new()
	motion.position = leon_card
	motion.global_position = leon_card
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	game.held_at -= 500
	game._arm_skill_hold()
	press_at(leon_card, false)
	expect(battle.range_slot == -1 and yuna.cooldowns[0] > 0.0 and leon.hp == 72,
		"one mouse drag from the skill button casts support on the card")
	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(skill_at, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(leon_card)
	leon.hp = 0
	game._refresh_battle()
	platform_finger(leon_card, false)
	expect(battle.aim_cursor == Vector2.INF and battle.range_slot == 0 and yuna.cooldowns[0] == 0.0,
		"an ally who falls before release has no support-card destination")
	battle.range_slot = -1
	battle.select(2)
	game._refresh_battle()
	platform_finger(skill_at, true)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_drag(leon_card)
	platform_finger(leon_card, false)
	expect(battle.range_slot == 0 and battle.focus == 2 and edda.cooldowns[0] == 0.0,
		"an attack skill released over a friendly card stays in aim")
	await process_frame

func check_interrupt_preview() -> void:
	game.go("beacon_platform", false)
	var battle := game.arena
	battle.set_process(false)
	var tio := battle.heroes_by_id["tio"]
	var guardian := battle.foes[0]
	var bystander := battle.foes[1]
	var distant := battle.foes[2]
	tio.at = Vector2(478, 431)
	guardian.at = Vector2(620, 430)
	bystander.at = Vector2(673, 454)
	distant.at = Vector2(921, 488)
	guardian.warning = 1.2
	distant.warning = 0.8
	battle.preview(0)
	press_at(guardian.at, true)
	game._refresh_battle()
	expect(game.objective.text.contains("적 2명 · 공격 중단 1명") and guardian.warning == 1.2 and tio.cooldowns[0] == 0.0,
		"aiming the device separates a charging foe from a bystander without spending the skill")
	expect(interrupted_units(battle).is_empty(), "the aim preview does not show an actual interruption badge")
	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(756, 466)
	root.push_input(drag, true)
	game._refresh_battle()
	expect(game.objective.text.contains("적 1명 · 공격 중단 0명"), "moving the aim off the charging foe updates the interruption count")
	drag.position = Vector2(1020, 510)
	root.push_input(drag, true)
	game._refresh_battle()
	expect(game.objective.text.begins_with("사거리 밖"), "an out-of-range aim shows the normal error instead of predicting interruptions")
	drag.position = guardian.at
	root.push_input(drag, true)
	bystander.warning = 0.9
	game._refresh_battle()
	expect(game.objective.text.contains("적 2명 · 공격 중단 2명"), "a second enemy beginning a windup updates the held preview")
	press_at(guardian.at, false)
	game._refresh_battle()
	expect(guardian.warning == 0.0 and bystander.warning == 0.0 and distant.warning == 0.8 and tio.cooldowns[0] > 0.0
		and not game.objective.text.contains("공격 중단 2명"), "releasing cancels both predicted windups and leaves the distant warning")
	expect(interrupted_units(battle) == [guardian, bystander], "the device marks each interrupted enemy and skips the distant attacker")
	battle._age_effects(1.15)
	guardian.warning = 0.6
	tio.cooldowns[0] = 0.0
	battle.cast(0, guardian.at)
	battle._age_effects(0.35)
	expect(interrupted_units(battle) == [guardian], "a second interruption refreshes that enemy's badge without duplicating it")
	battle._age_effects(2.0)
	expect(interrupted_units(battle).is_empty(), "interruption badges expire with the other battle effects")
	tio.cooldowns[0] = 0.0
	battle.cast(0, guardian.at)
	expect(interrupted_units(battle).is_empty(), "hitting idle enemies with the device does not mark an interruption")
	guardian.warning = 1.0
	battle.select(0)
	battle.heroes[0].at = Vector2(570, 430)
	battle.preview(1)
	battle.aim_cursor = guardian.at
	game._refresh_battle()
	expect(game.objective.text.contains("적 ") and not game.objective.text.contains("공격 중단"), "a normal attack aim keeps only its target count")
	game.go("bell_tower", false)
	battle = game.arena
	battle.set_process(false)
	battle.select(2)
	var edda := battle.heroes[battle.focus]
	var keeper := battle.foes[0]
	edda.at = Vector2(490, 421)
	keeper.at = Vector2(705, 424)
	battle.bell.wait = 0.0
	battle._step_bell(1.0 / 60.0)
	battle._deal(keeper, 1)
	expect(interrupted_units(battle).is_empty(), "a hit that leaves the bell charging does not show an interruption badge")
	battle.preview(0)
	press_at(keeper.at, true)
	game._refresh_battle()
	expect(keeper.warning == 0.0 and game.objective.text.contains("공격 중단 1명") and battle.bell.charge_left > 0.0,
		"the frost preview includes an active bell cast with no ordinary enemy warning")
	press_at(keeper.at, false)
	expect(keeper.frozen > 0.0 and battle.bell.charge_left == 0.0, "releasing frost cancels the predicted bell cast")
	expect(interrupted_units(battle) == [keeper], "canceling the bell shows a badge only over its keeper")
	battle._age_effects(2.0)
	keeper.frozen = 0.0
	battle.bell.wait = 0.0
	battle._step_bell(1.0 / 60.0)
	battle._deal(keeper, BellAttack.INTERRUPT_DAMAGE)
	expect(battle.bell.charge_left == 0.0 and interrupted_units(battle) == [keeper],
		"meeting the bell's damage threshold shows the same interruption badge")
	await process_frame

func interrupted_units(battle: Arena) -> Array:
	return battle.effects.filter(func(effect: Dictionary) -> bool: return effect.kind == "interrupt").map(
		func(effect: Dictionary) -> Unit: return effect.unit)

func check_secondary_skill_drag() -> void:
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var yuna := battle.heroes[1]
	var ally := battle.heroes[0]
	yuna.at = Vector2(420, 405)
	ally.at = Vector2(575, 451)
	ally.hp = 50
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var spell := game.skill_buttons[0].get_global_rect().get_center()
	var parked := Vector2(360, 405)
	var destination := Vector2(544, 448)
	platform_finger(parked, true)
	platform_finger(spell, true, 3)
	platform_drag(destination, 3)
	expect(battle.range_slot == 0 and battle.aim_cursor.is_equal_approx(destination) and yuna.cooldowns[0] == 0.0,
		"a skill-button drag can start with a different finger already on the battlefield")
	var other_spell := game.skill_buttons[1].get_global_rect().get_center()
	platform_finger(other_spell, true, 2)
	platform_finger(other_spell, false, 2)
	platform_drag(Vector2(460, 430))
	platform_finger(parked, false)
	platform_finger(other_spell, true, 2)
	platform_finger(other_spell, false, 2)
	expect(battle.range_slot == 0 and battle.aim_cursor.is_equal_approx(destination)
		and yuna.cooldowns[0] == 0.0 and yuna.cooldowns[1] == 0.0,
		"other fingers cannot aim or cast for the finger that started the skill")
	platform_finger(destination, false, 3)
	expect(battle.range_slot == -1 and battle.hymn_at.is_equal_approx(destination) and ally.hp == 60
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"the skill finger can cast just once after the first finger has lifted")

	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(parked, true)
	platform_finger(spell, true, 3)
	game.held_at -= 500
	platform_drag(destination, 3)
	platform_finger(destination, false, 3)
	expect(battle.range_slot == -1 and ally.hp == 70 and yuna.cooldowns[0] > 0.0,
		"the native skill finger can cast before a frame update while the first finger is still down")
	platform_finger(parked, false)

	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	platform_finger(parked, true)
	platform_finger(spell, true, 3)
	game.held_at -= 500
	game._process(0.0)
	platform_drag(destination, 3)
	platform_finger(destination, false, 3, true)
	platform_finger(parked, false)
	expect(battle.range_slot == 0 and battle.aim_cursor == Vector2.INF and yuna.cooldowns[0] == 0.0,
		"canceling the skill finger leaves two-step aiming without spending a skill")
	game._cancel_preview()
	var portrait := game.party_buttons[2].get_global_rect().get_center()
	platform_finger(portrait, true)
	platform_finger(spell, true, 3)
	game.held_at -= 500
	game._process(0.0)
	platform_drag(destination, 3)
	click(portrait)
	expect(battle.focus == 1 and battle.range_slot == 0 and battle.aim_cursor.is_equal_approx(destination),
		"a foreign mouse release cannot complete an earlier portrait press")
	platform_drag(parked)
	platform_finger(parked, false)
	expect(battle.focus == 1 and battle.range_slot == 0 and battle.aim_cursor.is_equal_approx(destination),
		"dragging an earlier portrait press off the button cancels the portrait tap without changing aim")
	platform_finger(destination, false, 3, true)
	game._cancel_preview()
	platform_finger(portrait, true)
	platform_finger(spell, true, 3)
	game.held_at -= 500
	game._process(0.0)
	platform_drag(destination, 3)
	platform_finger(portrait, false)
	platform_finger(destination, false, 3)
	expect(battle.focus == 2 and battle.range_slot == -1 and yuna.cooldowns[0] == 0.0
		and battle.heroes[2].cooldowns[0] == 0.0,
		"an already-pressed portrait can switch companions and cancel the other finger's aim")
	platform_touch(game.party_buttons[1].get_global_rect().get_center())
	game._refresh_battle()
	platform_finger(parked, true)
	platform_finger(spell, true, 3)
	platform_finger(spell, false, 3)
	platform_finger(parked, false)
	expect(battle.focus == 1 and battle.range_slot == -1 and battle.hymn_at == yuna.at and yuna.cooldowns[0] > 0.0,
		"a short skill tap still uses the default location while another finger is down")

	yuna.cooldowns[0] = 0.0
	game._refresh_battle()
	var pause_point := game.battle_pause_button.get_global_rect().get_center()
	platform_finger(pause_point, true)
	platform_finger(spell, true, 3)
	game.held_at -= 500
	game._process(0.0)
	platform_finger(pause_point, false)
	click_button(game.modal, "계속하기")
	battle.set_process(false)
	press_at(other_spell, true)
	platform_finger(spell, false, 3)
	press_at(other_spell, false)
	expect(game.modal == null and battle.range_slot == 1 and yuna.cooldowns[1] == 0.0 and yuna.cooldowns[0] == 0.0,
		"an old touch canceled by pause cannot cast or disturb a newer aim selection")
	game._refresh_battle()
	platform_finger(parked, true)
	platform_finger(spell, true, 2)
	game.held_at -= 500
	game._process(0.0)
	platform_drag(destination, 2)
	platform_finger(destination, false, 2)
	platform_finger(parked, false)
	expect(yuna.cooldowns[0] > 0.0 and battle.hymn_at.is_equal_approx(destination),
		"a canceled button can accept another native hold after its old finger lifts during a newer press")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_party_impact_badges() -> void:
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var cards := game.party_buttons
	var leon_badge := cards[0].get_node_or_null("ImpactBadge") as Panel
	var edda_badge := cards[2].get_node_or_null("ImpactBadge") as Panel
	expect(leon_badge != null and edda_badge != null and not leon_badge.visible and not edda_badge.visible,
		"combat cards start with their impact badges hidden")
	if leon_badge == null or edda_badge == null:
		game.go("title")
		await create_timer(0.12).timeout
		return
	battle.heroes[0].at = Vector2(540, 410)
	battle.heroes[1].at = Vector2(390, 430)
	battle.heroes[2].at = Vector2(710, 460)
	var first := battle.foes[0]
	first.warning = 1.5
	first.warning_at = battle.heroes[0].at
	first.warning_radius = 66.0
	var second := battle.foes[1]
	second.warning = 0.7
	second.warning_at = battle.heroes[2].at
	second.warning_radius = 61.0
	game._refresh_battle()
	expect(leon_badge.visible and edda_badge.visible and not game.impact_warning.visible and battle.focus == 1,
		"every threatened teammate is marked while the controlled teammate remains safe")
	expect(cards[2].get("accessibility_description") == "피격 위험" and cards[2].accessibility_name.contains("서리 매듭"),
		"the warning adds an accessible description alongside the existing ready skills")
	platform_touch(edda_badge.get_global_rect().get_center())
	game._refresh_battle()
	expect(battle.focus == 2 and game.impact_warning.visible and game.impact_warning_text.text == "에다 · 피격 위험 · 0.7초",
		"touching the badge selects its teammate and reveals the timing")
	battle.heroes[2].at = Vector2(785, 460)
	game._refresh_battle()
	expect(leon_badge.visible and not edda_badge.visible and not game.impact_warning.visible
		and cards[2].get("accessibility_description") == "", "leaving danger removes only that teammate's warning")
	battle.heroes[2].at = second.warning_at
	battle.heroes[2].hurt(battle.heroes[2].hp)
	first.warning = 0.0
	game._refresh_battle()
	expect(not leon_badge.visible and not edda_badge.visible and not game.impact_warning.visible,
		"interrupted attacks and incapacitated teammates have no warning")
	expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "party alerts are display only")
	await create_timer(0.12).timeout
	game.go("bell_tower", false)
	battle = game.arena
	battle.set_process(false)
	battle.bell.charge_left = 1.8
	battle.heroes[0].at = Vector2(640, 440)
	battle.heroes[1].at = BellAttack.LIGHTS[0]
	game._refresh_battle()
	leon_badge = game.party_buttons[0].get_node("ImpactBadge") as Panel
	var sera_badge := game.party_buttons[1].get_node("ImpactBadge") as Panel
	expect(leon_badge.visible and not sera_badge.visible and not game.impact_warning.visible,
		"the bell marks allies outside the safe light only")
	battle.resolved = true
	game._refresh_battle()
	expect(not leon_badge.visible, "resolved battles clear party warnings")
	await create_timer(0.12).timeout
	game.go("trail", false)
	expect(not game.party_buttons[0].has_node("ImpactBadge"), "investigation cards stay free of battle warnings")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_move_destination_marker() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	expect(battle.has_method("move_destination"), "the battle exposes the ground destination used by the marker")
	if not battle.has_method("move_destination"):
		game.go("title")
		await create_timer(0.12).timeout
		return
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var lead := battle.heroes[battle.focus]
	lead.at = Vector2(350, 465)
	expect(battle.call("move_destination") == Vector2.INF, "the marker starts hidden")
	var destination := Vector2(680, 510)
	touch(destination)
	for frame in 30:
		battle._hero_turn(lead, battle.focus, 1.0 / 60.0)
	expect(lead.at.distance_to(destination) > 30.0 and battle.call("move_destination") == destination,
		"the ground marker stays at the touch destination throughout a long move")
	var redirected := Vector2(570, 524)
	click(redirected)
	expect(battle.call("move_destination") == redirected, "a new ground order moves the marker immediately")
	press_key(KEY_ESCAPE)
	click(Vector2(160, 470))
	expect(game.modal != null and battle.call("move_destination") == redirected,
		"the paused battle preserves the destination and ignores background ground taps")
	click_button(game.modal, "계속하기")
	battle.set_process(false)
	for frame in 240:
		if not battle.goal_active:
			break
		battle._hero_turn(lead, battle.focus, 1.0 / 60.0)
	expect(lead.at.distance_to(redirected) <= 2.0 and battle.call("move_destination") == Vector2.INF,
		"reaching the destination clears the marker")
	touch(destination)
	var target := battle.foes[0]
	click(target.at - Vector2(0, 28))
	expect(battle.order_target == target and battle.call("move_destination") == Vector2.INF,
		"ordering an attack removes the ground marker")
	touch(destination)
	platform_touch(game.party_buttons[1].get_global_rect().get_center())
	expect(battle.focus == 1 and battle.call("move_destination") == Vector2.INF,
		"switching companions clears the previous movement marker")
	touch(destination)
	battle.resolved = true
	expect(battle.goal_active and battle.call("move_destination") == Vector2.INF
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "finished battles hide the display without writing to the checkpoint")
	await create_timer(0.12).timeout
	game.go("bell_tower", false)
	battle = game.arena
	battle.set_process(false)
	var light: Vector2 = BellAttack.LIGHTS[0]
	touch(battle._light_badge(light).get_center())
	expect(battle.call("move_destination") == light, "the safe-light marker shows the actual center instead of the tapped label")
	battle.heroes[battle.focus].hurt(battle.heroes[battle.focus].hp)
	expect(battle.call("move_destination") == Vector2.INF, "an incapacitated companion has no movement marker")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_battle_ground_drag() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	var enemy := battle.foes[0]
	enemy.at = Vector2(797, 425)
	var enemy_point := enemy.at - Vector2(0, 30)
	var start := Vector2(525, 450)
	var redirected := Vector2(651, 523)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	platform_finger(start, true)
	expect(battle.move_destination().is_equal_approx(start), "a floor touch immediately gives the usual move order")
	platform_drag(redirected)
	expect(battle.move_destination().is_equal_approx(redirected), "dragging on the battlefield updates the destination without lifting")
	platform_drag(enemy_point)
	expect(battle.order_target == null and battle.move_destination().is_equal_approx(enemy_point),
		"crossing an enemy during a floor drag keeps steering instead of targeting it")
	var pause_point := game.battle_pause_button.get_global_rect().get_center()
	platform_drag(pause_point)
	expect(battle.move_destination().is_equal_approx(enemy_point) and game.modal == null, "dragging over the HUD leaves the last ground destination")
	platform_finger(pause_point, false)
	platform_drag(redirected)
	expect(battle.move_destination().is_equal_approx(enemy_point) and game.modal == null, "release over the HUD ends the gesture without pressing a button")
	var leader := battle.heroes[battle.focus]
	var distance_before := leader.at.distance_to(enemy_point)
	battle._hero_turn(leader, battle.focus, 0.1)
	expect(leader.at.distance_to(enemy_point) < distance_before,
		"the selected hero continues moving toward the last destination after release")
	platform_finger(enemy_point, true)
	platform_drag(redirected)
	platform_finger(redirected, false)
	expect(battle.order_target == null and battle.move_destination().is_equal_approx(redirected),
		"steering far enough from an enemy converts the attack to a move")
	platform_finger(start, true)
	platform_drag(redirected)
	platform_finger(redirected, false, 0, true)
	platform_drag(enemy_point)
	expect(battle.move_destination().is_equal_approx(redirected), "canceling a touch keeps the last destination and ignores late drag events")
	platform_finger(start, true)
	platform_drag(redirected)
	var skill_at := game.skill_buttons[0].get_global_rect().get_center()
	platform_finger(skill_at, true, 1)
	game.held_at -= 500
	game._arm_skill_hold()
	platform_finger(skill_at, false, 1)
	platform_drag(enemy_point)
	expect(battle.range_slot == 0 and battle.move_destination().is_equal_approx(redirected),
		"starting a skill with another finger ends steering without changing the movement order")
	press_key(KEY_ESCAPE)
	platform_drag(enemy_point)
	platform_finger(enemy_point, false)
	expect(battle.move_destination().is_equal_approx(redirected), "canceling aim does not restart the old ground drag")
	platform_finger(start, true)
	platform_drag(redirected)
	press_key(KEY_ESCAPE)
	press_key(KEY_ESCAPE)
	if game.modal != null:
		click_button(game.modal, "계속하기")
	battle.set_process(false)
	platform_drag(Vector2(730, 520))
	platform_finger(Vector2(730, 520), false)
	expect(battle.move_destination().is_equal_approx(redirected) and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"the stored destination survives pause and a later drag cannot replace it")
	var off_world := Vector2(20, 450)
	platform_finger(start, true)
	platform_finger(off_world, true, 1)
	platform_drag(redirected, 1)
	expect(battle.move_destination().is_equal_approx(start), "a second finger cannot steer an active ground drag")
	platform_drag(redirected)
	expect(battle.move_destination().is_equal_approx(redirected), "an unrelated second touch does not cancel the ground drag")
	platform_finger(off_world, false, 1)
	platform_finger(redirected, false)
	click(Vector2(730, 520))
	platform_finger(off_world, true)
	platform_finger(start, true, 1)
	expect(battle.move_destination().is_equal_approx(start), "a ground touch can start with a nonzero index")
	platform_finger(off_world, false)
	platform_drag(redirected, 1)
	expect(battle.move_destination().is_equal_approx(redirected), "lifting the first finger does not cancel the second finger's ground drag")
	platform_finger(redirected, false, 1)
	var released_at := battle.move_destination()
	platform_drag(start, 1)
	expect(battle.move_destination().is_equal_approx(released_at), "a nonzero-index release ends its own ground drag")
	platform_finger(off_world, true)
	platform_finger(enemy_point, true, 1)
	platform_finger(enemy_point, false, 1)
	platform_finger(off_world, false)
	expect(battle.order_target == enemy, "a nonzero-index touch still selects an enemy")
	game.go("canal", false)
	battle = game.arena
	battle.set_process(false)
	var seal: Vector2 = Arena.CANAL_SEALS[0]
	platform_finger(seal, true)
	var approach := battle.move_destination()
	platform_drag(Vector2(759, 442))
	platform_finger(Vector2(759, 442), false)
	expect(battle.seal_order == 0 and approach != Vector2.INF and battle.move_destination() == approach,
		"a touch that begins on a seal still follows the seal approach")
	game.go("void_gate", false)
	battle = game.arena
	battle.set_process(false)
	var lower_ground := Vector2(510, 551)
	platform_finger(Vector2(510, 520), true)
	platform_drag(lower_ground)
	platform_finger(lower_ground, false)
	expect(battle.move_destination().is_equal_approx(lower_ground), "a drag reaches the same unobstructed lower ground as a tap")
	game.go("boss", false)
	battle = game.arena
	battle.set_process(false)
	battle.heroes[0].at = Vector2(530, 430)
	var boss := battle.foes[0]
	boss.at = Vector2(710, 430)
	boss.frozen = 1.0
	game._refresh_battle()
	var combo_point := game.combo_button.get_global_rect().get_center()
	platform_finger(Vector2(500, 468), true)
	platform_finger(combo_point, true, 1)
	platform_finger(combo_point, false, 1)
	platform_drag(Vector2(520, 509))
	platform_finger(Vector2(520, 509), false)
	expect(battle.linked and battle.order_target == boss and battle.move_destination() == Vector2.INF,
		"the previous ground finger cannot overwrite a combo's successful attack order")
	await process_frame

func check_exploration_destination() -> void:
	game.go("village", false)
	var village := game.village
	village.set_process(false)
	expect(village.has_method("move_destination"), "exploration exposes the current walking destination")
	if not village.has_method("move_destination"):
		game.go("title")
		await create_timer(0.12).timeout
		return
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	expect(village.call("move_destination") == Vector2.INF, "the idle village starts without a movement marker")
	var far_paving := Vector2(510, 282)
	platform_touch(far_paving)
	expect(village.move_destination().is_equal_approx(far_paving), "the paved village lane behind the residents accepts a ground tap")
	platform_touch(Vector2(1144, 320))
	expect(village.move_destination().is_equal_approx(far_paving), "tapping the village corner behind the fence preserves the walking order")
	var open_ground := Vector2(545, 540)
	touch(open_ground)
	for frame in 30:
		village._process(1.0 / 60.0)
	expect(village.hero.at.distance_to(open_ground) > 30.0 and village.call("move_destination") == open_ground,
		"village ground navigation keeps the walking destination marked until arrival")
	click(game.village_next.get_global_rect().get_center())
	var meeting_point := Vector2(295, 393)
	expect(village.resident == 0 and village.call("move_destination") == meeting_point,
		"the village objective marks the actual spot beside the resident")
	press_key(KEY_ESCAPE)
	touch(Vector2(527, 540))
	expect(game.modal != null and village.call("move_destination") == meeting_point,
		"pausing exploration preserves its destination and ignores a background tap")
	click_button(game.modal, "계속하기")
	village.set_process(false)
	for frame in 180:
		if game.modal != null:
			break
		village._process(1.0 / 60.0)
	expect(game.modal != null and village.visited[0] and village.call("move_destination") == Vector2.INF
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"arrival clears the marker and opens the original conversation")
	await create_timer(0.12).timeout
	game.go("trail", false)
	var trail := game.trail
	trail.set_process(false)
	expect(trail.has_method("move_destination"), "the trail also exposes its walking destination")
	if not trail.has_method("move_destination"):
		game.go("title")
		await create_timer(0.12).timeout
		return
	saved = FileAccess.get_file_as_bytes(TEMP_SAVE)
	var far_path := Vector2(774, 281)
	platform_touch(far_path)
	expect(trail.move_destination().is_equal_approx(far_path), "the light clearing at the back of the trail accepts a ground tap")
	for frame in 240:
		trail._process(1.0 / 60.0)
	expect(trail.party.all(func(unit: Unit) -> bool: return unit.at.y >= 273.0 - 0.01)
		and trail.at.is_equal_approx(far_path), "the party reaches the far trail path without a follower walking beyond the treeline")
	var trail_floor := Vector2(470, 511)
	click(trail_floor)
	expect(trail.call("move_destination") == trail_floor, "the trail marker starts at the tapped ground")
	touch(Vector2(640, 382))
	var clue_stop := Vector2(558, 515)
	expect(trail.destination == 1 and trail.call("move_destination") == clue_stop,
		"the trail marker moves to the chosen clue's approach position")
	for frame in 180:
		if trail.waiting >= 0:
			break
		trail._process(1.0 / 60.0)
	expect(trail.waiting == 1 and trail.call("move_destination") == Vector2.INF and game.trail_assist.visible
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"arriving at a clue clears the marker and offers the existing assist action")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_nearest_trail_clue() -> void:
	var clue_save := game.save_path + ".nearest-clue"
	var previous_save := game.save_path
	var previous_prepared := game.trail_prepared.duplicate()
	game.save_path = clue_save
	game.trail_prepared.clear()
	game.go("trail", false)
	var trail := game.trail
	trail.set_process(false)
	var shortcut := game.hud.get_node_or_null("NearestTrailClue") as Button
	expect(shortcut != null and shortcut.visible, "an uninvestigated trail presents the nearest-clue shortcut")
	if shortcut != null:
		var survey := shortcut.get_global_rect()
		var exit := game.trail_next.get_global_rect()
		expect(survey.size.y >= 72.0 and exit.size.y >= 72.0 and survey.position.y == exit.position.y
			and survey.end.x < exit.position.x and not survey.intersects(exit),
			"trail actions offer two large, separated touch targets in the same row")
		expect(game.objective.position.y >= game.trail_heading.position.y
			and game.trail_detail.get_theme_font_size("font_size") >= 22,
			"trail progress and readable instructions share one panel")
		var button_at := shortcut.get_global_rect().get_center()
		var saved := FileAccess.get_file_as_bytes(clue_save)
		press_at(button_at, true)
		touch(Vector2(640, 382))
		press_at(button_at, false)
		expect(trail.destination == 1 and trail.focus == 0 and game.trail_assist.visible,
			"a late shortcut release cannot replace or delegate a manually selected clue")
		touch(Vector2(219, 467))
		touch(button_at)
		expect(trail.destination == 0 and trail.focus == 1 and shortcut.visible and shortcut.text == "이동 중 · 멈추기"
			and not game.trail_assist.visible and game.trail_detail.text.contains("도착 후 리안 조사"),
			"one touch leads to the closest clue with its designated companion")
		touch(button_at)
		expect(trail.destination == -1 and trail.move_destination() == Vector2.INF and shortcut.text == "가까운 단서 조사"
			and FileAccess.get_file_as_bytes(clue_save) == saved, "stopping the shortcut approach does not move or save a clue")
		touch(button_at)
		expect(trail.prepared.is_empty() and game.trail_next.disabled and FileAccess.get_file_as_bytes(clue_save) == saved,
			"starting a shortcut approach does not award or save the preparation")
		trail._process(0.8)
		expect(trail.prepared == ["tracks"] and Checkpoint.progress(clue_save).prepared == ["tracks"]
			and shortcut.visible and not game.trail_next.disabled,
			"arrival saves the first clue and unlocks the ruins while offering another investigation")
		expect(game.objective.text.contains("1 / 3") and game.trail_detail.text.contains("지원 궁수 체력 감소"),
			"the completed clue presents its battle benefit alongside the updated count")
		touch(Vector2(1029, 511))
		trail._process(4.0)
		shortcut.grab_focus()
		press_key(KEY_ENTER)
		expect(trail.destination == 2 and trail.focus == 3,
			"keyboard activation chooses the closest unfinished clue from the current position")
		var after_tracks := FileAccess.get_file_as_bytes(clue_save)
		touch(Vector2(1029, 511))
		trail._process(1.0)
		expect(trail.prepared == ["tracks"] and FileAccess.get_file_as_bytes(clue_save) == after_tracks and shortcut.visible,
			"a new ground order cancels the shortcut without saving a second clue")
		touch(button_at)
		trail._process(1.2)
		expect(trail.prepared == ["tracks", "ward"], "the shortcut can be used again after canceling an approach")
		game.go("title", false)
		click_button(game.hud, "이어하기")
		trail = game.trail
		trail.set_process(false)
		shortcut = game.hud.get_node("NearestTrailClue") as Button
		touch(shortcut.get_global_rect().get_center())
		expect(trail.destination == 1 and trail.focus == 2, "continuing skips discoveries already saved on the trail")
		trail._process(2.0)
		expect(not shortcut.visible and Checkpoint.progress(clue_save).prepared == ["tracks", "rune", "ward"],
			"finishing all clues hides the shortcut and saves the three distinct preparations")
		click(game.trail_next.get_global_rect().get_center())
		await wait_for_battle_preparation()
		expect(game.stage == "boss" and game.arena.preparations.size() == 3 and game.arena.heroes[0].shield == 24,
			"the shortcut grants the existing battle effects when entering the ruins")
	game.save_path = previous_save
	game.trail_prepared.assign(previous_prepared)
	DirAccess.remove_absolute(clue_save)
	game.go("title", false)
	await process_frame

func check_trail_assist_in_transit() -> void:
	game.trail_prepared.clear()
	game.go("trail", false)
	var trail := game.trail
	trail.set_process(false)
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var assist := game.trail_assist.get_global_rect().get_center()
	touch(Vector2(640, 382))
	expect(trail.destination == 1 and trail.waiting == -1 and game.trail_assist.visible
		and game.trail_assist.text == "에다에게 맡기기" and game.objective.text.contains("이동 중"),
		"an uninvestigated clue offers its companion shortcut during the walk")
	press_at(assist, true)
	touch(Vector2(921, 365))
	press_at(assist, false)
	expect(trail.destination == 2 and trail.focus == 0 and game.trail_assist.text == "도란에게 맡기기",
		"retargeting cancels a held assist press for the previous clue")
	click(assist)
	expect(trail.focus == 3 and trail.destination == 2 and trail.waiting == -1 and not game.trail_assist.visible
		and game.trail_detail.text.contains("도착 후 도란 조사"),
		"assisting on the walk selects the right companion and confirms the pending investigation")
	expect(trail.prepared.is_empty() and game.trail_next.disabled and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"preparing the right companion before arrival does not investigate or save")
	press_key(KEY_ESCAPE)
	touch(Vector2(160, 382))
	click_button(game.modal, "계속하기")
	trail.set_process(false)
	expect(trail.focus == 3 and trail.destination == 2, "pausing a delegated approach preserves the clue and companion")
	for frame in 250:
		trail._process(1.0 / 60.0)
	expect(trail.prepared == ["ward"] and trail.destination == -1 and not game.trail_next.disabled
		and Checkpoint.progress(TEMP_SAVE).prepared == ["ward"],
		"the delegated companion automatically investigates and saves the clue on arrival")
	click(game.party_buttons[0].get_global_rect().get_center())
	touch(Vector2(921, 365))
	expect(not game.trail_assist.visible, "an already-investigated clue has no assist action during the walk")
	touch(Vector2(640, 382))
	click(assist)
	var after_ward := FileAccess.get_file_as_bytes(TEMP_SAVE)
	touch(Vector2(475, 504))
	for frame in 150:
		trail._process(1.0 / 60.0)
	expect(trail.destination == -1 and not game.trail_assist.visible and trail.prepared == ["ward"]
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == after_ward,
		"choosing ordinary ground cancels the pending investigation")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_pause_checkpoint_preview() -> void:
	var pause_save := TEMP_SAVE + ".pause-checkpoint"
	game.save_path = pause_save
	game.go("bell_tower", false)
	game.arena.set_process(false)
	var original := FileAccess.get_file_as_bytes(pause_save)
	click_button(game.hud, "일시정지")
	var label := game.modal.get_node_or_null("PauseCheckpoint") as Label
	expect(label != null and label.text == "타이틀에서 이어하기 · 기억 종탑 · 전투 시작",
		"battle pause shows how the currently saved encounter resumes")
	if label == null:
		game.go("title")
		game.save_path = TEMP_SAVE
		DirAccess.remove_absolute(pause_save)
		await create_timer(0.12).timeout
		return
	expect(not game.arena.is_processing() and FileAccess.get_file_as_bytes(pause_save) == original,
		"looking at the checkpoint freezes the battle and reads the save without writing")
	click_button(game.modal, "계속하기")
	Checkpoint.save(pause_save, "fog_city")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	label = game.modal.get_node("PauseCheckpoint") as Label
	var notice := game.modal.get_node("BackgroundPauseNotice") as Label
	var restart := game.modal.get_node("BattleRestartButton") as Button
	var leave := game.modal.get_node("SecondaryAction") as Button
	expect(label.text == "타이틀에서 이어하기 · 안개 도시" and game.stage == "bell_tower",
		"background pause reads the older checkpoint independently of the active scene")
	expect(not label.get_global_rect().intersects(notice.get_global_rect())
		and not label.get_global_rect().intersects(restart.get_global_rect())
		and not label.get_global_rect().intersects(leave.get_global_rect()),
		"the saved-location row fits beside the automatic pause notice and actions")
	click_button(game.modal, "계속하기")
	DirAccess.remove_absolute(pause_save)
	click_button(game.hud, "일시정지")
	label = game.modal.get_node("PauseCheckpoint") as Label
	expect(label.text == "이어할 저장 지점이 없습니다.", "pause explains a missing checkpoint")
	click_button(game.modal, "계속하기")
	var unavailable_path := pause_save.path_join("nested").path_join("progress.cfg")
	game.save_path = unavailable_path
	game._save_progress()
	click_button(game.hud, "일시정지")
	label = game.modal.get_node("PauseCheckpoint") as Label
	expect(game.save_error and label.text == "최근 저장 실패 · 이어할 저장 지점이 없습니다.",
		"pause retains the save failure notice after an unsuccessful write")
	await create_timer(0.12).timeout
	game.save_path = pause_save
	game.go("trail", false)
	Checkpoint.save(pause_save, "epilogue")
	click_button(game.hud, "일시정지")
	label = game.modal.get_node("PauseCheckpoint") as Label
	expect(label.text == "타이틀에서 엔딩 다시 보기 · 에필로그", "exploration pause shows the correct action for a completed save")
	click_button(game.modal, "계속하기")
	game.replay_mode = true
	click_button(game.hud, "일시정지")
	label = game.modal.get_node("PauseCheckpoint") as Label
	expect(label.text == "본편 저장 · 에필로그" and Checkpoint.read(pause_save) == "epilogue",
		"chapter replay pause distinguishes the main checkpoint from the replay scene")
	game.go("title")
	game.save_path = TEMP_SAVE
	DirAccess.remove_absolute(pause_save)
	await create_timer(0.12).timeout

func check_battle_help_shortcut() -> void:
	game.go("bell_tower", false)
	var battle := game.arena
	var shortcut := game.hud.get_node_or_null("BattleHelpShortcut") as Button
	expect(shortcut != null and shortcut.accessibility_name == "전투 도움말",
		"the active battle offers a labeled help shortcut")
	if shortcut == null:
		game.go("title")
		await create_timer(0.12).timeout
		return
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var speed := game.battle_speed_percent
	game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
	game._update_battle_speed_shortcut()
	expect(not shortcut.get_global_rect().intersects(game.battle_pause_button.get_global_rect())
		and shortcut.position.x < game.battle_pause_button.position.x,
		"the help shortcut stays clear of pause at the slower speed")
	game.battle_speed_percent = speed
	game._update_battle_speed_shortcut()
	battle.bell.charge_left = 2.0
	battle.preview(0)
	platform_touch(shortcut.get_global_rect().get_center())
	var help_modal := game.modal
	var help := help_modal.get_node_or_null("BattleHelp") if help_modal != null else null
	expect(help != null and not battle.is_processing()
		and (help.get_node("Tactics") as Label).text.contains("안전 지대"),
		"one touch opens the current encounter help while freezing combat")
	if help == null:
		game.go("title")
		await create_timer(0.12).timeout
		return
	var back := help.get_node("Back") as Button
	expect(back.text == "전투로" and root.gui_get_focus_owner() == back,
		"direct help focuses the action that returns to battle")
	var skills := help.get_node("CompanionSkillsButton") as Button
	platform_touch(skills.get_global_rect().get_center())
	expect(game.modal.has_node("CompanionSkills") and not battle.is_processing(),
		"the shortcut also reaches the existing companion skill pages")
	press_key(KEY_ESCAPE)
	expect(game.modal == help_modal and root.gui_get_focus_owner() == skills,
		"closing companion skills restores the direct help and its opener focus")
	platform_touch(back.get_global_rect().get_center())
	expect(game.modal == null and game.arena == battle and battle.is_processing() and battle.range_slot == 0
		and is_equal_approx(battle.bell.charge_left, 2.0) and root.gui_get_focus_owner() == shortcut,
		"closing direct help returns to the same aiming state instead of opening another menu")
	platform_touch(shortcut.get_global_rect().get_center())
	help_modal = game.modal
	help = game.modal.get_node("BattleHelp")
	back = help.get_node("Back") as Button
	var back_point := back.get_global_rect().get_center()
	press_at(back_point, true)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	press_at(back_point, false)
	expect(game.modal == help_modal and back.text == "일시정지로" and not battle.is_processing(),
		"a return press interrupted by backgrounding cannot dismiss the direct guide")
	platform_touch(back_point)
	click_button(game.modal, "계속하기")
	platform_touch(shortcut.get_global_rect().get_center())
	help = game.modal.get_node("BattleHelp")
	var combos := help.get_node("ComboGuideButton") as Button
	platform_touch(combos.get_global_rect().get_center())
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	press_key(KEY_ESCAPE)
	back = help.get_node("Back") as Button
	expect(back.text == "일시정지로" and not battle.is_processing(),
		"backgrounding a nested direct guide changes its exit to the pause menu")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	expect(game.modal != null and game.modal.has_node("BackgroundPauseNotice") and not battle.is_processing(),
		"closing direct help after backgrounding keeps combat paused until Continue")
	click_button(game.modal, "계속하기")
	expect(game.modal == null and battle.is_processing() and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"resuming after the shortcut does not write to the checkpoint")
	await create_timer(0.12).timeout
	game.go("trail", false)
	expect(not game.hud.has_node("BattleHelpShortcut"), "the direct battle shortcut is limited to battle screens")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_escort_blocker_display() -> void:
	game.go("escort_bridge", false)
	var battle := game.arena
	battle.set_process(false)
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var wagon := battle.escort
	var start := wagon.at
	battle.heroes[battle.focus].at = start + Vector2(160, -30)
	var near := battle.foes[0]
	var edge := battle.foes[1]
	near.at = start + Vector2(0, 62)
	edge.at = start + Vector2(EscortWagon.THREAT_DISTANCE, 0)
	battle._step_escort(0.05)
	game._refresh_battle()
	var plates := battle.health_plates()
	var marked := plates.filter(func(plate: Dictionary) -> bool: return plate.get("escort_blocker", false))
	expect(wagon.at == start and wagon.motion == EscortWagon.Motion.THREATENED and marked.size() == 2
		and game.objective.text.contains("수레를 막는 적 2명"),
		"both living enemies at or inside the blocking radius receive wagon markers")
	var status := game.hud.get_node_or_null("EscortMotion") as Label
	expect(status != null and status.text == "정지 · 적이 길을 막음",
		"the convoy gauge explains when enemies stop the wagon")
	for plate in plates:
		if plate.unit == near:
			var marker := Rect2(plate.rect.position + Vector2(5, 5), Vector2(16, 19))
			var overlap := marker.intersection(battle._wagon_rect())
			expect(overlap.has_area(), "the marked enemy plate can overlap the wagon art")
			touch(overlap.get_center())
			expect(battle.order_target == near and not battle.escort_follow,
				"tapping a blocker marker over the wagon art selects its enemy")
			break
	touch(battle._wagon_badge().get_center())
	expect(battle.escort_follow and battle.order_target == null, "the wagon label still orders the companion to follow")
	edge.at.x += 1.0
	near.hp = 0
	expect(not battle.health_plates().any(func(plate: Dictionary) -> bool: return plate.get("escort_blocker", false)),
		"enemies just outside the radius and defeated enemies lose the wagon marker")
	edge.at.x += 80.0
	battle._step_escort(0.05)
	game._refresh_battle()
	expect(wagon.at.x > start.x and game.objective.text.contains("수레가 이동"),
		"the wagon continues once its blockers are gone and a companion is nearby")
	expect(status != null and status.text == "이동 중", "the convoy gauge confirms when the wagon restarts")
	for hero in battle.heroes:
		hero.at = Vector2(1080, 350)
	battle.move_on_ground(Vector2(1050, 400))
	battle._step_escort(0.05)
	game._refresh_battle()
	expect(wagon.motion == EscortWagon.Motion.NEEDS_GUARD and game.objective.text.contains("동료가 수레 곁"),
		"waiting for an escort still gives the follow instruction")
	expect(status != null and status.text == "정지 · 호위 대기" and game.escort_button.text == "수레 곁으로",
		"the convoy gauge gives an immediate action when an escort is needed")
	touch(game.escort_button.get_global_rect().get_center())
	expect(battle.escort_follow, "the approach action still follows the wagon")
	wagon.at = EscortWagon.ROUTE[1]
	edge.at = Vector2(1010, 355)
	battle._step_escort(0.05)
	game._refresh_battle()
	expect(wagon.motion == EscortWagon.Motion.WAYPOINT and wagon.leg == 0
		and game.objective.text.contains("중간 길목의 남은 적 1명")
		and battle.health_plates().any(func(plate: Dictionary) -> bool: return plate.unit == edge and plate.get("escort_blocker", false)),
		"at the midpoint, a surviving enemy is marked even far away")
	battle.preview(0)
	game._refresh_battle()
	expect(status != null and status.text == "길목 정지 · 남은 적 처치",
		"the convoy gauge keeps the midpoint instruction during skill aim")
	battle.range_slot = -1
	edge.hp = 0
	battle._step_escort(0.05)
	expect(wagon.leg == 1 and not battle.health_plates().any(func(plate: Dictionary) -> bool: return plate.get("escort_blocker", false)),
		"clearing the midpoint starts the second leg and distant reinforcements are unmarked")
	wagon.at = Vector2(1030, 448.13)
	battle.heroes[battle.focus].at = Vector2(1075, 440)
	battle.foes[0].at = Vector2(1060, 380)
	battle.foes[1].at = Vector2(1045, 505)
	battle.foes[2].at = Vector2(1095, 440)
	game.cue_timeout = 0.0
	game._refresh_battle()
	marked = battle.health_plates().filter(func(plate: Dictionary) -> bool: return plate.escort_blocker)
	expect(marked.size() == 3 and game.objective.text.contains("수레를 막는 적 3명"),
		"all counted blockers keep a marked plate in a crowded group near the battlefield edge")
	battle.heroes[battle.focus].at = Vector2(1055, 490)
	battle.foes[0].at = Vector2(965, 425)
	battle.foes[1].at = Vector2(935, 505)
	battle.foes[2].at = Vector2(1035, 535)
	marked = battle.health_plates().filter(func(plate: Dictionary) -> bool: return plate.escort_blocker)
	var wagon_hit := battle._wagon_badge().grow(8)
	expect(marked.size() == 3 and not marked.any(func(plate: Dictionary) -> bool: return wagon_hit.intersects(plate.rect)),
		"crowded blocker plates retain a visible location clear of the wagon label")
	battle.resolved = true
	expect(not battle.health_plates().any(func(plate: Dictionary) -> bool: return plate.get("escort_blocker", false))
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "the marker ends with battle without writing the checkpoint")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_wagon_impact_warning() -> void:
	game.go("escort_bridge", false)
	var battle := game.arena
	battle.set_process(false)
	battle.simulation_speed = 0.75
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var warning := game.hud.get_node_or_null("WagonImpactWarning") as Panel
	expect(warning != null and not warning.visible, "wagon impact warning starts hidden without a threat")
	if warning == null:
		game.go("title")
		await create_timer(0.12).timeout
		return
	var copy := warning.get_node("WagonImpactWarningText") as Label
	var wagon_source := warning.get_node_or_null("Source") as Label
	var hero_source := game.impact_warning.get_node_or_null("Source") as Label
	var wagon := battle.escort
	var anchor := wagon.at
	var active := battle.heroes[battle.focus]
	active.at = anchor + Vector2(220, 0)
	var first := battle.foes[0]
	first.warning = 1.5
	first.warning_at = anchor
	first.warning_radius = 90.0
	var second := battle.foes[1]
	second.warning = 0.6
	second.warning_at = anchor + Vector2(0, 72)
	second.warning_radius = 100.0
	game._refresh_battle()
	expect(warning.visible and not game.impact_warning.visible and copy.text == "피난 수레 · 피격 위험 · 2.0초",
		"wagon-only danger uses the elliptical hit area and the current battle speed")
	second.warning_at = anchor + Vector2(45, 0)
	active.at = second.warning_at
	game._refresh_battle()
	expect(copy.text.ends_with("0.8초") and game.impact_warning.visible and game.impact_warning_text.text.begins_with("카인")
		and not warning.get_global_rect().intersects(game.impact_warning.get_global_rect()),
		"overlapping threats show the earliest time and both wagon and companion warnings fit")
	second.warning_at = anchor + Vector2(135, 0)
	active.at = second.warning_at
	game._refresh_battle()
	expect(wagon_source != null and wagon_source.text == first.info.name and copy.text.ends_with("2.0초")
		and hero_source != null and hero_source.text == second.info.name and game.impact_warning_text.text.ends_with("0.8초"),
		"the wagon and hero can display different attackers and times in the same frame")
	var first_position := first.at
	wagon.at = EscortWagon.ROUTE[1]
	active.at = Vector2(632, 425)
	first.at = Vector2(650, 307)
	first.warning_at = wagon.at
	second.warning_at = wagon.at
	game._refresh_battle()
	var plates := battle.health_plates().filter(func(plate: Dictionary) -> bool: return plate.unit == first)
	expect(plates.size() == 1 and plates[0].escort_blocker
		and not game.impact_warning.get_global_rect().intersects(plates[0].rect)
		and not warning.get_global_rect().intersects(plates[0].rect),
		"the two warnings leave the marked enemy plate at the top of the battlefield visible")
	wagon.at = anchor
	first.at = first_position
	first.warning_at = anchor
	second.warning_at = anchor + Vector2(45, 0)
	active.at = second.warning_at
	second.frozen = 0.5
	game._refresh_battle()
	expect(copy.text.ends_with("2.0초"), "freezing the earliest attacker exposes the later wagon warning")
	wagon.at = anchor + Vector2(160, 0)
	game._refresh_battle()
	expect(not warning.visible and game.impact_warning.visible
		and game.impact_warning.position == warning.position,
		"leaving the attack removes only the wagon warning and restores the companion row")
	wagon.at = anchor + Vector2(90, 0)
	first.warning = 0.1
	first.warning_power = 18
	game._refresh_battle()
	expect(warning.visible, "the wagon is warned on the exact damaging edge of an attack")
	var prior_hp := wagon.hp
	battle._enemy_turn(first, 0.1)
	game._refresh_battle()
	expect(wagon.hp == prior_hp - 18 and not warning.visible,
		"the forecast clears when the same hit geometry applies damage")
	first.warning = 0.4
	wagon.hp = 0
	game._refresh_battle()
	expect(not warning.visible, "a destroyed wagon has no forecast")
	wagon.hp = prior_hp
	battle.resolved = true
	game._refresh_battle()
	expect(not warning.visible and not game.impact_warning.visible and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"a finished encounter clears warnings without writing to the checkpoint")
	await create_timer(0.12).timeout
	game.go("bell_tower", false)
	expect(not game.hud.has_node("WagonImpactWarning"), "other encounters do not build a wagon warning")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_war_opening_countdown() -> void:
	game.go("war_memory", false)
	var battle := game.arena
	battle.set_process(false)
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var opening := game.hud.get_node_or_null("WarOpening") as Panel
	expect(opening != null and not opening.visible, "the armor opening timer starts hidden")
	if opening == null:
		game.go("title")
		await create_timer(0.12).timeout
		return
	var message := opening.get_node("WarOpeningText") as Label
	var gauge := opening.get_node("WarOpeningGauge") as ColorRect
	var echo := battle.foes[0]
	var lane := Rect2(Arena.WAR_FIELD.position, Vector2(Arena.WAR_FIELD.size.x * 0.5, Arena.WAR_FIELD.size.y))
	echo.at = Vector2(820, 410)
	battle.select(2)
	var edda := battle.heroes[battle.focus]
	edda.at = Vector2(745, 435)
	echo.warning = 0.5
	echo.warning_lane = lane
	game._refresh_battle()
	expect(not opening.visible, "a pending sweep has no armor opening timer")
	battle.cast(0, echo.at)
	game._refresh_battle()
	expect(echo.warning == 0.0 and battle.war_exposed_left == 0.0 and not opening.visible,
		"interrupting the sweep does not show a false attack opportunity")
	expect(interrupted_units(battle) == [echo] and not echo.warning_lane.has_area(),
		"freezing the war echo clears its lane and marks the interrupted enemy")
	battle.order_target = null
	echo.frozen = 0.0
	echo.warning = 0.5
	echo.warning_lane = lane
	battle._enemy_turn(echo, 0.5)
	game._refresh_battle()
	expect(opening.visible and message.text == "갑옷의 빈틈 · 3.3초" and is_equal_approx(gauge.size.x, 300.0)
		and game.boss_stat.text.contains(str(echo.hp)), "a completed sweep starts the countdown beside the unchanged HP")
	expect(game.objective.text.contains("지금 잔영을 공격"), "an opening with no selected enemy prompts the player to attack")
	battle.simulation_speed = 0.75
	var other := battle.foes[1]
	other.warning = 0.5
	other.warning_at = edda.at
	other.warning_radius = 80.0
	game._refresh_battle()
	expect(message.text == "갑옷의 빈틈 · 4.4초" and game.impact_warning.visible
		and not opening.get_global_rect().intersects(game.impact_warning.get_global_rect()),
		"real seconds use the current speed and the opening and danger stay readable together")
	var previous_point := edda.at
	var other_point := other.at
	opening.position.y += 60.0
	game.impact_warning.position.y += 60.0
	edda.at = Vector2(800, 353)
	other.at = edda.at
	other.warning_at = edda.at
	game._refresh_battle()
	var upper_plates := battle.health_plates().filter(func(plate: Dictionary) -> bool: return plate.unit == other)
	expect(upper_plates.size() == 1 and not game.impact_warning.get_global_rect().intersects(upper_plates[0].rect),
		"the two notices leave upper enemy plates readable with a large top inset")
	opening.position.y -= 60.0
	game.impact_warning.position.y -= 60.0
	edda.at = previous_point
	other.at = other_point
	other.warning_at = edda.at
	echo.frozen = 1.0
	battle.heroes_by_id["leon"].at = echo.at - Vector2(80, 0)
	game._refresh_battle()
	game._use_combo()
	var flashes := game.hud.get_children().filter(func(node: Node) -> bool:
		return node is Control and node.size == Vector2(337, 92))
	expect(flashes.size() == 1 and flashes[0].get_index() < opening.get_index(),
		"the opening gauge stays above a combo announcement")
	var elapsed := battle.war_exposed_left
	press_key(KEY_ESCAPE)
	await create_timer(0.15).timeout
	expect(game.modal != null and not battle.is_processing() and battle.war_exposed_left == elapsed
		and message.text == "갑옷의 빈틈 · 4.4초", "pausing freezes the opening timer")
	click_button(game.modal, "계속하기")
	battle.set_process(false)
	battle.war_exposed_left = 0.01
	game._refresh_battle()
	expect(message.text.ends_with("0.1초") and gauge.size.x > 0.0 and gauge.size.x < 300.0,
		"the gauge shrinks and a positive remaining window never displays zero")
	battle.step(0.02)
	game._refresh_battle()
	expect(not opening.visible and game.impact_warning.visible and game.impact_warning.position == opening.position
		and not game.objective.text.contains("갑옷의 빈틈"),
		"expiry hides the opening and restores the remaining danger message to the center")
	battle.war_exposed_left = 1.0
	var health := echo.hp
	echo.hp = 0
	game._refresh_battle()
	expect(not opening.visible, "a defeated boss has no opening timer")
	echo.hp = health
	battle.resolved = true
	game._refresh_battle()
	expect(not opening.visible and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"the battle ending clears the timer without writing to the checkpoint")
	await create_timer(0.12).timeout
	game.go("bell_tower", false)
	expect(not game.hud.has_node("WarOpening"), "other encounters do not build the war opening timer")
	await create_timer(0.12).timeout
	game.go("title")
	await create_timer(0.12).timeout

func check_battle_speed() -> void:
	game.go("bell_tower", false)
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var battle := game.arena
	click_button(game.hud, "일시정지")
	var paused := game.modal
	var speed := paused.get_node_or_null("BattleSpeedButton") as Button
	expect(speed != null and speed.text.ends_with("100%"), "battle pause defaults to standard speed")
	if speed == null:
		return
	platform_touch(speed.get_global_rect().get_center())
	var shortcut := game.hud.get_node_or_null("BattleSpeedShortcut") as Button
	expect(game.modal == paused and game.arena == battle and not battle.is_processing()
		and speed.text.ends_with("75%") and shortcut != null and shortcut.text.ends_with("75%"),
		"speed changes in place while combat stays paused and the HUD shows the active speed")
	var settings := ConfigFile.new()
	expect(settings.load(TEMP_AUDIO) == OK and settings.get_value("gameplay", "battle_speed", -1) == 75
		and settings.get_value("audio", "Music", -1) == 45 and settings.get_value("audio", "Effects", -1) == 50,
		"speed is saved immediately and preserves the user's audio levels")
	expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "changing speed does not write the checkpoint")
	click_button(game.modal, "계속하기")
	var hero := battle.heroes[battle.focus]
	var initial_position := hero.at
	battle.order(initial_position + Vector2(90, 0))
	battle.bell.charge_left = 1.5
	battle.bell.pressure_left = 100
	battle.combo_wait = 1.8
	hero.cooldowns[0] = 1.8
	game._refresh_battle()
	expect(game.bell_cast_label.text.contains("2.0초") and game.combo_prompt.text == "3초 남음"
		and game.skill_tags[0].text == "3초 남음", "countdowns show wall-clock seconds at reduced speed")
	battle._process(0.04)
	expect(is_equal_approx(battle.bell.charge_left, 1.47) and is_equal_approx(battle.combo_wait, 1.77)
		and is_equal_approx(hero.cooldowns[0], 1.77)
		and absf(hero.at.distance_to(initial_position) - float(hero.info.speed) * 0.03) < 0.01,
		"the live battle step slows movement, enemy warning and cooldowns together")
	var charge_before := battle.bell.charge_left
	battle._process(0.10)
	expect(is_equal_approx(charge_before - battle.bell.charge_left, 0.075),
		"slow frames use their elapsed time instead of stretching the displayed countdown")
	var reloaded: Game = load("res://scenes/main.tscn").instantiate()
	reloaded.save_path = TEMP_SAVE
	reloaded.settings_path = TEMP_AUDIO
	root.add_child(reloaded)
	reloaded.replay_mode = true
	reloaded.go("void_gate", false)
	var restored_speed := reloaded.hud.get_node_or_null("BattleSpeedShortcut") as Button
	expect(restored_speed != null and restored_speed.text.ends_with("75%")
		and is_equal_approx(reloaded.arena.simulation_speed, 0.75),
		"a fresh instance applies the saved speed to a new battle")
	await process_frame
	reloaded.silence()
	await create_timer(0.2).timeout
	reloaded.queue_free()
	await process_frame
	click_button(game.hud, "일시정지")
	click_button(game.modal, "전투 속도")
	click_button(game.modal, "계속하기")
	game._refresh_battle()
	expect(shortcut != null and shortcut.text.ends_with("100%") and not game.bell_cast_label.text.contains("2.0초")
		and settings.load(TEMP_AUDIO) == OK and settings.get_value("gameplay", "battle_speed", -1) == 100,
		"toggling again restores and saves standard speed")
	game.go("village", false)
	click_button(game.hud, "일시정지")
	expect(not game.modal.has_node("BattleSpeedButton"), "exploration pause has no combat speed setting")
	game.go("title")

func check_battle_speed_shortcut() -> void:
	game.go("bell_tower", false)
	var battle := game.arena
	var shortcut := game.hud.get_node_or_null("BattleSpeedShortcut") as Button
	expect(shortcut != null, "a live battle offers a speed shortcut")
	if shortcut == null:
		game.go("title", false)
		return
	var help := game.battle_help_button
	var pause := game.battle_pause_button
	var position := shortcut.get_global_rect().get_center()
	expect(shortcut.text == "속도 100%" and not shortcut.get_global_rect().intersects(help.get_global_rect())
		and not shortcut.get_global_rect().intersects(pause.get_global_rect()), "speed, help and pause each have their own touch area")
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var ally := battle.heroes[battle.focus]
	var destination := ally.at + Vector2(90, 0)
	battle.order(destination)
	battle.bell.charge_left = 1.5
	battle.combo_wait = 1.8
	battle.preview(0)
	var clock := battle.clock
	platform_touch(position)
	expect(game.modal == null and battle.is_processing() and battle.clock == clock and battle.simulation_speed == 0.75
		and shortcut.text == "속도 75%", "one platform touch changes the active speed without pausing or stepping the battle")
	expect(battle.move_destination() == destination and battle.range_slot == 0 and ally.cooldowns[0] == 0.0,
		"changing live speed preserves the active move and skill aim")
	expect(battle.bell.charge_left == 1.5 and battle.combo_wait == 1.8 and game.bell_cast_label.text.contains("2.0초")
		and game.combo_prompt.text == "3초 남음", "the same attack and cooldown immediately display real seconds at the new speed")
	var settings := ConfigFile.new()
	expect(settings.load(game.settings_path) == OK and settings.get_value("gameplay", "battle_speed", -1) == 75
		and FileAccess.get_file_as_bytes(game.save_path) == saved, "the shortcut saves the shared speed setting without writing the checkpoint")
	shortcut.grab_focus()
	press_key(KEY_ENTER)
	expect(game.battle_speed_percent == Game.NORMAL_BATTLE_SPEED and shortcut.text == "속도 100%", "keyboard activation restores standard speed")
	platform_finger(position, true)
	game._pause()
	expect(shortcut.focus_mode == Control.FOCUS_NONE and not battle.is_processing(), "pause suspends keyboard access to the live shortcut")
	click_button(game.modal, "전투 속도")
	game._resume()
	platform_finger(position, false)
	expect(game.battle_speed_percent == Game.SLOW_BATTLE_SPEED and shortcut.text == "속도 75%"
		and not shortcut.get_global_rect().intersects(help.get_global_rect()), "the pause setting updates the same shortcut and cancels an earlier held press")
	platform_touch(position)
	battle.resolved = true
	game._refresh_battle()
	platform_touch(position)
	expect(shortcut.disabled and game.battle_speed_percent == Game.NORMAL_BATTLE_SPEED,
		"a resolved battle disables its live speed shortcut")
	game.go("village", false)
	expect(not game.hud.has_node("BattleSpeedShortcut"), "exploration does not show the live battle speed shortcut")
	game.go("title", false)
	await process_frame

func check_battle_restart() -> void:
	var restart_save := TEMP_SAVE + ".restart"
	game.save_path = restart_save
	game.go("village", false)
	click_button(game.hud, "일시정지")
	expect(not game.modal.has_node("BattleRestartButton"), "exploration pause does not offer combat restart")
	game.trail_prepared.assign(["rune", "ward"])
	game.go("boss", false)
	var saved := FileAccess.get_file_as_bytes(restart_save)
	var battle := game.arena
	battle.heroes[0].hp -= 20
	battle.heroes[0].shield = 0
	battle.foes[0].hp -= 50
	battle.combo_wait = 3.0
	battle.range_slot = 1
	click_button(game.hud, "일시정지")
	var paused := game.modal
	var restart := paused.get_node_or_null("BattleRestartButton") as Button
	expect(restart != null, "combat pause offers restart")
	if restart != null:
		platform_touch(restart.get_global_rect().get_center())
		var back := root.gui_get_focus_owner() as Button
		expect(game.modal != paused and not paused.visible and back != null and back.text == "돌아가기"
			and not battle.is_processing(), "restart confirmation keeps combat paused and defaults to cancel")
		press_key(KEY_TAB)
		var chosen := root.gui_get_focus_owner() as Button
		expect(chosen != null and chosen.text == "다시 시작" and chosen.get_parent() == game.modal,
			"keyboard can switch directly to the restart action")
		press_key(KEY_TAB)
		press_key(KEY_ENTER)
		expect(game.modal == paused and root.gui_get_focus_owner() == restart and game.arena == battle
			and not battle.is_processing() and battle.heroes[0].hp == battle.heroes[0].max_hp - 20
			and battle.foes[0].hp == battle.foes[0].max_hp - 50 and battle.combo_wait == 3.0 and battle.range_slot == 1,
			"cancel restores the same pause, focus, health, targeting and cooldown")
		click_button(game.modal, "전투 다시 시작")
		press_key(KEY_ESCAPE)
		expect(game.modal == paused and game.arena == battle and root.gui_get_focus_owner() == restart,
			"Escape closes only the restart confirmation")
		var focus_stayed := true
		for step_index in 8:
			press_key(KEY_TAB)
			var selection := root.gui_get_focus_owner()
			focus_stayed = focus_stayed and selection != null and selection.get_parent() == paused
		expect(focus_stayed, "keyboard focus stays inside the pause menu after cancelling")
		click_button(game.modal, "전투 다시 시작")
		press_key(KEY_TAB)
		press_key(KEY_ENTER)
		expect(game.stage == "boss" and game.arena != battle and game.modal == null and game.arena.is_processing()
			and game.arena.foes[0].hp == game.arena.foes[0].max_hp and game.arena.combo_wait == 0.0 and game.arena.range_slot == -1,
			"confirm resets the encounter and skips the introduction")
		expect(game.arena.heroes[0].hp == game.arena.heroes[0].max_hp and game.arena.heroes[0].shield == 24
			and game.arena.boss_armor_multiplier() == 0.45 and FileAccess.get_file_as_bytes(restart_save) == saved,
			"restart retains investigation benefits and the regular checkpoint")

	Checkpoint.save(restart_save, "epilogue", [], [], false, false, 3, [], "royal")
	saved = FileAccess.get_file_as_bytes(restart_save)
	game.go("title")
	click_button(game.hud, "최종전 다시 도전")
	var shadow := game.modal.get_node("shadow") as Button
	click(shadow.get_global_rect().get_center())
	battle = game.arena
	battle._deal(battle.foes[0], 4000)
	battle.release_final_combo()
	click_button(game.hud, "일시정지")
	restart = game.modal.get_node_or_null("BattleRestartButton") as Button
	expect(restart != null, "replay pause offers combat restart")
	if restart != null:
		click_button(game.modal, "전투 다시 시작")
		click_button(game.modal, "다시 시작")
		expect(game.stage == "void_gate" and game.arena != battle and game.replay_mode and game.final_party == "shadow"
			and game.arena.heroes[1].info.id == "sera" and game.arena.heroes[3].info.id == "tio"
			and not game.arena.final_combo_used and game.arena.foes[0].hp == game.arena.foes[0].max_hp,
			"replay restart retains the chosen formation and restores the final encounter")
	expect(FileAccess.get_file_as_bytes(restart_save) == saved, "replay restart preserves the completed file byte for byte")
	DirAccess.remove_absolute(restart_save)
	game.save_path = TEMP_SAVE
	game.go("title")

func check_checkpoint_preview() -> void:
	var preview_save := TEMP_SAVE + ".preview"
	game.save_path = preview_save
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "stage", "boss")
	legacy.save(preview_save)
	var saved_bytes := FileAccess.get_file_as_bytes(preview_save)
	game.go("title")
	expect(checkpoint_label("Chapter") == "제1장 · 존재하지 않는 마을"
		and checkpoint_label("Place") == "고대의 석조 유적", "an older stage-only save shows its chapter and location")
	expect(FileAccess.get_file_as_bytes(preview_save) == saved_bytes, "showing checkpoint information does not change the save")
	Checkpoint.save(preview_save, "star_chart", [], [], false, false, 2)
	game.go("title")
	expect(checkpoint_label("Place") == "기억의 나침반" and checkpoint_label("Detail") == "맞춘 별 2 / 3",
		"the checkpoint card describes the saved compass progress")
	saved_bytes = FileAccess.get_file_as_bytes(preview_save)
	click_button(game.hud, "새 여정")
	var focus := root.gui_get_focus_owner() as Button
	expect(game.modal != null and game.modal.get_children().any(func(child: Node) -> bool:
		return child is Label and child.text.contains("기억의 나침반")), "the new journey prompt identifies which checkpoint it replaces")
	expect(focus != null and focus.text == "돌아가기", "new journey confirmation defaults to returning")
	if focus != null and focus.text == "돌아가기":
		var stayed_inside := true
		for step_index in 4:
			press_key(KEY_TAB)
			var selection := root.gui_get_focus_owner()
			stayed_inside = stayed_inside and selection != null and selection.get_parent() == game.modal
		expect(stayed_inside and root.gui_get_focus_owner() == focus, "confirmation keeps keyboard focus inside the prompt")
		press_key(KEY_ENTER)
	else:
		click_button(game.modal, "돌아가기")
	focus = root.gui_get_focus_owner() as Button
	expect(game.modal == null and focus != null and focus.text == "새 여정"
		and FileAccess.get_file_as_bytes(preview_save) == saved_bytes, "cancel restores focus and preserves the same save")
	var blocked_slot := preview_save + ".tmp"
	expect(DirAccess.make_dir_absolute(blocked_slot) == OK, "the test blocks the checkpoint staging file")
	click_button(game.hud, "이어하기")
	expect(game.stage == "star_chart" and game.star_chart.matched == 2, "continue resumes at the previewed compass state")
	expect(not game.save_error and game.star_chart.guide.text.contains("3번")
		and FileAccess.get_file_as_bytes(preview_save) == saved_bytes,
		"continuing from a readable checkpoint keeps the next clue even when writing is blocked")
	DirAccess.remove_absolute(blocked_slot)
	Checkpoint.save(preview_save, "joint_archive", [], [], false, false, 3, ["war_ledger"])
	game.go("title")
	expect(checkpoint_label("Detail") == "읽은 기록 1 / 2", "the archive checkpoint shows how many records were read")
	saved_bytes = FileAccess.get_file_as_bytes(preview_save)
	expect(DirAccess.make_dir_absolute(blocked_slot) == OK, "the test blocks the new journey's staging file")
	click_button(game.hud, "새 여정")
	click_button(game.modal, "새 여정")
	var failed_body := game.modal.get_node_or_null("DialogBody") as Label if game.modal != null else null
	expect(game.stage == "title" and failed_body != null and failed_body.text.contains("공동 기록소")
		and FileAccess.get_file_as_bytes(preview_save) == saved_bytes,
		"a failed replacement keeps the title and the saved journey available")
	DirAccess.remove_absolute(blocked_slot)
	if game.stage == "title" and game.modal != null:
		click_button(game.modal, "다시 시도")
	expect(game.stage == "village" and Checkpoint.read(preview_save) == "village",
		"a successful retry replaces the checkpoint and starts the first chapter")
	Checkpoint.save(preview_save, "void_gate", [], [], false, false, 3, [], "shadow")
	game.go("title")
	expect(checkpoint_label("Place") == "공허의 문" and checkpoint_label("Detail") == "기습 편성", "the final battle checkpoint shows its saved party")
	Checkpoint.save(preview_save, "epilogue")
	game.go("title")
	expect(checkpoint_label("Place") == "에필로그" and checkpoint_label("Detail") == "여정 완료"
		and game.chapter_replay_button != null, "completed journeys show the epilogue and retain chapter replay")
	click_button(game.hud, "엔딩 다시 보기")
	await wait_for_battle_preparation()
	expect(game.stage == "epilogue", "the completed card can open the ending")
	legacy.set_value("progress", "stage", "unknown")
	legacy.save(preview_save)
	game.go("title")
	expect(not game.hud.has_node("CheckpointPreview") and Checkpoint.read(preview_save).is_empty(),
		"unrecognized data does not offer the checkpoint card")
	DirAccess.remove_absolute(preview_save)
	game.save_path = TEMP_SAVE
	game.go("title")

func checkpoint_label(label_name: String) -> String:
	var label := game.hud.get_node_or_null("CheckpointPreview/" + label_name) as Label
	return label.text if label != null else ""

func check_battle_help() -> void:
	await process_frame
	var progress := FileAccess.get_file_as_bytes(TEMP_SAVE)
	game.replay_mode = true
	game.go("village", false)
	click_button(game.hud, "일시정지")
	expect(game.modal != null and not game.modal.has_node("BattleHelpButton"), "exploration pause keeps its existing actions")
	var stage_keywords := {
		"forest": "서리 분쇄", "boss": "돌갑옷", "canal": "푸른 봉인", "bell_tower": "안전 지대",
		"escort_bridge": "수레 따라가기", "memory_nave": "기억의 노래", "beacon_platform": "측량 장치",
		"war_memory": "안전 구역으로", "reunion_crossing": "동료 지원", "void_gate": "여덟의 합동기"
	}
	for area in stage_keywords:
		game.replay_mode = true
		game.go(area, false)
		game.replay_mode = area == "void_gate"
		game.arena.combo_wait = 4.0
		click_button(game.hud, "일시정지")
		var paused := game.modal
		var open_help := paused.get_node_or_null("BattleHelpButton") as Button if paused != null else null
		if open_help == null:
			expect(false, "%s pause offers battle help" % area)
			continue
		if area == "war_memory":
			for step_index in 5:
				if root.gui_get_focus_owner() == open_help:
					break
				press_key(KEY_TAB)
			expect(root.gui_get_focus_owner() == open_help, "keyboard can reach battle help from pause")
			press_key(KEY_ENTER)
		else:
			platform_touch(open_help.get_global_rect().get_center())
		var panel := game.modal.get_node_or_null("BattleHelp")
		var advice := panel.get_node("Tactics") as Label if panel != null else null
		expect(advice != null and advice.text.contains(stage_keywords[area]) and advice.size.x <= panel.size.x - 100.0
			and not game.arena.is_processing(), "%s help explains the active encounter while combat stays paused" % area)
		if area == "bell_tower" and panel != null:
			await create_timer(0.15).timeout
			press_key(KEY_TAB)
			var target := panel.get_node_or_null("CompanionSkillsButton")
			expect(target != null and root.gui_get_focus_owner() == target, "Tab reaches the companion skills link from battle help")
			press_key(KEY_TAB)
			var combos := panel.get_node_or_null("ComboGuideButton")
			expect(combos != null and root.gui_get_focus_owner() == combos, "Tab reaches the combo guide after companion skills")
			if combos != null:
				press_key(KEY_TAB)
			expect(root.gui_get_focus_owner() == panel.get_node("Back") and is_equal_approx(game.arena.combo_wait, 4.0),
				"battle help holds keyboard focus and the combat clock")
		press_key(KEY_ESCAPE)
		expect(game.modal == paused and paused.visible and root.gui_get_focus_owner() == open_help
			and not game.arena.is_processing(), "%s help returns to the same paused encounter" % area)
		click_button(game.modal, "계속하기")
		expect(game.modal == null and game.arena.is_processing(), "%s resumes only on Continue" % area)
	game.replay_mode = true
	game.final_party = "shadow"
	game.go("void_gate", false)
	game.arena._finish(false)
	await create_timer(0.85).timeout
	var defeated := game.modal
	var help_button := defeated.get_node_or_null("BattleHelpButton") as Button if defeated != null else null
	expect(help_button != null, "final defeat offers battle help before retrying")
	if help_button != null:
		click_button(defeated, "전투 도움말")
		click_button(game.modal.get_node("BattleHelp"), "뒤로")
		expect(game.modal == defeated and game.arena.resolved and root.gui_get_focus_owner() == help_button,
			"leaving help restores the defeat menu and its focus")
		var encounter := game.arena.get_instance_id()
		click_button(game.modal, "다시 도전")
		expect(game.stage == "void_gate" and game.arena.get_instance_id() != encounter and not game.arena.resolved
			and game.final_party == "shadow" and game.arena.heroes[1].info.id == "sera" and game.arena.heroes[3].info.id == "tio",
			"retry still restarts the selected final battle after reading help")
	expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == progress, "reading help does not write the checkpoint")
	game.go("title")

func check_companion_skills() -> void:
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	game.replay_mode = true
	game.go("memory_nave", false)
	var battle := game.arena
	battle.combo_wait = 3.0
	click_button(game.hud, "일시정지")
	var paused := game.modal
	click_button(paused, "전투 도움말")
	var help := game.modal
	var help_panel := help.get_node("BattleHelp")
	var skills_link := help_panel.get_node_or_null("CompanionSkillsButton") as Button
	expect(skills_link != null, "battle help offers a guide for the current companions")
	if skills_link == null:
		game.go("title")
		return
	platform_touch(skills_link.get_global_rect().get_center())
	var guide := game.modal.get_node("CompanionSkills")
	expect(root.gui_get_focus_owner() == guide.get_node("Hero1") and guide.get_node("SkillName0").text == "기억의 노래"
		and guide.get_node("SkillEffect0").text.contains("침묵") and guide.get_node("SkillEffect0").text.contains("매회 최대 10"),
		"the guide opens on Yuna with her hymn's healing per pulse and silence removal")
	var guide_effect := guide.get_node("SkillEffect0") as Label
	var guide_cooldown := guide.get_node("SkillCooldown0") as Label
	var guide_back := guide.get_node("Back") as Button
	expect(guide_effect.get_theme_font_size("font_size") >= 26 and guide_cooldown.get_theme_font_size("font_size") >= 24
		and guide_back.size.y >= 72.0, "companion effects, cooldowns and Back remain readable and tappable at the small window scale")
	press_key(KEY_RIGHT)
	press_key(KEY_RIGHT)
	press_key(KEY_ENTER)
	expect(guide.get_node("SkillName1").text == "온기의 맹세" and guide.get_node("SkillEffect1").text.contains("42")
		and game.arena.focus == 1 and not game.arena.is_processing(), "keyboard reads Doran's healing without changing combat focus")
	press_key(KEY_ESCAPE)
	expect(game.modal == help and root.gui_get_focus_owner() == skills_link and not paused.visible,
		"Escape returns to battle help rather than dismissing the pause stack")
	click_button(help_panel, "뒤로")
	expect(game.modal == paused and game.arena == battle and battle.combo_wait == 3.0 and not battle.is_processing(),
		"returning from both guides preserves the stopped encounter")
	await create_timer(0.08).timeout

	game.go("escort_bridge", false)
	game.arena._finish(false)
	await create_timer(0.85).timeout
	var defeated := game.modal
	click_button(defeated, "전투 도움말")
	help_panel = game.modal.get_node("BattleHelp")
	var original_safe := Vector2(game.safe_l, game.safe_r)
	game.safe_l = 150.0
	game.safe_r = 130.0
	click_button(help_panel, "동료 기술")
	game.safe_l = original_safe.x
	game.safe_r = original_safe.y
	guide = game.modal.get_node("CompanionSkills")
	expect(guide.get_node("SkillName2").text == "근위의 맹세" and guide.get_node("SkillEffect2").text.contains("6.0초")
		and guide.get_node("SkillEffect2").text.contains("도란") and guide.get_node("SkillEffect2").text.contains("왕국의 맹세"),
		"the guide explains Cain's combo opportunity when opened from defeat")
	guide_effect = guide.get_node("SkillEffect2") as Label
	var effect_px := guide_effect.get_theme_font_size("font_size")
	var visible_height := guide_effect.get_line_count() * guide_effect.get_theme_font("font").get_height(effect_px)
	expect(guide_effect.get_line_count() == 2 and visible_height + guide_effect.get_theme_constant("line_spacing") <= guide_effect.size.y,
		"the long combo description wraps inside its own row with large side insets")
	click_button(guide, "뒤로")
	click_button(help_panel, "뒤로")
	expect(game.modal == defeated and game.arena.resolved, "closing the skills guide also restores defeat and retry")

	game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
	game.final_party = "shadow"
	game.go("void_gate", false)
	game.arena.select(3)
	click_button(game.hud, "일시정지")
	click_button(game.modal, "전투 도움말")
	press_key(KEY_TAB)
	press_key(KEY_ENTER)
	guide = game.modal.get_node("CompanionSkills")
	expect(guide.get_node("Hero1").accessibility_name.contains("세라") and guide.get_node("Hero3").accessibility_name.contains("티오")
		and guide.get_node("SkillName0").text == "측량 장치" and guide.get_node("SkillEffect0").text.contains("공격 준비")
		and guide.get_node("SkillCooldown0").text == "재사용 8.7초",
		"final formation shows Tio's interrupt and scales its full cooldown to the selected battle speed")
	expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "reading skills does not change the saved checkpoint")
	await create_timer(0.08).timeout
	game.battle_speed_percent = Game.NORMAL_BATTLE_SPEED
	game.go("title")

func check_combo_guide() -> void:
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	game.replay_mode = true
	game.go("memory_nave", false)
	var battle := game.arena
	battle.hymn_at = battle.heroes_by_id["edda"].at
	battle.hymn_left = 3.0
	battle.hymn_radius = 116.0
	click_button(game.hud, "일시정지")
	var paused := game.modal
	click_button(paused, "전투 도움말")
	var help := game.modal
	var help_panel := help.get_node("BattleHelp")
	var link := help_panel.get_node_or_null("ComboGuideButton") as Button
	expect(link != null, "battle help opens the current party's combo guide")
	if link == null:
		game.go("title")
		return
	press_key(KEY_TAB)
	press_key(KEY_TAB)
	press_key(KEY_ENTER)
	var guide := game.modal.get_node("ComboGuide")
	expect(guide.has_node("Combo_canticle") and guide.has_node("Combo_frost")
		and not guide.has_node("Combo_pierce") and not guide.has_node("Combo_oath") and not guide.has_node("Combo_final"),
		"the guide lists combos for the current party and encounter")
	expect(guide.get_node("Combo_canticle/Status").text == "발동 가능"
		and guide.get_node("Combo_frost/Status").text == "조건 필요"
		and guide.get_node("Combo_canticle/Condition").text.contains("에다"),
		"the guide uses actual combo readiness and describes how to meet the condition")
	press_key(KEY_ESCAPE)
	expect(game.modal == help and root.gui_get_focus_owner() == link, "Escape restores the exact combat help screen")
	click_button(help_panel, "뒤로")
	expect(game.modal == paused and game.arena == battle and is_equal_approx(battle.hymn_left, 3.0)
		and not battle.is_processing(), "reading combo status leaves the encounter untouched")
	await create_timer(0.08).timeout

	game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
	game.final_party = "shadow"
	game.go("void_gate", false)
	battle = game.arena
	battle.combo_wait = 3.0
	battle._deal(battle.foes[0], 4000)
	click_button(game.hud, "일시정지")
	click_button(game.modal, "전투 도움말")
	help_panel = game.modal.get_node("BattleHelp")
	click_button(help_panel, "합동기 안내")
	guide = game.modal.get_node("ComboGuide")
	expect(guide.has_node("Combo_shadow") and not guide.has_node("Combo_oath")
		and guide.get_node("Combo_shadow/Status").text == "재사용 4.0초"
		and guide.get_node("Combo_final/Status").text == "발동 가능",
		"the final combo is ready independently of the ordinary combo cooldown")
	click_button(guide, "뒤로")
	battle.release_final_combo()
	click_button(help_panel, "합동기 안내")
	guide = game.modal.get_node("ComboGuide")
	expect(guide.get_node("Combo_final/Status").text == "사용 완료"
		and guide.get_node("ComboCooldown").text.contains("12.0초") and is_equal_approx(battle.combo_wait, 3.0),
		"the guide shows the spent final combo and the speed-adjusted shared cooldown")
	click_button(guide, "뒤로")
	click_button(help_panel, "뒤로")
	click_button(game.modal, "계속하기")
	battle._finish(false)
	await create_timer(0.85).timeout
	var defeated := game.modal
	click_button(defeated, "전투 도움말")
	help_panel = game.modal.get_node("BattleHelp")
	click_button(help_panel, "합동기 안내")
	guide = game.modal.get_node("ComboGuide")
	expect(guide.get_node("Combo_final/Status").text == "사용 완료"
		and guide.get_node("Combo_shadow/Status").text == "전투 종료",
		"defeat keeps the final combo's usage visible")
	click_button(guide, "뒤로")
	click_button(help_panel, "뒤로")
	expect(game.modal == defeated and battle.resolved, "closing the combo guide also restores defeat")
	game.go("escort_bridge", false)
	click_button(game.hud, "일시정지")
	click_button(game.modal, "전투 도움말")
	click_button(game.modal.get_node("BattleHelp"), "합동기 안내")
	guide = game.modal.get_node("ComboGuide")
	expect(guide.get_node("Combo_oath/Condition").text.contains("8.0초"),
		"the oath's activation window follows battle speed")
	expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == saved, "the combo guide never writes the checkpoint")
	await create_timer(0.08).timeout
	game.battle_speed_percent = Game.NORMAL_BATTLE_SPEED
	game.go("title")

func check_audio_settings() -> void:
	game.go("title")
	var music_bus := AudioServer.get_bus_index(&"Music")
	var effects_bus := AudioServer.get_bus_index(&"Effects")
	expect(music_bus >= 0 and effects_bus >= 0 and game.music.bus == &"Music"
		and game.sfx.bus == &"Effects" and game.cue_sfx.bus == &"Effects", "all three players have separate music and shared effect routing")
	var progress := FileAccess.get_file_as_bytes(TEMP_SAVE)
	for step_index in 5:
		var focused := root.gui_get_focus_owner() as Button
		if focused != null and focused.text == "소리 설정":
			break
		press_key(KEY_TAB)
	press_key(KEY_ENTER)
	var panel := game.modal.get_node_or_null("AudioSettings") if game.modal != null else null
	expect(panel != null, "the title opens sound settings")
	if panel == null or music_bus < 0 or effects_bus < 0:
		return
	var music := panel.get_node("Music") as HSlider
	var effects := panel.get_node("Effects") as HSlider
	expect(music.value == 100 and effects.value == 100 and not AudioServer.is_bus_mute(music_bus)
		and is_zero_approx(AudioServer.get_bus_volume_db(music_bus)), "missing settings use the original mix")
	expect(root.gui_get_focus_owner() == music, "sound settings start with the music slider focused")
	press_key(KEY_TAB)
	expect(root.gui_get_focus_owner() == effects, "Tab moves to the effects slider")
	press_key(KEY_TAB)
	press_key(KEY_TAB)
	expect(root.gui_get_focus_owner() == music, "keyboard focus stays inside the settings panel")
	platform_touch(music.get_global_rect().get_center())
	expect(is_equal_approx(music.value, 50.0) and absf(AudioServer.get_bus_volume_db(music_bus) - linear_to_db(0.25)) < 0.05
		and is_zero_approx(AudioServer.get_bus_volume_db(effects_bus)), "touch adjusts only music with perceptual volume scaling")
	press_key(KEY_LEFT)
	expect(is_equal_approx(music.value, 45.0), "arrow input adjusts the focused slider")
	platform_touch(effects.get_global_rect().position + Vector2(1, effects.size.y * 0.5))
	expect(is_zero_approx(effects.value) and AudioServer.is_bus_mute(effects_bus)
		and not AudioServer.is_bus_mute(music_bus), "zero effects mutes both effect players and leaves music audible")
	await create_timer(0.6).timeout
	var stored := ConfigFile.new()
	expect(stored.load(TEMP_AUDIO) == OK and stored.get_value("audio", "Music", -1) == 45
		and stored.get_value("audio", "Effects", -1) == 0, "volume is saved while the settings panel stays open")
	press_key(KEY_ESCAPE)
	var title_focus := root.gui_get_focus_owner() as Button
	expect(game.modal == null and title_focus != null and title_focus.text == "소리 설정", "Escape restores title settings focus")
	game.replay_mode = true
	game.go("forest", false)
	game.replay_mode = false
	click_button(game.hud, "일시정지")
	click_button(game.modal, "소리 설정")
	expect(game.modal.has_node("AudioSettings") and not game.arena.is_processing(), "regular pause offers settings without resuming play")
	press_key(KEY_ESCAPE)
	click_button(game.modal, "계속하기")
	game.replay_mode = true
	click_button(game.hud, "일시정지")
	click_button(game.modal, "소리 설정")
	panel = game.modal.get_node_or_null("AudioSettings")
	expect(panel != null and not game.arena.is_processing(), "replay pause also offers settings and keeps battle frozen")
	if panel == null:
		return
	effects = panel.get_node("Effects") as HSlider
	platform_touch(effects.get_global_rect().get_center())
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(stored.load(TEMP_AUDIO) == OK and stored.get_value("audio", "Effects", -1) == 50,
		"system back flushes a pending volume change before closing settings")
	await process_frame
	var pause_focus := root.gui_get_focus_owner() as Button
	expect(game.modal != null and not game.arena.is_processing()
		and pause_focus != null and pause_focus.text == "소리 설정", "settings back restores pause and its focus")
	click_button(game.modal, "계속하기")
	expect(game.modal == null and game.arena.is_processing(), "resume restarts the same battle")
	expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == progress, "volume changes and replay pause leave the checkpoint unchanged")
	stored.erase_section("gameplay")
	stored.save(TEMP_AUDIO)
	var reloaded: Game = load("res://scenes/main.tscn").instantiate()
	reloaded.save_path = TEMP_SAVE
	reloaded.settings_path = TEMP_AUDIO
	root.add_child(reloaded)
	expect(reloaded.audio_levels[&"Music"] == 45 and reloaded.audio_levels[&"Effects"] == 50
		and absf(AudioServer.get_bus_volume_db(music_bus) - linear_to_db(0.45 * 0.45)) < 0.05
		and absf(AudioServer.get_bus_volume_db(effects_bus) - linear_to_db(0.25)) < 0.05
		and not AudioServer.is_bus_mute(effects_bus) and reloaded.battle_speed_percent == Game.NORMAL_BATTLE_SPEED,
		"an older audio-only file restores both volumes and defaults to standard battle speed")
	reloaded.silence()
	reloaded.queue_free()

func check_city() -> void:
	await advance(2)
	touch(Vector2(976, 327))
	walk_to_resident()
	expect(game.story_title.text == "세라" and not game.city_notes.has("sera"), "Sera points to the remaining clues if approached early")
	await advance()
	click(game.village_next.get_global_rect().get_center())
	walk_to_resident()
	await advance()
	expect(game.city_notes == ["rowen"], "reading the keeper's testimony records the first clue")
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "fog_city" and game.city_notes == ["rowen"], "the city resumes with the discovered testimony")
	click(game.village_next.get_global_rect().get_center())
	walk_to_resident()
	await advance()
	click(game.village_next.get_global_rect().get_center())
	walk_to_resident()
	await advance(3)
	expect(game.city_notes.has("sera"), "both testimonies unlock Sera as the guide")
	click(game.village_next.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "canal", "Sera leads the party to the canal")
	await advance(2)
	game.arena.set_process(false)
	expect(game.arena.heroes[game.arena.focus].info.id == "sera", "Sera can be controlled in the canal fight")
	var guide := game.arena.heroes[1]
	expect(guide.front_art[Unit.Pose.IMPACT] != null and guide.rear_art[Unit.Pose.STEP_ONE] != null
		and guide.rear_art[Unit.Pose.HIT] != null, "Sera has original action, rear walking, and rear hit poses")
	expect(game.arena.seal_count() == 2, "the collector starts with both memory seals")
	var collector := game.arena.foes[0]
	var full_hp := collector.hp
	game.arena._deal(collector, 20)
	expect(full_hp - collector.hp == 4, "two live seals absorb most damage")
	for unit in game.arena.heroes:
		unit.hp = 0
	game.arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	click_button(game.modal, "다시 도전")
	game.arena.set_process(false)
	expect(game.arena.seal_count() == 2 and game.arena.heroes[1].info.id == "sera", "canal retry restores seals and Sera")
	touch(Vector2(475, 335))
	expect(game.arena.seal_count() == 2, "a distant seal waits until the active hero reaches it")
	for frame in 120:
		game.arena.step(1.0 / 60.0)
	expect(game.arena.seal_count() == 1, "approaching the first seal opens it")
	touch(Vector2(843, 498))
	for frame in 170:
		game.arena.step(1.0 / 60.0)
	expect(game.arena.seal_count() == 0, "a second seal can be opened by tapping it")
	collector = game.arena.foes[0]
	full_hp = collector.hp
	game.arena._deal(collector, 20)
	expect(full_hp - collector.hp == 20, "the collector takes full damage after both seals open")
	var active := game.arena.heroes[1]
	expect(active.info.id == "sera" and game.skill_captions[0].text == "그림자 걸음", "Sera's own skills appear in the combat HUD")
	var nearby := closest_from(active.at)
	if nearby != null and active.hp > 0:
		game.arena.order(nearby.at - Vector2(0, 25))
		click(game.skill_buttons[1].get_global_rect().get_center())
	expect(active.cooldowns[1] > 0.0 and nearby != null and nearby.marked > 0.0, "Sera's mark works through the skill button")
	play_battle(90.0)
	expect(game.arena.won and game.arena.wave == 1, "the canal encounter ends after its own enemy group")
	if not game.arena.won:
		return
	expect(Checkpoint.read(TEMP_SAVE) == "city_clear", "the victory saves the ledger before the reward button is pressed")
	await create_timer(0.85).timeout
	click_button(game.modal, "장부 읽기")
	expect(game.stage == "city_clear", "the recovered ledger closes the chapter two introduction")
	await advance(3)
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "이어하기")
	expect(game.stage == "city_clear", "continue restores the ledger after victory")

func check_bell() -> void:
	if game.stage != "city_clear":
		return
	await advance(3)
	click_button(game.modal, "장부 돌려주기")
	expect(game.stage == "city_return", "the previous ledger checkpoint continues to the city return")
	if game.stage != "city_return":
		return
	click(game.village_next.get_global_rect().get_center())
	walk_to_resident()
	await advance(3)
	expect(game.city_notes.has("returned") and Checkpoint.progress(TEMP_SAVE).city_notes.has("returned"),
		"handing the ledger to Rowen is saved immediately")
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "city_return" and game.village_next.text.begins_with("종탑 회랑"), "resume continues beyond the delivered ledger")
	click(game.village_next.get_global_rect().get_center())
	expect(game.stage == "bell_trail", "Rowen's clue leads to the bell passage")
	if game.stage != "bell_trail":
		return
	touch(Vector2(340, 330))
	for frame in 180:
		game.village._process(1.0 / 60.0)
	expect(not game.city_notes.has("crest") and game.modal == null, "an unmatched plaque leaves the passage available")
	touch(Vector2(654, 387))
	walk_to_resident()
	await advance(2)
	expect(game.city_notes.has("crest"), "the leaf crest opens the correct passage")
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "bell_trail" and game.village_next.text.begins_with("종탑 안으로"), "the unlocked passage survives continue")
	click(game.village_next.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "bell_tower", "the crest leads to the tower encounter")
	if game.stage != "bell_tower":
		return
	await advance(3)
	game.arena.set_process(false)
	game.arena.bell.wait = 0.0
	game.arena.step(1.0 / 60.0)
	for unit in game.arena.heroes:
		unit.hp = 0
	game.arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	click_button(game.modal, "다시 도전")
	game.arena.set_process(false)
	expect(game.arena.bell.charge_left == 0.0 and game.arena.bell.wait > 0.0
		and Checkpoint.read(TEMP_SAVE) == "bell_tower", "retry resets the tower encounter at its checkpoint")
	var keeper := game.arena.foes[0]
	var protected_hero := game.arena.heroes[game.arena.focus]
	var exposed_hero := game.arena.heroes[0]
	protected_hero.at = Vector2(347, 464)
	exposed_hero.at = Vector2(650, 440)
	game.arena.bell.wait = 0.0
	game.arena.step(1.0 / 60.0)
	expect(game.arena.bell.charge_left > 0.0, "the tower encounter warns before ringing")
	touch(game.arena._light_badge(BellAttack.LIGHTS[0]).get_center())
	expect(game.arena.goal == Vector2(347, 464), "tapping the safe-area label orders movement to its center")
	game.arena._deal(keeper, 40)
	expect(game.arena.bell.pressure_left == 60, "focused damage visibly lowers the interruption threshold")
	game.arena._deal(keeper, 60)
	expect(game.arena.bell.charge_left == 0.0, "sufficient damage interrupts the bell")
	game.arena.bell.wait = 0.0
	game.arena.step(1.0 / 60.0)
	game.arena.bell.charge_left = 0.001
	var safe_hp := protected_hero.hp
	var exposed_hp := exposed_hero.hp
	game.arena.step(1.0 / 60.0)
	expect(protected_hero.hp == safe_hp and exposed_hero.hp < exposed_hp, "the ringing bell reaches only heroes outside the light")
	game.arena.bell.wait = 0.0
	game.arena.step(1.0 / 60.0)
	var edda := game.arena.heroes[2]
	game.arena.select(2)
	edda.at = keeper.at - Vector2(125, 0)
	game.arena.order(keeper.at - Vector2(0, 34))
	expect(game.arena.cast(0) and keeper.frozen > 0.0 and game.arena.bell.charge_left == 0.0, "Edda can interrupt a bell cast with her frost skill")
	play_battle(105.0)
	expect(game.arena.won and Checkpoint.read(TEMP_SAVE) == "chapter_two_end", "defeating the keeper saves the chapter ending")
	if not game.arena.won:
		return
	await create_timer(0.85).timeout
	click_button(game.modal, "도시로 돌아가기")
	expect(game.stage == "chapter_two_end", "victory opens the city reunion")
	await advance(3)
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "이어하기")
	expect(game.stage == "chapter_two_end", "continue preserves the completed chapter")

func check_bell_refuge_shortcut() -> void:
	game.go("bell_tower", false)
	var battle := game.arena
	battle.set_process(false)
	var shortcut := game.hud.get_node_or_null("BellRefugeButton") as Button
	expect(shortcut != null, "the bell encounter has a refuge shortcut")
	if shortcut == null:
		return
	var saved := FileAccess.get_file_as_bytes(TEMP_SAVE)
	var left := battle.heroes[0]
	var right := battle.heroes[1]
	battle.select(0)
	left.at = Vector2(485, 463)
	right.at = Vector2(815, 475)
	var keeper := battle.foes[0]
	var left_entry := battle.bell.refuge_entry(left.at)
	var right_entry := battle.bell.refuge_entry(right.at)
	expect(not shortcut.visible, "the refuge shortcut is hidden before a bell cast")
	battle.bell.wait = 0.0
	battle._step_bell(1.0 / 60.0)
	game._refresh_battle()
	var point := shortcut.get_global_rect().get_center()
	expect(shortcut.visible and game.bell_cast_panel.visible and game.impact_warning.visible,
		"the refuge shortcut is usable alongside the bell and impact countdowns")
	var aim_control := game.hud.get_node("AimPicker") as Button
	expect(shortcut.position.y == aim_control.position.y and shortcut.size.y >= 64.0
		and shortcut.get_rect().end.x < aim_control.position.x and game.objective.get_rect().end.x < shortcut.position.x,
		"the timed refuge action is near the skill row without covering the objective or aim control")
	var archer := battle.foes[1]
	var old_position := archer.at
	archer.at = Vector2(1090, 245)
	expect(battle.health_plates().any(func(plate: Dictionary) -> bool:
		return plate.unit == archer and not shortcut.get_global_rect().intersects(plate.rect)),
		"the upper enemy nameplate stays reachable while the refuge shortcut is visible")
	archer.at = old_position
	battle.order_target = keeper
	battle.range_slot = 0
	var cooldown := left.cooldowns[0]
	platform_touch(point)
	expect(battle.move_destination().is_equal_approx(left_entry) and battle.order_target == null
		and battle.range_slot == -1 and left.cooldowns[0] == cooldown and left.at == Vector2(485, 463),
		"touch orders a walk to the left light and cancels aim without casting or teleporting")
	for frame in 120:
		if not battle.goal_active or battle.bell.in_light(left.at):
			break
		battle._hero_turn(left, 0, 1.0 / 60.0)
	game._refresh_battle()
	expect(not shortcut.visible and battle.move_destination().is_equal_approx(left_entry) and game.bell_cast_panel.visible,
		"entering the light hides the shortcut without discarding the move order")
	click(game.party_buttons[1].get_global_rect().get_center())
	game._refresh_battle()
	click(point)
	expect(battle.focus == 1 and right.at == Vector2(815, 475) and battle.move_destination().is_equal_approx(right_entry),
		"switching teammates and clicking walks the newly selected hero toward the right light")
	battle.order(Vector2(750, 430))
	game._pause()
	platform_touch(point)
	expect(battle.move_destination() == Vector2(750, 430) and shortcut.focus_mode == Control.FOCUS_NONE,
		"the pause menu blocks touch and keyboard access to the refuge shortcut")
	game._resume()
	battle.set_process(false)
	press_at(point, true)
	battle._deal(keeper, BellAttack.INTERRUPT_DAMAGE)
	press_at(point, false)
	game._refresh_battle()
	expect(not shortcut.visible and battle.move_destination() == Vector2(750, 430),
		"a release after the bell was interrupted does not replace the previous movement order")
	battle.bell.wait = 0.0
	battle._step_bell(1.0 / 60.0)
	game._refresh_battle()
	battle.bell.charge_left = 0.01
	click(point)
	var hp := right.hp
	battle.step(1.0 / 60.0)
	game._refresh_battle()
	expect(not shortcut.visible and right.hp < hp and battle.move_destination().is_equal_approx(right_entry),
		"starting too late still takes toll damage and the hero keeps walking to the light")
	battle.bell.wait = 0.0
	battle._step_bell(1.0 / 60.0)
	game._refresh_battle()
	battle.resolved = true
	game._refresh_battle()
	expect(not shortcut.visible and FileAccess.get_file_as_bytes(TEMP_SAVE) == saved,
		"a finished encounter hides the shortcut and evasion does not write the checkpoint")
	game.go("forest", false)
	expect(not game.hud.has_node("BellRefugeButton"), "the shortcut is absent in other encounters")
	await process_frame

func check_canal_seal_shortcut() -> void:
	game.go("canal", false)
	var battle := game.arena
	battle.set_process(false)
	var shortcut := game.hud.get_node_or_null("CanalSealButton") as Button
	expect(shortcut != null, "the canal has a shortcut to the nearest active seal")
	if shortcut == null:
		return
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var point := shortcut.get_global_rect().get_center()
	var lead := battle.heroes[battle.focus]
	var collector := battle.foes[0]
	var right_approach := Vector2(825, 511)
	var left_approach := Vector2(457, 348)
	lead.at = Vector2(650, 423)
	battle.order_target = collector
	battle.preview(0)
	var starting_position := lead.at
	var cooldown := lead.cooldowns[0]
	platform_touch(point)
	game._refresh_battle()
	expect(battle.move_destination() == right_approach and battle.order_target == null and lead.at == starting_position
		and battle.range_slot == -1 and lead.cooldowns[0] == cooldown and battle.seal_count() == 2,
		"touch selects the actual closer approach without casting, teleporting or opening the seal early")
	expect(shortcut.visible and shortcut.disabled and shortcut.text.contains("이동 중"),
		"an existing seal order displays the in-progress state and prevents repeat taps")
	click(point)
	expect(battle.move_destination() == right_approach, "repeated taps keep the active seal destination")
	click(Vector2(600, 410))
	game._refresh_battle()
	expect(battle.move_destination() == Vector2(600, 410) and not shortcut.disabled and battle.seal_count() == 2,
		"a ground order cancels the seal approach and makes the shortcut available again")
	click(point)
	game._refresh_battle()
	game._pause()
	expect(not battle.is_processing() and battle.move_destination() == right_approach
		and shortcut.focus_mode == Control.FOCUS_NONE, "pausing preserves the seal approach and closes keyboard access to the shortcut")
	game._resume()
	battle.set_process(false)
	for frame in 60:
		if not battle.goal_active:
			break
		battle._hero_turn(lead, battle.focus, 1.0 / 60.0)
	game._refresh_battle()
	var hp := collector.hp
	battle._deal(collector, 20)
	expect(battle.seal_count() == 1 and not shortcut.disabled and collector.hp == hp - 12,
		"arriving opens exactly one seal and applies the existing one-seal armor reduction")
	expect(shortcut.text == "남은 봉인으로", "the shortcut names the remaining seal after the first one opens")
	click(point)
	game._refresh_battle()
	expect(battle.move_destination() == left_approach and shortcut.disabled,
		"the remaining seal is chosen even when the opened seal is closer")
	click(game.party_buttons[0].get_global_rect().get_center())
	game._refresh_battle()
	expect(battle.focus == 0 and battle.move_destination() == Vector2.INF and not shortcut.disabled,
		"switching heroes cancels the old order and restores the shortcut")
	touch(Vector2(475, 335))
	game._refresh_battle()
	expect(battle.move_destination() == left_approach and shortcut.disabled,
		"directly tapping the seal uses the same approach and button state")
	lead = battle.heroes[battle.focus]
	for frame in 120:
		if not battle.goal_active:
			break
		battle._hero_turn(lead, battle.focus, 1.0 / 60.0)
	game._refresh_battle()
	expect(battle.seal_count() == 0 and not shortcut.visible and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"opening the last seal hides the shortcut without changing the battle checkpoint")
	game._pause()
	click_button(game.modal, "전투 다시 시작")
	click_button(game.modal, "다시 시작")
	game.arena.set_process(false)
	shortcut = game.hud.get_node("CanalSealButton") as Button
	expect(game.arena != battle and game.arena.seal_count() == 2 and shortcut.visible and not shortcut.disabled,
		"the restart menu restores both seals and the shortcut")
	shortcut.grab_focus()
	press_key(KEY_ENTER)
	expect(game.arena.move_destination() == left_approach, "keyboard activation from the starting position picks the left seal")
	var lantern := game.arena.foes[2]
	lantern.at = Vector2(896, 501)
	touch(Vector2(885, 480))
	expect(game.arena.order_target == lantern and game.arena.seal_order == -1,
		"an enemy body beside the visible seal badge takes precedence over the seal's extended touch area")
	touch(Vector2(843, 432))
	expect(game.arena.move_destination() == right_approach and game.arena.seal_order == 1,
		"the upper edge of the larger seal badge is an active seal target")
	game.arena.resolved = true
	game._refresh_battle()
	expect(not shortcut.visible, "the shortcut is hidden after the battle resolves with seals remaining")
	game.go("forest", false)
	expect(not game.hud.has_node("CanalSealButton"), "other encounters have no seal shortcut")
	await process_frame

func check_hymn_route_shortcut() -> void:
	var original_speed := game.battle_speed_percent
	game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
	game.go("memory_nave", false)
	var battle := game.arena
	battle.set_process(false)
	var shortcut := game.hud.get_node_or_null("HymnRouteButton") as Button
	expect(shortcut != null, "the chapel has a route shortcut for an active hymn")
	if shortcut == null:
		game.battle_speed_percent = original_speed
		return
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var point := shortcut.get_global_rect().get_center()
	var hero := battle.heroes[0]
	var yuna := battle.heroes_by_id["yuna"]
	yuna.at = Vector2(530, 425)
	hero.at = Vector2(375, 428)
	hero.hp = hero.max_hp - 35
	hero.mute_left = 1.6
	var center := Vector2(590, 428)
	expect(not shortcut.visible, "the route remains hidden before the hymn is cast")
	battle.select(1)
	battle.cast(0, center)
	game._refresh_battle()
	expect(not shortcut.visible, "a selected hero already in the hymn is not offered a route")
	battle.select(0)
	game._refresh_battle()
	expect(shortcut.visible and shortcut.text.ends_with("6.7초"), "the route for a silenced hero shows the active hymn's real duration at 75 percent")
	var prior_hp := hero.hp
	var prior_cooldown := yuna.cooldowns[0]
	var start := hero.at
	battle.order_target = battle.foes[0]
	platform_touch(point)
	var entry := battle.move_destination()
	print("Hymn walk distance: center %.1f, ordered %.1f" % [start.distance_to(center), start.distance_to(entry)])
	expect(battle._in_hymn(entry) and start.distance_to(entry) + 80.0 < start.distance_to(center),
		"the hymn route shortens the walk by stopping just inside the healing area")
	expect(battle.order_target == null and hero.at == start
		and hero.hp == prior_hp and hero.mute_left == 1.6 and yuna.cooldowns[0] == prior_cooldown,
		"one touch while silenced replaces the attack with a normal move and spends no skill")
	game._pause()
	expect(shortcut.focus_mode == Control.FOCUS_NONE and not battle.is_processing() and battle.move_destination() == entry,
		"pausing keeps the hymn route while removing keyboard access")
	game._resume()
	battle.set_process(false)
	for frame in 120:
		battle._hero_turn(hero, battle.focus, 1.0 / 60.0)
		if battle.move_destination() == Vector2.INF:
			break
	game._refresh_battle()
	expect(not shortcut.visible and hero.at.distance_to(entry) <= 2.0 and hero.mute_left > 0.0
		and battle._in_hymn(hero.at) and game.objective.text.contains("다음 회복"),
		"entering the hymn confirms a safe stop and explains that cleansing waits for the pulse")
	battle._step_hymn(1.0)
	expect(hero.hp == prior_hp + 10 and hero.mute_left == 0.0, "the real hymn pulse heals and clears silence after the move")
	battle.select(3)
	battle.heroes[3].at = Vector2(1000, 520)
	battle.preview(0)
	game._refresh_battle()
	var skill_cooldown := battle.heroes[3].cooldowns[0]
	click(point)
	expect(battle._in_hymn(battle.move_destination()) and battle.range_slot == -1 and battle.heroes[3].cooldowns[0] == skill_cooldown,
		"the route cancels an aimed skill without consuming it")
	battle.order(Vector2(780, 347))
	press_at(point, true)
	battle._step_hymn(4.0)
	press_at(point, false)
	game._refresh_battle()
	expect(not shortcut.visible and battle.move_destination() == Vector2(780, 347) and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"releasing after expiration preserves the previous order and the checkpoint")
	game.final_party = "royal"
	game.go("void_gate", false)
	battle = game.arena
	battle.set_process(false)
	battle.select(2)
	battle.heroes[2].at = Vector2(620, 420)
	battle.cast(0)
	battle.select(0)
	battle.heroes[0].at = Vector2(360, 440)
	battle._deal(battle.foes[0], battle.foes[0].max_hp)
	game._refresh_battle()
	shortcut = game.hud.get_node_or_null("HymnRouteButton") as Button
	expect(shortcut != null and shortcut.visible and not game.final_combo_button.disabled
		and not shortcut.get_global_rect().intersects(game.final_combo_button.get_global_rect()),
		"the royal formation's hymn route and the final combo remain independently available")
	battle.resolved = true
	game._refresh_battle()
	expect(shortcut != null and not shortcut.visible, "resolving the battle hides the hymn route")
	game.final_party = "standard"
	game.battle_speed_percent = original_speed
	game.go("void_gate", false)
	expect(not game.hud.has_node("HymnRouteButton"), "a formation without Yuna has no hymn shortcut")
	await process_frame

func walk_to_resident() -> void:
	for frame in 230:
		if game.modal != null:
			break
		game.village._process(1.0 / 60.0)

func check_fortress() -> void:
	if game.stage != "chapter_two_end":
		return
	await advance(3)
	click_button(game.modal, "옛 성채로")
	expect(game.stage == "fortress_gate", "the saved chapter two ending leads directly to the old fortress")
	if game.stage != "fortress_gate":
		return
	var village := game.village
	expect(village.objective_resident == 1 and game.village_next.size.y == 72.0,
		"the fortress singles out Cain and uses the larger exploration button")
	var cain_label_top: Vector2 = Game.ChapterThree.RESIDENTS[1][2] - Vector2(0, 160)
	touch(cain_label_top)
	expect(village.resident == 1 and village.move_destination() == village.meeting_point(1),
		"touching the upper part of Cain's label sets his meeting point")
	touch(Vector2(350, 326))
	walk_to_resident()
	await advance()
	expect(not game.fortress_ready and game.stage == "fortress_gate", "the optional memorial gives context without replacing the meeting")
	click(game.village_next.get_global_rect().get_center())
	expect(village.move_destination() == village.meeting_point(1),
		"the fortress shortcut and Cain's label lead to the same meeting point")
	walk_to_resident()
	await advance(4)
	expect(game.fortress_ready and Checkpoint.progress(TEMP_SAVE).fortress_ready, "Cain's meeting unlocks the escort and saves immediately")
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "fortress_gate" and game.village_next.text.begins_with("피난대 호위"), "resuming skips an already completed meeting")
	expect(game.village.objective_resident == -1, "resuming a completed meeting clears Cain's objective marker")
	click(game.village_next.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "escort_bridge", "the fortress scene leads to the escort battle")
	if game.stage != "escort_bridge":
		return
	await advance(3)
	var arena := game.arena
	arena.set_process(false)
	var wagon = arena.escort
	expect(arena.heroes[arena.focus].info.id == "cain" and game.skill_captions[0].text == "창끝 돌파", "Cain is playable with his own spear skills")
	var cain := arena.heroes[1]
	expect(cain.front_art[Unit.Pose.IMPACT] != null and cain.rear_art[Unit.Pose.STEP_ONE] != null
		and cain.rear_art[Unit.Pose.HIT] != null, "Cain uses original spear, rear walking, and recoil poses")
	var first_guard := arena.foes[0]
	first_guard.at = cain.at + Vector2(206, 16)
	var gap := cain.at.distance_to(first_guard.at)
	click(game.skill_buttons[0].get_global_rect().get_center())
	expect(cain.cooldowns[0] > 0.0 and cain.at.distance_to(first_guard.at) < gap and first_guard.hp < first_guard.max_hp,
		"Cain closes distance and deals damage through the spear skill button")
	var start: Vector2 = wagon.at
	for hero in arena.heroes:
		hero.at = Vector2(180, 304)
	for enemy in arena.foes:
		enemy.at = Vector2(1060, 304)
		enemy.frozen = 4.0
	arena.step(1.0 / 60.0)
	expect(wagon.at == start, "the wagon waits while no ally is nearby")
	arena.order(Vector2(207, 319))
	expect(not arena.escort_follow, "issuing another movement order leaves follow mode")
	click(game.escort_button.get_global_rect().get_center())
	expect(arena.escort_follow, "the HUD button resumes escort follow")
	arena.order(Vector2(207, 319))
	touch(wagon.at + Vector2(0, -25))
	expect(arena.escort_follow, "tapping the wagon follows it with the active ally")
	for frame in 100:
		arena.step(1.0 / 60.0)
	expect(wagon.at.x > start.x + 5.0, "an allied escort gives the wagon room to advance")
	var foe := arena.foes[0]
	foe.at = wagon.at + Vector2(65, 0)
	var blocked_at: Vector2 = wagon.at
	arena.step(1.0 / 60.0)
	expect(wagon.at == blocked_at, "a close enemy keeps the wagon from advancing")
	foe.frozen = 0.0
	foe.warning = 0.001
	foe.warning_total = 1.0
	foe.warning_at = wagon.at
	foe.warning_radius = 45.0
	foe.warning_power = 25
	var before: int = wagon.hp
	arena.step(1.0 / 60.0)
	expect(wagon.hp == before - 25, "enemy attacks that reach the wagon hurt the convoy")
	wagon.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	expect(arena.resolved and not arena.won and Checkpoint.read(TEMP_SAVE) == "escort_bridge", "losing the wagon fails the encounter without losing the checkpoint")
	click_button(game.modal, "다시 도전")
	arena = game.arena
	arena.set_process(false)
	expect(arena.escort.at == EscortWagon.ROUTE[0] and arena.escort.hp == EscortWagon.MAX_HP
		and arena.escort_follow, "retry restores the wagon, escort, and starting position")
	play_battle(115.0)
	expect(arena.won and arena.escort.leg == 1 and arena.escort.arrived(), "the wagon survives the second group and reaches the exit")
	if not arena.won:
		return
	expect(Checkpoint.read(TEMP_SAVE) == "chapter_three_end", "arrival saves the ending before opening the reward")
	await create_timer(0.85).timeout
	click_button(game.modal, "피난처로")
	expect(game.stage == "chapter_three_end", "a successful escort opens the reunion")
	await advance(3)
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "이어하기")
	expect(game.stage == "chapter_three_end", "the ending can be restored after an escort victory")

func check_chapel() -> void:
	await advance(3)
	click_button(game.modal, "아래 성가당으로")
	expect(game.stage == "lower_chapel", "chapter three checkpoint leads to the chapel")
	if game.stage != "lower_chapel":
		return
	expect(not Checkpoint.progress(TEMP_SAVE).chapel_ready, "chapel begins with Yuna unvisited")
	var village := game.village
	expect(village.objective_resident == 0 and game.village_next.size.y == 72.0,
		"the chapel highlights Yuna with the larger exploration action")
	var label_top: Vector2 = Game.ChapterFour.RESIDENTS[0][2] - Vector2(0, 152)
	touch(label_top)
	expect(village.resident == 0 and village.move_destination() == village.meeting_point(0),
		"touching the upper part of Yuna's nameplate sets her meeting point")
	touch(game.village_next.get_global_rect().get_center())
	expect(village.resident == -1 and village.move_destination() == Vector2.INF and game.village_next.text == "유나 만나기",
		"the chapel action stops a walk started from Yuna's nameplate")
	touch(game.village_next.get_global_rect().get_center())
	expect(village.resident == 0 and village.move_destination() == village.meeting_point(0),
		"Yuna's shortcut uses the same meeting point as her nameplate")
	walk_to_resident()
	expect(game.modal != null and game.story_title.text == "유나" and game.story_photo.texture != null,
		"chapel objective brings Leon to Yuna and shows her portrait")
	await advance(4)
	expect(Checkpoint.progress(TEMP_SAVE).get("chapel_ready", false), "Yuna's recruitment survives a restart")
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "lower_chapel" and game.village.objective_resident == -1
		and game.village_next.text.begins_with("예배실로"),
		"the chapel restores the nave action and clears the meeting marker")
	click(game.village_next.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "memory_nave", "resuming after recruitment enters the encounter")
	if game.arena == null:
		return
	await advance(3)
	var arena := game.arena
	arena.set_process(false)
	var yuna := arena.heroes[1]
	expect(arena.focus == 1 and yuna.info.id == "yuna", "chapter four begins with Yuna selected")
	var cantor := arena.foes[0]
	cantor.attack_wait = 30.0
	var near_ally := arena.heroes[0]
	var distant := arena.heroes[2]
	var fallen := arena.heroes[3]
	yuna.at = Vector2(360, 400)
	near_ally.at = Vector2(490, 430)
	distant.at = Vector2(315, 518)
	fallen.at = Vector2(513, 433)
	near_ally.hp -= 52
	distant.hp -= 25
	fallen.hp = 0
	near_ally.mute_left = 2.0
	var near_hp := near_ally.hp
	var far_hp := distant.hp
	var song := game.skill_buttons[0].get_global_rect().get_center()
	press_at(song, true)
	await create_timer(0.50).timeout
	press_at(song, false)
	expect(arena.range_slot == 0, "holding the hymn button opens floor targeting")
	expect(not arena.cast(0, Vector2(740, 416)) and arena.range_slot == 0 and yuna.cooldowns[0] == 0,
		"out of range hymn leaves the aim and cooldown untouched")
	expect(not arena.cast(0, Vector2(360, 115)) and arena.range_slot == 0 and yuna.cooldowns[0] == 0,
		"off-floor hymn taps cannot be redirected into cast range")
	touch(Vector2(520, 430))
	expect(arena.hymn_at == Vector2(520, 430) and arena.range_slot == -1, "a floor tap places the hymn at the chosen point")
	expect(near_ally.hp > near_hp and near_ally.mute_left == 0.0 and distant.hp == far_hp and fallen.hp == 0,
		"hymn heals and cleanses living allies inside its ring only")
	distant.at = Vector2(525, 435)
	for frame in 64:
		arena.step(1.0 / 60.0)
	expect(distant.hp > far_hp, "a later hymn pulse heals allies who enter the ring")
	cantor.at = Vector2(625, 424)
	near_ally.at = Vector2(510, 430)
	distant.at = Vector2(510, 520)
	yuna.at = Vector2(325, 430)
	cantor.attack_wait = 0.0
	cantor.attacks = 1
	arena._enemy_turn(cantor, 1.0 / 60.0)
	expect(cantor.warning > 0.0 and cantor.warning_mutes, "the cantor telegraphs its silence attack before impact")
	var center := cantor.warning_at
	near_ally.at = center
	yuna.at = center + Vector2(-205, 0)
	distant.at = center + Vector2(0, 94)
	arena.select(2)
	arena.preview(0)
	var protected_hp := near_ally.hp
	var safe_hp := yuna.hp
	arena._enemy_turn(cantor, cantor.warning)
	expect(near_ally.mute_left == 0.0 and distant.mute_left > 0.0 and yuna.mute_left == 0.0,
		"hymn provides shelter from a silence pulse while heroes outside the warning dodge")
	expect(near_ally.hp < protected_hp and yuna.hp == safe_hp, "the red ring deals damage even inside the hymn")
	expect(arena.range_slot == -1 and not arena.cast(0), "silence dismisses aim and temporarily blocks casting")
	game._refresh_battle()
	expect(game.skill_buttons[0].disabled and game.skill_tags[0].text.contains("침묵")
		and game.objective.text.begins_with("침묵 상태"), "HUD replaces the warning with current silence guidance")
	for unit in arena.heroes:
		unit.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	expect(Checkpoint.read(TEMP_SAVE) == "memory_nave", "defeat leaves the encounter checkpoint intact")
	click_button(game.modal, "다시 도전")
	arena = game.arena
	arena.set_process(false)
	expect(arena.heroes[1].hp == arena.heroes[1].max_hp and arena.heroes[2].mute_left == 0.0
		and arena.hymn_left == 0.0, "retry resets the hymn, silence and party health")
	yuna = arena.heroes[1]
	yuna.hp -= 68
	click(game.skill_buttons[0].get_global_rect().get_center())
	expect(arena.hymn_at == yuna.at and arena.hymn_left > 0.0, "tapping the hymn casts at Yuna's feet")
	for frame in 310:
		arena._step_hymn(1.0 / 60.0)
	expect(yuna.hp == yuna.max_hp - 18 and arena.hymn_left == 0.0, "the hymn heals exactly five times at 60 FPS")
	yuna.hp = yuna.max_hp
	play_battle(110.0)
	expect(arena.won and arena.wave == 1 and arena.foes[0].attacks > 0, "the chapel can be cleared without spawning a forest wave")
	if not arena.won:
		return
	expect(Checkpoint.read(TEMP_SAVE) == "chapter_four_end", "chapter four victory saves its ending immediately")
	await create_timer(0.85).timeout
	click_button(game.modal, "기억을 들으러")
	expect(game.stage == "chapter_four_end", "victory opens the chapel epilogue")
	await advance(4)
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "이어하기")
	expect(game.stage == "chapter_four_end" and game.story_title.text == "유나",
		"continue restores the chapter four ending")

func check_observatory() -> void:
	await advance(4)
	click_button(game.modal, "천문대로")
	expect(game.stage == "star_observatory", "chapter four checkpoint leads to the observatory")
	if game.stage != "star_observatory":
		return
	expect(Checkpoint.progress(TEMP_SAVE).star_progress == -1, "observatory starts before meeting Tio")
	click(game.village_next.get_global_rect().get_center())
	walk_to_resident()
	expect(game.modal != null and game.story_title.text == "티오" and game.story_photo.texture != null, "observatory shows Tio's portrait and dialogue")
	await advance(4)
	expect(Checkpoint.progress(TEMP_SAVE).star_progress == 0, "meeting Tio saves the compass invitation")
	click(game.village_next.get_global_rect().get_center())
	expect(game.stage == "star_chart", "Tio opens the playable compass")
	if game.stage != "star_chart":
		return
	var chart := game.star_chart
	expect(chart.continue_button.disabled, "the beacon remains locked until all three stars align")
	var hint := chart.get_node_or_null("ObservationHint") as Label
	expect(hint != null and hint.text.contains("1번") and chart.buttons[0].size.y == 66.0,
		"the first observation and the larger direction buttons are shown")
	click_button(game.hud, "일시정지")
	expect(chart.buttons[6].focus_mode == Control.FOCUS_NONE, "the pause modal keeps keyboard focus off the compass")
	click_button(game.modal, "계속하기")
	expect(chart.buttons[6].focus_mode == Control.FOCUS_ALL, "resuming returns keyboard control to the compass")
	click(chart.buttons[6].get_global_rect().get_center())
	click(chart.buttons[3].get_global_rect().get_center())
	expect(chart.guide.text.contains("남동") and chart.guide.text.contains("2번")
		and hint != null and hint.text.contains("2번"),
		"a wrong direction is named without changing the current observation")
	expect(chart.matched == 1 and chart.continue_button.disabled
		and Checkpoint.progress(TEMP_SAVE).star_progress == 1, "a wrong choice preserves the first confirmed star")
	game.go("title")
	click_button(game.hud, "이어하기")
	chart = game.star_chart
	expect(game.stage == "star_chart" and chart.matched == 1 and chart.buttons[6].disabled, "continue restores the marked star and the next step")
	hint = chart.get_node_or_null("ObservationHint") as Label
	expect(hint != null and hint.text.contains("2번") and chart.guide.text.contains("2번"),
		"both sides of the chart show the restored next observation")
	var second: Vector2 = chart.buttons[1].get_global_rect().get_center()
	touch(second)
	expect(chart.matched == 2, "touch selects the next star")
	click(chart.buttons[3].get_global_rect().get_center())
	expect(chart.matched == 3 and not chart.continue_button.disabled
		and Checkpoint.progress(TEMP_SAVE).star_progress == 3, "the third star saves and unlocks the beacon")
	expect(hint != null and hint.text.contains("확인했습니다"), "the completed observations stop asking for a next star")
	click(chart.continue_button.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "beacon_platform", "aligned compass opens the beacon encounter")
	if game.arena == null:
		return
	await advance(2)
	var arena := game.arena
	arena.set_process(false)
	var tio := arena.heroes[1]
	expect(arena.focus == 1 and tio.info.id == "tio", "the beacon starts with Tio selected")
	var guardian := arena.foes[0]
	guardian.at = Vector2(688, 423)
	tio.at = Vector2(511, 423)
	arena.heroes[0].at = Vector2(560, 425)
	var nearby := arena.foes[1]
	nearby.at = Vector2(747, 448)
	var distant := arena.foes[2]
	distant.at = Vector2(958, 495)
	for foe in [nearby, distant]:
		foe.warning = 1.3
		foe.warning_total = 1.3
		foe.warning_at = foe.at
		foe.warning_radius = 80.0
	guardian.attack_wait = 0.0
	guardian.attacks = 1
	arena._enemy_turn(guardian, 1.0 / 60.0)
	expect(guardian.warning > 0.0 and game.cue_text.begins_with("별빛 파동"), "guardian telegraphs its wide attack")
	guardian.warning = 0.04
	var skill := game.skill_buttons[0].get_global_rect().get_center()
	press_at(skill, true)
	await create_timer(0.50).timeout
	press_at(skill, false)
	touch(Vector2(663, 427))
	expect(guardian.warning == 0.0 and guardian.hp < guardian.max_hp and tio.cooldowns[0] > 0.0 and nearby.warning == 0.0
		and distant.warning > 0.0 and game.cue_text.begins_with("공격 준비"), "Tio's aimed device cancels two nearby warnings and preserves the distant one")
	var hero := arena.heroes[0]
	var before := hero.hp
	arena._enemy_turn(guardian, 0.05)
	expect(hero.hp == before, "the canceled warning cannot resolve on the next frame")
	guardian.warning = 1.3
	arena.order_attack(distant)
	tio.cooldowns[0] = 0.0
	game._refresh_battle()
	expect(game.skill_tags[0].text == "파동 중단" and game.objective.text.contains("측량 장치"),
		"the beacon advertises the interrupt only when Tio can reach the wave")
	touch(skill)
	expect(guardian.warning == 0.0 and tio.cooldowns[0] > 0.0 and distant.warning > 0.0,
		"a quick device tap stops the wave even while a distant enemy was selected")
	guardian.warning = 1.3
	game._refresh_battle()
	expect(game.objective.text.contains("붉은 원 밖") and game.skill_tags[0].text != "파동 중단",
		"the beacon recommends dodging while the device is on cooldown")
	tio.cooldowns[0] = 0.0
	tio.at = Vector2(305, 423)
	game._refresh_battle()
	expect(game.objective.text.contains("붉은 원 밖") and game.skill_tags[0].text != "파동 중단",
		"the beacon recommends dodging when Tio cannot reach the wave")
	for unit in arena.heroes:
		unit.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	expect(Checkpoint.read(TEMP_SAVE) == "beacon_platform", "defeat preserves the beacon and solved compass checkpoint")
	click_button(game.modal, "다시 도전")
	arena = game.arena
	arena.set_process(false)
	expect(arena.heroes[1].hp == arena.heroes[1].max_hp and arena.heroes[1].cooldowns[0] == 0.0
		and Checkpoint.progress(TEMP_SAVE).star_progress == 3, "retry restores Tio without replaying the puzzle")
	play_battle(105.0)
	expect(arena.won and arena.wave == 1, "the beacon can be won without spawning a forest wave")
	if not arena.won:
		return
	expect(Checkpoint.read(TEMP_SAVE) == "chapter_five_end", "beacon victory saves the new ending immediately")
	await create_timer(0.85).timeout
	click_button(game.modal, "봉화 밝히기")
	expect(game.stage == "chapter_five_end", "victory opens the beacon epilogue")
	await advance(4)
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "이어하기")
	expect(game.stage == "chapter_five_end" and game.story_title.text == "티오", "continue restores the chapter five ending")

func check_archive() -> void:
	await advance(4)
	click_button(game.modal, "공동 기록소로")
	expect(game.stage == "joint_archive", "chapter five checkpoint leads to the joint archive")
	if game.stage != "joint_archive":
		return
	expect(Checkpoint.progress(TEMP_SAVE).archive_records.is_empty(), "the archive starts with both records unread")
	expect(game.village.objective_resident == 0 and game.village_next.size.y == 72.0
		and game.objective.text.contains("전쟁 장부"),
		"the archive names and highlights the next record and uses the larger touch action")
	touch(Vector2(892, 257))
	expect(game.village.resident == 1 and game.village.move_destination() == game.village.meeting_point(1),
		"the top edge of the seal order nameplate opens the optional first reading")
	if game.village.resident != 1:
		touch(Vector2(892, 361))
	walk_to_resident()
	expect(game.story_lines.size() == 1 and game.story_copy.text.contains("다섯 왕국")
		and game.story_copy.text.contains("표지석"), "the single seal order page retains both clues")
	expect(not game.village.visited[1], "opening the seal order does not mark it read until the dialogue finishes")
	await advance()
	expect(Checkpoint.progress(TEMP_SAVE).archive_records == ["seal_order"],
		"the seal order can be read first and saves independently")
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "joint_archive" and game.village.visited == [false, true],
		"continuing restores the specific archive record already read")
	expect(game.village.objective_resident == 0 and game.objective.text.contains("1 / 2")
		and game.objective.text.contains("전쟁 장부"),
		"the resumed archive shows the count and points to the unread war ledger")
	click(game.village_next.get_global_rect().get_center())
	expect(game.village.move_destination() == game.village.meeting_point(0),
		"the archive shortcut walks to the same point as the target's nameplate")
	walk_to_resident()
	expect(game.story_lines.size() == 1 and game.story_title.text == "리안"
		and game.story_copy.text.contains("전쟁이 끝난 날"), "the ledger retains Rian's link to the end of the war")
	await advance()
	expect(Checkpoint.progress(TEMP_SAVE).archive_records.size() == 2, "reading both records opens the throne hall")
	expect(game.village.objective_resident == -1 and game.village_next.text.begins_with("왕좌의 홀로"),
		"finishing both records clears the objective marker and points to the throne")
	click(game.village_next.get_global_rect().get_center())
	expect(game.stage == "sealed_throne" and game.story_title.text == "무명의 왕" and game.story_photo.texture != null,
		"the throne scene opens with the Nameless King's portrait and testimony")
	if game.stage != "sealed_throne":
		return
	await advance(4)
	click_button(game.modal, "전쟁의 기억으로")
	await wait_for_battle_preparation()
	expect(game.stage == "war_memory", "the King's testimony leads to the playable war memory")
	if game.arena == null:
		return
	await advance(2)
	var arena := game.arena
	arena.set_process(false)
	var echo := arena.foes[0]
	var leader := arena.heroes[0]
	var ally := arena.heroes[1]
	var safe := arena.heroes[2]
	echo.at = Vector2(664, 410)
	leader.at = Vector2(558, 467)
	ally.at = Vector2(539, 379)
	safe.at = Vector2(756, 423)
	echo.attack_wait = 0.0
	echo.attacks = 1
	arena._enemy_turn(echo, 1.0 / 60.0)
	var lane := echo.warning_lane
	expect(echo.warning > 0.0 and lane.has_point(leader.at) and not lane.has_point(safe.at),
		"the attack telegraphs just the half occupied by the controlled hero")
	expect(echo.heading.x < 0.0, "the sweep pose faces the warned half even when the nearest ally is on the other side")
	var ally_x := ally.at.x
	arena._hero_turn(ally, 1, 1.0 / 60.0)
	expect(ally.at.x > ally_x, "an uncontrolled companion automatically starts moving toward safety")
	arena.order_attack(echo)
	arena.preview(0)
	game._refresh_battle()
	click_button(game.hud, "안전 구역으로")
	expect(arena.goal_active and not lane.has_point(arena.goal) and arena.range_slot == -1
		and arena.move_destination() == arena.goal, "the safety button cancels aiming and marks the move into the opposite half")
	var leader_hp := leader.hp
	var ally_hp := ally.hp
	arena._hero_turn(leader, 0, 0.68)
	arena._hero_turn(leader, 0, 1.0 / 60.0)
	game._refresh_battle()
	expect(arena.order_target == null and arena.counterattack_pending()
		and game.objective.text.contains("파동이 지나가면"),
		"after reaching safety the hero waits for the sweep with the selected enemy retained")
	arena._enemy_turn(echo, echo.warning)
	expect(leader.hp == leader_hp and ally.hp < ally_hp, "impact checks each hero's current position, not its position at warning time")
	arena._hero_turn(leader, 0, 1.0 / 60.0)
	expect(arena.order_target == echo and arena.war_exposed_left > 0.0,
		"the hero resumes the selected attack in the opening without a second tap")
	var before := echo.hp
	arena._deal(echo, 30)
	expect(echo.hp < before - 30, "the echo takes bonus damage while its armor is exposed")
	for frame in 204:
		arena.step(1.0 / 60.0)
	expect(arena.war_exposed_left == 0.0, "the armor opening expires after its advertised window")
	leader.at = Vector2(748, 415)
	safe.at = Vector2(594, 430)
	echo.at = Vector2(710, 418)
	echo.attack_wait = 0.0
	echo.attacks = 3
	arena._enemy_turn(echo, 1.0 / 60.0)
	expect(arena.active_war_lane().has_point(leader.at) and not arena.active_war_lane().has_point(safe.at),
		"the sweep also targets the right half when the active hero is on that side")
	arena.select(2)
	expect(arena.cast(0, echo.at) and not arena.active_war_lane().has_area() and arena.war_exposed_left == 0.0,
		"freeze cancels the sweep without granting the post-impact damage bonus")
	for unit in arena.heroes:
		unit.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	expect(Checkpoint.read(TEMP_SAVE) == "war_memory", "defeat preserves the war memory checkpoint")
	click_button(game.modal, "다시 도전")
	arena = game.arena
	arena.set_process(false)
	expect(arena.heroes[0].hp == arena.heroes[0].max_hp and Checkpoint.progress(TEMP_SAVE).archive_records.size() == 2,
		"retry restores the party and the independently recorded evidence")
	play_battle(105.0)
	expect(arena.won and arena.wave == 1, "the memory can be won without spawning a forest wave")
	if not arena.won:
		return
	expect(Checkpoint.read(TEMP_SAVE) == "chapter_six_end", "war memory victory saves the split immediately")
	await create_timer(0.85).timeout
	click_button(game.modal, "기록소로 돌아가기")
	expect(game.stage == "chapter_six_end" and game.story_title.text == "리안", "the aftermath shows the party's disagreement")
	await advance(5)
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "이어하기")
	expect(game.stage == "chapter_six_end", "continue restores the chapter six ending")

func check_reunion() -> void:
	await advance(5)
	click_button(game.modal, "작은 역참으로")
	expect(game.stage == "river_waystation", "chapter six checkpoint leads to the river waystation")
	if game.stage != "river_waystation":
		return
	var village := game.village
	expect(village.objective_resident == 0 and game.village_next.size.y == 72.0,
		"the waystation highlights the letter and uses a larger touch action")
	touch(Vector2(775, 284))
	expect(village.resident == 0 and village.move_destination() == village.meeting_point(0),
		"the top of the letter nameplate sets its meeting point")
	click(game.village_next.get_global_rect().get_center())
	expect(village.move_destination() == Vector2.INF and game.village_next.text == "편지 살펴보기",
		"the waystation action can stop before inspecting the letter")
	click(game.village_next.get_global_rect().get_center())
	expect(village.move_destination() == village.meeting_point(0),
		"the waystation shortcut and the nameplate use the same meeting point")
	walk_to_resident()
	expect(game.modal != null and game.story_title.text == "레온", "the waystation button brings Leon to the letter")
	await advance()
	expect(game.story_next.text.begins_with("기록 듣기"), "the last letter line names the action that opens the mother's record")
	await advance()
	expect(game.stage == "mother_record" and Checkpoint.read(TEMP_SAVE) == "mother_record",
		"finding the letter saves the mother's record before it is read")
	if game.stage != "mother_record":
		return
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "mother_record" and game.story_title.text == "레온의 어머니" and game.story_photo.texture != null,
		"continuing opens the illustrated record with the mother's portrait")
	expect(game.story_lines.size() == 3 and game.story_copy.text.contains("답장")
		and str(game.story_lines[1][1]).contains("스스로 길을 고를"), "the shortened record preserves the replies and the choice to cross")
	await advance(3)
	click_button(game.modal, "강 건너 불빛으로")
	await wait_for_battle_preparation()
	expect(game.stage == "reunion_crossing", "the recorded message leads to the river crossing")
	if game.arena == null:
		return
	await advance(3)
	var arena := game.arena
	arena.set_process(false)
	game.cue_timeout = 0.0
	game._refresh_battle()
	expect(game.objective.text.contains("보호막 26") and game.objective.text.contains("이탈 후"),
		"the support preview distinguishes a shield now from a possible later return")
	click_button(game.hud, "일시정지")
	game.reunion_support.pressed.emit()
	expect(not arena.support_spent and game.reunion_support.focus_mode == Control.FOCUS_NONE,
		"the pause modal blocks support activation and keyboard focus")
	click_button(game.modal, "계속하기")
	arena.set_process(false)
	var fallen := arena.heroes[1]
	var other := arena.heroes[2]
	fallen.hurt(fallen.hp + fallen.shield)
	fallen.death = 0.90
	fallen.mute_left = 2.0
	other.hurt(other.hp + other.shield)
	var active := arena.heroes[0]
	active.shield = 40
	game._notice("파수병의 공격")
	game._refresh_battle()
	expect(game.reunion_support.text.contains("리안 복귀"), "the support button names the ally who will return")
	var expected_hp := roundi(fallen.max_hp * Arena.SUPPORT_HEALTH_FRACTION)
	expect(game.objective.text.contains("리안 체력 %d로 복귀" % expected_hp)
		and game.objective.text.contains("보호막 26"),
		"the support preview shows the real return health and shield even after a short battle notice")
	touch(game.reunion_support.get_global_rect().get_center())
	expect(fallen.hp == roundi(fallen.max_hp * 0.40) and fallen.death == 0.0 and fallen.mute_left == 0.0
		and other.hp == 0, "support revives just the indicated ally with temporary ailments cleared")
	expect(active.shield == 40 and fallen.shield == 26 and arena.heroes[3].shield == 26 and other.shield == 0,
		"support protects living allies and keeps stronger barriers")
	game._refresh_battle()
	expect(game.reunion_support.disabled and not arena.request_support() and other.hp == 0,
		"the support can only be spent once per attempt")
	for unit in arena.heroes:
		unit.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	expect(Checkpoint.read(TEMP_SAVE) == "reunion_crossing", "defeat keeps the crossing checkpoint")
	click_button(game.modal, "다시 도전")
	arena = game.arena
	arena.set_process(false)
	expect(not game.reunion_support.disabled and arena.heroes[1].hp == arena.heroes[1].max_hp,
		"retry restores the party and the support charge without rereading the letter")
	click_button(game.hud, "동료 지원")
	expect(arena.heroes.all(func(hero: Unit) -> bool: return hero.shield == 26 and hero.hp == hero.max_hp),
		"support can shield the full party before anyone falls")
	play_battle(110.0)
	expect(arena.won and arena.wave == 1, "the crossing can be won without spawning a forest wave")
	if not arena.won:
		return
	expect(Checkpoint.read(TEMP_SAVE) == "chapter_seven_end", "crossing victory saves the reunion immediately")
	await create_timer(0.85).timeout
	click_button(game.modal, "동료들의 불빛으로")
	expect(game.stage == "chapter_seven_end" and game.story_title.text == "세라",
		"the victory opens the reunion cutscene")
	var names: Dictionary = {}
	for line in game.story_lines:
		names[line[0]] = true
	expect(names.size() == 8, "each of the eight returning companions speaks at the reunion")
	await advance(8)
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "이어하기")
	expect(game.stage == "chapter_seven_end", "continue restores the chapter seven ending")

func check_finale() -> void:
	await advance(8)
	click_button(game.modal, "잊혀진 수도로")
	expect(game.stage == "forgotten_capital", "chapter seven checkpoint leads to the forgotten capital")
	if game.stage != "forgotten_capital":
		return
	var village := game.village
	expect(village.objective_resident == 0 and game.village_next.size.y == 72.0,
		"the capital highlights its beacon and uses a larger touch action")
	touch(Vector2(793, 257))
	expect(village.resident == 0 and village.move_destination() == village.meeting_point(0),
		"the top of the capital beacon nameplate sets its meeting point")
	click(game.village_next.get_global_rect().get_center())
	expect(village.move_destination() == Vector2.INF and game.village_next.text == "봉화 살펴보기",
		"the capital action can stop before investigating the beacon")
	click(game.village_next.get_global_rect().get_center())
	expect(village.resident == 0 and village.move_destination() == village.meeting_point(0),
		"the capital shortcut and nameplate lead to the same spot")
	walk_to_resident()
	expect(game.modal != null and game.story_title.text == "티오", "the capital objective brings the party to the beacon")
	await advance()
	expect(game.story_next.text.begins_with("빛 잇기"), "the last beacon line names the action that opens the gate")
	await advance()
	expect(game.stage == "void_opening" and Checkpoint.read(TEMP_SAVE) == "void_opening", "the opening of the gate is saved")
	if game.stage != "void_opening":
		return
	await advance(5)
	click_button(game.modal, "공허의 문으로")
	var standard := game.modal.get_node_or_null("standard") as Button
	expect(standard != null and game.modal.has_node("royal") and game.modal.has_node("shadow"), "the gate offers three four-person formations")
	if standard == null:
		return
	click(standard.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "void_gate", "the opening leads to the final battle")
	if game.arena == null:
		return
	await advance(2)
	var arena := game.arena
	arena.set_process(false)
	var button := game.final_combo_button
	var core := arena.foes[0]
	expect(button.disabled, "the final combination waits for the barrier")
	var barrier_meter := game.boss_target_button.get_node_or_null("ProtectedCoreHealth") as ColorRect
	game.cue_timeout = 0.0
	game._refresh_battle()
	expect(barrier_meter != null and barrier_meter.visible
		and is_equal_approx(barrier_meter.size.x, game.boss_gauge.size.x * 0.5)
		and game.objective.text.contains("1090"),
		"the core gauge previews the protected half and the exact damage to reach it")
	core.marked = 2.0
	arena._deal(core, 4000)
	var protected_hp := core.hp
	arena._deal(core, 4000)
	game._refresh_battle()
	expect(protected_hp == core.max_hp / 2 and core.hp == protected_hp and not button.disabled,
		"even marked overkill stops at the halfway barrier and enables the final combination")
	expect(barrier_meter != null and barrier_meter.visible and game.objective.text.contains("피해를 막습니다"),
		"the exposed barrier explains why hits stop working")
	expect(arena.effects.any(func(effect: Dictionary) -> bool: return effect.kind == "number" and effect.copy == "장막"),
		"blocked hits name the barrier at the core")
	click_button(game.hud, "일시정지")
	button.pressed.emit()
	expect(not arena.final_combo_used and button.focus_mode == Control.FOCUS_NONE,
		"pause protects the one-time combination from keyboard activation")
	click_button(game.modal, "계속하기")
	arena.set_process(false)
	core.marked = 0.0
	core.warning = 1.0
	core.warning_total = 1.0
	core.warning_radius = 125.0
	core.warning_at = arena.heroes[0].at
	var leader := arena.heroes[0]
	leader.hurt(48)
	var before := leader.hp
	for index in range(1, arena.heroes.size()):
		arena.heroes[index].hurt(arena.heroes[index].hp)
	touch(button.get_global_rect().get_center())
	expect(arena.final_combo_used and core.hp < protected_hp and core.warning == 0.0, "the team combo breaks the barrier and cancels the warning")
	expect(arena.foes.size() == 4 and arena.foes[-1].info.id == "mist_lantern" and arena.foes[-1].attack_wait >= 2.5
		and not arena.release_final_combo(),
		"breaking the barrier adds one delayed reinforcement and cannot spawn it twice")
	game._refresh_battle()
	expect(barrier_meter != null and not barrier_meter.visible, "breaking the barrier removes the protected health tint")
	expect(interrupted_units(arena) == [core], "the team combo marks the interrupted core")
	expect(leader.hp == before + 26 and leader.shield == 24,
		"the final combination still works with one surviving hero and protects that hero")
	expect(game.modal != null and not arena.is_processing(), "the full-screen combination pauses the battle")
	game._skill_down(0)
	game.held_at = Time.get_ticks_msec() - 500
	game._process(0.0)
	expect(arena.range_slot == -1, "a held skill input cannot arm targeting behind the combination")
	await create_timer(1.60).timeout
	expect(game.modal == null and arena.is_processing() and button.disabled, "the combination closes and cannot be used again")
	arena.set_process(false)
	var remaining := core.hp
	arena._deal(core, 34)
	expect(core.hp == remaining - 34, "normal attacks can damage the boss after the barrier breaks")
	for unit in arena.heroes:
		unit.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	expect(Checkpoint.read(TEMP_SAVE) == "void_gate", "defeat keeps the final encounter checkpoint")
	click_button(game.modal, "다시 도전")
	arena = game.arena
	arena.set_process(false)
	expect(not arena.final_combo_used and arena.foes[0].hp == arena.foes[0].max_hp, "retry resets the gate and combination")
	var final_seconds := play_battle(150.0)
	expect(arena.won and arena.final_combo_used, "the final battle can be won through both phases")
	if not arena.won:
		print("Final battle after %.1fs, combo=%s, allies=%s, enemies=%s" % [final_seconds, arena.final_combo_used,
			arena.heroes.map(func(hero: Unit) -> int: return hero.hp), arena.foes.map(func(enemy: Unit) -> int: return enemy.hp)])
		return
	expect(Checkpoint.read(TEMP_SAVE) == "new_road", "final victory immediately saves the new seal")
	await create_timer(0.85).timeout
	click_button(game.modal, "기억의 길 잇기")
	expect(game.stage == "new_road", "the final victory opens the King's farewell")
	await advance(6)
	expect(game.story_title.text == "아렌", "the Nameless King recovers his name")
	await advance()
	click_button(game.modal, "새 편지를 들고")
	expect(game.stage == "epilogue" and Checkpoint.read(TEMP_SAVE) == "epilogue", "the delivery epilogue is saved")
	await advance(3)
	var departure := game.page.get_node_or_null("DepartureBackdrop") as TextureRect
	expect(departure != null and departure.texture != null, "the final line shows Leon departing with the next letter")
	await advance()
	var ending_saved := game.modal.get_node_or_null("EndingSaveStatus") as Label
	var ending_panel := game.modal.get_node_or_null("EndingPanel") as Panel
	expect(ending_saved != null and ending_saved.text == "엔딩 저장 완료"
		and ending_panel != null and ending_panel.position.y >= 540.0,
		"the ending leaves the departure artwork open and confirms the save")
	expect(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text == "타이틀로",
		"the ending keeps the default focus on the way back to the title")
	click_button(game.modal, "타이틀로")
	click_button(game.hud, "엔딩 다시 보기")
	await wait_for_battle_preparation()
	expect(game.stage == "epilogue" and game.story_title.text == "니아", "the title can replay the final letter delivery")
	game.go("title")
	var completed := Checkpoint.progress(TEMP_SAVE)
	click_button(game.hud, "최종전 다시 도전")
	expect(game.modal != null and game.modal.has_node("shadow"), "a completed save can open final formations directly")
	if game.modal == null or not game.modal.has_node("shadow"):
		return
	var replay := game.modal.get_node("shadow") as Button
	click(replay.get_global_rect().get_center())
	expect(game.stage == "void_gate" and Checkpoint.progress(TEMP_SAVE) == completed,
		"replaying the battle never replaces the completed checkpoint or its chosen formation")
	game.arena.set_process(false)
	game.arena._finish(true)
	expect(Checkpoint.progress(TEMP_SAVE) == completed, "winning a rematch also preserves the completed checkpoint")
	game.go("title")
	click_button(game.hud, "엔딩 다시 보기")
	await wait_for_battle_preparation()
	expect(game.stage == "epilogue", "the completed epilogue is still directly available after the rematch")

func check_chapter_replay() -> void:
	game.go("title")
	var completed := FileAccess.get_file_as_bytes(TEMP_SAVE)
	click_button(game.hud, "장 다시 하기")
	expect(game.modal != null and game.modal.get_child_count() > 0 and game.modal.has_node("ChapterReplay"),
		"the completed title opens the chapter picker")
	if game.modal == null or not game.modal.has_node("ChapterReplay"):
		return
	var picker := game.modal.get_node("ChapterReplay")
	expect(root.gui_get_focus_owner() == picker.get_node("village"), "the chapter picker starts with the first chapter focused")
	for step_index in 10:
		press_key(KEY_TAB)
	expect(root.gui_get_focus_owner() == picker.get_node("village"), "keyboard focus cycles through chapter cards, back and mode switch")
	press_key(KEY_ESCAPE)
	expect(game.stage == "title" and game.modal == null and FileAccess.get_file_as_bytes(TEMP_SAVE) == completed,
		"back returns to the title without changing the checkpoint")
	for entry in ["village", "fog_city", "fortress_gate", "lower_chapel", "star_observatory", "joint_archive", "river_waystation", "forgotten_capital"]:
		click_button(game.hud, "장 다시 하기")
		var button := game.modal.get_node("ChapterReplay").get_node(entry) as Button
		touch(button.get_global_rect().get_center())
		expect(game.stage == entry and FileAccess.get_file_as_bytes(TEMP_SAVE) == completed,
			"%s opens at its chapter entry while preserving the ending save" % entry)
		if entry == "star_observatory":
			expect(game.star_progress == -1 and game.village_next.text == "티오 만나기", "a replay starts before chapter-specific discoveries")
			touch(game.village_next.get_global_rect().get_center())
			walk_to_resident()
			await advance()
			var previous := game.modal.get_node_or_null("PreviousDialogue") as Button
			expect(previous != null and not previous.disabled, "the Tio conversation overlay offers Previous on its second line")
			if previous != null:
				click(previous.get_global_rect().get_center())
				expect(game.story_index == 0 and game.star_progress == -1 and not game.village.is_processing(),
					"rewinding a recruitment dialogue leaves the world paused and the next objective locked")
				await advance()
			var skip := game.modal.get_node_or_null("SkipDialogue") as Button
			expect(skip != null and skip.is_visible_in_tree() and not game.village.is_processing(),
				"replay offers skip partway through Tio's introduction")
			if skip == null:
				await advance(3)
			else:
				press_key(KEY_TAB)
				expect(root.gui_get_focus_owner() == skip, "keyboard can reach the replay skip")
				platform_touch(skip.get_global_rect().get_center())
			expect(game.star_progress == 0 and FileAccess.get_file_as_bytes(TEMP_SAVE) == completed,
				"skipping the introduction unlocks the compass without writing the checkpoint")
			game._observatory_talk(0)
			expect(not game.modal.has_node("SkipDialogue") and not game.modal.has_node("PreviousDialogue"),
				"single-line replay conversations use one continue button")
			await advance()
			click(game.village_next.get_global_rect().get_center())
			click_button(game.hud, "일시정지")
			click_button(game.modal, "장 선택")
			expect(game.modal.has_node("ChapterReplay"), "pause opens the chapter picker during replay")
			click_button(game.modal.get_node("ChapterReplay"), "뒤로")
			click_button(game.modal, "계속하기")
			expect(game.stage == "star_chart" and game.modal == null, "back and resume return to the current chapter")
			click_button(game.hud, "일시정지")
			click_button(game.modal, "장 선택")
			var next_card := game.modal.get_node("ChapterReplay/joint_archive") as Button
			touch(next_card.get_global_rect().get_center())
			expect(game.stage == "joint_archive" and game.archive_records.is_empty()
				and FileAccess.get_file_as_bytes(TEMP_SAVE) == completed, "pause can switch to another fresh chapter")
		game.go("title")
	await check_replay_dialogue_exits(completed)
	click_button(game.hud, "엔딩 다시 보기")
	await wait_for_battle_preparation()
	expect(game.stage == "epilogue" and not game.modal.has_node("SkipDialogue")
		and FileAccess.get_file_as_bytes(TEMP_SAVE) == completed,
		"the original epilogue still opens after replaying chapters")

func check_battle_replay_picker() -> void:
	var original_save := game.save_path
	var replay_save := original_save + ".battle-replay"
	game.save_path = replay_save
	Checkpoint.save(replay_save, "canal")
	game.go("title", false)
	game._open_chapter_picker(false)
	expect(game.chapter_replay_button == null and game.modal == null, "battle replay stays locked before the ending")
	Checkpoint.save(replay_save, "epilogue", ["tracks", "rune", "ward"], [], false, false, -1, [], "shadow")
	game.go("title", false)
	expect(not game.hud.has_node("RecentBattleReplay"), "an ending without a recorded practice battle has no recent action")
	var completed := FileAccess.get_file_as_bytes(game.save_path)
	click_button(game.hud, "장 다시 하기")
	var toggle := game.modal.get_node_or_null("ChapterReplay/ReplayModeButton") as Button
	expect(toggle != null, "the completed chapter picker offers direct battle replay")
	if toggle == null:
		game.save_path = original_save
		DirAccess.remove_absolute(replay_save)
		game.go("title", false)
		return
	var chapter_tab := game.modal.get_node_or_null("ChapterReplay/ReplayCurrentMode") as Panel
	var battle_tab_bounds := toggle.get_global_rect()
	expect(chapter_tab != null and chapter_tab.get_node("ModeLabel").text == "장 다시 하기"
		and battle_tab_bounds.size.y >= 56.0,
		"the replay picker shows both modes with a larger mode switch")
	var chapter_tab_bounds := chapter_tab.get_global_rect() if chapter_tab != null else Rect2()
	platform_touch(toggle.get_global_rect().get_center())
	var picker := game.modal.get_node("ChapterReplay")
	var battle_tab := picker.get_node_or_null("ReplayCurrentMode") as Panel
	expect(battle_tab != null and battle_tab.get_node("ModeLabel").text == "전투 다시 하기"
		and battle_tab.get_global_rect() == battle_tab_bounds
		and (picker.get_node("ReplayModeButton") as Button).get_global_rect() == chapter_tab_bounds,
		"chapter and battle tabs keep their positions after touch switching")
	expect(root.gui_get_focus_owner() == picker.get_node("forest") and FileAccess.get_file_as_bytes(game.save_path) == completed,
		"battle picker starts focused on the forest and opening it preserves the ending save")
	for step_index in 12:
		press_key(KEY_TAB)
	expect(root.gui_get_focus_owner() == picker.get_node("forest"), "battle-picker keyboard focus stays inside the list, back and mode switch")
	press_key(KEY_ESCAPE)
	expect(game.modal.has_node("ChapterReplay/village") and root.gui_get_focus_owner() == game.modal.get_node("ChapterReplay/ReplayModeButton"),
		"Escape returns to the chapter picker at the mode button")
	press_key(KEY_ESCAPE)
	expect(game.modal == null and root.gui_get_focus_owner() == game.chapter_replay_button,
		"closing the chapter picker returns to its title shortcut")
	click_button(game.hud, "장 다시 하기")
	click_button(game.modal.get_node("ChapterReplay"), "전투 다시 하기")
	click((game.modal.get_node("ChapterReplay/void_gate") as Button).get_global_rect().get_center())
	var saved_formation: String = Checkpoint.progress(game.save_path).final_party
	expect(game.stage == "title" and root.gui_get_focus_owner() == game.modal.get_node(saved_formation),
		"opening final battle practice from the title focuses the formation from the ending save")
	press_key(KEY_ESCAPE)
	expect(game.modal.has_node("ChapterReplay/void_gate"), "keyboard Back from the formation chooser returns to the battle list")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	expect(game.modal.has_node("ChapterReplay/village"), "Android Back from the battle list returns to the chapter list")
	press_key(KEY_ESCAPE)
	for entry in ["forest", "boss", "canal", "bell_tower", "escort_bridge", "memory_nave", "beacon_platform", "war_memory", "reunion_crossing"]:
		click_button(game.hud, "장 다시 하기")
		click_button(game.modal.get_node("ChapterReplay"), "전투 다시 하기")
		var card := game.modal.get_node("ChapterReplay").get_node(entry) as Button
		if entry == "boss":
			game.trail_prepared.assign(["tracks", "rune", "ward"])
		platform_touch(card.get_global_rect().get_center())
		await wait_for_battle_preparation()
		expect(game.stage == entry and game.modal == null and game.arena.is_processing() and game.replay_mode
			and game.trail_prepared.is_empty() and FileAccess.get_file_as_bytes(game.save_path) == completed,
			"%s starts directly in its fresh battle and preserves the ending save" % entry)
		if entry != "reunion_crossing":
			game.go("title", false)
	var crossing := game.arena
	crossing.set_process(false)
	crossing.heroes[0].hp -= 12
	var prior_hp := crossing.heroes[0].hp
	game._pause()
	click_button(game.modal, "장 선택")
	click_button(game.modal.get_node("ChapterReplay"), "전투 다시 하기")
	click((game.modal.get_node("ChapterReplay/void_gate") as Button).get_global_rect().get_center())
	expect(game.stage == "reunion_crossing" and game.modal.has_node("royal") and not crossing.is_processing(),
		"the final battle opens the existing formation choice over the paused encounter")
	click_button(game.modal, "뒤로")
	expect(game.modal.has_node("ChapterReplay/void_gate") and root.gui_get_focus_owner() == game.modal.get_node("ChapterReplay/void_gate"),
		"leaving formation choice restores focus to the final battle card")
	press_key(KEY_ESCAPE)
	press_key(KEY_ESCAPE)
	click_button(game.modal, "계속하기")
	expect(game.arena == crossing and crossing.heroes[0].hp == prior_hp and crossing.is_processing(),
		"canceling battle selection from pause preserves the exact active encounter")
	game._pause()
	click_button(game.modal, "장 선택")
	click_button(game.modal.get_node("ChapterReplay"), "전투 다시 하기")
	click((game.modal.get_node("ChapterReplay/void_gate") as Button).get_global_rect().get_center())
	click((game.modal.get_node("royal") as Button).get_global_rect().get_center())
	expect(game.stage == "void_gate" and game.final_party == "royal" and game.modal == null and game.arena.is_processing()
		and game.arena.heroes_by_id.has("yuna"), "choosing a formation from pause starts the final replay without its introduction")
	game.arena.clock = 42.3
	game.arena._finish(true)
	await create_timer(0.85).timeout
	expect(game.modal != null and FileAccess.get_file_as_bytes(game.save_path) == completed,
		"winning a directly launched battle preserves the original ending checkpoint")
	await check_battle_replay_results(completed)
	await check_recent_battle_replay(completed)
	game.go("title", false)
	expect(game.chapter_replay_button != null, "the completed title still offers chapter and battle replay")
	game.save_path = original_save
	DirAccess.remove_absolute(replay_save)
	await process_frame

func wait_for_battle_preparation() -> void:
	var wait_until := Time.get_ticks_msec() + 4000
	while (is_instance_valid(game.modal) and game.modal.name == Game.BATTLE_PREPARATION_MODAL
			and Time.get_ticks_msec() < wait_until):
		await process_frame

func check_battle_replay_results(completed: PackedByteArray) -> void:
	expect(game.modal != null and game.modal.name == "BattleReplayResult", "practice victory opens the quick replay result")
	if game.modal == null or game.modal.name != "BattleReplayResult":
		return
	var time_label := game.modal.get_node_or_null("ReplayTime") as Label
	var record_label := game.modal.get_node_or_null("ReplayRecord") as Label
	expect(time_label != null and time_label.text.contains("42.3초") and record_label != null
		and record_label.text == "첫 기록" and game.arena.clock > 42.3,
		"the first win captures combat time at resolution and shows the new best")
	expect(time_label.text == "이번 기록 42.3초"
		and (root.gui_get_focus_owner() as Button).text == "같은 전투 다시",
		"the victory distinguishes this attempt and names the focused retry action")
	var body := game.modal.get_node("DialogBody") as Label
	var formation := game.modal.get_node("ChangeFormation") as Button
	var select_battle := game.modal.get_node("SelectBattle") as Button
	expect(body.get_theme_font_size("font_size") >= 26 and time_label.get_theme_font_size("font_size") >= 24
		and formation.size.y >= 64.0 and select_battle.size.y >= 72.0
		and formation.get_rect().end.y <= body.position.y and time_label.get_rect().end.y <= select_battle.position.y,
		"practice result offers readable records and separated touch controls")
	var finished := game.arena
	click_button(game.modal, "전투 선택")
	var focused := root.gui_get_focus_owner()
	expect(game.modal.has_node("ChapterReplay/void_gate") and focused == game.modal.get_node("ChapterReplay/void_gate")
		and game.arena == finished and not finished.is_processing(), "victory opens the battle list at the finished encounter")
	press_key(KEY_ESCAPE)
	expect(game.modal.name == "BattleReplayResult" and game.arena == finished and finished.won
		and root.gui_get_focus_owner() == game.modal.get_node("SelectBattle"), "Back restores the same victory and focuses its list button")
	record_label = game.modal.get_node_or_null("ReplayRecord") as Label
	expect(record_label != null and record_label.text == "첫 기록",
		"reopening the result keeps the original record marker")
	click_button(game.modal, "전투 선택")
	game.last_system_back_ms = -Game.SYSTEM_BACK_REPEAT_MS
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	expect(game.modal.name == "BattleReplayResult" and game.arena == finished, "Android Back also returns from the battle list to its result")
	click_button(game.modal, "같은 전투 다시")
	expect(game.arena != finished and game.stage == "void_gate" and game.final_party == "royal" and game.modal == null
		and not game.arena.resolved and game.arena.is_processing(), "victory can restart the same final formation immediately")
	game.arena.clock = 10.5
	game.arena._finish(false)
	await create_timer(0.85).timeout
	expect(game.modal.name == "BattleReplayResult" and game.modal.has_node("BattleHelpButton"), "practice defeat keeps combat help next to retry and battle selection")
	time_label = game.modal.get_node_or_null("ReplayTime") as Label
	record_label = game.modal.get_node_or_null("ReplayRecord") as Label
	expect(time_label != null and time_label.text.contains("10.5초") and record_label != null
		and record_label.text.contains("42.3초") and not record_label.text.contains("신기록"),
		"a shorter defeat displays its time without replacing the winning record")
	expect(time_label.text == "패배까지 10.5초", "the defeat labels elapsed time as a loss rather than a clear")
	click_button(game.modal, "편성 바꾸기")
	press_key(KEY_ESCAPE)
	expect(game.modal.name == "BattleReplayResult" and root.gui_get_focus_owner() == game.modal.get_node("ChangeFormation")
		and not game.arena.won, "canceling formation choice returns to the same defeat and button")
	click_button(game.modal, "편성 바꾸기")
	click((game.modal.get_node("shadow") as Button).get_global_rect().get_center())
	expect(game.stage == "void_gate" and game.final_party == "shadow" and game.modal == null and game.arena.is_processing(),
		"changing formation from the result restarts practice without a story introduction")
	game.arena._finish(false)
	await create_timer(0.85).timeout
	expect(game.modal.has_node("ReplayTime") and not game.modal.has_node("ReplayRecord"),
		"a different final formation has its own record history")
	click_button(game.modal, "전투 선택")
	var forest := game.modal.get_node("ChapterReplay/forest") as Button
	platform_touch(forest.get_global_rect().get_center())
	await wait_for_battle_preparation()
	expect(game.stage == "forest" and game.modal == null and game.arena.is_processing(), "a defeat can lead directly to a different encounter")
	game.arena.clock = 38.6
	game.arena._finish(true)
	await create_timer(0.85).timeout
	expect(game.modal.name == "BattleReplayResult" and game.stage == "forest" and FileAccess.get_file_as_bytes(game.save_path) == completed,
		"a normal practice battle keeps the quick result instead of advancing the chapter or writing the save")
	click_button(game.modal, "같은 전투 다시")
	game.arena.clock = 40.4
	game.arena._finish(true)
	await create_timer(0.85).timeout
	record_label = game.modal.get_node_or_null("ReplayRecord") as Label
	expect(record_label != null and record_label.text.contains("38.6초") and not record_label.text.contains("신기록"),
		"a slower win keeps the existing best")
	click_button(game.modal, "같은 전투 다시")
	game.arena.clock = 32.7
	game.arena._finish(true)
	await create_timer(0.85).timeout
	record_label = game.modal.get_node_or_null("ReplayRecord") as Label
	time_label = game.modal.get_node_or_null("ReplayTime") as Label
	expect(time_label != null and time_label.text.contains("32.7초") and record_label != null
		and record_label.text == "신기록 · 5.9초 단축",
		"a faster win shows the exact improvement over the previous best")
	var records := ConfigFile.new()
	expect(records.load(game.settings_path) == OK and records.has_section_key("battle_replay_times", "forest")
		and records.has_section_key("battle_replay_times", "void_gate_royal")
		and records.get_value("battle_replay_times", "forest", -1) == 327
		and records.get_value("battle_replay_times", "void_gate_royal", -1) == 423
		and records.get_value("audio", "Music", -1) == game.audio_levels[&"Music"]
		and records.get_value("gameplay", "battle_speed", -1) == game.battle_speed_percent
		and FileAccess.get_file_as_bytes(game.save_path) == completed,
		"encounter and formation bests are saved separately from the ending checkpoint")
	var reloaded: Game = load("res://scenes/main.tscn").instantiate()
	reloaded.save_path = game.save_path
	reloaded.settings_path = game.settings_path
	root.add_child(reloaded)
	reloaded._start_replay("forest", true)
	reloaded.arena.clock = 33.5
	reloaded.arena._finish(false)
	await create_timer(0.85).timeout
	record_label = reloaded.modal.get_node_or_null("ReplayRecord") as Label
	expect(record_label != null and record_label.text.contains("32.7초"), "a new game instance restores the saved best time")
	click_button(reloaded.modal, "전투 선택")
	var list_record := reloaded.modal.get_node_or_null("ChapterReplay/forest/BestTime") as Label
	var final_count := reloaded.modal.get_node_or_null("ChapterReplay/void_gate/BestTime") as Label
	expect(list_record != null and list_record.text == "최고 32.7초"
		and (list_record.get_parent() as Button).accessibility_name.contains("32.7초")
		and not reloaded.modal.has_node("ChapterReplay/escort_bridge/BestTime"),
		"battle selection reads the saved time on the recorded card and keeps unrecorded cards clear")
	expect(final_count != null and final_count.text == "기록 1/3", "the final battle card shows how many formations have a recorded victory")
	var final_card := reloaded.modal.get_node("ChapterReplay/void_gate") as Button
	click(final_card.get_global_rect().get_center())
	var royal_record := reloaded.modal.get_node_or_null("royal/BestTime") as Label
	expect(royal_record != null and royal_record.text == "최고 기록 42.3초"
		and not reloaded.modal.has_node("shadow/BestTime") and not reloaded.modal.has_node("standard/BestTime"),
		"the practice formation chooser shows only each formation's own saved time")
	press_key(KEY_ESCAPE)
	expect(root.gui_get_focus_owner() == reloaded.modal.get_node("ChapterReplay/void_gate"),
		"leaving the practice formations returns to the final battle card")
	reloaded.go("void_opening", false)
	reloaded._open_final_party(false)
	expect(not reloaded.modal.has_node("royal/BestTime"), "the story formation screen uses its regular cards")
	reloaded.silence()
	reloaded.queue_free()
	await process_frame
	click_button(game.modal, "전투 선택")
	list_record = game.modal.get_node_or_null("ChapterReplay/forest/BestTime") as Label
	expect(list_record != null and list_record.text == "최고 32.7초", "a fresh win updates the list immediately in the same session")
	click((game.modal.get_node("ChapterReplay/escort_bridge") as Button).get_global_rect().get_center())
	await wait_for_battle_preparation()
	game.arena.escort.hp = 0
	game.arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	expect(game.modal.name == "BattleReplayResult" and (game.modal.get_node("DialogBody") as Label).text.contains("피난 수레가 멈췄습니다"),
		"a lost escort explains why the practice battle ended when the wagon is destroyed")
	click_button(game.modal, "전투 선택")
	click_button(game.modal.get_node("ChapterReplay"), "장 다시 하기")
	click((game.modal.get_node("ChapterReplay/village") as Button).get_global_rect().get_center())
	game.go("forest", false)
	game.arena._finish(true)
	await create_timer(0.85).timeout
	click_button(game.modal, "숲길 조사")
	expect(game.stage == "trail" and FileAccess.get_file_as_bytes(game.save_path) == completed,
		"starting a chapter from the result list restores the chapter's original battle ending")

func check_recent_battle_replay(completed: PackedByteArray) -> void:
	game.go("title", false)
	var recent := game.hud.get_node_or_null("RecentBattleReplay") as Button
	expect(recent != null and recent.accessibility_name.contains("성채의 돌다리"),
		"the title names the last battle started through practice")
	if recent == null:
		return
	var checkpoint := game.hud.get_node("CheckpointPreview") as Control
	expect(checkpoint.get_global_rect().encloses(recent.get_global_rect()), "the recent action fits in the ending save card")
	platform_touch(recent.get_global_rect().get_center())
	expect(game.stage == "escort_bridge" and game.modal == null and game.arena.is_processing() and game.battle_replay_mode,
		"one touch starts the named battle directly in practice mode")
	game._start_replay("void_gate", true, "shadow")
	game.go("title", false)
	var settings := ConfigFile.new()
	expect(settings.load(game.settings_path) == OK and settings.has_section_key("recent_battle_replay", "stage")
		and settings.get_value("recent_battle_replay", "stage", "") == "void_gate"
		and settings.get_value("recent_battle_replay", "formation", "") == "shadow"
		and FileAccess.get_file_as_bytes(game.save_path) == completed,
		"the recent battle and formation are saved separately from the ending checkpoint")
	var reloaded: Game = load("res://scenes/main.tscn").instantiate()
	reloaded.save_path = game.save_path
	reloaded.settings_path = game.settings_path
	root.add_child(reloaded)
	recent = reloaded.hud.get_node_or_null("RecentBattleReplay") as Button
	expect(recent != null and recent.accessibility_name.contains("공허의 문") and recent.accessibility_name.contains("기습 편성"),
		"a fresh instance shows the last played final formation on its title")
	if recent != null:
		recent.grab_focus()
		press_key(KEY_ENTER)
		expect(reloaded.stage == "void_gate" and reloaded.final_party == "shadow" and reloaded.modal == null
			and reloaded.arena.heroes_by_id.has("tio"), "keyboard activation starts the previous formation without another chooser")
	reloaded._start_replay("fortress_gate")
	reloaded.go("boss", false)
	reloaded.go("title", false)
	recent = reloaded.hud.get_node_or_null("RecentBattleReplay") as Button
	expect(recent != null and recent.accessibility_name.contains("기습 편성"), "chapter replay does not replace the previous practice encounter")
	var unfinished_path := reloaded.save_path + ".unfinished"
	Checkpoint.save(unfinished_path, "canal")
	reloaded.save_path = unfinished_path
	reloaded.go("title", false)
	expect(not reloaded.hud.has_node("RecentBattleReplay"), "a recent preference does not unlock practice before the ending")
	DirAccess.remove_absolute(unfinished_path)
	reloaded.silence()
	reloaded.queue_free()
	await process_frame

func check_battle_defeat_cause() -> void:
	game.go("forest", false)
	var battle := game.arena
	battle.set_process(false)
	for hero in battle.heroes:
		hero.hp = 0
	var first := battle.heroes[0]
	first.at = Vector2(540, 415)
	first.hp = 1
	var last := battle.heroes[1]
	last.at = Vector2(766, 478)
	last.hp = 1
	var hit := battle.foes[0]
	hit.warning_at = first.at
	hit.warning = 0.05
	hit.warning_radius = 55.0
	hit.warning_power = 12
	battle._enemy_turn(hit, 0.06)
	var archer := battle.foes[1]
	archer.warning_at = last.at
	archer.warning = 0.05
	archer.warning_radius = 50.0
	archer.warning_power = 10
	battle._enemy_turn(archer, 0.06)
	battle.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	var body := game.modal.get_node("DialogBody") as Label
	expect(body.text.contains("리안 이탈") and body.text.contains(archer.info.name) and not body.text.contains("레온 이탈")
		and game.modal.has_node("BattleHelpButton"), "the story defeat shows the attack that actually removed the final companion")
	click_button(game.modal, "다시 도전")
	game.arena._finish(false)
	await create_timer(0.85).timeout
	body = game.modal.get_node("DialogBody") as Label
	expect(body.text.contains("이 전투의 시작 지점") and not body.text.contains(archer.info.name),
		"a retry with no attributable hit uses the standard defeat message")
	game.go("escort_bridge", false)
	battle = game.arena
	battle.set_process(false)
	battle.escort.hp = 1
	for hero in battle.heroes:
		hero.at = Vector2(682, 480)
	archer = battle.foes[1]
	archer.warning_at = battle.escort.at
	archer.warning = 0.05
	archer.warning_radius = 70.0
	archer.warning_power = 22
	battle._enemy_turn(archer, 0.06)
	battle.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	body = game.modal.get_node("DialogBody") as Label
	expect(body.text.contains("피난 수레") and body.text.contains(archer.info.name) and battle.heroes[0].hp > 0,
		"the escort failure attributes the wagon's destroying hit even with living companions")
	game.go("war_memory", false)
	battle = game.arena
	battle.set_process(false)
	for hero in battle.heroes:
		hero.hp = 0
	last = battle.heroes[0]
	last.hp = 1
	hit = battle.foes[0]
	hit.warning_lane = Rect2(last.at - Vector2(30, 30), Vector2(60, 60))
	hit.warning = 0.05
	hit.warning_power = 32
	battle._enemy_turn(hit, 0.06)
	battle.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	body = game.modal.get_node("DialogBody") as Label
	expect(body.text.contains("전쟁의 파동") and body.text.contains(hit.info.name),
		"the lane hit retains its attack name after clearing its warning")
	game.go("void_gate", false)
	battle = game.arena
	battle.set_process(false)
	for hero in battle.heroes:
		hero.hp = 0
	last = battle.heroes[0]
	last.hp = 1
	hit = battle.foes[0]
	hit.warning_at = last.at
	hit.warning = 0.05
	hit.warning_radius = 80.0
	hit.warning_power = 32
	hit.attacks = 2
	battle._enemy_turn(hit, 0.06)
	battle.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	click_button(game.modal, "편성 바꾸기")
	click_button(game.modal, "뒤로")
	body = game.modal.get_node("DialogBody") as Label
	expect(body.text.contains("공허의 폭주") and body.text.contains(hit.info.name)
		and game.modal.has_node("BattleHelpButton"), "the final defeat still identifies the surge after returning from formation selection")
	game.go("epilogue", false)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game._start_replay("bell_tower", true)
	battle = game.arena
	battle.set_process(false)
	for hero in battle.heroes:
		hero.hp = 0
	last = battle.heroes[0]
	last.hp = 1
	last.at = Vector2(630, 445)
	battle.bell.wait = 0.0
	battle._step_bell(1.0 / 60.0)
	battle._step_bell(BellAttack.SECONDS)
	battle.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	body = game.modal.get_node("DialogBody") as Label
	expect(body.text.contains("레온 이탈") and body.text.contains("망각의 종")
		and body.text.contains(battle.foes[0].info.name) and game.modal.has_node("ReplayTime")
		and FileAccess.get_file_as_bytes(game.save_path) == saved,
		"practice attributes a fatal bell toll by name alongside its normal result without writing the ending")
	game.go("title", false)
	await process_frame

func check_battle_victory_exit() -> void:
	var previous_save := game.save_path
	var victory_save := previous_save + ".victory-exit"
	game.save_path = victory_save
	game.go("forest", false)
	game.arena.wave = 2
	for foe in game.arena.foes:
		foe.hp = 0
	game.arena.step(0.02)
	expect(Checkpoint.read(victory_save) == "trail" and game.modal == null,
		"the forest saves the next exploration before the result appears")
	await create_timer(0.85).timeout
	var result := game.modal
	var exit := result.get_node_or_null("SecondaryAction") as Button
	var status := result.get_node_or_null("VictoryCheckpoint") as Label
	expect(exit != null and status != null and status.text == "저장 완료 · 사라지는 길",
		"the story victory offers a title exit and names the saved destination")
	var body := result.get_node("DialogBody") as Label
	var continue_journey := root.gui_get_focus_owner() as Button
	var art := result.get_node_or_null("BattleResultArt") as TextureRect
	var scene_art := game.page.get_node_or_null("SceneBackdrop") as TextureRect
	expect(art != null and scene_art != null and art.texture is AtlasTexture and art.texture.atlas == scene_art.texture
		and art.get_rect().end.y <= body.position.y and art.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"battle result uses the current arena art in a noninteractive heading strip")
	var saved_band := result.get_node_or_null("VictoryStatusBand") as Panel
	var saved_color := status.get_theme_color("font_color")
	expect(saved_band != null and saved_band.get_rect().encloses(status.get_rect())
		and saved_band.get_rect().end.y < exit.position.y,
		"the victory save line has its own space above the exit controls")
	expect(status.get_theme_font_size("font_size") >= 24 and body.get_theme_font_size("font_size") >= 26
		and body.get_rect().end.y <= status.position.y and status.get_rect().end.y <= exit.position.y
		and exit.size.y >= 72.0 and continue_journey.size.y >= 72.0,
		"story victory keeps its checkpoint readable and both actions large")
	if exit != null:
		touch(exit.get_global_rect().get_center())
		expect(game.stage == "title" and Checkpoint.read(victory_save) == "trail",
			"leaving a saved victory reaches the title without reopening the battle")
		click_button(game.hud, "이어하기")
		expect(game.stage == "trail" and not is_instance_valid(game.arena), "Continue opens the next playable scene")
	game.trail_prepared.assign(["rune"])
	game.go("boss", false)
	game.arena._finish(true)
	var boss_save := Checkpoint.progress(victory_save)
	expect(boss_save.stage == "beacon" and boss_save.prepared == ["rune"],
		"victory in the ruins saves the first beacon along with known preparations")
	await create_timer(0.85).timeout
	var uncommitted := ConfigFile.new()
	uncommitted.set_value("progress", "stage", "boss")
	uncommitted.save(victory_save + ".tmp")
	var uncommitted_bytes := FileAccess.get_file_as_bytes(victory_save + ".tmp")
	click_button(game.modal, "봉화로")
	expect(game.stage == "beacon", "the main victory action still continues the chapter directly")
	expect(Checkpoint.read(victory_save) == "beacon" and not uncommitted_bytes.is_empty()
		and FileAccess.get_file_as_bytes(victory_save + ".tmp") == uncommitted_bytes,
		"entering the already saved victory destination does not commit the checkpoint a second time")
	game.go("epilogue", false)
	var ending := FileAccess.get_file_as_bytes(victory_save)
	game._start_replay("forest")
	await advance(3)
	game.arena._finish(true)
	await create_timer(0.85).timeout
	result = game.modal
	exit = result.get_node_or_null("SecondaryAction") as Button
	status = result.get_node_or_null("VictoryCheckpoint") as Label
	expect(exit != null and status != null and status.text == "장 다시 하기 · 본편 저장 유지"
		and FileAccess.get_file_as_bytes(victory_save) == ending, "chapter replay victory leaves the ending checkpoint intact")
	if exit != null:
		touch(exit.get_global_rect().get_center())
		expect(game.modal != result and game.stage == "forest", "leaving chapter replay asks before ending the session")
		await system_back()
		expect(game.modal == result and root.gui_get_focus_owner() == exit, "Back restores the result and its title button")
		touch(exit.get_global_rect().get_center())
		click_button(game.modal, "타이틀로")
		expect(game.stage == "title" and FileAccess.get_file_as_bytes(victory_save) == ending,
			"confirming the replay exit still preserves the ending checkpoint")
	var unavailable_folder := previous_save + ".victory-retry-%d" % Time.get_ticks_usec()
	game.save_path = unavailable_folder.path_join("checkpoint.cfg")
	game.go("boss", false)
	game.arena._finish(true)
	await create_timer(0.85).timeout
	result = game.modal
	exit = result.get_node_or_null("SecondaryAction") as Button
	status = result.get_node_or_null("VictoryCheckpoint") as Label
	expect(exit != null and status != null and status.text.begins_with("저장 실패"), "a failed victory save is visible on the result")
	expect(result.has_node("VictoryStatusBand") and status.get_theme_color("font_color") != saved_color,
		"a failed victory save uses a different status accent from a saved victory")
	if exit != null:
		touch(exit.get_global_rect().get_center())
		var copy := game.modal.get_node("DialogBody") as Label
		expect(game.modal != result and copy.text.contains("저장하지 못했습니다"),
			"leaving after a failed retry requires a confirmation that describes the save failure")
		click_button(game.modal, "돌아가기")
		DirAccess.make_dir_recursive_absolute(unavailable_folder)
		touch(exit.get_global_rect().get_center())
		expect(game.stage == "title" and Checkpoint.read(game.save_path) == "beacon",
			"retrying from the result can recover the save and return to the title")
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(unavailable_folder)
	DirAccess.remove_absolute(victory_save)
	game.save_path = previous_save
	game.go("title", false)
	await process_frame

func check_replay_dialogue_exits(completed: PackedByteArray) -> void:
	click_button(game.hud, "장 다시 하기")
	var capital := game.modal.get_node("ChapterReplay/forgotten_capital") as Button
	touch(capital.get_global_rect().get_center())
	game.go("void_gate")
	expect(not game.arena.is_processing(), "a replay battle waits for the introduction")
	var skip := game.modal.get_node_or_null("SkipDialogue") as Button
	if skip == null:
		expect(false, "replay battle introduction has a skip")
		game.go("title")
		return
	press_key(KEY_TAB)
	press_key(KEY_ENTER)
	expect(game.stage == "void_gate" and game.modal == null and game.arena.is_processing(),
		"skipping with the keyboard starts the same encounter")
	game.go("epilogue")
	click_button(game.modal, "대화 건너뛰기")
	await create_timer(0.65).timeout
	var departure := game.page.get_node_or_null("DepartureBackdrop") as TextureRect
	expect(game.modal != null and game.modal.get_node_or_null("SkipDialogue") == null
		and departure != null and departure.is_visible_in_tree() and is_equal_approx(departure.modulate.a, 1.0),
		"skipping to journey completion also fades in the departure artwork")
	click_button(game.modal, "에필로그 다시 보기")
	await advance(3)
	skip = game.modal.get_node_or_null("SkipDialogue") as Button
	expect(skip != null and not skip.visible and root.gui_get_focus_owner() == game.story_next,
		"the last line hides skip and keeps Continue focused")
	var previous := game.modal.get_node_or_null("PreviousDialogue") as Button
	expect(previous != null and not previous.disabled, "the last epilogue line can be reread from the previous line")
	if previous != null:
		press_key(KEY_LEFT)
		expect(root.gui_get_focus_owner() == previous, "the left arrow reaches Previous from Continue")
		press_key(KEY_ENTER)
		expect(game.story_counter.text == "3 / 4" and skip.visible and not game.page.has_node("DepartureBackdrop"),
			"rewinding the epilogue restores its earlier background and replay skip")
		click(game.story_next.get_global_rect().get_center())
		var departure_layers := game.page.get_children().filter(func(child: Node) -> bool:
			return child is TextureRect and child.texture != null and child.texture.resource_path.ends_with("epilogue_departure.webp"))
		expect(game.page.has_node("DepartureBackdrop") and departure_layers.size() == 1 and not skip.visible,
			"advancing immediately restores one departure backdrop and the final controls")
	await advance()
	expect(FileAccess.get_file_as_bytes(TEMP_SAVE) == completed, "replay dialogue exits preserve the original ending file")
	game.go("title")
	var unavailable_folder := "user://ending-retry-%d" % OS.get_process_id()
	var retry_save := unavailable_folder.path_join("checkpoint.cfg")
	var previous_save := game.save_path
	game.save_path = retry_save
	game.go("epilogue")
	await advance(4)
	var status := game.modal.get_node_or_null("EndingSaveStatus") as Label
	expect(status != null and status.text.contains("저장 실패"), "an unwritable ending save shows a failure on the completion screen")
	DirAccess.make_dir_recursive_absolute(unavailable_folder)
	click_button(game.modal, "다시 저장")
	status = game.modal.get_node_or_null("EndingSaveStatus") as Label
	expect(Checkpoint.read(retry_save) == "epilogue" and status != null and status.text == "엔딩 저장 완료",
		"retrying saves the ending while leaving the departure screen open")
	game.save_path = previous_save
	game.go("title")
	DirAccess.remove_absolute(retry_save)
	DirAccess.remove_absolute(unavailable_folder)

func check_pair_combos() -> void:
	game.go("forest", false)
	var arena := game.arena
	arena.set_process(false)
	var leon := arena.heroes[0]
	var rian := arena.heroes[1]
	var target := arena.foes[0]
	leon.at = Vector2(430, 435)
	rian.at = Vector2(407, 414)
	target.at = Vector2(580, 421)
	target.max_hp = 400
	target.hp = 400
	click(game.party_buttons[1].get_global_rect().get_center())
	game._refresh_battle()
	var caption := game.get("combo_caption") as Label
	var prompt := game.get("combo_prompt") as Label
	expect(caption != null and prompt != null and caption.text == "약점 관통" and game.combo_button.disabled
		and prompt.text.contains("표식"), "selecting Rian shows Pierce's unmet condition")
	if caption == null or prompt == null:
		return
	arena.cast(1, target.at)
	target.frozen = 2.0
	game._refresh_battle()
	expect(caption.text == "약점 관통" and not game.combo_button.disabled
		and prompt.text.contains("합동기") and game.combo_button.accessibility_name == "약점 관통 합동기",
		"Rian prioritizes the mark combo when a target is also frozen")
	var button := game.combo_button.get_global_rect().get_center()
	var target_hp := target.hp
	press_at(button, true)
	target.marked = 0.0
	game._refresh_battle()
	expect(caption.text == "서리 분쇄" and not game.combo_button.disabled, "an expired mark exposes the existing frost combo")
	press_at(button, false)
	expect(target.hp == target_hp and arena.combo_wait == 0.0, "releasing an expired combo does not fire a different displayed offer")
	target.marked = 7.0
	arena.foes[1].at = target.at + Vector2(30, 20)
	var nearby_hp := arena.foes[1].hp
	var start := leon.at
	game._refresh_battle()
	touch(button)
	expect(target.hp == target_hp - 152 and target.marked == 0.0 and arena.foes[1].hp == nearby_hp and leon.at == start,
		"Pierce consumes the mark for one strong hit and leaves Leon in place")
	game._refresh_battle()
	expect(game.combo_button.disabled and prompt.text.contains("초"), "all ordinary combos share the visible cooldown")

	game.go("memory_nave", false)
	arena = game.arena
	arena.set_process(false)
	var yuna := arena.heroes[1]
	var edda := arena.heroes[2]
	var outside := arena.heroes[0]
	var fallen := arena.heroes[3]
	yuna.at = Vector2(410, 440)
	edda.at = Vector2(665, 440)
	outside.at = Vector2(290, 500)
	fallen.at = Vector2(487, 445)
	fallen.hp = 0
	edda.hp -= 50
	outside.hp -= 30
	var outside_hp := outside.hp
	arena.cast(0, Vector2(488, 442))
	game._refresh_battle()
	expect(game.combo_button.disabled and game.get("combo_caption").text == "기억의 찬가",
		"Canticle stays unavailable while Edda is outside the hymn's circle")
	edda.at = Vector2(513, 442)
	yuna.mute_left = 1.0
	game._refresh_battle()
	expect(game.combo_button.disabled, "silence prevents the support pair from activating the combo")
	yuna.mute_left = 0.0
	edda.shield = 46
	var edda_hp := edda.hp
	game._refresh_battle()
	expect(not game.combo_button.disabled, "the button lights up when Edda enters the song and both allies can act")
	click(game.combo_button.get_global_rect().get_center())
	expect(edda.hp == edda_hp + 24 and edda.shield == 46 and yuna.shield == 32
		and outside.hp == outside_hp and outside.shield == 0 and fallen.hp == 0,
		"Canticle restores living allies inside the song and preserves stronger shields")
	expect(arena.combo_wait > 0.0 and game.cue_text.begins_with("기억의 찬가"), "Canticle uses the same combo cooldown and announces the pair")

func check_final_formations() -> void:
	game.go("void_opening", false)
	await advance(5)
	click_button(game.modal, "공허의 문으로")
	var royal := game.modal.get_node_or_null("royal") as Button
	expect(royal != null, "royal formation is available at the gate")
	if royal == null:
		return
	touch(royal.get_global_rect().get_center())
	await wait_for_battle_preparation()
	var arena := game.arena
	if arena == null:
		expect(false, "royal formation starts the final battle")
		return
	await advance(2)
	arena.set_process(false)
	expect(arena.heroes.map(func(hero: Unit) -> String: return hero.info.id) == ["leon", "cain", "yuna", "doran"]
		and Checkpoint.progress(TEMP_SAVE).get("final_party") == "royal", "royal formation enters and saves the chosen cast")
	var cain := arena.heroes[1]
	var doran := arena.heroes[3]
	cain.at = Vector2(474, 418)
	doran.at = Vector2(716, 423)
	arena.heroes[0].at = Vector2(827, 501)
	arena.heroes[2].at = Vector2(505, 484)
	arena.heroes[2].shield = 65
	cain.shield = 40
	arena.select(1)
	arena.preview(2)
	arena.aim_cursor = cain.at
	expect(arena.aim_feedback().contains("맹세 연계 준비") and arena.cast(2, cain.at)
		and cain.shield == 40 and arena.oath_left > 0.0, "Cain can prepare the oath even when every shield in range stays unchanged")
	game._refresh_battle()
	expect(game.combo_caption.text == "왕국의 맹세" and game.combo_button.disabled and game.combo_prompt.text == "두 기사 접근",
		"oath shows the missing distance condition after Cain uses his guard")
	doran.at = Vector2(564, 421)
	game._refresh_battle()
	expect(not game.combo_button.disabled, "a fresh guard and close knight unlock the oath")
	click(game.combo_button.get_global_rect().get_center())
	expect(cain.shield == 48 and doran.shield == 48 and arena.heroes[2].shield == 65 and arena.heroes[0].shield == 0,
		"oath reinforces nearby allies and preserves stronger or out-of-range shields")
	for hero in arena.heroes:
		hero.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	click_button(game.modal, "편성 바꾸기")
	var shadow := game.modal.get_node_or_null("shadow") as Button
	expect(shadow != null, "a defeat offers another formation")
	if shadow == null:
		return
	click(shadow.get_global_rect().get_center())
	game.go("title")
	click_button(game.hud, "이어하기")
	expect(game.stage == "void_gate" and game.arena.heroes[1].info.id == "sera" and game.arena.heroes[3].info.id == "tio",
		"continuing the gate restores the chosen shadow formation")
	if game.arena == null:
		return
	await advance(2)
	arena = game.arena
	arena.set_process(false)
	var core := arena.foes[0]
	var sera_unit := arena.heroes[1]
	var tio_unit := arena.heroes[3]
	core.at = Vector2(675, 427)
	sera_unit.at = Vector2(507, 433)
	tio_unit.at = Vector2(486, 485)
	arena.select(1)
	arena.cast(1, core.at)
	game._refresh_battle()
	expect(game.combo_caption.text == "그림자 나침반" and game.combo_button.disabled, "a mark alone does not unlock the interrupt combo")
	core.warning = 0.05
	core.warning_total = 1.4
	core.warning_radius = 125.0
	core.warning_at = sera_unit.at
	game._refresh_battle()
	expect(arena.enemy_combo_preview == core and game.combo_button.accessibility_description.contains(core.info.name),
		"Shadow Compass identifies the marked enemy preparing an attack")
	var old_hp := core.hp
	click(game.combo_button.get_global_rect().get_center())
	expect(core.warning == 0.0 and core.marked > 0.0 and core.hp < old_hp and arena.combo_wait > 0.0,
		"Shadow Compass interrupts the marked foe and keeps the mark")
	expect(interrupted_units(arena) == [core], "Shadow Compass marks the interrupted core")
	for hero in arena.heroes:
		hero.hp = 0
	arena.step(1.0 / 60.0)
	await create_timer(0.85).timeout
	click_button(game.modal, "다시 도전")
	expect(game.arena.heroes[1].info.id == "sera" and game.arena.heroes[3].info.id == "tio" and game.arena.combo_wait == 0.0,
		"retry restores the same formation and resets shared combo state")
	for id in ["royal", "shadow"]:
		game.final_party = id
		game.go("void_gate", false)
		arena = game.arena
		arena.set_process(false)
		var ran := play_battle(150.0)
		expect(arena.won and arena.final_combo_used, "%s formation can finish the complete final encounter" % id)
		if not arena.won:
			print("Formation %s after %.1fs, allies=%s, enemies=%s" % [id, ran,
				arena.heroes.map(func(hero: Unit) -> int: return hero.hp),
				arena.foes.map(func(enemy: Unit) -> int: return enemy.hp)])
		if arena.resolved:
			await create_timer(0.85).timeout

func check_clustered_plates() -> void:
	var starting := []
	var units := game.arena.heroes + game.arena.foes
	for unit in units:
		starting.append(unit.at)
		unit.at = Vector2(635, 328)
	var plates := game.arena.health_plates()
	var disjoint := true
	for i in plates.size():
		for j in range(i + 1, plates.size()):
			if plates[i].rect.intersects(plates[j].rect):
				disjoint = false
	expect(plates.size() == 4 and disjoint, "active ally and all enemies get separate health plates in a tight cluster")
	var last: Dictionary = plates.back()
	touch(last.rect.get_center())
	expect(game.arena.order_target == last.unit, "tapping a moved health plate selects its enemy")
	for i in units.size():
		units[i].at = starting[i]
	game.arena.order_target = game.arena.foes[0]

func inspect_trail() -> void:
	expect(game.trail_next.disabled, "scout at least one clue before continuing")
	touch(Vector2(345, 393))
	for frame in 190:
		game.trail._process(1.0 / 60.0)
	expect(game.trail_assist.visible and game.trail.focus == 0, "wrong leader shows a shortcut to the right companion")
	click(game.trail_assist.get_global_rect().get_center())
	for frame in 36:
		game.trail._process(1.0 / 60.0)
	expect(game.trail.focus == 1 and not game.trail_next.disabled, "direct role shortcut investigates and unlocks the exit")
	game.go("title")
	click_button(game.hud, "이어하기")
	await wait_for_battle_preparation()
	expect(game.stage == "trail" and game.trail.prepared == ["tracks"], "continue restores a partially investigated road")
	touch(Vector2(345, 393))
	for frame in 110:
		game.trail._process(1.0 / 60.0)
	expect(game.trail.prepared == ["tracks"] and not game.trail_assist.visible, "revisiting a clue keeps its reward unique")
	click(game.party_buttons[2].get_global_rect().get_center())
	click(Vector2(640, 454))
	for frame in 185:
		game.trail._process(1.0 / 60.0)
	expect(game.trail.prepared.has("rune"), "Edda investigates the frost rune")
	click(game.party_buttons[3].get_global_rect().get_center())
	click(Vector2(921, 369))
	for frame in 185:
		game.trail._process(1.0 / 60.0)
	expect(game.trail.prepared.has("ward"), "Doran prepares the protective ward")

func advance(count := 1) -> void:
	for line in count:
		if game.modal == null:
			expect(false, "expected a dialogue panel")
			return
		click(game.story_next.get_global_rect().get_center())
		await process_frame

func click_button(parent: Node, label: String) -> void:
	if parent != null:
		for child in parent.get_children():
			if child is Button and child.text.begins_with(label):
				click(child.get_global_rect().get_center())
				return
	expect(false, "button exists: " + label)

func click(at: Vector2) -> void:
	press_at(at, true)
	press_at(at, false)

func touch(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = at
		event.pressed = down
		root.push_input(event, true)

func platform_touch(at: Vector2) -> void:
	for down in [true, false]:
		platform_finger(at, down)

func platform_finger(at: Vector2, down: bool, index := 0, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.pressed = down
	event.canceled = canceled
	# Pass through Input to get the same mouse emulation as platform touch.
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func platform_drag(at: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func press_at(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)

func press_key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)

func closest_from(point: Vector2) -> Unit:
	var nearest: Unit
	var distance := INF
	for foe in game.arena.foes:
		if game.arena.is_boss and game.arena.boss_protected() and foe.info.id == "golem":
			continue
		var next: float = foe.at.distance_to(point)
		if foe.hp > 0 and next < distance:
			nearest = foe
			distance = next
	return nearest

func check_encounter_density() -> void:
	var args := OS.get_cmdline_user_args()
	var verify := "--verify-encounter-density" in args
	var trial_five := "--trial-five-enemies" in args
	for area in ["canal", "memory_nave", "beacon_platform", "reunion_crossing"]:
		for policy in ["hold", "skills"]:
			game.go(area, false, Checkpoint.OPENING_BRAM, false)
			var arena := game.arena
			arena.set_process(false)
			arena.ended.disconnect(game._battle_end)
			if trial_five:
				var fifth := arena._spawn(game.enemies["canal_archer" if area == "canal" else "fortress_archer"],
					Vector2(790, 397), false)
				fifth.attack_wait = 3.4
				arena.foes.append(fifth)
			var count := arena.foes.size()
			var plates := arena.health_plates()
			var visible_enemies := 0
			for plate in plates:
				if not plate.unit.ally:
					visible_enemies += 1
			if verify and policy == "skills":
				var extra := arena.foes[-1]
				expect(count == 4 and extra.attack_wait > 0.65 and arena._ground().has_point(extra.at),
					"%s adds a fourth enemy on the field with a staggered first attack" % area)
				var targets := count - int(arena.boss_unit() != null)
				expect(visible_enemies == targets, "%s gives each selectable enemy a visible plate" % area)
			if policy == "skills":
				if area == "canal":
					for frame in 420:
						if arena.seal_count() == 0 or arena.resolved:
							break
						arena.seek_nearest_seal()
						arena.step(1.0 / 60.0)
				play_battle(100.0)
				if verify:
					expect(arena.won, "%s can still be cleared with skill and movement inputs" % area)
			else:
				for frame in 6000:
					if arena.resolved:
						break
					arena.step(1.0 / 60.0)
			var survivors := arena.heroes.filter(func(hero: Unit) -> bool: return hero.hp > 0).size()
			var outcome := "win" if arena.won else ("loss" if arena.resolved else "timeout")
			print("METRIC encounter %s %s enemies=%d plates=%d %s %.2fs survivors=%d" % [
				area, policy, count, visible_enemies, outcome, arena.clock, survivors])

func check_escort_war_density(verify: bool) -> void:
	for area in ["escort_bridge", "war_memory"]:
		for policy in ["hold", "skills"]:
			game.go(area, false, Checkpoint.OPENING_BRAM, false)
			var arena := game.arena
			arena.set_process(false)
			arena.ended.disconnect(game._battle_end)
			var first_count := arena.foes.size()
			if verify and policy == "skills" and arena.escort != null:
				expect(first_count == 2, "escort first group still introduces the wagon with two opponents")
			if verify and policy == "skills" and arena.is_war_memory:
				var enemy_plates := arena.health_plates().filter(func(plate: Dictionary) -> bool: return not plate.unit.ally)
				expect(first_count == 4 and enemy_plates.size() == 3, "war opens with the boss and three readable enemy plates")
			if policy == "skills":
				play_battle(115.0)
				if verify:
					expect(arena.won, "%s can still be cleared with skill and movement inputs" % area)
					if arena.escort != null:
						expect(arena.wave == 2 and arena.foes.size() == 4 and arena.escort.arrived() and arena.escort.hp > 0,
							"the wagon survives the four-enemy second group and reaches the exit")
			else:
				for frame in 6900:
					if arena.resolved:
						break
					arena.step(1.0 / 60.0)
			var survivors := arena.heroes.filter(func(hero: Unit) -> bool: return hero.hp > 0).size()
			var outcome := "win" if arena.won else ("loss" if arena.resolved else "timeout")
			print("METRIC escort_war %s %s first=%d last=%d %s %.2fs survivors=%d wagon_hp=%d" % [
				area, policy, first_count, arena.foes.size(), outcome, arena.clock, survivors, arena.escort.hp if arena.escort != null else 0])

func check_tower_lookout_density(verify: bool) -> void:
	for area in ["bell_tower", "sluice_lookout"]:
		for policy in ["hold", "skills"]:
			game.go(area, false, Checkpoint.OPENING_BRAM, false)
			var arena := game.arena
			arena.set_process(false)
			arena.ended.disconnect(game._battle_end)
			var count := arena.foes.size()
			var enemy_plates := arena.health_plates().filter(func(plate: Dictionary) -> bool: return not plate.unit.ally)
			if verify and policy == "skills":
				expect(count == 4 and enemy_plates.size() == count - int(arena.boss_unit() != null),
					"%s has four enemies with visible target controls" % area)
				if arena.is_lookout:
					var patrol := arena.foes[-1]
					var hero := arena.heroes[arena.focus]
					patrol.warning_at = hero.at
					patrol.warning_radius = 45.0
					patrol.warning = 1.0
					expect(arena.incoming_attack(hero) == patrol and arena.lookout_water_threat() == null
						and arena.lookout_protects(arena.foes[1]) and not arena.lookout_protects(arena.foes[2]),
						"the new melee guard warns without replacing the two water shooters or their cover rules")
					patrol.warning = 0.0
			if policy == "skills":
				play_battle(100.0, true)
				if verify:
					expect(arena.won, "%s can be cleared while responding to its warning mechanic" % area)
			else:
				for frame in 6000:
					if arena.resolved:
						break
					arena.step(1.0 / 60.0)
			var survivors := arena.heroes.filter(func(hero: Unit) -> bool: return hero.hp > 0).size()
			var outcome := "win" if arena.won else ("loss" if arena.resolved else "timeout")
			print("METRIC tower_lookout %s %s foes=%d plates=%d %s %.2fs survivors=%d" % [
				area, policy, count, enemy_plates.size(), outcome, arena.clock, survivors])

func check_final_density(verify: bool) -> void:
	for formation in ["standard", "royal", "shadow"]:
		game.final_party = formation
		game.go("void_gate", false, Checkpoint.OPENING_BRAM, false)
		var arena := game.arena
		arena.set_process(false)
		arena.ended.disconnect(game._battle_end)
		var first_count := arena.foes.size()
		play_battle(150.0)
		var survivors := arena.heroes.filter(func(hero: Unit) -> bool: return hero.hp > 0).size()
		var outcome := "win" if arena.won else ("loss" if arena.resolved else "timeout")
		print("METRIC final_density %s first=%d last=%d %s %.2fs survivors=%d combo=%s" % [
			formation, first_count, arena.foes.size(), outcome, arena.clock, survivors, arena.final_combo_used])
		if verify:
			expect(first_count == 3 and arena.foes.size() == 4 and arena.won and arena.final_combo_used,
				"%s clears the three-enemy opening and the added second-phase foe" % formation)

func play_battle(limit: float, respond_to_refuge_and_water := false) -> float:
	var arena := game.arena
	for frame in roundi(limit * 60.0):
		if arena.resolved:
			return frame / 60.0
		arena.step(1.0 / 60.0)
		if frame % 30 != 0:
			continue
		if respond_to_refuge_and_water:
			if arena.bell != null and arena.bell.charge_left > 0.0:
				arena.seek_bell_light()
				continue
			if arena.is_lookout and arena.evade_lookout_water_shot():
				continue
		if arena.active_war_lane().has_area():
			arena.evade_war_lane()
			continue
		if arena.is_crossing and arena.support_candidate() != null:
			arena.request_support()
		if arena.final_combo_ready():
			arena.release_final_combo()
		var hero := arena.heroes[arena.focus]
		var foe := closest_from(hero.at)
		if arena.escort != null and (foe == null or hero.at.distance_to(arena.escort.at) > 212.0):
			arena.follow_wagon()
			continue
		if foe == null:
			continue
		if arena.combo_target() != null:
			arena.combo()
		for unit in arena.heroes:
			if unit.info.id == "doran" and unit.hp > 0 and unit.cooldowns[1] <= 0.0 and hero.hp < hero.max_hp * 0.72:
				arena.select(3)
				arena.cast(1)
				break
		if arena.is_final:
			prepare_alternate_formation(arena, hero, foe)
		var edda: Unit = arena.heroes_by_id.get("edda")
		if edda != null and edda.hp > 0 and edda.cooldowns[0] <= 0.0 and edda.at.distance_to(foe.at) < 330:
			arena.select(arena.heroes.find(edda))
			arena.cast(0, foe.at)
		elif arena.heroes[1].hp > 0 and arena.heroes[1].at.distance_to(foe.at) < 425 and arena.heroes[1].cooldowns[0] <= 0.0:
			arena.select(1)
			if arena.heroes[1].info.id == "yuna":
				arena.cast(0)
			else:
				arena.cast(0, foe.at)
		hero = arena.heroes[arena.focus]
		if foe.warning > 0.0 and ((hero.at - foe.warning_at) * Vector2(1.0, 1.45)).length() < foe.warning_radius:
			var escape := foe.warning_at.direction_to(hero.at)
			arena.order((hero.at + (Vector2.LEFT if escape == Vector2.ZERO else escape) * 188.0).clamp(Vector2(170, 282), Vector2(1110, 548)))
		else:
			arena.order(foe.at - Vector2(0, 25))
	return limit

func prepare_alternate_formation(arena: Arena, hero: Unit, foe: Unit) -> void:
	var cain: Unit = arena.heroes_by_id.get("cain")
	if cain != null and cain.hp > 0 and cain.cooldowns[2] <= 0.0:
		arena.select(arena.heroes.find(cain))
		arena.cast(2)
	var yuna: Unit = arena.heroes_by_id.get("yuna")
	if yuna != null and yuna.hp > 0 and yuna.cooldowns[0] <= 0.0 and hero.hp * 4 < hero.max_hp * 3:
		arena.select(arena.heroes.find(yuna))
		arena.cast(0, hero.at)
	var sera_unit: Unit = arena.heroes_by_id.get("sera")
	if sera_unit != null and sera_unit.hp > 0 and sera_unit.cooldowns[1] <= 0.0 and sera_unit.at.distance_to(foe.at) < 225.0:
		arena.select(arena.heroes.find(sera_unit))
		arena.cast(1, foe.at)
	var tio_unit: Unit = arena.heroes_by_id.get("tio")
	if tio_unit != null and tio_unit.hp > 0 and tio_unit.cooldowns[2] <= 0.0 and hero.shield == 0:
		arena.select(arena.heroes.find(tio_unit))
		arena.cast(2, hero.at)

func expect(ok: bool, check: String) -> void:
	if ok:
		print("PASS ", check)
	else:
		failures += 1
		printerr("FAIL ", check)
