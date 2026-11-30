extends SceneTree

const Checkpoint = preload("res://scripts/checkpoint.gd")
const Game = preload("res://scripts/game.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	create_timer(12.0).timeout.connect(func() -> void:
		printerr("FAIL the game did not finish closing")
		quit(1))
	var base := "user://save-recovery-%d" % OS.get_process_id()
	var progress := base + "-progress.cfg"
	var settings := base + "-settings.cfg"
	var incomplete := base + "-incomplete.cfg"
	write(incomplete, "[progress]\nstage=\"boss\"\n")
	var previous_bytes := FileAccess.get_file_as_bytes(incomplete)
	write(incomplete + ".tmp", "[progress]\nstage=\"village\"\n")
	var complete := ConfigFile.new()
	complete.set_value("progress", "stage", "village")
	complete.set_value("progress", "opening_step", Checkpoint.OPENING_FOREST)
	expect(Checkpoint._commit_written_config(complete.encode_to_text(), incomplete) == ERR_FILE_CANT_WRITE
		and FileAccess.get_file_as_bytes(incomplete) == previous_bytes
		and not FileAccess.file_exists(incomplete + ".tmp"),
		"a readable but incomplete temporary write cannot replace the committed save")
	expect(Checkpoint.commit_config(complete, incomplete) == OK
		and Checkpoint.progress(incomplete).get("opening_step") == Checkpoint.OPENING_FOREST,
		"retrying a complete write replaces the previous save")
	write(progress, "[progress]\nstage=\"void_gate\"\nfinal_party=\"shadow\"\nstar_progress=3\nbroken=[\n")
	write(progress + ".tmp", "[progress]\nstage=\"star_chart\"\n")
	var restored := Checkpoint.progress(progress)
	expect(restored.get("stage") == "star_chart", "a truncated checkpoint recovers from the complete temporary file")
	expect(restored.get("final_party") == "standard" and restored.get("star_progress") == -1,
		"fields parsed from the damaged file do not bleed into the recovered checkpoint")

	write(progress, "[progress]\nstage=\"unknown_stage\"\ncity_notes=[\"rowen\"]\n")
	restored = Checkpoint.progress(progress)
	expect(restored.get("stage") == "star_chart" and restored.get("city_notes") == [],
		"a readable file with an invalid stage also leaves the fallback isolated")
	var recovered_bytes := FileAccess.get_file_as_bytes(progress + ".tmp")
	restored = Checkpoint.progress(progress, true)
	expect(restored.get("stage") == "star_chart" and FileAccess.get_file_as_bytes(progress) == recovered_bytes
		and not FileAccess.file_exists(progress + ".tmp"),
		"continuing promotes the complete fallback without rewriting its contents")

	write(progress + ".tmp", "[progress]\nstage=\"star_chart\"\n")
	write(progress, "[progress]\nstage=\"boss\"\n")
	expect(Checkpoint.read(progress) == "boss", "the committed checkpoint takes priority over a leftover temporary file")
	expect(Checkpoint.save(progress, "beacon") == OK and Checkpoint.read(progress) == "beacon",
		"the next normal autosave replaces the committed checkpoint")

	var blocked := base + "-blocked.cfg"
	DirAccess.make_dir_absolute(blocked)
	write(blocked + ".tmp", "[progress]\nstage=\"star_chart\"\n")
	var backup_bytes := FileAccess.get_file_as_bytes(blocked + ".tmp")
	expect(Checkpoint.progress(blocked, true).get("stage") == "star_chart"
		and FileAccess.get_file_as_bytes(blocked + ".tmp") == backup_bytes,
		"continuing can use the recovery file when promoting it is blocked")
	expect(Checkpoint.save(blocked, "beacon") != OK and FileAccess.get_file_as_bytes(blocked + ".tmp") == backup_bytes,
		"a blocked commit preserves the only valid recovery checkpoint byte for byte")
	DirAccess.remove_absolute(blocked)
	expect(Checkpoint.save(blocked, "beacon") == OK and Checkpoint.read(blocked) == "beacon",
		"retry after the obstruction clears promotes the fallback and saves progress")

	write(settings, "[gameplay]\nbattle_speed=75\n[audio]\nMusic=4\nbroken=[\n")
	write(settings + ".tmp", "[audio]\nEffects=36\n")
	var game := Game.new()
	game.settings_path = settings
	game._load_settings()
	expect(game.audio_levels[&"Effects"] == 36, "audio settings reload from the complete temporary file")
	expect(game.audio_levels[&"Music"] == 100 and game.battle_speed_percent == 100,
		"damaged volume and speed fields cannot override fallback defaults")
	var blocked_settings := base + "-blocked-settings.cfg"
	DirAccess.make_dir_absolute(blocked_settings)
	write(blocked_settings + ".tmp", "[gameplay]\ncoastal_supply=\"bandage\"\n[audio]\nEffects=36\n")
	var settings_backup := FileAccess.get_file_as_bytes(blocked_settings + ".tmp")
	game.settings_path = blocked_settings
	game.settings_timer = Timer.new()
	game.add_child(game.settings_timer)
	game.coastal_supply = "oil"
	game.settings_dirty = true
	game._save_settings()
	expect(game.settings_dirty and FileAccess.get_file_as_bytes(blocked_settings + ".tmp") == settings_backup,
		"a blocked settings commit preserves the only valid recovery settings byte for byte")
	DirAccess.remove_absolute(blocked_settings)
	game._save_settings()
	var saved_settings := ConfigFile.new()
	expect(not game.settings_dirty and saved_settings.load(blocked_settings) == OK
		and saved_settings.get_value("gameplay", "coastal_supply") == "oil"
		and not FileAccess.file_exists(blocked_settings + ".tmp"),
		"retry commits the pending settings once the recovery path clears")
	game.free()

	await check_pending_record_quit(base)
	for path in [progress, settings, incomplete, blocked, blocked_settings]:
		for suffix in ["", ".tmp"]:
			DirAccess.remove_absolute(path + suffix)
	print("Save recovery checks: ", failures, " failure(s)")
	if failures != 0:
		quit(1)
	# On success the game's own shutdown timer closes the tree.

