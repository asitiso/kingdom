extends SceneTree

const Game = preload("res://scripts/game.gd")
const SceneWait = preload("res://tests/scene_wait.gd")
const DRYDOCK := "sequel_drydock_escape"
const DRYDOCK_TITLE := "폐선 조선소 철수로"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://willow-practice-loading-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + "-settings.cfg"
	root.add_child(game)
	var config := ConfigFile.new()
	config.set_value("sequel", "checkpoint", Game.SequelProgress.DRYDOCK_ESCAPE_CLEARED)
	var sequel_save := game._sequel_save_path()
	if config.save(sequel_save) != OK:
		push_error("Could not create the sequel save fixture.")
		quit(1)
		return
	game.go("title", false)
	var shortcut := game.hud.get_node("TitleWillowPractice") as Button
	shortcut.pressed.emit()
	(game.modal.get_node("AddedPracticeNext") as Button).pressed.emit()
	(game.modal.get_node(DRYDOCK) as Button).pressed.emit()
	var loading := game.modal
	var preparing := loading != null and loading.name == Game.BATTLE_PREPARATION_MODAL
	_expect(preparing, "selecting the cold drydock battle opens the loading screen")
	if preparing:
		var cancel := root.gui_get_focus_owner() as Button
		var panel := cancel.get_parent()
		var titles := panel.get_children().filter(func(node: Node) -> bool:
			return node is Label and node.text == DRYDOCK_TITLE)
		_expect(titles.size() == 1, "the loading screen names the selected drydock battle")
		if "--capture" in OS.get_cmdline_user_args() and titles.size() == 1:
			# A held return button keeps the preparation screen visible until capture.
			cancel.set_pressed_no_signal(true)
			await RenderingServer.frame_post_draw
			var output := "res://docs/screenshots/coastal-expansion/sequel-practice-loading-1.634.png"
			_expect(root.get_texture().get_image().save_png(output) == OK, "captured the loading screen")
			cancel.set_pressed_no_signal(false)
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape, true)
		var row := game.modal.get_node_or_null(DRYDOCK) as Button
		_expect(game.stage == "title" and row != null and row.has_focus(),
			"Escape during preparation returns to the selected battle on the same page")
		if row != null:
			escape.pressed = false
			root.push_input(escape, true)
			escape.pressed = true
			root.push_input(escape, true)
			_expect(game.modal == null and shortcut.has_focus(), "Escape from the practice list restores focus to the title shortcut")
			escape.pressed = false
			root.push_input(escape, true)
			if game.modal == null:
				shortcut.pressed.emit()
				row = game.modal.get_node(DRYDOCK) as Button
			row.pressed.emit()
			await SceneWait.after_preparation(game)
			_expect(game.stage == DRYDOCK and game.replay_mode, "selecting again opens the drydock practice battle")
	config.set_value("sequel", "checkpoint", Game.SequelProgress.WILLOW_SAND_BUOY_ESCORTED)
	if config.save(sequel_save) == OK:
		game.go(Game.SequelPrologue.BRIDGE_RECALL, false, 0, false)
		var bridge_shortcut := game.hud.get_node_or_null("WillowPracticeShortcut") as Button
		if bridge_shortcut != null:
			bridge_shortcut.pressed.emit()
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			root.push_input(escape, true)
		_expect(bridge_shortcut != null and game.modal == null and bridge_shortcut.has_focus(),
			"Escape from the practice list restores focus to the bridge shortcut")
	else:
		_expect(false, "loading the bridge practice fixture succeeds")
	DirAccess.remove_absolute(sequel_save)
	game.go("title", false)
	await create_timer(1.0).timeout
	game.queue_free()
	await process_frame
	print("Willow practice loading checks: %d failure(s)" % failures)
	quit(int(failures > 0))

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", message])
