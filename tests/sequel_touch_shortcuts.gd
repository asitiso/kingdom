extends SceneTree
const Game = preload("res://scripts/game.gd")
const Arena = preload("res://scripts/arena.gd")
const Scenes = Game.SequelPrologue

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://added-layout-%d.cfg" % OS.get_process_id()
	game.settings_path = game.save_path + "-settings.cfg"
	root.add_child(game)
	var cases := [
		[Scenes.OBSERVATORY_DEFENSE, "DawnLampTarget"],
		[Scenes.CUSTOMS_GALLERY_GUARD, "CustomsGalleryCounterTarget"],
		[Scenes.MOORING_PATROL, "MooringArcherTarget"],
		[Scenes.RETURN_POST_GUARD, "CanalSealButton"],
		[Scenes.SALT_CARGO_ESCORT, "SaltEscortTarget"],
		[Scenes.WEST_BUOY_GUARD, "BuoyWaveInterrupt"],
		[Scenes.WEST_WARNING_GUARD, "TowerWaveInterrupt"],
		[Scenes.DRYDOCK_ESCAPE, "DrydockGunnerTarget"],
		[Scenes.MIDNIGHT_QUAY_PURSUIT, "MidnightQuayCounterTarget"],
	]
	var failed := 0
	for insets: Vector4 in [Vector4.ZERO, Vector4(90, 66, 30, 52), Vector4(66, 90, 30, 52)]:
		game.safe_l = insets.x
		game.safe_r = insets.y
		game.safe_t = insets.z
		game.safe_b = insets.w
		for row in cases:
			var scene: String = row[0]
			game.go(scene, false, 0, false)
			var arena := game.arena
			arena.set_process(false)
			_set_action_state(game)
			game._refresh_battle()
			var button := game.hud.get_node_or_null(row[1]) as Button
			var safe := Rect2(insets.x, insets.z, 1280.0 - insets.x - insets.y, 720.0 - insets.z - insets.w)
			var passed := button != null and button.visible and not button.disabled
			if passed:
				var bounds := button.get_global_rect()
				passed = safe.encloses(bounds) and bounds.size.y >= 48 and not bounds.intersects(game.objective.get_global_rect())
				for neighbor: Button in [game.aim_picker, game.bell_refuge_button, game.lookout_flank, game.lookout_evade, game.war_dodge, game.dyke_evade, game.tide_evade_button, game.waterway_move_stop]:
					if neighbor != button and is_instance_valid(neighbor) and neighbor.visible and bounds.intersects(neighbor.get_global_rect()):
						passed = false
			if passed:
				await process_frame
				failed += _check_interrupted_touches(game, button)
				passed = _tap_action(game, button)
			if passed:
				print("PASS %s %s" % [scene, insets])
			else:
				print("FAIL %s %s visible=%s" % [scene, insets, button != null and button.visible])
				failed += 1
			await process_frame
	game.go("title", false)
	await create_timer(1.2).timeout
	game.queue_free()
	await process_frame
	print("Added encounter native touch: %d failure(s)" % failed)
	quit(failed)

func _set_action_state(game: Game) -> void:
	var arena := game.arena
	match game.stage:
		Scenes.OBSERVATORY_DEFENSE:
			var cricket := arena.dawn_post_lamp_threat()
			cricket.warning_at = Arena.SEQUEL_LAMP
			cricket.warning_radius = 72.0
			cricket.warning_total = 1.0
			cricket.warning = 0.8
			arena.heroes_by_id["ina"].at = cricket.at - Vector2(170, 0)
		Scenes.CUSTOMS_GALLERY_GUARD:
			arena.war_exposed_left = 2.0
		Scenes.SALT_CARGO_ESCORT:
			arena.follow_wagon()
			arena.foes[0].at = arena.escort.at + Vector2(32, 0)
		Scenes.WEST_BUOY_GUARD:
			arena.foes[0].warning_at = arena.heroes[arena.focus].at
			arena.foes[0].warning_radius = 176.0
			arena.foes[0].warning_total = 1.85
			arena.foes[0].warning = 1.0
			arena.foes[0].warning_mutes = true
			arena.heroes_by_id["ina"].at = arena.foes[0].at - Vector2(170, 0)
		Scenes.WEST_WARNING_GUARD:
			arena.bell.wait = 0.0
			arena.step(1.0 / 60.0)
			arena.heroes[0].at = arena.heroes_by_id["ina"].at
			arena.heroes_by_id["ina"].at = arena.foes[0].at - Vector2(170, 0)
			arena.focus = 0
		Scenes.DRYDOCK_ESCAPE:
			arena.heroes[arena.focus].at = arena.lookout_flank_destination()
		Scenes.MIDNIGHT_QUAY_PURSUIT:
			arena.dyke_exposed_until = arena.clock + 1.5