func check_pending_record_quit(base: String) -> void:
	var game := load("res://scenes/main.tscn").instantiate() as Game
	game.save_path = base + "-record-story.cfg"
	game.settings_path = base + "-record-settings.cfg"
	root.add_child(game)
	# A pending practice record comes from an active session.
	expect(await playback_advances(game.music, 0.0), "title music has played before the window-close sequence")
	var previous_focus := root.gui_get_focus_owner()
	var obstruction := game.settings_path + ".tmp"
	DirAccess.make_dir_absolute(obstruction)
	var area := Game.SequelPrologue.WILLOW_NAMELESS_ARCHIVE
	game.replay_best_times[area] = 180
	game.pending_willow_record_saves[area] = true
	game.settings_dirty = true
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var prompt := game.record_quit_prompt
	var keep := root.gui_get_focus_owner() as Button
	expect(is_instance_valid(prompt) and not game.quitting and paused and keep != null and keep.text == "돌아가기",
		"blocked record saving pauses exit with the safe choice focused")
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	expect(is_instance_valid(prompt) and game.record_quit_prompt == prompt and not game.quitting,
		"a repeated window close keeps the same confirmation")
	expect(await audio_mix_advances() and await audio_mix_advances() and game.music.stream_paused,
		"the mixer processes the confirmation's pause before the player cancels")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not is_instance_valid(game.record_quit_prompt) and not paused and root.gui_get_focus_owner() == previous_focus
		and game.pending_willow_record_saves.has(area), "system back keeps the record and restores the previous screen")
	# Let resumed playback reach the mixer before issuing the next close.
	expect(await playback_advances(game.music, game.music.get_playback_position()), "title music resumes after canceling exit")
	DirAccess.remove_absolute(obstruction)
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved := ConfigFile.new()
	expect(game.quitting and not is_instance_valid(game.record_quit_prompt)
		and saved.load(game.settings_path) == OK and saved.get_value("battle_replay_times", area, 0) == 180,
		"closing after storage recovery persists the record before normal exit")
	expect(not game.music.playing and game.music.stream == null and game.sfx.stream == null and game.cue_sfx.stream == null,
		"the game stops and releases all player streams before closing")
	DirAccess.remove_absolute(game.settings_path)

func playback_advances(player: AudioStreamPlayer, from_position: float) -> bool:
	var deadline := Time.get_ticks_msec() + 2000
	while player.get_playback_position() <= from_position and Time.get_ticks_msec() < deadline:
		await process_frame
	return player.get_playback_position() > from_position

func audio_mix_advances() -> bool:
	var start := Time.get_ticks_usec()
	var deadline := start + 2_000_000
	while Time.get_ticks_usec() < deadline:
		var since_mix := roundi(AudioServer.get_time_since_last_mix() * 1_000_000.0)
		# Allow for the time between the engine timestamp and this sample.
		if Time.get_ticks_usec() - since_mix > start + 1000:
			return true
		await process_frame
	return false

func write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(content)

func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
