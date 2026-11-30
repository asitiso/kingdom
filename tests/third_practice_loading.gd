extends SceneTree

const Game = preload("res://scripts/game.gd")
const SceneWait = preload("res://tests/scene_wait.gd")
const Third = Game.ThirdPrologue
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://third-practice-loading-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + ".settings"
	root.add_child(game)
	var sequel_path := game._sequel_save_path()
	var third_path := game._third_save_path()
	var sequel := ConfigFile.new()
	sequel.set_value("sequel", "checkpoint", Game.SequelProgress.WILLOW_ARCHIVE_LETTERS_RETURNED)
	var ending := ConfigFile.new()
	var progress := {
		"bridge": {"route": Third.STEPS, "cleared": true},
		"repair": {"first": Third.FOOTWAY},
		"control": {"started": true, "cleared": true},
		"watch": {"order": Third.EVACUATE},
		"mission": {"started": true, "cleared": true},
		"envelope": {"traced": true},
		"ending": {"letter_sent": true},
	}
	for section: String in progress:
		for key: String in progress[section]:
			ending.set_value(section, key, progress[section][key])
	if sequel.save(sequel_path) != OK or ending.save(third_path) != OK:
		push_error("Could not set up completed campaign saves.")
		quit(1)
		return
	var sequel_hash := FileAccess.get_sha256(sequel_path)
	var third_hash := FileAccess.get_sha256(third_path)
	game.go("title", false)
	(game.hud.get_node("TitleThirdPractice") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.modal.get_node("ThirdTitleMission2") as Button).pressed.emit()
	await SceneWait.after_preparation(game)
	(game.modal.get_node("ThirdPracticeVariantOption1") as Button).pressed.emit()
	var preparing := game.modal != null and game.modal.name == Game.BATTLE_PREPARATION_MODAL
	_expect(preparing, "the cold bridge battle shows a preparation screen")
	if preparing:
		var cancel := root.gui_get_focus_owner() as Button
		_expect(cancel != null and cancel.text == "조건 선택", "preparation offers a return to condition selection")
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape, true)
		await SceneWait.after_preparation(game)
		var option := game.modal.get_node_or_null("ThirdPracticeVariantOption1") as Button
		_expect(option != null and option.has_focus(), "canceling preparation restores focus to the tapped route")
		if option != null:
			_expect(option.text == "아래 우편길", "the canceled route is not labeled as played")
			if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var shot := "res://docs/screenshots/coastal-expansion/third-practice-loading-canceled-1.637.png"
				_expect(root.get_texture().get_image().save_png(shot) == OK, "captured the restored condition chooser")
			(game.modal.get_node("ThirdPracticeVariantOption0") as Button).pressed.emit()
			await SceneWait.after_preparation(game)
			_expect(game.stage == Third.BRIDGE and game._in_third_practice() and game.third_bridge_route == Third.STEPS,
				"the other route starts directly from the restored chooser")
	_expect(FileAccess.get_sha256(sequel_path) == sequel_hash and FileAccess.get_sha256(third_path) == third_hash,
		"canceling and entering practice preserve both campaign saves")
	DirAccess.remove_absolute(sequel_path)
	DirAccess.remove_absolute(third_path)
	game.go("title", false)
	await create_timer(1.0).timeout
	game.queue_free()
	await process_frame
	print("Third practice loading checks: %d failure(s)" % failures)
	quit(int(failures > 0))

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", message])