func _tap_action(game: Game, button: Button) -> bool:
	var arena := game.arena
	var expected := arena.foes[0]
	var hits := arena.sequel_lamp_hits
	match game.stage:
		Scenes.OBSERVATORY_DEFENSE:
			expected = arena.dawn_post_lamp_threat()
		Scenes.MOORING_PATROL:
			expected = arena.foes[3]
		Scenes.DRYDOCK_ESCAPE:
			expected = arena.foes[1]
	var point := button.get_global_rect().get_center()
	_finger(point, true)
	_finger(point, false)
	match game.stage:
		Scenes.OBSERVATORY_DEFENSE:
			return expected.warning <= 0.0 and arena.heroes_by_id["ina"].cooldowns[0] > 0.0 and arena.sequel_lamp_hits == hits
		Scenes.RETURN_POST_GUARD:
			return arena.seal_order >= 0 and arena.goal_active
		Scenes.SALT_CARGO_ESCORT:
			return arena.order_target == expected and arena.escort_resume_after_attack
		Scenes.WEST_BUOY_GUARD:
			return expected.warning <= 0.0 and arena.heroes_by_id["ina"].cooldowns[0] > 0.0
		Scenes.WEST_WARNING_GUARD:
			return arena.bell.charge_left == 0.0 and arena.heroes_by_id["ina"].cooldowns[0] > 0.0
		_:
			return arena.order_target == expected

func _check_interrupted_touches(game: Game, button: Button) -> int:
	var arena := game.arena
	var point := button.get_global_rect().get_center()
	var before := _command_state(arena)
	_finger(point, true)
	_finger(point, false, true)
	var canceled := _command_state(arena) == before
	print("%s canceled touch %s" % ["PASS" if canceled else "FAIL", game.stage])

	_finger(point, true)
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	var pause := game.modal
	_finger(point, false)
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	var paused := is_instance_valid(pause) and game.modal == pause and pause.has_node("BackgroundPauseNotice")
	var preserved := paused and game.arena == arena and not arena.is_processing() and _command_state(arena) == before
	if paused:
		var resume := pause.get_node("ResumeAction") as Button
		var resume_point := resume.get_global_rect().get_center()
		_finger(resume_point, true)
		_finger(resume_point, false)
		arena.set_process(false)
		preserved = preserved and game.modal == null and _command_state(arena) == before
	print("%s backgrounded touch %s" % ["PASS" if preserved else "FAIL", game.stage])
	return int(not canceled) + int(not preserved)


func _command_state(arena: Arena) -> Array:
	return [arena.clock, arena.focus, arena.order_target, arena.goal_active, arena.seal_order,
		arena.escort_resume_after_attack, arena.heroes_by_id["ina"].cooldowns[0], arena.sequel_lamp_hits]


func _finger(point: Vector2, down: bool, canceled := false) -> void:
	var finger := InputEventScreenTouch.new()
	finger.index = 0
	finger.position = root.get_final_transform() * point
	finger.pressed = down
	finger.canceled = canceled
	Input.parse_input_event(finger)
	Input.flush_buffered_events()
