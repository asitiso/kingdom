extends SceneTree

const Game = preload("res://scripts/game.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Arena = preload("res://scripts/arena.gd")
const Unit = preload("res://scripts/unit.gd")
const HUD_SAMPLES := 1500

class DeliveryProbe extends Game:
	var delivery_time := 0

	func go(next: String, intro := true, opening_from_save := Checkpoint.OPENING_BRAM, write_checkpoint := true) -> void:
		var started := Time.get_ticks_usec()
		super(next, intro, opening_from_save, write_checkpoint)
		if next == "coastal_delivery":
			delivery_time = Time.get_ticks_usec() - started

class BattleHUDProbe extends Game:
	var refreshes := 0
	var refresh_us := 0

	func _refresh_battle() -> void:
		var started := Time.get_ticks_usec()
		super()
		refreshes += 1
		refresh_us += Time.get_ticks_usec() - started

class RetrySaveProbe extends Game:
	var checkpoint_us := 0

	func _write_checkpoint(for_stage: String, equipment: Dictionary, post_visits: Variant = null, skip_unchanged := false) -> Error:
		var started := Time.get_ticks_usec()
		var result := super(for_stage, equipment, post_visits, skip_unchanged)
		checkpoint_us = Time.get_ticks_usec() - started
		return result

class BattleDrawProbe extends Arena:
	var draw_samples: Array[int] = []
	var plate_layouts := 0

	func health_plates() -> Array[Dictionary]:
		plate_layouts += 1
		return super()

	func _draw() -> void:
		var started := Time.get_ticks_usec()
		super()
		draw_samples.append(Time.get_ticks_usec() - started)

class AmbienceDrawProbe extends Game.Ambience:
	var draw_calls := 0
	var draw_us := 0

	func _draw() -> void:
		var started := Time.get_ticks_usec()
		super()
		draw_us += Time.get_ticks_usec() - started
		draw_calls += 1

class MovementMarkerProbe extends Node2D:
	const MARKERS_PER_SAMPLE := 64
	var samples: Array[int] = []

	func _draw() -> void:
		var start := Time.get_ticks_usec()
		for index in MARKERS_PER_SAMPLE:
			Game.UI.draw_move_destination(self, Vector2(200 + index, 240))
		samples.append(Time.get_ticks_usec() - start)

func _measure_movement_marker() -> bool:
	var probe := MovementMarkerProbe.new()
	root.add_child(probe)
	for frame in 140:
		probe.queue_redraw()
		await process_frame
		if probe.samples.size() >= 130:
			break
	var samples := probe.samples.slice(10, 130)
	probe.queue_free()
	if samples.size() != 120:
		push_error("Expected 120 movement marker draw samples after warm-up")
		return false
	samples.sort()
	print("movement_marker_draw p50=%.2f us p95=%.2f us per marker" % [
		samples[59] / float(MovementMarkerProbe.MARKERS_PER_SAMPLE),
		samples[113] / float(MovementMarkerProbe.MARKERS_PER_SAMPLE),
	])
	return true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if "--movement-marker-draw" in OS.get_cmdline_user_args():
		var passed := await _measure_movement_marker()
		quit(0 if passed else 1)
		return
	var scene := load("res://scenes/main.tscn") as PackedScene
	var measure_delivery := "--coastal-delivery" in OS.get_cmdline_user_args()
	var measure_idle := "--battle-hud-idle" in OS.get_cmdline_user_args()
	var game: Game
	if "--defeat-retry-save" in OS.get_cmdline_user_args():
		game = RetrySaveProbe.new()
	elif measure_idle:
		game = BattleHUDProbe.new()
	elif measure_delivery:
		game = DeliveryProbe.new()
	else:
		game = scene.instantiate()
	game.save_path = "user://performance-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + ".settings"
	var measure_practice_return := "--willow-practice-return" in OS.get_cmdline_user_args()
	if measure_practice_return or "--willow-practice-entry" in OS.get_cmdline_user_args():
		await _measure_willow_practice(game, measure_practice_return)
		return
	var start := Time.get_ticks_usec()
	root.add_child(game)
	_report("title_ready", start)
	if game is RetrySaveProbe:
		var passed := await _measure_defeat_retry_save(game as RetrySaveProbe)
		await _finish(game, 0 if passed else 1)
		return
	if "--new-journey" in OS.get_cmdline_user_args():
		var passed := await _measure_new_journey(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--continue-trail" in OS.get_cmdline_user_args():
		var passed := await _measure_continue_trail(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--continue-exploration" in OS.get_cmdline_user_args():
		var passed := await _measure_continue_exploration(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--continue-harbor" in OS.get_cmdline_user_args():
		var passed := await _measure_continue_harbor(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--city-to-canal" in OS.get_cmdline_user_args():
		var passed := await _measure_city_to_canal(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--passage-to-tower" in OS.get_cmdline_user_args():
		var passed := await _measure_passage_to_tower(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--chapter-to-fortress" in OS.get_cmdline_user_args():
		var passed := await _measure_chapter_to_fortress(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--fortress-to-escort" in OS.get_cmdline_user_args():
		var passed := await _measure_fortress_to_escort(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--chapel-route" in OS.get_cmdline_user_args():
		var passed := await _measure_chapel_route(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--observatory-route" in OS.get_cmdline_user_args():
		var passed := await _measure_observatory_route(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--archive-route" in OS.get_cmdline_user_args():
		var passed := await _measure_archive_route(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--waystation-route" in OS.get_cmdline_user_args():
		var passed := await _measure_waystation_route(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--reunion-to-capital" in OS.get_cmdline_user_args():
		var passed := await _measure_reunion_to_capital(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--dialogue-portrait-turns" in OS.get_cmdline_user_args():
		var passed := await _measure_dialogue_portrait_turns(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--exploration-idle-draw" in OS.get_cmdline_user_args():
		var passed := await _measure_exploration_idle_draw(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--trail-idle-draw" in OS.get_cmdline_user_args():
		var passed := await _measure_trail_idle_draw(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--ambience-draw" in OS.get_cmdline_user_args():
		var passed := await _measure_ambience_draw(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--lookout-stable-readout" in OS.get_cmdline_user_args():
		var passed := await _measure_lookout_stable_readout(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--retarget-scene-art" in OS.get_cmdline_user_args():
		var passed := await _measure_retarget_scene_art(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--city-route" in OS.get_cmdline_user_args():
		var passed := await _measure_city_route(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--battle-audio" in OS.get_cmdline_user_args():
		var passed := await _measure_battle_audio(game)
		await _finish(game, 0 if passed else 1)
		return
	if measure_idle:
		game.silence()
		game.tracks.clear()
		var passed := await _measure_battle_hud_idle(game as BattleHUDProbe)
		await _finish(game, 0 if passed else 1)
		return
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--harbor-departure="):
			var passed := await _measure_harbor_departure(game, argument.get_slice("=", 1))
			await _finish(game, 0 if passed else 1)
			return
		if argument.begins_with("--coastal-record-retry="):
			var passed := await _measure_coastal_record_retry(game, argument.get_slice("=", 1))
			await _finish(game, 0 if passed else 1)
			return
		if argument.begins_with("--continue-cinematic="):
			var passed := await _measure_continue_cinematic(game, argument.get_slice("=", 1))
			await _finish(game, 0 if passed else 1)
			return
		if argument.begins_with("--quick-cinematic-battle="):
			var passed := await _measure_quick_cinematic_battle(game, argument.get_slice("=", 1))
			await _finish(game, 0 if passed else 1)
			return
		if argument.begins_with("--quick-exploration-battle="):
			var passed := await _measure_quick_exploration_battle(game, argument.get_slice("=", 1))
			await _finish(game, 0 if passed else 1)
			return
		if argument.begins_with("--recent-replay="):
			game.silence()
			game.tracks.clear()
			await _measure_recent_replay(game, argument.trim_prefix("--recent-replay="))
			await _finish(game)
			return
	var continue_coastal := "--continue-coastal-battle" in OS.get_cmdline_user_args()
	var continue_story := "--continue-story-battle" in OS.get_cmdline_user_args()
	if continue_coastal or continue_story or "--continue-final-battle" in OS.get_cmdline_user_args():
		if not continue_story:
			game.silence()
			game.tracks.clear()
		var area := "last_ferry" if continue_coastal else ("bell_tower" if continue_story else "void_gate")
		var passed := await _measure_continue_battle(game, area)
		await _finish(game, 0 if passed else 1)
		return
	if "--replay-picker" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_replay_picker(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--replay-result" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_replay_result(game)
		await _finish(game, 0 if passed else 1)
		return
	if measure_delivery:
		game.silence()
		game.tracks.clear()
		await _measure_coastal_delivery(game as DeliveryProbe)
		await _finish(game)
		return
	if "--coastal-next" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		await _measure_coastal_next(game)
		await _finish(game)
		return
	if "--first-coastal-trip" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		await _measure_first_coastal_trip(game)
		await _finish(game)
		return
	if "--ending-flow" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		await _measure_ending_flow(game)
		await _finish(game)
		return
	if "--final-chapter" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_final_chapter(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--final-rematch" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_final_rematch(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--coastal-retry" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_coastal_retry(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--coastal-result-return" in OS.get_cmdline_user_args():
		var passed := await _measure_coastal_result_return(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--coastal-workshop-retry" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_workshop_retry(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--direct-workshop-departure" in OS.get_cmdline_user_args():
		var passed := await _measure_direct_workshop_departure(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--post-travel" in OS.get_cmdline_user_args():
		var passed := await _measure_post_travel(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--coastal-menus" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_coastal_menus(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--battle-waves" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		await _measure_waves(game)
		await _finish(game)
		return
	await create_timer(0.9).timeout
	start = Time.get_ticks_usec()
	game.go("village", false)
	_report("title_village", start)
	await create_timer(0.55).timeout
	if "--opening-letter" in OS.get_cmdline_user_args():
		start = Time.get_ticks_usec()
		game._village_talk(Game.BRAM)
		_report("village_letter", start)
		await _finish(game)
		return
	if "--battle-targeting" in OS.get_cmdline_user_args():
		await _measure_targeting(game)
		await _finish(game)
		return
	if "--battle-hud-active" in OS.get_cmdline_user_args():
		game.silence()
		game.tracks.clear()
		var passed := await _measure_active_battle_hud(game)
		await _finish(game, 0 if passed else 1)
		return
	if "--battle-aim-draw" in OS.get_cmdline_user_args():
		var passed := await _measure_battle_aim_draw(game)
		await _finish(game, 0 if passed else 1)
		return
	start = Time.get_ticks_usec()
	game.go("forest", false)
	_report("village_forest", start)

	for area: String in ["forest", "last_ferry"]:
		if game.stage != area:
			game.go(area, false, 0, false)
		game.arena.set_process(false)
		await process_frame
		var samples: Array[int] = []
		for index in HUD_SAMPLES:
			start = Time.get_ticks_usec()
			game._refresh_battle()
			samples.append(Time.get_ticks_usec() - start)
		samples.sort()
		print("METRIC %s_hud_p50_us %d p95_us %d" % [area, samples[750], samples[1425]])

	await _finish(game)

func _finish(game: Game, code := 0) -> void:
	var checkpoint := game.save_path
	var settings := game.settings_path
	game.silence()
	game.queue_free()
	await create_timer(0.2).timeout
	DirAccess.remove_absolute(checkpoint)
	if FileAccess.file_exists(settings):
		DirAccess.remove_absolute(settings)
	quit(code)

func _measure_new_journey(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var fast := "--fast-new-journey" in args
	if not fast:
		await create_timer(0.7).timeout
	var started := Time.get_ticks_usec()
	var opener := root.gui_get_focus_owner() as Button
	opener.pressed.emit()
	_report("new_journey_village_dispatch", started)
	if not fast and game.stage != "village":
		push_error("New journey should enter directly once the village art is ready")
		return false
	if "--verify-new-journey-cancel" in args:
		if (game.stage != "title" or not is_instance_valid(game.modal)
				or game.modal.name != Game.BATTLE_PREPARATION_MODAL or FileAccess.file_exists(game.save_path)):
			push_error("A cold new journey should prepare the village before creating a checkpoint")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.35).timeout
		if (game.stage != "title" or game.modal != null or root.gui_get_focus_owner() != opener
				or FileAccess.file_exists(game.save_path) or FileAccess.file_exists(game.save_path + ".tmp")):
			push_error("Canceling a new journey should restore title focus and leave the save absent")
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	while game.stage == "title" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
	_report("new_journey_village_enter", started)
	if game.stage != "village" or Checkpoint.read(game.save_path) != "village":
		return false
	if "--verify-walking-assets" not in args:
		return true
	return _verify_walking_art(game.village.hero)

func _measure_continue_trail(game: Game) -> bool:
	var from_victory := "--trail-from-victory" in OS.get_cmdline_user_args()
	var clues: Array[String] = []
	if from_victory:
		game.go("forest", false)
		game.arena._finish(true)
		await create_timer(0.85).timeout
	else:
		clues.append("tracks")
		assert(Checkpoint.save(game.save_path, "trail", clues) == OK)
		game.go("title", false)
		if "--fast-continue" in OS.get_cmdline_user_args():
			await process_frame
			await process_frame
		else:
			await create_timer(0.7).timeout
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var started := Time.get_ticks_usec()
	if from_victory:
		(root.gui_get_focus_owner() as Button).pressed.emit()
	elif not await _continue_exploration_from_title(game, "trail", saved, "continue_trail", started):
		return false
	_report("continue_trail_enter", started)
	if (game.stage != "trail" or not is_instance_valid(game.trail) or game.trail.party.size() != 4
			or game.trail.prepared != clues or FileAccess.get_file_as_bytes(game.save_path) != saved):
		return false
	if "--verify-walking-assets" in OS.get_cmdline_user_args():
		for hero in game.trail.party:
			if not _verify_walking_art(hero):
				return false
	return true

func _measure_continue_exploration(game: Game) -> bool:
	assert(Checkpoint.save(game.save_path, "fog_city", [], ["rowen"]) == OK)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game.go("title", false)
	var fast := "--fast-continue" in OS.get_cmdline_user_args()
	var verify := "--verify-exploration-preparation" in OS.get_cmdline_user_args()
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
		if verify and not ResourceLoader.has_cached("res://assets/sprites/miren.png"):
			push_error("The title did not prepare the saved region's residents")
			return false
	var started := Time.get_ticks_usec()
	if not await _continue_exploration_from_title(game, "fog_city", saved, "continue_exploration", started):
		return false
	_report("continue_exploration_enter", started)
	return (game.stage == "fog_city" and game.city_notes == ["rowen"] and game.village.visited[0]
		and game.village.resident_art.size() == Game.ChapterTwo.RESIDENTS.size()
		and game.village.resident_art[1].resource_path == "res://assets/sprites/miren.png"
		and FileAccess.get_file_as_bytes(game.save_path) == saved and _verify_walking_art(game.village.hero))

func _continue_exploration_from_title(game: Game, destination: String, saved: PackedByteArray, metric: String,
		started: int) -> bool:
	var opener := root.gui_get_focus_owner() as Button
	opener.pressed.emit()
	_report(metric + "_dispatch", started)
	var args := OS.get_cmdline_user_args()
	var cancel := "--verify-exploration-continue-cancel" in args
	if cancel or "--verify-exploration-continue-modal" in args:
		if not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL:
			push_error("Immediate exploration continue should prepare art without leaving the title")
			return false
	if cancel:
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.35).timeout
		if game.stage != "title" or game.modal != null or root.gui_get_focus_owner() != opener \
				or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("Canceling preparation did not restore the title, focus and checkpoint")
			return false
		opener.pressed.emit()
		started = Time.get_ticks_usec()
	while game.stage == "title" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
	return game.stage == destination

func _measure_city_to_canal(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var ready := "--canal-route-known" in args
	game.city_notes.assign(["rowen", "miren", "sera"] if ready else ["rowen", "miren"])
	game.go("fog_city", false)
	if not ready:
		game.village_next.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
		if not is_instance_valid(game.story_next) or game.story_title.text != "세라":
			push_error("Sera's dialogue did not open")
			return false
	var fast := "--fast-canal" in args
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
		if "--verify-canal-preparation" in args and not ResourceLoader.has_cached(Game._backdrop_path("canal")):
			push_error("The city did not prepare the canal backdrop")
			return false
	if not ready:
		for _line in Game.ChapterTwo.SERA:
			game.story_next.pressed.emit()
	if not game.city_notes.has("sera") or not game.village_next.text.begins_with("운하로"):
		return false
	var started := Time.get_ticks_usec()
	game.village_next.pressed.emit()
	_report("city_to_canal_enter", started)
	await _await_battle_entry(game, "fog_city")
	return (game.stage == "canal" and is_instance_valid(game.arena)
		and game.music.playing and game.music.stream.resource_path == Game._audio_path(Game._music_tag("canal"))
		and game.story_title.text == "세라" and Checkpoint.read(game.save_path) == "canal")

func _measure_passage_to_tower(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var fast := "--fast-tower" in args
	game.city_notes.assign(["rowen", "miren", "sera", "returned"])
	if fast:
		game.city_notes.append("crest")
	game.go("bell_trail", false)
	if fast:
		await process_frame
		await process_frame
	else:
		var before := FileAccess.get_file_as_bytes(game.save_path)
		game.village.approach_resident(1)
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
		if not is_instance_valid(game.story_next) or game.story_lines != Game.ChapterTwo.OPEN_PASSAGE:
			push_error("The matching plaque did not open its dialogue")
			return false
		await create_timer(0.7).timeout
		if FileAccess.get_file_as_bytes(game.save_path) != before:
			push_error("The passage checkpoint changed before the dialogue ended")
			return false
		if "--verify-tower-preparation" in args and not ResourceLoader.has_cached("res://assets/sprites/bell_keeper.png"):
			push_error("The passage did not prepare the bell keeper sprite")
			return false
		for _line in Game.ChapterTwo.OPEN_PASSAGE:
			game.story_next.pressed.emit()
	if not game.village_next.text.begins_with("종탑 안으로") or not Checkpoint.progress(game.save_path).city_notes.has("crest"):
		return false
	var started := Time.get_ticks_usec()
	game.village_next.pressed.emit()
	_report("passage_to_tower_enter", started)
	await _await_battle_entry(game, "bell_trail")
	var checkpoint := Checkpoint.progress(game.save_path)
	return (game.stage == "bell_tower" and is_instance_valid(game.arena)
		and game.arena.foes[0].info.id == "bell_keeper" and game.story_lines == Game.ChapterTwo.TOWER_INTRO
		and game.music.playing and game.music.stream.resource_path == Game._audio_path("tower")
		and checkpoint.stage == "bell_tower" and checkpoint.city_notes == game.city_notes)

func _measure_chapter_to_fortress(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	game.city_notes.assign(["rowen", "miren", "sera", "returned", "crest"])
	game.go("chapter_two_end")
	var before := FileAccess.get_file_as_bytes(game.save_path)
	if "--fast-fortress" in args:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
		if "--verify-fortress-preparation" in args and not ResourceLoader.has_cached("res://assets/sprites/fortress_standard.png"):
			push_error("The chapter ending did not prepare the fortress standard")
			return false
	if game.story_lines != Game.ChapterTwo.EPILOGUE:
		return false
	for _line in Game.ChapterTwo.EPILOGUE:
		game.story_next.pressed.emit()
	var depart := root.gui_get_focus_owner() as Button
	if depart == null or depart.text != "옛 성채로" or FileAccess.get_file_as_bytes(game.save_path) != before:
		return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("chapter_to_fortress_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	return (game.stage == "fortress_gate" and is_instance_valid(game.village)
		and game.village.objective_resident == 1 and game.village_next.text == "카인 만나기"
		and game.music.playing and game.music.stream.resource_path == Game._audio_path("fortress")
		and checkpoint.stage == "fortress_gate" and checkpoint.city_notes == game.city_notes)

func _measure_fortress_to_escort(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var fast := "--fast-escort" in args
	game.fortress_ready = fast
	game.go("fortress_gate")
	if fast:
		await process_frame
		await process_frame
	else:
		var before := FileAccess.get_file_as_bytes(game.save_path)
		game.village_next.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
		if not is_instance_valid(game.story_next) or game.story_lines != Game.ChapterThree.CAIN:
			push_error("Cain's recruitment dialogue did not open")
			return false
		await create_timer(0.7).timeout
		if FileAccess.get_file_as_bytes(game.save_path) != before:
			push_error("The fortress checkpoint changed before the recruitment dialogue ended")
			return false
		if "--verify-escort-preparation" in args and not ResourceLoader.has_cached("res://assets/sprites/escort_wagon.png"):
			push_error("The fortress did not prepare the escort wagon")
			return false
		for _line in Game.ChapterThree.CAIN:
			game.story_next.pressed.emit()
	if not game.village_next.text.begins_with("피난대 호위") or not Checkpoint.progress(game.save_path).fortress_ready:
		return false
	var started := Time.get_ticks_usec()
	game.village_next.pressed.emit()
	_report("fortress_to_escort_enter", started)
	await _await_battle_entry(game, "fortress_gate")
	var checkpoint := Checkpoint.progress(game.save_path)
	return (game.stage == "escort_bridge" and is_instance_valid(game.arena)
		and game.arena.escort != null and game.arena.wagon_art != null
		and game.arena.heroes[1].info.id == "cain" and game.story_lines == Game.ChapterThree.ESCORT_INTRO
		and game.music.playing and game.music.stream.resource_path == Game._audio_path("fortress")
		and checkpoint.stage == "escort_bridge" and checkpoint.fortress_ready)

func _measure_chapel_route(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var to_nave := "--to-nave" in args
	var fast := "--fast-chapel" in args
	var destination := "memory_nave" if to_nave else "lower_chapel"
	game.fortress_ready = true
	game.chapel_ready = to_nave and fast
	game.go("lower_chapel" if to_nave else "chapter_three_end")
	var before := FileAccess.get_file_as_bytes(game.save_path)
	if to_nave and not fast:
		game.village_next.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
		if game.story_lines != Game.ChapterFour.YUNA:
			push_error("Yuna's recruitment dialogue did not open")
			return false
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
		if "--verify-chapel-preparation" in args and not ResourceLoader.has_cached(Game._backdrop_path(destination)):
			push_error("The current scene did not prepare the backdrop for " + destination)
			return false
	if FileAccess.get_file_as_bytes(game.save_path) != before:
		return false
	if not to_nave or not fast:
		var lines: Array = Game.ChapterFour.YUNA if to_nave else Game.ChapterThree.EPILOGUE
		if game.story_lines != lines:
			return false
		for _line in lines:
			game.story_next.pressed.emit()
	var depart := game.village_next if to_nave else root.gui_get_focus_owner() as Button
	var label := "예배실로" if to_nave else "아래 성가당으로"
	if depart == null or not depart.text.begins_with(label):
		return false
	if to_nave and not Checkpoint.progress(game.save_path).chapel_ready:
		return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("chapel_route_enter", started)
	await _await_battle_entry(game, "lower_chapel")
	var checkpoint := Checkpoint.progress(game.save_path)
	if (game.stage != destination or checkpoint.stage != destination or not checkpoint.fortress_ready
			or not game.music.playing or game.music.stream.resource_path != Game._audio_path("chapel")):
		return false
	if to_nave:
		return (checkpoint.chapel_ready and game.arena.is_nave and game.arena.heroes[1].info.id == "yuna"
			and game.story_lines == Game.ChapterFour.NAVE_INTRO)
	return not checkpoint.chapel_ready and game.village.objective_resident == 0 and game.village_next.text == "유나 만나기"

func _measure_observatory_route(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var to_chart := "--to-chart" in args
	var to_platform := "--to-platform" in args
	var fast := "--fast-platform" in args
	var origin := "star_chart" if to_platform else ("star_observatory" if to_chart else "chapter_four_end")
	var destination := "beacon_platform" if to_platform else ("star_chart" if to_chart else "star_observatory")
	if to_platform:
		game.star_progress = Game.ChapterFive.ALIGNMENT.size() if fast else 0
	game.go(origin)
	var before := FileAccess.get_file_as_bytes(game.save_path)
	if to_chart:
		game.village_next.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
		if game.story_lines != Game.ChapterFive.TIO:
			push_error("Tio's dialogue did not open")
			return false
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
		if "--verify-observatory-preparation" in args and not ResourceLoader.has_cached(Game._backdrop_path(destination)):
			push_error("The current scene did not prepare " + destination)
			return false
	if FileAccess.get_file_as_bytes(game.save_path) != before:
		return false
	var depart: Button
	if to_platform:
		var chart := game.star_chart
		if not fast:
			chart.buttons[0].pressed.emit()
			if chart.matched != 0 or not chart.continue_button.disabled or FileAccess.get_file_as_bytes(game.save_path) != before:
				return false
			for index: int in Game.ChapterFive.ALIGNMENT:
				chart.buttons[index].pressed.emit()
		depart = chart.continue_button
		if depart.disabled or Checkpoint.progress(game.save_path).star_progress != Game.ChapterFive.ALIGNMENT.size():
			return false
	else:
		var lines: Array = Game.ChapterFive.TIO if to_chart else Game.ChapterFour.EPILOGUE
		if game.story_lines != lines:
			return false
		for _line in lines:
			game.story_next.pressed.emit()
		depart = game.village_next if to_chart else root.gui_get_focus_owner() as Button
		if depart == null or depart.text != ("나침반 맞추기" if to_chart else "천문대로"):
			return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("observatory_route_enter", started)
	if to_platform:
		var check_loading := "--verify-platform-preparation" in args
		var cancel := "--verify-platform-cancel" in args
		if check_loading or cancel:
			if (game.stage != "star_chart" or not is_instance_valid(game.modal)
					or game.modal.name != Game.BATTLE_PREPARATION_MODAL or FileAccess.get_file_as_bytes(game.save_path) != before):
				push_error("Cold platform entry did not show preparation before saving")
				return false
		if cancel:
			game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
			await create_timer(0.7).timeout
			return (game.stage == "star_chart" and game.modal == null and root.gui_get_focus_owner() == depart
				and game.star_chart.matched == Game.ChapterFive.ALIGNMENT.size() and not depart.disabled
				and FileAccess.get_file_as_bytes(game.save_path) == before)
		var deadline := Time.get_ticks_msec() + 5000
		while game.stage == "star_chart" and Time.get_ticks_msec() < deadline:
			await process_frame
		_report("observatory_platform_ready", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	if (game.stage != destination or checkpoint.stage != destination or not game.music.playing
			or game.music.stream.resource_path != Game._audio_path("observatory")):
		return false
	if to_platform:
		return (checkpoint.star_progress == Game.ChapterFive.ALIGNMENT.size() and game.arena.is_platform
			and game.arena.heroes[1].info.id == "tio" and game.story_lines == Game.ChapterFive.PLATFORM_INTRO)
	if to_chart:
		return checkpoint.star_progress == 0 and game.star_chart.matched == 0 and game.star_chart.continue_button.disabled
	return checkpoint.star_progress == -1 and game.village_next.text == "티오 만나기"

func _measure_archive_route(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var to_throne := "--to-throne" in args
	var to_trial := "--to-trial" in args
	var origin := "sealed_throne" if to_trial else ("joint_archive" if to_throne else "chapter_five_end")
	var destination := "war_memory" if to_trial else ("sealed_throne" if to_throne else "joint_archive")
	game.star_progress = Game.ChapterFive.ALIGNMENT.size()
	if to_trial:
		game.archive_records.assign(Game.ChapterSix.RECORD_IDS)
	elif to_throne:
		game.archive_records.append(Game.ChapterSix.RECORD_IDS[0])
	game.go(origin)
	var before := FileAccess.get_file_as_bytes(game.save_path)
	if to_throne:
		game.village_next.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
	await create_timer(0.7).timeout
	if "--verify-archive-preparation" in args and not ResourceLoader.has_cached(Game._backdrop_path(destination)):
		push_error("The current scene did not prepare " + destination)
		return false
	var lines: Array = Game.ChapterSix.THRONE if to_trial else (
		Game.ChapterSix.RECORDS[1] if to_throne else Game.ChapterFive.EPILOGUE)
	if game.story_lines != lines or FileAccess.get_file_as_bytes(game.save_path) != before:
		return false
	for _line in lines:
		game.story_next.pressed.emit()
	var depart := game.village_next if to_throne else root.gui_get_focus_owner() as Button
	var label := "전쟁의 기억으로" if to_trial else ("왕좌의 홀로" if to_throne else "공동 기록소로")
	if depart == null or not depart.text.begins_with(label):
		return false
	if to_throne and Checkpoint.progress(game.save_path).archive_records != Game.ChapterSix.RECORD_IDS:
		return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("archive_route_enter", started)
	await _await_battle_entry(game, origin)
	var checkpoint := Checkpoint.progress(game.save_path)
	if (game.stage != destination or checkpoint.stage != destination or checkpoint.archive_records != game.archive_records
			or checkpoint.star_progress != Game.ChapterFive.ALIGNMENT.size() or not game.music.playing
			or game.music.stream.resource_path != Game._audio_path("archive")):
		return false
	if to_trial:
		return is_instance_valid(game.arena) and game.story_lines == Game.ChapterSix.TRIAL_INTRO
	if to_throne:
		return game.story_lines == Game.ChapterSix.THRONE
	return game.village.objective_resident == 0 and checkpoint.archive_records.is_empty()

func _measure_waystation_route(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var to_letter := "--to-letter" in args
	var to_crossing := "--to-crossing" in args
	var origin := "mother_record" if to_crossing else ("river_waystation" if to_letter else "chapter_six_end")
	var destination := "reunion_crossing" if to_crossing else ("mother_record" if to_letter else "river_waystation")
	game.archive_records.assign(Game.ChapterSix.RECORD_IDS)
	game.go(origin)
	var before := FileAccess.get_file_as_bytes(game.save_path)
	if to_letter:
		game.village_next.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
	await create_timer(0.7).timeout
	if "--verify-waystation-preparation" in args and not ResourceLoader.has_cached(Game._backdrop_path(destination)):
		push_error("The current scene did not prepare " + destination)
		return false
	var lines: Array = Game.ChapterSeven.MOTHER if to_crossing else (
		Game.ChapterSeven.LETTER if to_letter else Game.ChapterSix.EPILOGUE)
	if game.story_lines != lines or FileAccess.get_file_as_bytes(game.save_path) != before:
		return false
	var advances := lines.size() - 1 if to_letter else lines.size()
	for _line in advances:
		game.story_next.pressed.emit()
	var depart := game.story_next if to_letter else root.gui_get_focus_owner() as Button
	var label := "기록 듣기" if to_letter else ("강 건너 불빛으로" if to_crossing else "작은 역참으로")
	if depart == null or not depart.text.begins_with(label):
		return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("waystation_route_enter", started)
	await _await_battle_entry(game, origin)
	var checkpoint := Checkpoint.progress(game.save_path)
	if (game.stage != destination or checkpoint.stage != destination or checkpoint.archive_records != Game.ChapterSix.RECORD_IDS
			or not game.music.playing or game.music.stream.resource_path != Game._audio_path("reunion")):
		return false
	if to_crossing:
		return is_instance_valid(game.arena) and game.story_lines == Game.ChapterSeven.CROSSING_INTRO
	if to_letter:
		return game.story_lines == Game.ChapterSeven.MOTHER
	return game.village.objective_resident == 0 and game.village_next.text == "편지 살펴보기"

func _measure_reunion_to_capital(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	game.archive_records.assign(Game.ChapterSix.RECORD_IDS)
	game.go("chapter_seven_end")
	var before := FileAccess.get_file_as_bytes(game.save_path)
	if "--fast-capital" in args:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
		if "--verify-capital-preparation" in args and not ResourceLoader.has_cached(Game.Village.resident_art_path("capital_beacon")):
			push_error("The chapter ending did not prepare the capital beacon")
			return false
	if game.story_lines != Game.ChapterSeven.EPILOGUE:
		return false
	for _line in Game.ChapterSeven.EPILOGUE:
		game.story_next.pressed.emit()
	var depart := root.gui_get_focus_owner() as Button
	if depart == null or depart.text != "잊혀진 수도로" or FileAccess.get_file_as_bytes(game.save_path) != before:
		return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("reunion_to_capital_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	var entered: bool = (game.stage == "forgotten_capital" and is_instance_valid(game.village)
		and game.village.objective_resident == 0 and game.village_next.text == "봉화 살펴보기"
		and game.village.resident_art[0].resource_path == Game.Village.resident_art_path("capital_beacon")
		and game.next_scene_to_prepare == "final_approach"
		and game.music.playing and game.music.stream.resource_path == Game._audio_path("finale")
		and checkpoint.stage == "forgotten_capital" and checkpoint.archive_records == game.archive_records)
	# Let the capital's next scene finish preparing before this short probe quits.
	await create_timer(0.7).timeout
	return entered

func _measure_city_route(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var to_return := "--to-return" in args
	var to_passage := "--to-passage" in args
	var origin := "city_return" if to_passage else ("city_clear" if to_return else "beacon")
	var destination := "bell_trail" if to_passage else ("city_return" if to_return else "fog_city")
	if to_return or to_passage:
		game.city_notes.assign(["rowen", "miren", "sera"])
	game.go(origin)
	var before := FileAccess.get_file_as_bytes(game.save_path)
	if to_passage:
		game.village_next.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while not is_instance_valid(game.modal) and Time.get_ticks_msec() < deadline:
			await process_frame
	await create_timer(0.7).timeout
	if "--verify-city-preparation" in args:
		var resident: Array = Game.EXPLORATION_RESIDENTS[destination][0]
		if not ResourceLoader.has_cached(Game.Village.resident_art_path(resident[0])):
			push_error("The current scene did not prepare the residents for " + destination)
			return false
	var lines: Array = Game.ChapterTwo.RETURN_LEDGER if to_passage else (
		Game.ChapterTwo.LEDGER if to_return else Game.BEACON)
	if game.story_lines != lines or FileAccess.get_file_as_bytes(game.save_path) != before:
		return false
	for _line in lines:
		game.story_next.pressed.emit()
	var depart := game.village_next if to_passage else root.gui_get_focus_owner() as Button
	var label := "종탑 회랑으로" if to_passage else ("장부 돌려주기" if to_return else "안개 도시로")
	if depart == null or not depart.text.begins_with(label):
		return false
	if to_passage and not Checkpoint.progress(game.save_path).city_notes.has("returned"):
		return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("city_route_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	if (game.stage != destination or checkpoint.stage != destination or checkpoint.city_notes != game.city_notes
			or not game.music.playing or game.music.stream.resource_path != Game._audio_path("city")):
		return false
	if to_passage:
		return checkpoint.city_notes.has("returned") and game.village.resident_art.size() == Game.ChapterTwo.PLAQUES.size()
	if to_return:
		return not checkpoint.city_notes.has("returned") and game.village_next.text == "장부 건네기"
	return checkpoint.city_notes.is_empty() and game.story_lines == Game.ChapterTwo.ARRIVAL

func _measure_quick_exploration_battle(game: Game, entry: String) -> bool:
	var origins := {"forest": "village", "boss": "trail", "canal": "fog_city", "bell_tower": "bell_trail",
		"escort_bridge": "fortress_gate", "memory_nave": "lower_chapel"}
	if not origins.has(entry):
		push_error("Unsupported exploration battle: " + entry)
		return false
	var origin: String = origins[entry]
	game.city_notes.assign(["rowen", "miren", "sera", "returned", "crest"])
	game.fortress_ready = true
	game.chapel_ready = true
	if origin == "trail":
		game.trail_prepared.assign(["tracks", "ward"])
	game.go(origin, false, Checkpoint.OPENING_FOREST)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	await process_frame
	await process_frame
	var opener := game.trail_next if origin == "trail" else game.village_next
	var exploration: Node2D = game.trail if origin == "trail" else game.village
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report("exploration_battle_dispatch", started)
	var args := OS.get_cmdline_user_args()
	var cancel := "--verify-exploration-battle-cancel" in args
	if cancel or "--verify-exploration-battle-preparation" in args:
		if (game.stage != origin or not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL
				or exploration.is_processing() or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("Cold exploration battle did not show preparation before saving")
			return false
	if cancel:
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.7).timeout
		if (game.stage != origin or game.modal != null or not exploration.is_processing()
				or root.gui_get_focus_owner() != opener or FileAccess.get_file_as_bytes(game.save_path) != saved):
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	await _await_battle_entry(game, origin)
	_report("exploration_battle_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	if origin == "village":
		return game.stage == entry and is_instance_valid(game.arena) and checkpoint.stage == entry and checkpoint.city_notes.is_empty()
	if origin == "trail" and (checkpoint.prepared != ["tracks", "ward"] or game.arena == null or game.arena.heroes[0].shield != 24):
		return false
	return (game.stage == entry and is_instance_valid(game.arena) and checkpoint.stage == entry
		and checkpoint.city_notes == game.city_notes and checkpoint.fortress_ready and checkpoint.chapel_ready)

func _measure_quick_cinematic_battle(game: Game, entry: String) -> bool:
	if not entry in ["war_memory", "reunion_crossing"]:
		push_error("Unsupported cinematic battle: " + entry)
		return false
	var to_war := entry == "war_memory"
	var origin := "sealed_throne" if to_war else "mother_record"
	var label := "전쟁의 기억으로" if to_war else "강 건너 불빛으로"
	var dialogue: Array = Game.ChapterSix.THRONE if to_war else Game.ChapterSeven.MOTHER
	var intro: Array = Game.ChapterSix.TRIAL_INTRO if to_war else Game.ChapterSeven.CROSSING_INTRO
	game.archive_records.assign(Game.ChapterSix.RECORD_IDS)
	game.go(origin)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	await process_frame
	await process_frame
	if game.story_lines != dialogue:
		return false
	for _line in dialogue:
		game.story_next.pressed.emit()
	var depart := root.gui_get_focus_owner() as Button
	if depart == null or depart.text != label:
		return false
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	_report("cinematic_battle_dispatch", started)
	if "--verify-cinematic-battle-cancel" in OS.get_cmdline_user_args():
		if (game.stage != origin or not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL
				or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("Cold cinematic battle did not show preparation before saving")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.7).timeout
		depart = root.gui_get_focus_owner() as Button
		if (game.stage != origin or not is_instance_valid(game.modal) or depart == null or depart.text != label
				or not game.modal.is_ancestor_of(depart) or FileAccess.get_file_as_bytes(game.save_path) != saved):
			return false
		started = Time.get_ticks_usec()
		depart.pressed.emit()
	await _await_battle_entry(game, origin)
	_report("cinematic_battle_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	return (game.stage == entry and is_instance_valid(game.arena) and game.story_lines == intro
		and checkpoint.stage == entry and checkpoint.archive_records == Game.ChapterSix.RECORD_IDS)

func _await_battle_entry(game: Game, origin: String) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while game.stage == origin and is_instance_valid(game.modal) and game.modal.name == Game.BATTLE_PREPARATION_MODAL and Time.get_ticks_msec() < deadline:
		await process_frame

func _measure_defeat_retry_save(game: RetrySaveProbe) -> bool:
	var args := OS.get_cmdline_user_args()
	var coastal := "--retry-last-ferry" in args
	var area := "last_ferry" if coastal else "void_gate"
	if coastal:
		for reward: String in Equipment.REWARD_ORDER:
			game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
		game.equipment_state = Equipment.equip(Equipment.enhance(game.equipment_state, "dyke_sword"), "leon", "dyke_sword")
		game.coastal_post_visits.assign(["coastal_toren"])
	else:
		game.final_party = "shadow"
	game.go(area, false)
	var checkpoint := FileAccess.get_file_as_bytes(game.save_path)
	var blocked := "--verify-unmodified-retry" in args
	if blocked and DirAccess.make_dir_absolute(game.save_path + ".tmp") != OK:
		return false
	if "--verify-retry-repair" in args:
		if Checkpoint.save(game.save_path, "void_gate", [], [], false, false, -1, [], "royal") != OK:
			return false
	var before := game.arena
	if coastal:
		before.select(1)
	var focus := before.heroes[before.focus].info.id as String
	var hero := before.heroes[before.focus]
	if coastal:
		hero.hp = 0
	before._finish(false)
	await create_timer(0.85).timeout
	var retry := root.gui_get_focus_owner() as Button
	if retry == null or retry.text != "다시 도전":
		if blocked:
			DirAccess.remove_absolute(game.save_path + ".tmp")
		return false
	game.checkpoint_us = 0
	var started := Time.get_ticks_usec()
	retry.pressed.emit()
	_report("defeat_retry", started)
	print("METRIC defeat_retry_checkpoint_us ", game.checkpoint_us)
	if blocked:
		DirAccess.remove_absolute(game.save_path + ".tmp")
	var restored := game.arena.heroes[game.arena.focus]
	var correct_party: bool
	if coastal:
		correct_party = restored != hero and restored.info.id == focus and restored.hp == restored.max_hp \
			and game.arena.seals == [true, true] and game.arena.foes.size() == 1
		if "--verify-retry-pose-reuse" in args and (not is_same(restored.front_art, hero.front_art)
				or not is_same(restored.rear_art, hero.rear_art)):
			push_error("The restarted unit should reuse the pose textures without inheriting combat state")
			return false
	else:
		correct_party = game.arena.heroes[1].info.id == "sera"
	return (not game.save_error and game.stage == area and game.arena != before and correct_party
		and Checkpoint.read(game.save_path) == area and FileAccess.get_file_as_bytes(game.save_path) == checkpoint)

func _measure_dialogue_portrait_turns(game: Game) -> bool:
	game.go("chapter_seven_end")
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var sera := Game._portrait_path("sera")
	var cain := Game._portrait_path("cain")
	if game.story_photo.texture.resource_path != sera:
		return false
	game.story_next.pressed.emit()
	if game.story_photo.texture.resource_path != cain:
		return false
	var verify := "--verify-dialogue-portrait-lifetime" in OS.get_cmdline_user_args()
	if verify and not ResourceLoader.has_cached(sera):
		push_error("The dialogue released the previous portrait before it could be revisited")
		return false
	var samples: Array[int] = []
	for _turn in 20:
		var started := Time.get_ticks_usec()
		game.story_previous.pressed.emit()
		samples.append(Time.get_ticks_usec() - started)
		if game.story_index != 0 or game.story_photo.texture.resource_path != sera:
			return false
		started = Time.get_ticks_usec()
		game.story_next.pressed.emit()
		samples.append(Time.get_ticks_usec() - started)
		if game.story_index != 1 or game.story_photo.texture.resource_path != cain:
			return false
	samples.sort()
	print("METRIC dialogue_portrait_turn_p50_us ", samples[ceili(samples.size() * 0.5) - 1])
	print("METRIC dialogue_portrait_turn_p95_us ", samples[ceili(samples.size() * 0.95) - 1])
	if FileAccess.get_file_as_bytes(game.save_path) != saved:
		return false
	if verify:
		game.story_next.pressed.emit()
		if ResourceLoader.has_cached(sera):
			push_error("The dialogue kept more than the current and previous portraits")
			return false
		game.go("title", false)
		await process_frame
		await process_frame
		return not ResourceLoader.has_cached(cain)
	await create_timer(0.7).timeout
	return true

func _measure_exploration_idle_draw(game: Game) -> bool:
	game.go("joint_archive", false)
	var village := game.village
	var draw_count := [0]
	village.draw.connect(func() -> void: draw_count[0] += 1)
	await process_frame
	await process_frame
	draw_count[0] = 0
	for _frame in 120:
		await process_frame
	print("METRIC archive_idle_draw_calls ", draw_count[0])
	if "--verify-exploration-redraw" not in OS.get_cmdline_user_args():
		return true
	if draw_count[0] != 0:
		push_error("The static archive redrew while idle")
		return false
	var from := village.hero.at
	village.order(from + Vector2(80, 0))
	await create_timer(0.5).timeout
	if draw_count[0] == 0 or village.hero.at == from or village.hero.walked or village.move_destination() != Vector2.INF:
		return false
	draw_count[0] = 0
	game._archive_read(0)
	game.story_next.pressed.emit()
	await process_frame
	await process_frame
	if draw_count[0] == 0 or not village.visited[0] or village.objective_resident != 1:
		return false
	draw_count[0] = 0
	# Reading the highlighted record is not the only way a visit mark can change.
	village.visited[0] = false
	await process_frame
	await process_frame
	if draw_count[0] == 0:
		return false
	game.go("star_observatory", false)
	var animated_draws := [0]
	game.village.draw.connect(func() -> void: animated_draws[0] += 1)
	for _frame in 6:
		await process_frame
	return animated_draws[0] >= 4

func _measure_trail_idle_draw(game: Game) -> bool:
	game.go("trail", false)
	var trail := game.trail
	var draw_count := [0]
	trail.draw.connect(func() -> void: draw_count[0] += 1)
	await create_timer(0.7).timeout
	draw_count[0] = 0
	for _frame in 120:
		await process_frame
	print("METRIC trail_idle_draw_calls ", draw_count[0])
	if "--verify-trail-redraw" not in OS.get_cmdline_user_args():
		return true
	if draw_count[0] != 0:
		push_error("The trail redrew while all four companions were idle")
		return false
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	trail.order(Game.Trail.CLUES[0].point)
	await create_timer(0.9).timeout
	if trail.waiting != 0 or trail.move_destination() != Vector2.INF or FileAccess.get_file_as_bytes(game.save_path) != saved:
		return false
	draw_count[0] = 0
	for _frame in 6:
		await process_frame
	if draw_count[0] < 4:
		return false
	trail.select(1)
	await create_timer(0.8).timeout
	if (trail.waiting != -1 or trail.prepared != ["tracks"] or Checkpoint.progress(game.save_path).prepared != ["tracks"]
			or trail.party.any(func(hero: Unit) -> bool: return hero.walked)):
		return false
	draw_count[0] = 0
	for _frame in 12:
		await process_frame
	return draw_count[0] == 0 and trail.focus == 1

func _measure_ambience_draw(game: Game) -> bool:
	game.go("forest", false)
	var arena := game.arena
	arena.set_process(false)
	var dust := AmbienceDrawProbe.new()
	arena.add_sibling(dust)
	dust.set_process(false)
	var arena_draws := [0]
	arena.draw.connect(func() -> void: arena_draws[0] += 1)
	await create_timer(0.7).timeout
	arena.preview(1)
	await process_frame
	arena_draws[0] = 0
	dust.draw_calls = 0
	dust.draw_us = 0
	for frame in 120:
		arena.aim_cursor = Vector2(450 + frame, 420)
		dust._process(1.0 / 60.0)
		await process_frame
	print("METRIC ambience_draw_calls ", dust.draw_calls)
	print("METRIC ambience_draw_total_us ", dust.draw_us)
	print("METRIC ambience_aim_draw_calls ", arena_draws[0])
	if "--verify-ambience-budget" not in OS.get_cmdline_user_args():
		return true
	return (dust.draw_calls in [59, 60] and arena_draws[0] >= 119 and is_equal_approx(dust.clock, 2.0))

func _measure_lookout_stable_readout(game: Game) -> bool:
	game.go("sluice_lookout", false)
	game.set_process(false)
	var arena := game.arena
	arena.set_process(false)
	arena.foes[0].at = Vector2(745, 403)
	arena.foes[1].at = Vector2(930, 403)
	var active := arena.heroes[arena.focus]
	active.at = Vector2(330, 405)
	var banner := game.lookout_stat
	var draws := [0]
	banner.draw.connect(func() -> void: draws[0] += 1)
	game._refresh_battle()
	await process_frame
	await process_frame
	if banner.text != "정면 방호 · 안쪽 수압사수":
		return false
	draws[0] = 0
	var samples: Array[int] = []
	for _frame in 120:
		var started := Time.get_ticks_usec()
		game._refresh_battle()
		samples.append(Time.get_ticks_usec() - started)
		await process_frame
	samples.sort()
	print("METRIC lookout_stable_draw_calls ", draws[0])
	print("METRIC lookout_refresh_p50_us ", samples[59])
	print("METRIC lookout_refresh_p95_us ", samples[113])
	if "--verify-lookout-readout" not in OS.get_cmdline_user_args():
		return true
	if draws[0] != 0:
		push_error("An unchanged lookout banner still redrew")
		return false
	active.at = Vector2(980, 405)
	game._refresh_battle()
	if banner.text != "%s · 후방 공격 가능" % active.info.name:
		return false
	arena.foes[0].frozen = 1.0
	game._refresh_battle()
	if banner.text != "안쪽 수압사수 · 방호 해제":
		return false
	arena.foes[1].hp = 0
	game._refresh_battle()
	return not banner.visible

func _measure_retarget_scene_art(game: Game) -> bool:
	var abandoned := game._scene_art_paths("final_rematch").slice(0, 7)
	var retained := game._scene_art_paths("village")
	var shared := Game.Village.resident_art_path("leon")
	if shared not in retained or shared in abandoned:
		return false
	var pending: Array[String] = abandoned.duplicate()
	pending.append(shared)
	game._retarget_scene_art("final_rematch", pending)
	for path in pending:
		game._request_scene_art(path)
	var headless := DisplayServer.get_name() == "headless"
	var expected_requests := 0 if headless else pending.size()
	if game.scene_art_requests.size() != expected_requests:
		push_error("Scene-art preparation used the wrong loader for this renderer")
		return false
	game.next_scene_to_prepare = "village"
	game._retarget_scene_art("village", retained)
	if headless:
		var pending_before := game.scene_art_queue.size()
		game._prepare_next_scene()
		if pending_before - game.scene_art_queue.size() != mini(pending_before, Game.SCENE_ART_REQUEST_LIMIT):
			push_error("Headless scene-art preparation should use the same per-frame request budget")
			return false
	var deadline := Time.get_ticks_msec() + 5000
	while (not game.scene_art_requests.is_empty() or not game.scene_art_queue.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not game.scene_art_requests.is_empty() or not game.scene_art_queue.is_empty():
		return false
	await process_frame
	await process_frame
	await process_frame
	var stale := 0
	var shared_retained := false
	for resource: Resource in game.prepared_scene_art:
		stale += int(resource.resource_path in abandoned)
		shared_retained = shared_retained or resource.resource_path == shared
	print("METRIC obsolete_scene_resources ", stale)
	if "--verify-scene-art-retention" in OS.get_cmdline_user_args():
		if stale != 0:
			push_error("Abandoned requests are still pinned after they finish")
			return false
		return shared_retained and not ResourceLoader.has_cached(Game._backdrop_path("void_gate"))
	return true

func _verify_walking_art(hero: Unit) -> bool:
	for poses: Array[Texture2D] in [hero.front_art, hero.rear_art]:
		if poses[Unit.Pose.IMPACT] != null or poses[Unit.Pose.HIT] != null:
			push_error("Exploration loaded unused combat animation poses")
			return false
		for pose in [Unit.Pose.IDLE] + Unit.WALK_CYCLE:
			if poses[pose] == null:
				push_error("Exploration is missing a walking pose")
				return false
	return true

func _measure_battle_audio(game: Game) -> bool:
	if not game.music.playing or game.music.stream.resource_path != Game._audio_path("title"):
		return false
	var verify := "--verify-lazy-audio" in OS.get_cmdline_user_args()
	if verify and game.tracks.bell_charge != null:
		push_error("The title loaded a combat effect before the first battle")
		return false
	await process_frame
	var started := Time.get_ticks_usec()
	game.go("bell_tower", false, 0, false)
	_report("battle_audio_first_enter", started)
	var tower_stream := game.music.stream
	if not game.music.playing or tower_stream.resource_path != Game._audio_path("tower"):
		return false
	started = Time.get_ticks_usec()
	game._play_sound("bell_charge")
	_report("battle_audio_first_effect", started)
	if not game.cue_sfx.playing or game.cue_sfx.stream.resource_path != Game._audio_path("bell_charge"):
		return false
	game.go("title", false)
	await process_frame
	started = Time.get_ticks_usec()
	game.go("bell_tower", false, 0, false)
	_report("battle_audio_repeat_enter", started)
	if not game.music.playing or game.music.stream != tower_stream:
		return false
	var chapel_path := Game._audio_path("chapel")
	game._request_scene_art(chapel_path)
	started = Time.get_ticks_usec()
	game._music_for("memory_nave")
	_report("battle_audio_prepared_music", started)
	if verify and chapel_path in game.scene_art_requests:
		push_error("Starting the music did not consume the existing load request")
		return false
	return game.music.playing and game.music.stream.resource_path == chapel_path

func _measure_targeting(game: Game) -> void:
	for area in ["forest", "escort_bridge", "void_gate"]:
		game.go(area, false, 0, false)
		game.arena.set_process(false)
		await process_frame
		for frame in 75:
			game.arena.step(1.0 / 60.0)
		game._refresh_battle()
		var target: Rect2 = game.arena.health_plates()[1].rect
		var foreground := Vector2(game.arena.health_plate_area.get_center().x, game.arena.health_plate_area.end.y + 8)
		for point: Vector2 in [target.get_center(), foreground]:
			var samples: Array[int] = []
			for index in HUD_SAMPLES:
				var start := Time.get_ticks_usec()
				game.arena._hit_enemy(point)
				samples.append(Time.get_ticks_usec() - start)
			samples.sort()
			var path := "target" if point == target.get_center() else "foreground"
			print("METRIC %s_%s_p50_us %d p95_us %d" % [area, path, samples[750], samples[1425]])

func _measure_battle_aim_draw(game: Game) -> bool:
	var arena := BattleDrawProbe.new()
	arena.configure(game.original_party, game.enemies, "forest")
	root.add_child(arena)
	arena.set_process(false)
	arena.foes[0].at = arena.heroes[0].at + Vector2(118, 0)
	await process_frame
	var one_layout_per_draw := true
	for scenario in ["idle", "aim"]:
		if scenario == "aim":
			arena.preview(1)
		arena.draw_samples.clear()
		arena.plate_layouts = 0
		for frame in 90:
			if scenario == "aim":
				arena.aim_cursor = arena.foes[0].at + Vector2(frame % 9, 0)
			arena.queue_redraw()
			await RenderingServer.frame_post_draw
		var samples := arena.draw_samples
		samples.sort()
		print("METRIC battle_draw_%s_p50_us %d p95_us %d" % [scenario, samples[45], samples[85]])
		print("METRIC battle_draw_%s_plate_layouts %d draws %d" % [scenario, arena.plate_layouts, samples.size()])
		one_layout_per_draw = one_layout_per_draw and arena.plate_layouts == samples.size()
	arena.queue_free()
	return one_layout_per_draw or "--verify-aim-layout" not in OS.get_cmdline_user_args()

func _measure_active_battle_hud(game: Game) -> bool:
	for area in ["forest", "last_ferry", "tide_corridor", "void_gate"]:
		game.go(area, false, 0, false)
		game.arena.set_process(false)
		await process_frame
		var hero := game.arena.heroes[0]
		var scenarios := ["stable", "changing"]
		if game.arena.is_tide or game.arena.is_ferry:
			scenarios.append("lamp_warning")
		for scenario in scenarios:
			if scenario == "lamp_warning":
				var near := game.arena._seal_approach(0)
				var enemy := game.arena.foes[0]
				enemy.warning_at = hero.at.lerp(near, 0.5)
				enemy.warning_radius = 17.0
				enemy.warning = hero.at.distance_to(near) * 0.5 / float(hero.info.speed)
			var samples: Array[int] = []
			for index in HUD_SAMPLES:
				if scenario == "changing":
					hero.hp = hero.max_hp - index % 3
					hero.shield = index % 3
				var started := Time.get_ticks_usec()
				game._refresh_battle()
				samples.append(Time.get_ticks_usec() - started)
			samples.sort()
			print("METRIC %s_%s_hud_p50_us %d p95_us %d" % [area, scenario, samples[750], samples[1425]])
		if not _verify_battle_health(game):
			return false
	return true

func _verify_battle_health(game: Game) -> bool:
	var hero := game.arena.heroes[0]
	var label := game.party_labels[0]
	var gauge := game.party_gauges[0]
	var card := game.party_buttons[0]
	hero.hp = 7
	hero.max_hp = 40
	hero.shield = 5
	game._refresh_battle()
	if label.text != "7 +5" or not is_equal_approx(gauge.size.x, (card.size.x - 74.0) * 7.0 / 40.0):
		push_error("Health and shield did not refresh in the current frame")
		return false
	hero.max_hp = 20
	game._refresh_battle()
	if not is_equal_approx(gauge.size.x, (card.size.x - 74.0) * 7.0 / 20.0):
		push_error("Health gauge ignored a max health change")
		return false
	card.size.x += 10.0
	game._refresh_battle()
	if not is_equal_approx(gauge.size.x, (card.size.x - 74.0) * 7.0 / 20.0):
		push_error("Health gauge ignored a card width change")
		return false
	hero.hp = 0
	game._refresh_battle()
	if label.text != "이탈" or not card.disabled:
		push_error("Defeated companion's card did not update")
		return false
	hero.hp = 14
	hero.shield = 0
	game._refresh_battle()
	if label.text != "14" or card.disabled:
		push_error("Revived companion's card did not update")
		return false
	return true

func _measure_battle_hud_idle(game: BattleHUDProbe) -> bool:
	assert(Checkpoint.save(game.save_path, "epilogue") == OK)
	game._start_replay("void_gate", true, "shadow")
	await create_timer(0.55).timeout
	game._pause()
	var paused := _sample_battle_hud(game, "pause")
	game.cue_timeout = 1.0 / 120.0
	game._process(1.0 / 60.0)
	var cue_refreshes := game.refreshes - paused
	game._resume()
	var resumed := _sample_battle_hud(game, "resumed")
	game._open_battle_help(game.battle_help_button)
	var help := _sample_battle_hud(game, "help")
	game._close_direct_battle_help(game.battle_help_button)
	var before_finish := game.refreshes
	game.arena._finish(true)
	var final_refreshes := game.refreshes - before_finish
	var locked_before_results := game.skill_buttons[0].disabled and game.battle_help_button.disabled
	var finishing := _sample_battle_hud(game, "finishing")
	await create_timer(0.85).timeout
	var result := _sample_battle_hud(game, "result")
	if ("--verify-idle-battle-hud" in OS.get_cmdline_user_args()
			and (paused != 0 or help != 0 or result != 0 or finishing != 0 or resumed != 120
			or cue_refreshes != 1 or final_refreshes != 1 or not locked_before_results)):
		push_error("Battle HUD did not follow the refresh budget or did not lock immediately at battle end")
		return false
	return (game.modal.name == &"BattleReplayResult" and game.skill_buttons[0].disabled
		and Checkpoint.read(game.save_path) == "epilogue")

func _sample_battle_hud(game: BattleHUDProbe, screen: String) -> int:
	game.cue_timeout = 0.0
	game.refreshes = 0
	game.refresh_us = 0
	for frame in 120:
		game._process(1.0 / 60.0)
	print("METRIC battle_hud_%s_refreshes %d cpu_us %d" % [screen, game.refreshes, game.refresh_us])
	return game.refreshes

func _measure_waves(game: Game) -> void:
	var area := "boss" if "--boss-only" in OS.get_cmdline_user_args() else "forest"
	game.go(area, false, 0, false)
	var arena := game.arena
	arena.set_process(false)
	await create_timer(0.55).timeout
	if area == "forest":
		for foe in arena.foes:
			foe.hp = 0
		arena.step(1.0 / 60.0)
		arena.incoming = 0.001
	else:
		arena.foes[0].hp = floori(arena.foes[0].max_hp * 0.6)
	var start := Time.get_ticks_usec()
	arena.step(1.0 / 60.0)
	_report("%s_reinforcements" % area, start)
	assert(arena.foes.size() == (4 if area == "forest" else 3))

func _report(metric: String, start: int) -> void:
	print("METRIC %s_us %d" % [metric, Time.get_ticks_usec() - start])

func _measure_willow_practice(game: Game, measure_return: bool) -> void:
	Engine.max_fps = 60
	var checkpoint := ConfigFile.new()
	var progress_path := game._sequel_save_path()
	checkpoint.set_value("sequel", "checkpoint", Game.SequelProgress.WILLOW_ARCHIVE_LETTERS_RETURNED)
	if checkpoint.save(progress_path) != OK:
		game.free()
		quit(1)
		return
	root.add_child(game)
	var passed: bool
	if measure_return:
		passed = await _measure_willow_practice_return(game)
	else:
		passed = await _measure_willow_practice_entry(game)
	DirAccess.remove_absolute(progress_path)
	await _finish(game, 0 if passed else 1)

func _measure_willow_practice_entry(game: Game) -> bool:
	game._open_willow_practice(false, "", Game.WillowPracticeTab.LATER)
	await create_timer(0.8).timeout
	var battle := Game.SequelPrologue.WILLOW_NAMELESS_ARCHIVE
	var cached := game._scene_art_paths(battle).filter(func(path: String) -> bool: return ResourceLoader.has_cached(path))
	print("METRIC willow_practice_cached_paths ", cached.size())
	var passed := true
	for attempt in ["first", "retry"]:
		var start := Time.get_ticks_usec()
		game._start_willow_practice(battle)
		var deadline := start + 5000000
		while (game.stage != battle or is_instance_valid(game.modal)) and Time.get_ticks_usec() < deadline:
			await process_frame
		if not is_instance_valid(game.arena) or game.stage != battle or is_instance_valid(game.modal):
			push_error("The nameless archive practice battle did not become ready")
			passed = false
			break
		_report("willow_practice_" + attempt, start)
		game.arena.set_process(false)
	return passed

func _measure_willow_practice_return(game: Game) -> bool:
	var origin := Game.SequelPrologue.BRIDGE_RECALL
	if "--title-origin" in OS.get_cmdline_user_args():
		origin = "title"
	game.go(origin, false)
	await create_timer(0.45).timeout
	game._open_willow_practice(true, "", Game.WillowPracticeTab.LATER)
	await create_timer(0.65).timeout
	var battle := Game.SequelPrologue.WILLOW_NAMELESS_ARCHIVE
	game._start_willow_practice(battle)
	var deadline := Time.get_ticks_msec() + 5000
	while (game.stage != battle or is_instance_valid(game.modal)) and Time.get_ticks_msec() < deadline:
		await process_frame
	if game.stage != battle or not is_instance_valid(game.arena) or is_instance_valid(game.modal):
		push_error("The nameless archive practice battle did not become ready")
		return false
	game.arena.set_process(false)
	game.arena.clock = Arena.ARCHIVE_BELL_LIMIT
	game.arena.step(1.0 / 60.0)
	await create_timer(1.65).timeout
	var button := game.modal.get_node_or_null("SecondaryAction") as Button if is_instance_valid(game.modal) else null
	if button == null or button.text != "전투 선택":
		push_error("The practice result did not offer battle selection")
		return false
	var start := Time.get_ticks_usec()
	button.pressed.emit()
	_report("willow_practice_return_" + origin, start)
	return game.stage == origin and is_instance_valid(game.modal) and game.modal.name == "WillowPracticeMenu"

func _measure_coastal_menus(game: Game) -> bool:
	for reward: String in Equipment.REWARD_ORDER:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	game.go("coastal_harbor", false)
	await create_timer(0.55).timeout
	var verify_workshop := "--verify-workshop-icon-preparation" in OS.get_cmdline_user_args()
	var workshop := game.hud.get_node("CoastalWorkshop") as Button
	var saved_before := FileAccess.get_file_as_bytes(game.save_path)
	if verify_workshop:
		for id: String in game.equipment_state.owned:
			if id != "dyke_sword" and not ResourceLoader.has_cached(Game.EquipmentScreen.item_icon_path(id)):
				push_error("The harbor should prepare the owned equipment icon before opening the workshop: " + id)
				return false
		workshop.grab_focus()
	var started := Time.get_ticks_usec()
	workshop.pressed.emit()
	_report("workshop_open", started)
	var panel := game.modal.get_node("EquipmentScreen")
	if verify_workshop:
		for id: String in game.equipment_state.owned:
			if (panel.get_node(id) as Button).icon == null:
				push_error("The workshop should display an icon for owned equipment: " + id)
				return false
		if FileAccess.get_file_as_bytes(game.save_path) != saved_before:
			push_error("Opening the workshop should preserve the checkpoint")
			return false
	started = Time.get_ticks_usec()
	(panel.get_node("dyke_sword") as Button).pressed.emit()
	_report("workshop_compare", started)
	started = Time.get_ticks_usec()
	(panel.get_node("EnhanceAndEquip") as Button).pressed.emit()
	_report("workshop_enhance_save", started)
	var gear: Dictionary = Checkpoint.progress(game.save_path).equipment
	if gear.levels.get("dyke_sword") != 1 or gear.equipped.leon.weapon != "dyke_sword":
		push_error("Enhancing at the workshop should save and equip the upgraded sword")
		return false
	(panel.get_node("Return") as Button).pressed.emit()
	if verify_workshop and root.gui_get_focus_owner() != workshop:
		push_error("Closing the workshop should restore its harbor button focus")
		return false
	await process_frame
	var verify := "--verify-coastal-menu-preparation" in OS.get_cmdline_user_args()
	var banners_ready := true
	for area: String in Game.COASTAL_BATTLE_REWARDS:
		banners_ready = banners_ready and ResourceLoader.has_cached(Game._coastal_record_banner_path(area))
	started = Time.get_ticks_usec()
	var records := game.hud.get_node("CoastalRecords") as Button
	records.pressed.emit()
	_report("coastal_records_open", started)
	if not game.modal.has_node("RecordArt_last_ferry"):
		return false
	if verify:
		if not banners_ready:
			push_error("Record banners should already be cached in the harbor while post stories remain")
			return false
		var saved := FileAccess.get_file_as_bytes(game.save_path)
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		if game.modal != null or root.gui_get_focus_owner() != records or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("Closing the records should restore their button and preserve the checkpoint")
			return false
		await create_timer(0.65).timeout
		(game.hud.get_node("PostDeparture") as Button).pressed.emit()
		var progress := Checkpoint.progress(game.save_path)
		return game.stage == "far_shore_post" and progress.stage == "far_shore_post" and progress.equipment.levels.dyke_sword == 1
	return true

func _measure_coastal_retry(game: Game) -> bool:
	for reward: String in Equipment.REWARD_ORDER:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	var gear := Equipment.equip(Equipment.enhance(game.equipment_state, "dyke_sword"), "leon", "dyke_sword")
	game.equipment_state = gear
	game.coastal_post_visits.assign(["coastal_toren"])
	game.go("coastal_harbor", false)
	await create_timer(0.7).timeout
	if "--verify-coastal-retry-party" in OS.get_cmdline_user_args():
		for id: String in ["leon", "rian", "eda", "doran"]:
			for path in Unit.sprite_paths(id, true):
				if ResourceLoader.exists(path) and not ResourceLoader.has_cached(path):
					push_error("The harbor should prepare a combat pose shared by the coastal battles: " + path)
					return false
	(game.hud.get_node("CoastalRecords") as Button).pressed.emit()
	var started := Time.get_ticks_usec()
	(game.modal.get_node("Retry_last_ferry") as Button).pressed.emit()
	_report("coastal_retry_ferry_dispatch", started)
	await _await_battle_entry(game, "coastal_harbor")
	_report("coastal_retry_ferry", started)
	var progress := Checkpoint.progress(game.save_path)
	if game.stage != "last_ferry" or progress.stage != "last_ferry" or progress.equipment != gear \
			or progress.coastal_post_visits != ["coastal_toren"]:
		return false
	started = Time.get_ticks_usec()
	var result := game._write_checkpoint("last_ferry", game.equipment_state)
	_report("coastal_checkpoint_write", started)
	assert(result == OK)
	game.arena.set_process(false)
	game.arena.resolved = true
	assert(game._save_coastal_victory("last_ferry_clear", false, "") == OK)
	game._coastal_rematch_result(215)
	await process_frame
	var retry := root.gui_get_focus_owner() as Button
	assert(retry != null and retry.text == "같은 전투 다시")
	started = Time.get_ticks_usec()
	retry.pressed.emit()
	await _await_battle_entry(game, "last_ferry")
	_report("coastal_retry_from_result", started)
	return game.stage == "last_ferry" and not game.arena.resolved

func _measure_coastal_record_retry(game: Game, area: String) -> bool:
	var args := OS.get_cmdline_user_args()
	for reward: String in Equipment.REWARD_ORDER:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	var gear := Equipment.equip(Equipment.enhance(game.equipment_state, "dyke_sword"), "leon", "dyke_sword")
	game.equipment_state = gear
	game.coastal_post_visits.assign(["coastal_toren"])
	game.go("coastal_harbor", false)
	await create_timer(0.7).timeout
	(game.hud.get_node("CoastalRecords") as Button).pressed.emit()
	if "--read-coastal-records" in args:
		await create_timer(0.65).timeout
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var retry := game.modal.get_node("Retry_" + area) as Button
	var started := Time.get_ticks_usec()
	retry.button_down.emit()
	_report("coastal_record_button_down", started)
	if "--hold-coastal-record-retry" in args:
		await create_timer(0.08).timeout
	if game.stage != "coastal_harbor" or FileAccess.get_file_as_bytes(game.save_path) != saved:
		push_error("A held record button must not change the saved stage before release")
		return false
	if "--verify-held-record-preparation" in args and Game._art_needs_preparation(game._scene_art_paths(area)):
		push_error("Holding the selected record button should prepare its battle assets")
		return false
	started = Time.get_ticks_usec()
	retry.pressed.emit()
	_report("coastal_record_dispatch", started)
	await _await_battle_entry(game, "coastal_harbor")
	_report("coastal_record_enter", started)
	var progress := Checkpoint.progress(game.save_path)
	return (game.stage == area and progress.stage == area and progress.equipment == gear
		and progress.coastal_post_visits == ["coastal_toren"])

func _measure_coastal_result_return(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var won := "--result-defeat" not in args
	var workshop := "--result-workshop" in args
	for reward: String in Equipment.REWARD_ORDER:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	var gear := Equipment.equip(Equipment.enhance(game.equipment_state, "dyke_sword"), "leon", "dyke_sword")
	game.equipment_state = gear
	game.coastal_post_visits.assign(["coastal_toren"])
	game.go("last_ferry", false)
	game.arena.clock = 21.5
	game.arena._finish(won)
	await create_timer(0.85).timeout
	var result := game.modal
	var opener := result.get_node("TertiaryAction" if workshop else "SecondaryAction") as Button
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var verify := "--verify-result-return" in args
	if verify and not ResourceLoader.has_cached(Game._backdrop_path("coastal_harbor")):
		push_error("The coastal result should prepare the harbor backdrop before its return button can be pressed")
		return false
	var obstacle := game.save_path + ".tmp"
	var fail_save := "--verify-result-return-save-failure" in args
	if fail_save and DirAccess.make_dir_absolute(obstacle) != OK:
		return false
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report("coastal_result_return", started)
	if fail_save:
		DirAccess.remove_absolute(obstacle)
		var back := root.gui_get_focus_owner() as Button
		if game.stage != "last_ferry" or back == null or back.text != "돌아가기" \
				or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("A failed defeat return should keep the battle checkpoint")
			return false
		back.pressed.emit()
		if game.modal != result or root.gui_get_focus_owner() != opener:
			push_error("Canceling a failed return should restore the same result and button")
			return false
		opener.pressed.emit()
	var progress := Checkpoint.progress(game.save_path)
	return (game.stage == "coastal_harbor" and progress.stage == "coastal_harbor" and progress.equipment == gear
		and progress.coastal_post_visits == ["coastal_toren"]
		and (not won or (FileAccess.get_file_as_bytes(game.save_path) == saved and game.coastal_rematch_records.last_ferry.time == 215))
		and (not workshop or game.modal.has_node("EquipmentScreen/sluice_seal")))

func _measure_workshop_retry(game: Game) -> bool:
	for reward: String in Equipment.REWARD_ORDER:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	game.last_coastal_battle = "windbreak_dyke"
	game.go("coastal_harbor", false)
	await create_timer(0.7).timeout
	(game.hud.get_node("CoastalRecords") as Button).pressed.emit()
	(game.modal.get_node("RecordsWorkshop") as Button).pressed.emit()
	var workshop := game.modal.get_node("EquipmentScreen")
	(workshop.get_node("dyke_sword") as Button).pressed.emit()
	(workshop.get_node("EnhanceAndEquip") as Button).pressed.emit()
	await create_timer(0.45).timeout
	(workshop.get_node("Return") as Button).pressed.emit()
	var verify := "--verify-workshop-retry-preparation" in OS.get_cmdline_user_args()
	if verify and not ResourceLoader.has_cached("res://assets/sprites/ferry_keeper.png"):
		push_error("The workbench did not prepare the rematch enemy art")
		return false
	var retry := game.modal.get_node("Retry_last_ferry") as Button
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	retry.button_down.emit()
	await create_timer(0.08).timeout
	if game.stage != "coastal_harbor" or FileAccess.get_file_as_bytes(game.save_path) != saved:
		push_error("Pressing the rematch button before release changed the checkpoint")
		return false
	if verify and not ResourceLoader.has_cached(game._backdrop_path("last_ferry")):
		push_error("The held rematch button did not prepare the battle backdrop")
		return false
	if "--verify-workshop-retry-save-failure" in OS.get_cmdline_user_args():
		var obstruction := game.save_path + ".tmp"
		assert(DirAccess.make_dir_absolute(obstruction) == OK)
		retry.pressed.emit()
		await _await_battle_entry(game, "coastal_harbor")
		DirAccess.remove_absolute(obstruction)
		if game.stage != "coastal_harbor" or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("A failed rematch departure changed the checkpoint")
			return false
		retry = game.modal.get_node("SecondaryAction") as Button
	var started := Time.get_ticks_usec()
	retry.pressed.emit()
	await _await_battle_entry(game, "coastal_harbor")
	_report("workshop_retry_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	return (game.stage == "last_ferry" and checkpoint.stage == "last_ferry" and checkpoint.equipment.stones == 7
		and checkpoint.equipment.levels.dyke_sword == 1 and checkpoint.equipment.equipped.leon.weapon == "dyke_sword")

func _measure_direct_workshop_departure(game: Game) -> bool:
	for reward: String in Equipment.REWARD_ORDER:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	game.last_coastal_battle = "windbreak_dyke"
	game.go("coastal_harbor", false)
	game._open_equipment("", Callable(), "last_ferry")
	var previous := game.modal
	var workbench := previous.get_node("EquipmentScreen")
	(workbench.get_node("dyke_sword") as Button).pressed.emit()
	(workbench.get_node("EnhanceAndEquip") as Button).pressed.emit()
	var opener := workbench.get_node("CoastalDeparture") as Button
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var args := OS.get_cmdline_user_args()
	var obstruction := game.save_path + ".tmp"
	var fail_save := "--verify-direct-workshop-save-failure" in args
	if fail_save:
		assert(DirAccess.make_dir_absolute(obstruction) == OK)
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report("direct_workshop_departure_dispatch", started)
	if "--verify-direct-workshop-cancel" in args:
		if (game.stage != "coastal_harbor" or not is_instance_valid(game.modal)
				or game.modal.name != Game.BATTLE_PREPARATION_MODAL or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("The workshop should prepare the rematch before committing its checkpoint")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.35).timeout
		if (game.modal != previous or root.gui_get_focus_owner() != opener
				or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("Canceling preparation should preserve the same workshop, focus and saved gear")
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	await _await_battle_entry(game, "coastal_harbor")
	if fail_save:
		DirAccess.remove_absolute(obstruction)
		var back := root.gui_get_focus_owner() as Button
		if (game.stage != "coastal_harbor" or not is_instance_valid(game.modal)
				or back == null or back.text != "돌아가기" or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("The failed departure should preserve the workshop checkpoint")
			return false
		back.pressed.emit()
		if game.modal != previous or root.gui_get_focus_owner() != opener:
			push_error("Dismissing the save failure did not restore the same workshop and focus")
			return false
		opener.pressed.emit()
		await _await_battle_entry(game, "coastal_harbor")
	_report("direct_workshop_departure_enter", started)
	var progress := Checkpoint.progress(game.save_path)
	return (game.stage == "last_ferry" and progress.stage == "last_ferry" and progress.equipment.stones == 7
		and progress.equipment.levels.dyke_sword == 1 and progress.equipment.equipped.leon.weapon == "dyke_sword")

func _measure_post_travel(game: Game) -> bool:
	var args := OS.get_cmdline_user_args()
	var returning := "--post-return" in args
	var origin := "far_shore_post" if returning else "coastal_harbor"
	var destination := "coastal_harbor" if returning else "far_shore_post"
	var metric := "post_to_harbor" if returning else "harbor_to_post"
	for reward: String in Equipment.REWARD_ORDER:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	var gear := Equipment.equip(Equipment.enhance(game.equipment_state, "dyke_sword"), "leon", "dyke_sword")
	game.equipment_state = gear
	var visits: Array[String] = ["coastal_toren"]
	game.coastal_post_visits.assign(visits)
	game.go(origin, false)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var opener := game.hud.get_node(Game.COASTAL_DEPARTURE_BUTTONS[destination]) as Button
	var page := game.page
	if "--wait-post-travel" in args:
		await create_timer(0.65).timeout
	else:
		await process_frame
		await process_frame
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report(metric + "_dispatch", started)
	if "--verify-post-travel-ready" in args and game.stage != destination:
		push_error("Prepared travel should open without a preparation dialog")
		return false
	if "--verify-post-travel-cancel" in args:
		if (game.stage != origin or not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL
				or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("The destination should be prepared before committing travel")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.4).timeout
		if game.stage != origin or game.page != page or game.modal != null or root.gui_get_focus_owner() != opener \
				or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("Canceling travel did not restore the original location and focus")
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	await _await_battle_entry(game, origin)
	_report(metric + "_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	return (game.stage == destination and checkpoint.stage == destination
		and checkpoint.coastal_post_visits == visits and checkpoint.equipment == gear
		and (returning or game.village.visited == [false, true]))

func _measure_continue_harbor(game: Game) -> bool:
	var equipment := Equipment.grant_reward({}, "coastal_arrival")
	equipment = Equipment.grant_reward(equipment, "dyke_clear")
	equipment = Equipment.equip(Equipment.enhance(equipment, "dyke_sword"), "leon", "dyke_sword")
	assert(Checkpoint.save(game.save_path, "coastal_harbor", [], [], false, false, -1, [],
		"standard", Checkpoint.OPENING_BRAM, equipment) == OK)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game.go("title", false)
	var args := OS.get_cmdline_user_args()
	if "--fast-continue" in args:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
	var opener := root.gui_get_focus_owner() as Button
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report("continue_harbor_dispatch", started)
	if "--verify-harbor-continue-cancel" in args:
		if (game.stage != "title" or not is_instance_valid(game.modal)
				or game.modal.name != Game.BATTLE_PREPARATION_MODAL):
			push_error("Fast Continue should prepare the saved harbor before opening it")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.5).timeout
		if (game.stage != "title" or game.modal != null or root.gui_get_focus_owner() != opener
				or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("Canceling the harbor preparation did not restore the title, focus and saved progress")
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	elif "--fast-continue" not in args and game.stage != "coastal_harbor":
		push_error("The prepared harbor should open directly")
		return false
	while game.stage == "title" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
	_report("continue_harbor_enter", started)
	return (game.stage == "coastal_harbor" and game.hud.has_node("TideDeparture")
		and game.equipment_state == equipment and FileAccess.get_file_as_bytes(game.save_path) == saved)

func _measure_continue_cinematic(game: Game, area: String) -> bool:
	var speakers := {"void_opening": "티오", "new_road": "레온", "epilogue": "니아", "coastal_delivery": "레온"}
	if not speakers.has(area):
		push_error("Unknown cinematic checkpoint: " + area)
		return false
	var equipment: Dictionary = {}
	if area == "coastal_delivery":
		for reward: String in Equipment.REWARD_ORDER:
			equipment = Equipment.grant_reward(equipment, reward)
		equipment = Equipment.equip(Equipment.enhance(equipment, "dyke_sword"), "leon", "dyke_sword")
	assert(Checkpoint.save(game.save_path, area, ["tracks"], [], false, false, -1, [], "shadow",
		Checkpoint.OPENING_BRAM, equipment) == OK)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game.go("title", false)
	var args := OS.get_cmdline_user_args()
	var fast := "--fast-continue" in args
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
	var opener := root.gui_get_focus_owner() as Button
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report("continue_%s_dispatch" % area, started)
	var cancel := "--verify-cinematic-continue-cancel" in args
	if cancel:
		if (game.stage != "title" or not is_instance_valid(game.modal)
				or game.modal.name != Game.BATTLE_PREPARATION_MODAL):
			push_error("Fast Continue should prepare the saved cinematic before opening it")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.5).timeout
		if (game.stage != "title" or game.modal != null or root.gui_get_focus_owner() != opener
				or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("Canceling Continue did not restore the title or preserved save")
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	elif not fast and game.stage != area:
		push_error("Prepared cinematic should open directly")
		return false
	while game.stage == "title" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
	_report("continue_%s_enter" % area, started)
	var restored: bool = (game.stage == area and game.story_index == 0 and game.story_title.text == speakers[area]
		and (game.story_photo.texture != null) == (area != "epilogue")
		and game.final_party == "shadow" and game.trail_prepared == ["tracks"]
		and game.equipment_state == equipment
		and FileAccess.get_file_as_bytes(game.save_path) == saved)
	if restored and area == "coastal_delivery" and "--finish-coastal-reply" in args:
		return await _measure_coastal_reply_return(game, saved)
	return restored

func _measure_coastal_reply_return(game: Game, saved: PackedByteArray) -> bool:
	var gear := game.equipment_state
	var args := OS.get_cmdline_user_args()
	var warm := "--wait-coastal-reply" in args
	if warm:
		await create_timer(0.65).timeout
	for line in range(1, Game.COASTAL_DELIVERY.size()):
		game.story_next.pressed.emit()
	var reply := game.modal
	var opener := game.story_next
	var obstruction := game.save_path + ".tmp"
	var fail_save := "--verify-reply-return-save-failure" in args
	if fail_save and DirAccess.make_dir_absolute(obstruction) != OK:
		return false
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report("reply_return_dispatch", started)
	if warm and not fail_save and game.stage != "coastal_harbor":
		push_error("Prepared harbor should open without a preparation dialog")
		return false
	if "--verify-reply-return-cancel" in args:
		if game.stage != "coastal_delivery" or game.modal.name != Game.BATTLE_PREPARATION_MODAL \
				or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("Finishing a cold reply should prepare the harbor before changing the checkpoint")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.45).timeout
		if game.modal != reply or root.gui_get_focus_owner() != opener \
				or game.story_index != Game.COASTAL_DELIVERY.size() - 1 or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("Canceling harbor preparation should keep the last reply and its checkpoint")
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	await _await_battle_entry(game, "coastal_delivery")
	_report("reply_return_enter", started)
	if fail_save:
		DirAccess.remove_absolute(obstruction)
		var retry := root.gui_get_focus_owner() as Button
		if game.stage != "coastal_delivery" or retry == null or retry.text != "다시 저장" \
				or FileAccess.get_file_as_bytes(game.save_path) != saved or game.equipment_state != gear:
			push_error("A failed harbor save should keep the delivery checkpoint and its equipment")
			return false
		retry.pressed.emit()
	var checkpoint := Checkpoint.progress(game.save_path)
	return (game.stage == "coastal_harbor" and checkpoint.stage == "coastal_harbor" and checkpoint.equipment == gear
		and game.modal != null and game.modal.has_node("EquipmentScreen/sluice_seal"))

func _measure_continue_battle(game: Game, area: String) -> bool:
	var coastal := area == "last_ferry"
	var story := area == "bell_tower"
	var metric := "continue_coastal" if coastal else ("continue_story" if story else "continue_final")
	var gear := {}
	if coastal:
		for reward: String in Equipment.REWARD_ORDER:
			gear = Equipment.grant_reward(gear, reward)
		gear = Equipment.equip(Equipment.enhance(gear, "dyke_sword"), "leon", "dyke_sword")
		game.coastal_supply = "oil"
	assert(Checkpoint.save(game.save_path, area, [], [], false, false, -1, [], "shadow", Checkpoint.OPENING_BRAM, gear) == OK)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game.go("title", false)
	var fast := "--fast-continue" in OS.get_cmdline_user_args()
	var verify := "--verify-continue-preparation" in OS.get_cmdline_user_args()
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
		var sprite := "res://assets/sprites/ferry_keeper.png" if coastal else (
			"res://assets/sprites/bell_keeper.png" if story else "res://assets/sprites/sera.png")
		if verify and not ResourceLoader.has_cached(sprite):
			push_error("The title did not prepare a sprite for the saved battle")
			return false
	if coastal:
		var read_started := Time.get_ticks_usec()
		var checkpoint := Checkpoint.progress(game.save_path)
		_report(metric + "_read", read_started)
		assert(checkpoint.stage == area and checkpoint.equipment.stones == 7)
	var opener := root.gui_get_focus_owner() as Button
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report(metric + "_dispatch", started)
	var cancel := "--verify-continue-cancel" in OS.get_cmdline_user_args()
	if (cancel or (fast and verify)) and (not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL):
		push_error("Fast continue did not show preparation for the saved battle")
		return false
	if cancel:
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.3).timeout
		return (game.stage == "title" and game.modal == null and root.gui_get_focus_owner() == opener
			and FileAccess.get_file_as_bytes(game.save_path) == saved)
	while game.stage == "title" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
	_report(metric + "_enter", started)
	if game.stage != area or FileAccess.get_file_as_bytes(game.save_path) != saved:
		return false
	if coastal:
		return (game.equipment_state == gear and game.arena.coastal_supply == "oil"
			and game.arena.heroes[0].info.damage == game.original_party[0].damage + Equipment.weapon_bonus(gear, "dyke_sword"))
	if story:
		return (game.arena.bell != null and game.arena.heroes[1].info.id == "sera"
			and game.music.playing and game.music.stream.resource_path == Game._audio_path("tower"))
	return game.final_party == "shadow" and game.arena.heroes[1].info.id == "sera"

func _measure_final_chapter(game: Game) -> bool:
	var selected := "standard"
	var origin := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--formation="):
			selected = Game.ChapterEight.formation_id(argument.trim_prefix("--formation="))
		elif argument.begins_with("--final-origin="):
			origin = argument.trim_prefix("--final-origin=")
	match origin:
		"capital":
			game.go("forgotten_capital", false, 0, false)
			await create_timer(0.7).timeout
			game._capital_read(0)
			game._advance_story()
			var start := Time.get_ticks_usec()
			game._advance_story()
			_report("final_opening_enter", start)
		"title":
			assert(Checkpoint.save(game.save_path, "void_opening") == OK)
			game.go("title", false)
			await create_timer(0.7).timeout
			var start := Time.get_ticks_usec()
			game._continue_play()
			_report("final_opening_enter", start)
		_:
			assert(Checkpoint.save(game.save_path, "void_opening") == OK)
			game.go("void_opening", false, 0, false)
	assert(game.stage == "void_opening")
	if "--fast-opening" in OS.get_cmdline_user_args():
		await process_frame
		await process_frame
		for line in 4:
			game._advance_story()
	else:
		await create_timer(0.7).timeout
	var started := Time.get_ticks_usec()
	game._open_final_party(false)
	_report("final_formation_open", started)
	var before := FileAccess.get_file_as_bytes(game.save_path)
	var saved_formation := game.final_party
	started = Time.get_ticks_usec()
	(game.modal.get_node(selected) as Button).pressed.emit()
	_report("final_battle_dispatch", started)
	var verify := "--verify-final-story-preparation" in OS.get_cmdline_user_args()
	var cancel := "--verify-final-story-cancel" in OS.get_cmdline_user_args()
	if (verify or cancel) and (not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL
			or game.stage != "void_opening" or FileAccess.get_file_as_bytes(game.save_path) != before):
		push_error("Cold final deployment should show preparation before saving")
		return false
	if cancel:
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.3).timeout
		return (game.stage == "void_opening" and is_instance_valid(game.modal)
			and root.gui_get_focus_owner() == game.modal.get_node_or_null(selected)
			and game.final_party == saved_formation and FileAccess.get_file_as_bytes(game.save_path) == before)
	while game.stage == "void_opening" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
	_report("final_battle_enter", started)
	var progress := Checkpoint.progress(game.save_path)
	if (game.stage != "void_gate" or progress.stage != "void_gate" or progress.final_party != selected
			or game.arena.heroes[1].info.id != Game.ChapterEight.FORMATIONS[selected].members[1]):
		push_error("The entered final battle did not preserve the selected formation in the checkpoint")
		return false
	game._resume()
	game.arena.set_process(false)
	await create_timer(0.55).timeout
	game.arena.boss_unit().hp = game.arena.final_barrier_hp()
	game._refresh_battle()
	started = Time.get_ticks_usec()
	game.final_combo_button.pressed.emit()
	_report("final_combo_press", started)
	return game.modal != null and game.modal.name == "FinalComboCutin"

func _measure_final_rematch(game: Game) -> bool:
	assert(Checkpoint.save(game.save_path, "epilogue") == OK)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game.go("title", false)
	await create_timer(0.7).timeout
	var verify := "--verify-final-rematch-preparation" in OS.get_cmdline_user_args()
	if verify and not game._scene_art_paths("completed_title").has(game._portrait_path("sera")):
		push_error("Completed title did not prepare the formation portraits")
		return false
	var started := Time.get_ticks_usec()
	game._open_final_replay()
	_report("final_rematch_formation_open", started)
	var wait_started := Time.get_ticks_usec()
	if "--fast-opening" in OS.get_cmdline_user_args():
		await process_frame
		await process_frame
	else:
		await create_timer(0.55).timeout
		if verify and not game._scene_art_paths("final_rematch").has("res://assets/sprites/sera.png"):
			push_error("Formation picker did not prepare the alternate party sprites")
			return false
	_report("final_rematch_chooser_wait", wait_started)
	started = Time.get_ticks_usec()
	(game.modal.get_node("shadow") as Button).pressed.emit()
	_report("final_rematch_battle_enter", started)
	return (game.stage == "void_gate" and game.final_party == "shadow" and game.modal == null
		and game.arena.heroes[1].info.id == "sera" and FileAccess.get_file_as_bytes(game.save_path) == saved)

func _measure_ending_flow(game: Game) -> void:
	game.go("void_gate", false)
	game.arena._finish(true)
	assert(Checkpoint.read(game.save_path) == "new_road")
	await create_timer(0.9).timeout
	var action := root.gui_get_focus_owner() as Button
	assert(action != null and action.text == "기억의 길 잇기")
	var started := Time.get_ticks_usec()
	action.pressed.emit()
	_report("ending_new_road_enter", started)
	assert(game.stage == "new_road")
	started = Time.get_ticks_usec()
	game._advance_story()
	_report("ending_king_portrait", started)
	assert(game.story_title.text == "무명의 왕" and game.story_photo.texture != null)
	for line in range(1, Game.ChapterEight.NEW_ROAD.size()):
		game._advance_story()
	action = root.gui_get_focus_owner() as Button
	assert(action != null and action.text == "새 편지를 들고")
	started = Time.get_ticks_usec()
	action.pressed.emit()
	_report("ending_epilogue_enter", started)
	assert(Checkpoint.read(game.save_path) == "epilogue")
	for line in range(1, Game.ChapterEight.EPILOGUE.size() - 1):
		game._advance_story()
	started = Time.get_ticks_usec()
	game._advance_story()
	_report("ending_departure_reveal", started)
	assert(game.page.has_node("DepartureBackdrop"))

func _measure_first_coastal_trip(game: Game) -> void:
	game.go("epilogue", false)
	await create_timer(0.7).timeout
	for line in Game.ChapterEight.EPILOGUE.size():
		game._advance_story()
	var started := Time.get_ticks_usec()
	(game.modal.get_node("CoastalJourney") as Button).pressed.emit()
	_report("first_harbor_enter", started)
	var progress := Checkpoint.progress(game.save_path)
	assert(progress.stage == "coastal_harbor" and progress.equipment.stones == 2)
	await process_frame
	await process_frame
	started = Time.get_ticks_usec()
	(game.hud.get_node("DykeDeparture") as Button).pressed.emit()
	await _await_battle_entry(game, "coastal_harbor")
	_report("first_dyke_enter", started)
	assert(game.stage == "windbreak_dyke" and Checkpoint.read(game.save_path) == "windbreak_dyke")
	started = Time.get_ticks_usec()
	var result := game._write_checkpoint("windbreak_dyke", game.equipment_state)
	_report("first_coastal_checkpoint_write", started)
	assert(result == OK)

func _measure_harbor_departure(game: Game, destination: String) -> bool:
	var index := Game.COASTAL_BATTLE_REWARDS.keys().find(destination)
	if index < 0:
		return false
	for reward: String in Equipment.REWARD_ORDER.slice(0, index + 1):
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	var gear := Equipment.equip(Equipment.enhance(game.equipment_state, "dyke_sword"), "leon", "dyke_sword")
	game.equipment_state = gear
	game.go("coastal_harbor", false)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var opener := game.hud.get_node(Game.COASTAL_DEPARTURE_BUTTONS[destination]) as Button
	var args := OS.get_cmdline_user_args()
	var ready := "--verify-harbor-departure-ready" in args
	if ready:
		await create_timer(0.9).timeout
	else:
		await process_frame
		await process_frame
	var cancel := "--verify-harbor-departure-cancel" in args
	var block_save := "--verify-harbor-departure-save-failure" in args
	var obstruction := game.save_path + ".tmp"
	if block_save:
		assert(DirAccess.make_dir_absolute(obstruction) == OK)
	var started := Time.get_ticks_usec()
	opener.pressed.emit()
	_report(destination + "_harbor_dispatch", started)
	if ready and game.stage != destination:
		push_error("Prepared departure must enter directly")
		return false
	if cancel:
		if (game.stage != "coastal_harbor" or not is_instance_valid(game.modal)
				or game.modal.name != Game.BATTLE_PREPARATION_MODAL or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("Cold departure must prepare before committing the checkpoint")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.4).timeout
		if game.modal != null or game.stage != "coastal_harbor" or root.gui_get_focus_owner() != opener \
				or FileAccess.get_file_as_bytes(game.save_path) != saved:
			push_error("Canceling departure must restore the harbor, focus and checkpoint")
			return false
		started = Time.get_ticks_usec()
		opener.pressed.emit()
	while game.stage == "coastal_harbor" and Time.get_ticks_usec() - started < 4000000:
		if block_save and game.modal != null and game.modal.has_node("SecondaryAction"):
			break
		await process_frame
	if block_save:
		DirAccess.remove_absolute(obstruction)
		if (game.stage != "coastal_harbor" or not is_instance_valid(game.modal)
				or not game.modal.has_node("SecondaryAction") or FileAccess.get_file_as_bytes(game.save_path) != saved):
			push_error("A failed departure save must preserve the harbor checkpoint and offer retry")
			return false
		(game.modal.get_node("SecondaryAction") as Button).pressed.emit()
	_report(destination + "_harbor_enter", started)
	var checkpoint := Checkpoint.progress(game.save_path)
	return game.stage == destination and checkpoint.stage == destination and checkpoint.equipment == gear

func _measure_coastal_next(game: Game) -> void:
	var tide := "--tide-clear" in OS.get_cmdline_user_args()
	game.equipment_state = Equipment.grant_reward({}, "coastal_arrival")
	if tide:
		game.equipment_state = Equipment.grant_reward(game.equipment_state, "dyke_clear")
	var area := "tide_corridor" if tide else "windbreak_dyke"
	var destination := "sluice_lookout" if tide else "tide_corridor"
	game.go(area, false)
	game.arena._finish(true)
	await create_timer(0.9).timeout
	var progress := Checkpoint.progress(game.save_path)
	assert(progress.stage == "coastal_harbor" and progress.equipment.reward_ids.has(Game.COASTAL_BATTLE_REWARDS[area]))
	var depart := (root.gui_get_focus_owner() if tide else game.modal.get_node("EquipmentScreen/CoastalDeparture")) as Button
	assert(depart != null and depart.text == ("수문 전망대로" if tide else "밀물 회랑으로"))
	var started := Time.get_ticks_usec()
	depart.pressed.emit()
	await _await_battle_entry(game, "coastal_harbor")
	_report("coastal_next_" + destination, started)
	assert(game.stage == destination and Checkpoint.read(game.save_path) == destination)

func _measure_coastal_delivery(game: DeliveryProbe) -> void:
	for reward: String in Equipment.REWARD_ORDER.slice(0, 4):
		game.equipment_state = Equipment.grant_reward(game.equipment_state, reward)
	game.go("last_ferry", false)
	game.arena._finish(true)
	await create_timer(0.9).timeout
	assert(game.stage == "coastal_delivery" and Checkpoint.read(game.save_path) == "coastal_delivery")
	print("METRIC delivery_enter_us ", game.delivery_time)
	for line in range(1, Game.COASTAL_DELIVERY.size()):
		game._advance_story()
	var started := Time.get_ticks_usec()
	game._advance_story()
	await _await_battle_entry(game, "coastal_delivery")
	_report("delivery_harbor_return", started)
	assert(game.stage == "coastal_harbor")
	var panel := game.modal.get_node("EquipmentScreen")
	(panel.get_node("Return") as Button).pressed.emit()
	await process_frame
	await process_frame
	started = Time.get_ticks_usec()
	(game.hud.get_node("PostDeparture") as Button).pressed.emit()
	await _await_battle_entry(game, "coastal_harbor")
	_report("delivery_post_enter", started)
	assert(Checkpoint.read(game.save_path) == "far_shore_post")
	started = Time.get_ticks_usec()
	game._coastal_post_talk(0)
	_report("delivery_post_talk", started)
	assert(game.story_photo.texture is AtlasTexture)

func _measure_replay_picker(game: Game) -> bool:
	assert(Checkpoint.save(game.save_path, "epilogue") == OK)
	game.go("title", false)
	var fast := "--fast-replay" in OS.get_cmdline_user_args()
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.7).timeout
	if "--verify-replay-preparation" in OS.get_cmdline_user_args():
		assert(ResourceLoader.has_cached("res://assets/battle_previews/forest.webp"),
			"the completed title should prepare the battle thumbnails")
	var started := Time.get_ticks_usec()
	game._open_chapter_picker(false)
	_report("replay_chapter_picker", started)
	var chapters := game.modal.get_node("ChapterReplay")
	started = Time.get_ticks_usec()
	(chapters.get_node("ReplayModeButton") as Button).pressed.emit()
	_report("replay_battle_picker", started)
	var battles := game.modal.get_node("ChapterReplay")
	if fast:
		await process_frame
		await process_frame
	else:
		await create_timer(0.55).timeout
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var recent_before := game.recent_replay_stage
	var settings_before := FileAccess.get_file_as_bytes(game.settings_path) if FileAccess.file_exists(game.settings_path) else PackedByteArray()
	started = Time.get_ticks_usec()
	(battles.get_node("forest") as Button).pressed.emit()
	if "--verify-responsive-replay" in OS.get_cmdline_user_args():
		if not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL:
			push_error("Cold replay did not show preparation feedback")
			return false
	_report("replay_forest_dispatch", started)
	if "--verify-replay-cancel" in OS.get_cmdline_user_args():
		var loading := game.modal
		if not is_instance_valid(loading) or loading.name != Game.BATTLE_PREPARATION_MODAL:
			push_error("Cold replay did not enter preparation before Back")
			return false
		game._handle_system_back(game.page.get_instance_id(), loading.get_instance_id())
		await create_timer(0.4).timeout
		var card := game.modal.get_node_or_null("ChapterReplay/forest") if is_instance_valid(game.modal) else null
		var settings_after := FileAccess.get_file_as_bytes(game.settings_path) if FileAccess.file_exists(game.settings_path) else PackedByteArray()
		var cancelled := (game.stage == "title" and card != null and root.gui_get_focus_owner() == card
			and game.recent_replay_stage == recent_before and settings_before == settings_after
			and FileAccess.get_file_as_bytes(game.save_path) == saved)
		if not cancelled:
			push_error("Back did not restore the replay list: stage=%s card=%s focus=%s recent=%s settings_match=%s" %
				[game.stage, card, root.gui_get_focus_owner(), game.recent_replay_stage, settings_before == settings_after])
		return cancelled
	var longest := 0
	var last_frame := Time.get_ticks_usec()
	while game.stage == "title" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
		var now := Time.get_ticks_usec()
		longest = maxi(longest, now - last_frame)
		last_frame = now
	print("METRIC replay_forest_longest_wait_frame_us ", longest)
	_report("replay_forest_enter", started)
	return game.stage == "forest" and game.battle_replay_mode and FileAccess.get_file_as_bytes(game.save_path) == saved

func _measure_replay_result(game: Game) -> bool:
	assert(Checkpoint.save(game.save_path, "epilogue") == OK)
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	game._start_replay("forest", true)
	var resolve := func() -> void:
		game.arena.clock = 20.0
		game.arena._finish(true)
	resolve.call()
	await create_timer(0.85).timeout
	var retry := root.gui_get_focus_owner() as Button
	assert(retry != null and retry.text == "같은 전투 다시")
	var started := Time.get_ticks_usec()
	retry.pressed.emit()
	_report("replay_result_same_battle", started)
	assert(game.stage == "forest" and not game.arena.resolved)
	resolve.call()
	await create_timer(0.85).timeout
	var verify := "--verify-result-preparation" in OS.get_cmdline_user_args()
	if verify and not ResourceLoader.has_cached("res://assets/battle_previews/bell_tower.webp"):
		push_error("Result did not prepare the battle previews")
		return false
	started = Time.get_ticks_usec()
	(game.modal.get_node("SelectBattle") as Button).pressed.emit()
	_report("replay_result_picker", started)
	var entry := game.modal.get_node("ChapterReplay/bell_tower") as Button
	started = Time.get_ticks_usec()
	entry.pressed.emit()
	_report("replay_result_switch_dispatch", started)
	if verify and (not is_instance_valid(game.modal) or game.modal.name != Game.BATTLE_PREPARATION_MODAL):
		push_error("Cold battle switch did not show preparation feedback")
		return false
	if "--verify-result-cancel" in OS.get_cmdline_user_args():
		var finished := game.arena
		var settings := FileAccess.get_file_as_bytes(game.settings_path)
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		await create_timer(0.25).timeout
		if not is_instance_valid(game.modal) or root.gui_get_focus_owner() != game.modal.get_node_or_null("ChapterReplay/bell_tower"):
			push_error("Cancellation did not refocus the selected battle")
			return false
		game._handle_system_back(game.page.get_instance_id(), game.modal.get_instance_id())
		return (is_instance_valid(game.modal) and game.modal.name == &"BattleReplayResult" and finished == game.arena
			and game.arena.resolved and root.gui_get_focus_owner() == game.modal.get_node("SelectBattle")
			and FileAccess.get_file_as_bytes(game.settings_path) == settings
			and FileAccess.get_file_as_bytes(game.save_path) == saved)
	while game.stage == "forest" and Time.get_ticks_usec() - started < 4000000:
		await process_frame
	_report("replay_result_switch_enter", started)
	return game.stage == "bell_tower" and game.battle_replay_mode and FileAccess.get_file_as_bytes(game.save_path) == saved

func _measure_recent_replay(game: Game, battle: String) -> void:
	assert(Game.ChapterReplay.BATTLES.has(battle))
	assert(Checkpoint.save(game.save_path, "epilogue") == OK)
	game.recent_replay_stage = battle
	game.recent_replay_formation = "shadow" if battle == "void_gate" else "standard"
	game.go("title", false)
	if "--verify-recent-preparation" in OS.get_cmdline_user_args():
		var planned := game._scene_art_paths("completed_title")
		var missing := not planned.has(game._backdrop_path(battle))
		if battle == "void_gate":
			missing = missing or not planned.has("res://assets/sprites/sera.png")
		if missing:
			push_error("Recent battle art missing from title preparation: " + battle)
			quit(1)
			return
	await create_timer(0.8).timeout
	var saved := FileAccess.get_file_as_bytes(game.save_path)
	var started := Time.get_ticks_usec()
	(game.hud.get_node("RecentBattleReplay") as Button).pressed.emit()
	_report("recent_" + battle + "_enter", started)
	assert(game.stage == battle and game.battle_replay_mode and game.modal == null)
	assert(FileAccess.get_file_as_bytes(game.save_path) == saved)
	if battle == "void_gate":
		assert(game.final_party == "shadow" and game.arena.heroes[1].info.id == "sera")
