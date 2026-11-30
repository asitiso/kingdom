extends SceneTree

const Game = preload("res://scripts/game.gd")
const Arena = preload("res://scripts/arena.gd")
const Unit = preload("res://scripts/unit.gd")
const BellAttack = preload("res://scripts/bell_attack.gd")
const EscortWagon = preload("res://scripts/escort_wagon.gd")

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	var directory := args[0] if not args.is_empty() else "res://docs/screenshots"
	var selected := args[1] if args.size() > 1 else ""
	var suffix := args[2] if args.size() > 2 else ""
	DirAccess.make_dir_recursive_absolute(directory)
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://capture-checkpoint.cfg"
	game.settings_path = "user://capture-audio.cfg"
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.settings_path)
	root.add_child(game)
	for stage in ["title", "village", "letter", "forest", "trail", "boss", "beacon", "fog_city", "canal", "city_clear",
		"city_return", "bell_trail", "bell_tower", "chapter_two_end", "fortress_gate", "escort_bridge", "chapter_three_end",
		"lower_chapel", "memory_nave", "chapter_four_end", "star_observatory", "star_chart", "beacon_platform",
		"chapter_five_end", "joint_archive", "sealed_throne", "war_memory", "chapter_six_end",
		"river_waystation", "mother_record", "reunion_crossing", "chapter_seven_end",
		"forgotten_capital", "void_opening", "void_gate", "new_road", "epilogue"]:
		if not selected.is_empty() and selected != stage:
			continue
		if stage == "title" and suffix == "-recent-battle-20x9":
			game.go("epilogue", false)
			game._start_replay("void_gate", true, "royal")
			game.go("title", false)
		if stage == "title" and suffix in ["-rematch", "-chapter-picker", "-chapter-picker-20x9", "-battle-picker-20x9",
			"-battle-records-20x9", "-formation-records-20x9"]:
			game.go("epilogue", false)
			game.go("title", false)
			var showing_records := suffix in ["-battle-records-20x9", "-formation-records-20x9"]
			if showing_records:
				game.replay_best_times.assign({"forest": 327, "boss": 486, "canal": 508, "memory_nave": 582,
					"void_gate_royal": 423, "void_gate_shadow": 459})
			if suffix != "-rematch":
				game._open_chapter_picker(false)
				if suffix == "-battle-picker-20x9" or showing_records:
					game.modal.get_node("ChapterReplay/ReplayModeButton").pressed.emit()
				if suffix == "-formation-records-20x9":
					game.modal.get_node("ChapterReplay/void_gate").pressed.emit()
		if stage == "title" and suffix.begins_with("-checkpoint"):
			game.star_progress = 2
			game.go("star_chart", false)
			game.go("title", false)
			if suffix in ["-checkpoint-confirm", "-checkpoint-save-failure-20x9"]:
				for child in game.hud.get_children():
					if child is Button and child.text == "새 여정":
						child.pressed.emit()
						break
			if suffix == "-checkpoint-save-failure-20x9":
				var staging_slot := game.save_path + ".tmp"
				DirAccess.make_dir_absolute(staging_slot)
				for child in game.modal.get_children():
					if child is Button and child.text == "새 여정":
						child.pressed.emit()
						break
				DirAccess.remove_absolute(staging_slot)
		if stage == "title" and suffix == "-sound-settings":
			game._open_audio_settings(false)
		if stage == "title" and suffix == "-licenses-20x9":
			game.hud.get_node("LicenseNoticesButton").pressed.emit()
		if stage == "title" and suffix.begins_with("-story-recap"):
			var checkpoint := "river_waystation"
			if suffix == "-story-recap-20x9":
				checkpoint = "epilogue"
			elif suffix == "-story-recap-first":
				checkpoint = "fog_city"
			game.go(checkpoint, false)
			game.go("title", false)
			game.hud.get_node("StoryRecapButton").pressed.emit()
		if stage != "title":
			if stage == "void_gate" and suffix in ["-royal", "-shadow"]:
				game.final_party = suffix.trim_prefix("-")
			if stage == "void_gate" and suffix == "-companion-skills-20x9":
				game.final_party = "shadow"
				game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
			if stage == "void_gate" and suffix == "-combo-guide-20x9":
				game.final_party = "shadow"
				game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
			if stage == "void_gate" and suffix == "-hymn-route":
				game.final_party = "royal"
			if stage == "memory_nave" and suffix == "-hymn-route-20x9":
				game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
			if stage == "void_gate" and suffix in ["-skill-readiness-20x9", "-skill-aim-20x9", "-skill-aim-invalid-20x9"]:
				game.final_party = "shadow"
			if stage == "trail" and suffix == "-nearest-clue-on-way-20x9":
				game.trail_prepared.assign(["tracks"])
			if suffix.begins_with("-replay-skip"):
				game.replay_mode = true
			if stage == "epilogue" and suffix == "-previous-dialogue-20x9":
				game.replay_mode = true
			if stage == "bell_tower" and (suffix.begins_with("-speed") or suffix in ["-help-shortcut-20x9", "-refuge-move-20x9"]):
				game.battle_speed_percent = Game.NORMAL_BATTLE_SPEED if suffix == "-speed-shortcut-20x9" else Game.SLOW_BATTLE_SPEED
			if stage == "war_memory" and suffix in ["-impact-warning-20x9", "-opening-countdown-20x9"]:
				game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
			if stage == "escort_bridge" and suffix in ["-wagon-impact-20x9", "-impact-sources-20x9"]:
				game.battle_speed_percent = Game.SLOW_BATTLE_SPEED
			var replay_recap: bool = stage == "void_gate" and suffix == "-pause-recap-replay-20x9"
			var replay_auto: bool = stage == "void_gate" and suffix == "-dialogue-auto-replay-20x9"
			var auto_final: bool = stage == "forest" and suffix == "-dialogue-auto-final"
			var replay_exit: bool = stage == "fortress_gate" and suffix == "-title-exit-replay-20x9"
			var replay_checkpoint: bool = stage == "fortress_gate" and suffix == "-pause-checkpoint-replay-20x9"
			if replay_exit or replay_checkpoint:
				Game.Checkpoint.save(game.save_path, "epilogue")
			if replay_recap or replay_auto or replay_exit or replay_checkpoint:
				game.replay_mode = true
			game.go(stage, replay_auto or auto_final or (stage == "void_gate" and suffix == "-replay-skip-20x9"))
			if stage in ["forest", "bell_tower"] and suffix in ["-victory-exit-20x9", "-victory-save-failed-20x9"]:
				if suffix == "-victory-save-failed-20x9":
					game.save_path = "user://missing-capture-save-%d/checkpoint.cfg" % OS.get_process_id()
				if stage == "forest":
					game.arena.wave = 2
				for enemy in game.arena.foes:
					enemy.hp = 0
					enemy.death = 0.7
				game.arena.step(1.0 / 60.0)
				await create_timer(0.85).timeout
			if (stage == "forest" and suffix == "-replay-victory") or (stage == "void_gate" and suffix == "-replay-defeat-20x9"):
				game._start_replay(stage, true, "royal" if stage == "void_gate" else "standard")
				var won: bool = stage == "forest"
				game.arena.clock = 38.6 if won else 53.4
				game.replay_best_times["forest" if won else "void_gate_royal"] = 452 if won else 485
				if won:
					game.arena.wave = 2
				var fallen := game.arena.foes if won else game.arena.heroes
				for unit in fallen:
					unit.hp = 0
					unit.death = 0.7
				game.arena._finish(won)
				await create_timer(0.85).timeout
			if replay_checkpoint:
				game._pause()
			if replay_auto or auto_final or (stage == "letter" and suffix == "-dialogue-auto"):
				await create_timer(0.15).timeout
				var automatic := game.modal.get_node("AutoDialogue") as Button
				automatic.button_pressed = true
				if auto_final:
					game._auto_advance_story()
					game._auto_advance_story()
			if replay_recap or (stage == "bell_tower" and suffix in ["-pause-recap", "-pause-recap-menu"]):
				game._pause()
				if suffix != "-pause-recap-menu":
					game.modal.get_node("StoryRecapButton").pressed.emit()
			if stage in ["memory_nave", "void_gate"] and suffix.begins_with("-combo-guide"):
				if stage == "memory_nave":
					game.arena.hymn_at = game.arena.heroes_by_id["edda"].at
					game.arena.hymn_left = 3.0
					game.arena.hymn_radius = 116.0
				else:
					game.arena.combo_wait = 3.0
					game.arena._deal(game.arena.foes[0], 4000)
				game._pause()
				game.modal.get_node("BattleHelpButton").pressed.emit()
				game.modal.get_node("BattleHelp/ComboGuideButton").pressed.emit()
			if stage in ["memory_nave", "void_gate", "escort_bridge"] and suffix.begins_with("-companion-skills"):
				if stage == "void_gate":
					game.arena.select(3)
				if stage == "escort_bridge":
					game.arena._finish(false)
					await create_timer(0.85).timeout
				else:
					game._pause()
				game.modal.get_node("BattleHelpButton").pressed.emit()
				game.modal.get_node("BattleHelp/CompanionSkillsButton").pressed.emit()
			if stage == "letter" and suffix == "-previous-dialogue":
				game._advance_story()
			if stage == "bell_tower" and suffix == "-speed-menu":
				game._pause()
			if stage == "forest" and suffix in ["-sound-pause-20x9", "-replay-pause"]:
				game.replay_mode = suffix == "-replay-pause"
				game._pause()
				if suffix == "-sound-pause-20x9":
					game.audio_levels[&"Music"] = 65
					game.audio_levels[&"Effects"] = 35
					game._open_audio_settings(true)
			if stage == "void_opening" and suffix in ["-formation", "-formation-20x9"]:
				game._open_final_party(false)
			if stage == "bell_tower" and suffix.begins_with("-battle-help"):
				game.arena.bell.wait = 0.0
				game.arena.step(1.0 / 60.0)
				game._pause()
				game.modal.get_node("BattleHelpButton").pressed.emit()
			if stage == "bell_tower" and suffix == "-direct-help":
				game.hud.get_node("BattleHelpShortcut").pressed.emit()
			if stage == "void_gate" and suffix == "-defeat-help-20x9":
				game.arena._finish(false)
				await create_timer(0.85).timeout
			if stage == "bell_tower" and suffix == "-defeat-cause-20x9":
				game._start_replay(stage, true)
				game.arena.clock = 24.5
				for hero in game.arena.heroes:
					hero.hp = 0
					hero.death = 0.7
				game.arena.heroes[0].hp = 1
				game.arena.heroes[0].death = 0.0
				game.arena.heroes[0].at = Vector2(630, 445)
				game.arena.bell.wait = 0.0
				game.arena._step_bell(1.0 / 60.0)
				game.arena._step_bell(BellAttack.SECONDS)
				game.arena.step(1.0 / 60.0)
				await create_timer(0.85).timeout
			if stage == "escort_bridge" and suffix == "-defeat-cause":
				var archer := game.arena.foes[1]
				game.arena.escort.hp = 1
				for index in game.arena.heroes.size():
					game.arena.heroes[index].at = Vector2(438, 348) + Vector2(42, 48) * index
				archer.warning_at = game.arena.escort.at
				archer.warning = 0.05
				archer.warning_radius = 70.0
				archer.warning_power = 22
				game.arena._enemy_turn(archer, 0.06)
				game.arena.step(1.0 / 60.0)
				await create_timer(0.85).timeout
			if stage == "boss" and suffix == "-pause-restart":
				game._pause()
			if stage == "void_gate" and suffix == "-restart-confirm-20x9":
				game.replay_mode = true
				game._pause()
				game.modal.get_node("BattleRestartButton").pressed.emit()
			if stage == "fortress_gate" and suffix == "-cain":
				game.village.order(Vector2(884, 360))
				for frame in 230:
					if game.modal != null:
						break
					game.village._process(1.0 / 60.0)
			if stage == "lower_chapel" and suffix == "-yuna":
				game._chapel_continue()
				for frame in 230:
					if game.modal != null:
						break
					game.village._process(1.0 / 60.0)
			if stage == "star_observatory" and suffix in ["-tio", "-replay-skip"]:
				game._observatory_continue()
				for frame in 230:
					if game.modal != null:
						break
					game.village._process(1.0 / 60.0)
			if stage == "joint_archive" and suffix == "-record":
				game._archive_continue()
				for frame in 230:
					if game.modal != null:
						break
					game.village._process(1.0 / 60.0)
			if stage == "river_waystation" and suffix == "-letter":
				game._waystation_approach()
				for frame in 230:
					if game.modal != null:
						break
					game.village._process(1.0 / 60.0)
			if stage == "new_road" and suffix == "-aren":
				for line in 6:
					game._advance_story()
			if stage == "epilogue" and suffix == "-departure":
				for line in 3:
					game._advance_story()
			if stage == "epilogue" and suffix == "-completion-20x9":
				for line in 4:
					game._advance_story()
			if stage == "epilogue" and suffix == "-previous-dialogue-20x9":
				for line in 3:
					game._advance_story()
				game._previous_story()
			if stage == "star_chart" and suffix in ["-alignment", "-20x9"]:
				game.star_chart._choose(6)
				game.star_chart._choose(1)
			if stage == "fog_city" and suffix == "-sera":
				game.city_notes.assign(["rowen", "miren"])
				game._city_update()
				game.village.order(Vector2(976, 327))
				for frame in 230:
					if game.modal != null:
						break
					game.village._process(1.0 / 60.0)
			if stage == "trail" and suffix == "-assist":
				game.trail.order(Vector2(345, 393))
				for frame in 65:
					game.trail._process(1.0 / 60.0)
			if stage == "village" and suffix == "-orr-objective":
				game.village.set_process(false)
				game.village_next.pressed.emit()
				for frame in 180:
					if game.modal != null:
						break
					game.village._process(1.0 / 60.0)
				for line in 3:
					game._advance_story()
				game.village.set_process(false)
			if stage == "village" and suffix == "-far-paving":
				game.village.set_process(false)
				game.village.order(Vector2(510, 282))
				for frame in 56:
					game.village._process(1.0 / 60.0)
			if stage == "trail" and suffix == "-far-path":
				game.trail.set_process(false)
				game.trail.order(Vector2(774, 281))
				for frame in 128:
					game.trail._process(1.0 / 60.0)
			if stage == "village" and suffix == "-move-destination":
				game.village.set_process(false)
				game.village.hero.at = Vector2(498, 541)
				game.village_next.pressed.emit()
				game.village._process(0.23)
			if stage == "trail" and suffix in ["-move-destination-20x9", "-assist-on-way"]:
				game.trail.set_process(false)
				game.trail.order(Vector2(640, 382))
				if suffix == "-assist-on-way":
					game.trail_assist.pressed.emit()
				for frame in 24:
					game.trail._process(1.0 / 60.0)
			if stage == "trail" and suffix == "-nearest-clue-on-way-20x9":
				game.trail.set_process(false)
				game.hud.get_node("NearestTrailClue").pressed.emit()
				for frame in 32:
					game.trail._process(1.0 / 60.0)
			if game.arena != null:
				game.arena.set_process(false)
				if stage == "bell_tower" and suffix in ["-ally-refuge-move-20x9", "-ally-refuge-toll-20x9"]:
					var arena := game.arena
					var doran := arena.heroes_by_id["doran"]
					var keeper := arena.foes[0]
					doran.at = Vector2(647, 315)
					doran.attack_wait = 60.0
					keeper.at = Vector2(693, 338)
					arena.heroes[0].at = Vector2(352, 493)
					arena.heroes[1].at = Vector2(664, 444)
					arena.heroes[2].at = Vector2(950, 457)
					arena.bell.wait = 0.0
					arena._step_bell(1.0 / 60.0)
					for _step in (104 if suffix == "-ally-refuge-move-20x9" else 190):
						arena._hero_turn(doran, 3, 1.0 / 60.0)
						arena._step_bell(1.0 / 60.0)
						if arena.bell.charge_left == 0.0:
							break
					arena.queue_redraw()
				if stage == "forest" and suffix in ["-opening-lesson", "-opening-frost"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(480, 456)
					arena.heroes[2].at = Vector2(426, 491)
					arena.foes[0].at = Vector2(656, 440)
					if suffix == "-opening-frost":
						arena.select(2)
						arena.quick_cast(0)
						arena.foes[0].tick(0.21)
						arena._age_effects(0.21)
					arena.queue_redraw()
				if suffix == "-regional-enemy-20x9" and stage in ["forest", "canal", "beacon_platform"]:
					var arena := game.arena
					var slot := 2
					if stage == "forest":
						arena.wave = 2
						arena._spawn_wave()
					elif stage == "beacon_platform":
						slot = 1
					var enemy := arena.foes[slot]
					enemy.at = Vector2(780, 474)
					var hero := arena.heroes[arena.focus]
					hero.at = enemy.at - Vector2(88, 24)
					if stage == "canal":
						hero.at.x -= 96
						enemy.attacks = 1
					enemy.attack_wait = 0.0
					arena._enemy_turn(enemy, 1.0 / 60.0)
					arena.queue_redraw()
				if stage in ["memory_nave", "void_gate"] and suffix.begins_with("-hymn-route"):
					var arena := game.arena
					var yuna := arena.heroes_by_id["yuna"]
					var lead := arena.heroes[0]
					lead.at = Vector2(414, 485)
					lead.hp -= 39
					yuna.at = Vector2(711, 478)
					arena.select(arena.heroes.find(yuna))
					arena.cast(0, Vector2(632, 429))
					arena.select(0)
					if arena.is_nave:
						lead.mute_left = Arena.SILENCE_SECONDS
						game._refresh_battle()
						game.hymn_route_button.pressed.emit()
						for frame in 18:
							arena.step(1.0 / 60.0)
					else:
						arena._deal(arena.foes[0], arena.foes[0].max_hp)
						arena._age_effects(0.65)
				if stage == "canal" and suffix == "-seal-move-20x9":
					var arena := game.arena
					var lead := arena.heroes[arena.focus]
					lead.at = Vector2(637, 449)
					game.canal_seal_button.pressed.emit()
					for frame in 16:
						arena.step(1.0 / 60.0)
				if stage == "forest" and suffix == "-move-destination":
					var arena := game.arena
					var lead := arena.heroes[arena.focus]
					lead.at = Vector2(398, 440)
					arena.order(Vector2(680, 510))
					arena._hero_turn(lead, arena.focus, 0.22)
					arena.queue_redraw()
				if stage == "forest" and suffix == "-short-press-aim-20x9":
					var arena := game.arena
					arena.select(2)
					arena.heroes[0].at = Vector2(550, 492)
					arena.heroes[1].at = Vector2(362, 394)
					arena.heroes[2].at = Vector2(470, 442)
					arena.heroes[3].at = Vector2(464, 520)
					arena.foes[0].at = Vector2(664, 407)
					arena.foes[1].at = Vector2(990, 367)
					arena.order_attack(arena.foes[1])
					game.skill_buttons[0].pressed.emit()
					arena.queue_redraw()
				if stage == "forest" and suffix == "-quick-heal-20x9":
					var arena := game.arena
					arena.select(3)
					arena.heroes[0].at = Vector2(636, 412)
					arena.heroes[0].hp = 29
					arena.heroes[1].at = Vector2(721, 459)
					arena.heroes[1].hp = 69
					arena.heroes[2].at = Vector2(309, 477)
					arena.heroes[3].at = Vector2(430, 450)
					game.skill_buttons[1].pressed.emit()
					arena._age_effects(0.19)
					arena.queue_redraw()
				if stage == "memory_nave" and suffix == "-party-impact":
					var arena := game.arena
					arena.heroes[0].at = Vector2(522, 431)
					arena.heroes[1].at = Vector2(370, 420)
					arena.heroes[2].at = Vector2(625, 449)
					arena.heroes[3].at = Vector2(437, 500)
					var sentinel := arena.foes[0]
					sentinel.at = Vector2(780, 390)
					sentinel.warning_at = Vector2(594, 428)
					sentinel.warning_radius = 134.0
					sentinel.warning_total = 1.85
					sentinel.warning = 1.2
					sentinel.warning_mutes = true
				if stage == "memory_nave" and suffix in ["-support-card-aim-20x9", "-support-card-drag-20x9"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(671, 406)
					arena.heroes[1].at = Vector2(491, 435)
					arena.heroes[2].at = Vector2(920, 526)
					arena.heroes[3].at = Vector2(498, 516)
					arena.heroes[0].hp = 48
					if suffix == "-support-card-aim-20x9":
						arena.preview(0)
					else:
						var press := InputEventScreenTouch.new()
						press.position = root.get_final_transform() * game.skill_buttons[0].get_global_rect().get_center()
						press.pressed = true
						Input.parse_input_event(press)
						Input.flush_buffered_events()
						game.held_at -= 500
						game._arm_skill_hold()
						var drag := InputEventScreenDrag.new()
						drag.position = root.get_final_transform() * game.party_buttons[0].get_global_rect().get_center()
						Input.parse_input_event(drag)
						Input.flush_buffered_events()
						if not arena.aim_cursor.is_equal_approx(arena.heroes[0].at):
							printerr("FAIL support card drag did not preview the ally")
							quit(1)
							return
					arena.queue_redraw()
				if stage == "memory_nave" and suffix in ["-skill-aim", "-skill-button-drag-20x9"]:
					game.arena.heroes[1].at = Vector2(420, 398)
					game.arena.heroes[0].at = Vector2(627, 454)
					game.arena.heroes[2].at = Vector2(547, 382)
					game.arena.heroes[3].at = Vector2(412, 497)
					if suffix == "-skill-aim":
						game.arena.preview(0)
						game.arena.aim_cursor = Vector2(567, 428)
					else:
						var resting := InputEventScreenTouch.new()
						resting.position = root.get_final_transform() * Vector2(80, 62)
						resting.pressed = true
						Input.parse_input_event(resting)
						Input.flush_buffered_events()
						var press := InputEventScreenTouch.new()
						press.index = 3
						press.position = root.get_final_transform() * game.skill_buttons[0].get_global_rect().get_center()
						press.pressed = true
						Input.parse_input_event(press)
						Input.flush_buffered_events()
						game.held_at -= 500
						game._process(0.0)
						var drag := InputEventScreenDrag.new()
						drag.index = press.index
						drag.position = root.get_final_transform() * Vector2(567, 428)
						Input.parse_input_event(drag)
						Input.flush_buffered_events()
						if not game.arena.aim_cursor.is_equal_approx(Vector2(567, 428)):
							printerr("FAIL second touch did not aim from skill button")
							quit(1)
							return
				if stage == "void_gate" and suffix in ["-skill-aim-20x9", "-skill-aim-invalid-20x9"]:
					game.arena.select(3)
					game.arena.heroes[3].at = Vector2(510 if suffix == "-skill-aim-invalid-20x9" else 550, 470)
					game.arena.foes[0].at = Vector2(798, 421)
					game.arena.foes[1].at = Vector2(830, 484)
					game.arena.preview(0)
					game.arena.aim_cursor = Vector2(803, 445)
				if stage == "memory_nave" and suffix == "-skill-readiness":
					game.arena.heroes_by_id["edda"].cooldowns[0] = 4.0
					game.arena.heroes_by_id["edda"].cooldowns[2] = 2.0
					game.arena.heroes_by_id["doran"].mute_left = 1.8
					game.arena.heroes_by_id["leon"].hp = 58
					game.arena.cast(0)
				if stage == "void_gate" and suffix == "-skill-readiness-20x9":
					game.arena.heroes_by_id["sera"].cooldowns[2] = 2.0
					game.arena.heroes_by_id["edda"].hp = 0
					game.arena.heroes_by_id["edda"].death = 0.8
					game.arena.heroes_by_id["tio"].cooldowns[0] = 4.5
					game.arena.heroes_by_id["tio"].cooldowns[1] = 1.0
				if stage == "void_gate" and suffix in ["-royal", "-shadow"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(590, 454)
					arena.heroes[1].at = Vector2(465, 420)
					arena.heroes[2].at = Vector2(358, 487)
					arena.heroes[3].at = Vector2(527, 493)
					var target := arena.foes[0]
					target.at = Vector2(670, 415)
					arena.select(1)
					if suffix == "-royal":
						arena.cast(2)
					else:
						arena.cast(1, target.at)
						target.warning = 1.1
						target.warning_total = 1.55
						target.warning_radius = 125.0
						target.warning_at = arena.heroes[0].at
					game._refresh_battle()
					game._use_combo()
					arena._age_effects(0.17)
				if stage == "forest" and suffix in ["-pierce-ready", "-pierce"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(492, 413)
					arena.heroes[1].at = Vector2(322, 474)
					arena.heroes[2].at = Vector2(352, 352)
					arena.heroes[3].at = Vector2(438, 523)
					var target := arena.foes[0]
					target.at = Vector2(661, 424)
					arena.select(1)
					arena.cast(1, target.at)
					game._refresh_battle()
					if suffix == "-pierce":
						game._use_combo()
						arena._age_effects(0.17)
				if stage == "memory_nave" and suffix in ["-canticle", "-canticle-20x9"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(506, 465)
					arena.heroes[1].at = Vector2(373, 422)
					arena.heroes[2].at = Vector2(546, 398)
					arena.heroes[3].at = Vector2(617, 482)
					arena.heroes[0].hp -= 39
					arena.heroes[2].hp -= 45
					arena.cast(0, Vector2(474, 431))
					game._refresh_battle()
					game._use_combo()
					arena._age_effects(0.13)
				if stage == "void_gate" and suffix in ["-barrier", "-combo", "-20x9"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(567, 461)
					arena.heroes[1].at = Vector2(420, 395)
					arena.heroes[2].at = Vector2(408, 514)
					arena.heroes[3].at = Vector2(630, 399)
					arena.foes[0].at = Vector2(816, 422)
					arena._deal(arena.foes[0], arena.foes[0].max_hp)
					arena._age_effects(0.45)
					if suffix == "-combo":
						game._use_final_combo()
				if stage == "reunion_crossing" and suffix in ["-support", "-20x9"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(505, 422)
					arena.heroes[1].at = Vector2(427, 479)
					arena.heroes[2].at = Vector2(359, 433)
					arena.heroes[3].at = Vector2(547, 512)
					arena.foes[0].at = Vector2(755, 423)
					arena.heroes[1].hurt(arena.heroes[1].hp)
					arena.heroes[1].death = 0.80
					if suffix == "-support":
						arena.request_support()
						arena._age_effects(0.17)
				if stage == "war_memory" and suffix in [
					"-sweep", "-exposed", "-20x9", "-impact-warning-20x9", "-background-pause-20x9",
					"-move-destination-20x9", "-opening-countdown-20x9"
				]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(518, 481)
					arena.heroes[1].at = Vector2(435, 415)
					arena.heroes[2].at = Vector2(695, 502)
					arena.heroes[3].at = Vector2(655, 400)
					var echo := arena.foes[0]
					echo.at = Vector2(814, 433)
					echo.attack_wait = 0.0
					echo.attacks = 1
					arena._enemy_turn(echo, 0.0)
					echo.warning *= 0.53
					if suffix in ["-exposed", "-opening-countdown-20x9"]:
						arena.heroes[0].at = Vector2(702, 459)
						arena._enemy_turn(echo, echo.warning)
						arena._deal(echo, 40)
					if suffix == "-opening-countdown-20x9":
						arena._age_effects(0.6)
						arena.war_exposed_left = 2.25
						var attacker := arena.foes[1]
						attacker.at = Vector2(785, 510)
						attacker.warning_at = arena.heroes[0].at + Vector2(0, 5)
						attacker.warning = 0.8
						attacker.warning_total = 1.4
						attacker.warning_radius = 98.0
					if suffix == "-move-destination-20x9":
						arena.heroes[2].at = Vector2(756, 512)
						arena.order_attack(echo)
						game._war_evade()
						arena._hero_turn(arena.heroes[0], arena.focus, 0.22)
						arena.queue_redraw()
				if stage == "beacon_platform" and suffix in ["-wave", "-interrupt", "-interrupt-aim-20x9", "-interrupt-result-20x9",
					"-quick-wave-20x9"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(541, 366)
					arena.heroes[1].at = Vector2(513, 484)
					arena.heroes[2].at = Vector2(326, 391)
					arena.heroes[3].at = Vector2(634, 421)
					var guardian := arena.foes[0]
					guardian.at = Vector2(796, 394)
					guardian.attack_wait = 0.0
					guardian.attacks = 1
					arena.foes[1].at = Vector2(924, 496)
					if suffix in ["-interrupt-aim-20x9", "-interrupt-result-20x9"]:
						arena.heroes[1].at = Vector2(526, 457)
						guardian.at = Vector2(760, 410)
						arena.foes[1].at = Vector2(820, 476)
						arena.foes[2].at = Vector2(965, 501)
					arena._enemy_turn(guardian, 0.0)
					guardian.warning *= 0.61
					if suffix == "-quick-wave-20x9":
						arena.order_attack(arena.foes[2])
					if suffix == "-interrupt":
						arena.cast(0, guardian.at)
					if suffix == "-interrupt-result-20x9":
						var guard := arena.foes[1]
						guard.warning = 0.8
						guard.warning_total = 1.2
						guard.warning_at = arena.heroes[3].at
						guard.warning_radius = 74.0
						var archer := arena.foes[2]
						archer.warning = 0.7
						archer.warning_total = 1.3
						archer.warning_at = Vector2(1018, 454)
						archer.warning_radius = 77.0
						arena.cast(0, guardian.at)
						arena._age_effects(0.28)
					if suffix == "-interrupt-aim-20x9":
						arena.preview(0)
						arena.aim_cursor = guardian.at
				if stage == "memory_nave" and suffix in ["-hymn", "-20x9"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(539, 477)
					arena.heroes[0].hp -= 35
					arena.heroes[1].at = Vector2(394, 492)
					arena.heroes[2].at = Vector2(442, 371)
					arena.heroes[3].at = Vector2(602, 407)
					arena.foes[0].at = Vector2(801, 365)
					arena.foes[0].attack_wait = 0.0
					arena.foes[0].attacks = 1
					arena.foes[1].at = Vector2(922, 506)
					arena.cast(0, Vector2(504, 471))
					arena._enemy_turn(arena.foes[0], 0.0)
					arena.foes[0].warning *= 0.60
				if stage == "escort_bridge":
					game.arena.heroes[0].at = Vector2(445, 405)
					game.arena.heroes[1].at = Vector2(370, 494)
					game.arena.heroes[2].at = Vector2(224, 379)
					game.arena.heroes[3].at = Vector2(465, 511)
					if suffix == "-pursuit":
						game.arena.escort.at = Vector2(632, 451)
						for enemy in game.arena.foes:
							enemy.hp = 0
					if suffix == "-wagon-blockers":
						game.arena.escort.at = Vector2(468, 457)
						game.arena.heroes[0].at = Vector2(440, 519)
						game.arena.foes[0].at = Vector2(556, 479)
						game.arena.foes[1].at = Vector2(582, 416)
					if suffix == "-waypoint-blockers-20x9":
						game.arena.escort.at = EscortWagon.ROUTE[1]
						game.arena.foes[0].hp = 0
						game.arena.foes[0].death = 0.8
						game.arena.foes[1].at = Vector2(974, 410)
					if suffix in ["-wagon-impact", "-wagon-impact-20x9"]:
						var arena := game.arena
						arena.escort.at = Vector2(463, 455)
						arena.heroes[0].at = Vector2(512, 516)
						arena.heroes[1].at = Vector2(418, 415) if suffix == "-wagon-impact-20x9" else Vector2(292, 432)
						var attacker := arena.foes[0]
						attacker.at = Vector2(589, 407)
						attacker.warning_at = arena.escort.at
						attacker.warning = 0.9
						attacker.warning_total = 1.6
						attacker.warning_radius = 106.0
					if suffix in ["-impact-sources-20x9", "-warning-attack-aim-20x9"]:
						var arena := game.arena
						var focus := 2 if suffix == "-warning-attack-aim-20x9" else 1
						arena.escort.at = Vector2(435, 455)
						arena.heroes[0].at = Vector2(376, 504)
						arena.heroes[focus].at = Vector2(690, 421)
						arena.heroes[3].at = Vector2(540, 504)
						var guard := arena.foes[0]
						guard.at = Vector2(554, 454)
						guard.warning_at = arena.escort.at
						guard.warning = 1.2
						guard.warning_total = 1.6
						guard.warning_radius = 96.0
						var archer := arena.foes[1]
						archer.at = Vector2(815, 373)
						archer.warning_at = arena.heroes[focus].at
						archer.warning = 0.62
						archer.warning_total = 1.2
						archer.warning_radius = 90.0
						if suffix == "-warning-attack-aim-20x9":
							arena.select(focus)
							arena.preview(0)
					game.arena.step(1.0 / 60.0)
				if stage == "bell_tower" and not suffix.begins_with("-ally-refuge-"):
					game.arena.heroes[1].at = Vector2(347, 464)
					game.arena.heroes[0].at = Vector2(574, 405)
					game.arena.bell.wait = 0.0
					game.arena.step(1.0 / 60.0)
					if suffix == "-party-impact-20x9":
						game.arena.heroes[3].at = BellAttack.LIGHTS[1] + Vector2(54, 10)
						game.arena.bell.charge_left = 1.8
					if suffix == "-impact-warning-20x9":
						game.arena.select(0)
						game.arena.bell.charge_left = 2.0
					if suffix == "-speed-shortcut-20x9":
						game.arena.select(0)
						game.arena.bell.charge_left = 1.5
						game.battle_speed_button.pressed.emit()
					if suffix == "-boss-target-20x9":
						game.arena.foes[0].at = Vector2(790, 421)
						game.arena.foes[1].at = Vector2(843, 460)
						game.arena.foes[2].at = Vector2(1015, 358)
						var target := game.hud.get_node("BossTarget") as Button
						for down in [true, false]:
							var event := InputEventScreenTouch.new()
							event.position = target.get_global_rect().get_center()
							event.pressed = down
							root.push_input(event, true)
						game.arena.queue_redraw()
					if suffix == "-quick-interrupt-20x9":
						var arena := game.arena
						arena.select(2)
						arena.heroes[0].at = Vector2(393, 361)
						arena.heroes[1].at = Vector2(346, 453)
						arena.heroes[2].at = Vector2(452, 434)
						arena.heroes[3].at = Vector2(473, 513)
						arena.foes[0].at = Vector2(749, 391)
						arena.foes[1].at = Vector2(565, 496)
						arena.foes[2].at = Vector2(989, 382)
						game.skill_buttons[0].pressed.emit()
						arena._age_effects(0.18)
						arena.queue_redraw()
					if suffix in ["-boss-attack-aim-20x9", "-boss-attack-drag-20x9"]:
						var arena := game.arena
						arena.select(2)
						arena.heroes[0].at = Vector2(573, 498)
						arena.heroes[1].at = Vector2(346, 453)
						arena.heroes[2].at = Vector2(515, 429)
						arena.heroes[3].at = Vector2(403, 498)
						arena.foes[0].at = Vector2(790, 406)
						arena.foes[1].at = Vector2(817, 492)
						arena.foes[2].at = Vector2(1015, 358)
						if suffix == "-boss-attack-aim-20x9":
							arena.preview(0)
							game.cue_timeout = 0.0
						else:
							var press := InputEventScreenTouch.new()
							press.position = root.get_final_transform() * game.skill_buttons[0].get_global_rect().get_center()
							press.pressed = true
							Input.parse_input_event(press)
							Input.flush_buffered_events()
							game.held_at -= 500
							game._arm_skill_hold()
							var drag := InputEventScreenDrag.new()
							drag.position = root.get_final_transform() * game.boss_target_button.get_global_rect().get_center()
							Input.parse_input_event(drag)
							Input.flush_buffered_events()
							if arena.aim_enemy != arena.boss_unit():
								printerr("FAIL boss drag did not preview the boss")
								quit(1)
								return
						arena.queue_redraw()
					if suffix == "-interrupt-aim":
						var arena := game.arena
						arena.select(2)
						arena.heroes[2].at = Vector2(587, 470)
						arena.foes[0].at = Vector2(839, 422)
						arena.bell.charge_left = 2.4
						arena.preview(0)
						arena.aim_cursor = arena.foes[0].at
					if suffix.begins_with("-refuge-"):
						game.arena.select(0)
						game._refresh_battle()
						if suffix == "-refuge-move-20x9":
							game.arena.heroes[1].at = Vector2(670, 488)
							game.arena.heroes[2].at = Vector2(470, 520)
							game.arena.heroes[3].at = Vector2(474, 390)
							game.bell_refuge_button.pressed.emit()
							for frame in 18:
								game.arena.step(1.0 / 60.0)
					if suffix == "-background-pause":
						game.arena.select(0)
						game.arena.bell.charge_left = 1.6
					if suffix == "-toll":
						game.arena.bell.charge_left = 0.001
						game.arena.step(1.0 / 60.0)
				if stage == "forest" and suffix in ["-impact-warning", "-warning-target"]:
					var arena := game.arena
					arena.heroes[0].at = Vector2(585, 425)
					var scout := arena.foes[1] if suffix == "-warning-target" else arena.foes[0]
					scout.at = arena.heroes[0].at + Vector2(float(scout.info.reach) * 0.9, 0)
					scout.attack_wait = 0.0
					arena._enemy_turn(scout, 0.0)
					if suffix == "-warning-target":
						arena.foes[0].at = Vector2(936, 374)
						game._refresh_battle()
						var target := game.impact_warning.get_node("TargetEnemy") as Button
						for down in [true, false]:
							var event := InputEventMouseButton.new()
							event.button_index = MOUSE_BUTTON_LEFT
							event.pressed = down
							event.position = target.get_global_rect().get_center()
							root.push_input(event, true)
					arena.queue_redraw()
				if stage == "forest" and suffix == "-directions":
					var headings := [Vector2(80, -45), Vector2(80, 45), Vector2(-80, 45), Vector2(-80, -45)]
					var origins := [Vector2(415, 395), Vector2(551, 498), Vector2(312, 510), Vector2(650, 404)]
					for i in game.arena.heroes.size():
						var unit := game.arena.heroes[i]
						unit.at = origins[i]
						unit.walk(unit.at + headings[i], float(unit.info.speed), 0.15)
				if stage == "forest" and suffix == "-foes":
					var scout := game.arena.foes[0]
					scout.walk(scout.at + Vector2(-76, -40), 129.0, 0.10)
					var archer := game.arena.foes[1]
					archer.look_toward(Vector2(-70, -49))
					game.arena._deal(archer, 12)
				if stage == "boss" and suffix == "-ground-drag-20x9":
					var arena := game.arena
					var lead := arena.heroes[0]
					var boss := arena.foes[0]
					lead.at = Vector2(596, 460)
					arena.heroes[1].at = Vector2(392, 394)
					arena.heroes[2].at = Vector2(446, 504)
					arena.heroes[3].at = Vector2(691, 422)
					boss.at = Vector2(790, 442)
					boss.warning = 1.34
					boss.warning_total = 2.1
					boss.warning_at = lead.at
					boss.warning_radius = 157.0
					var finger := InputEventScreenTouch.new()
					finger.position = Vector2(493, 457)
					finger.pressed = true
					root.push_input(finger, true)
					var drag := InputEventScreenDrag.new()
					drag.position = Vector2(315, 478)
					root.push_input(drag, true)
					arena._hero_turn(lead, 0, 0.24)
					arena.queue_redraw()
					finger.position = drag.position
					finger.pressed = false
					root.push_input(finger, true)
				elif stage == "boss" and suffix.begins_with("-opening-"):
					var arena := game.arena
					var boss := arena.foes[0]
					var reattack := suffix == "-opening-counterattack"
					arena.heroes[0].at = Vector2(635, 430 if reattack else 350)
					arena.heroes[1].at = Vector2(385, 345)
					arena.heroes[2].at = Vector2(330, 488)
					arena.heroes[3].at = Vector2(459, 530)
					boss.at = Vector2(805, 430)
					boss.attack_wait = 0.0
					arena._enemy_turn(boss, 1.0 / 60.0)
					if reattack:
						arena.order_attack(boss)
						arena.order(Vector2(390, 430))
						for _step in 78:
							arena.step(1.0 / 60.0)
					else:
						arena._enemy_turn(boss, boss.warning * 0.44)
						if suffix != "-opening-ready":
							arena._enemy_turn(boss, boss.warning)
						if suffix == "-opening-recover":
							boss.tick(0.18)
							arena._age_effects(0.18)
					arena.queue_redraw()
				elif stage == "boss" and not suffix.begins_with("-party-spacing-"):
					game.arena.heroes[0].at = Vector2(620, 390)
					game.arena.heroes[3].at = Vector2(679, 508)
					game.arena.heroes[2].at = Vector2(468, 476)
					game.arena.heroes[1].at = Vector2(530, 320)
					for frame in 65:
						game.arena.step(1.0 / 60.0)
					if suffix == "-impact":
						var boss := game.arena.foes[0]
						for frame in 180:
							if boss.pose_kind() == Unit.Pose.IMPACT:
								break
							game.arena.step(1.0 / 60.0)
				if stage in ["forest", "boss"] and suffix.begins_with("-party-spacing-"):
					for tick in int(suffix.trim_prefix("-party-spacing-")):
						game.arena.step(1.0 / 60.0)
					game._refresh_battle()
				if ((stage == "bell_tower" and suffix in ["-background-pause", "-pause-checkpoint"])
						or (stage == "war_memory" and suffix == "-background-pause-20x9")):
					game._refresh_battle()
					game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			if replay_exit or (stage == "boss" and suffix == "-title-exit-confirm"):
				game._pause()
				game.modal.get_node("SecondaryAction").pressed.emit()
		await create_timer(0.65 if suffix == "-departure" else 0.53).timeout
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var result := image.save_png(directory.path_join(stage + suffix + ".png"))
		if result != OK:
			printerr("FAIL capture: ", stage, " ", result)
			quit(1)
			return
		print("CAPTURE ", stage, " ", image.get_size())
		if stage == "memory_nave" and suffix == "-skill-button-drag-20x9":
			for index in [3, 0]:
				var cancel := InputEventScreenTouch.new()
				cancel.index = index
				cancel.position = root.get_final_transform() * (Vector2(567, 428) if index == 3 else Vector2(80, 62))
				cancel.canceled = true
				Input.parse_input_event(cancel)
				Input.flush_buffered_events()
		if ((stage == "memory_nave" and suffix == "-support-card-drag-20x9")
				or (stage == "bell_tower" and suffix == "-boss-attack-drag-20x9")):
			var target := game.party_buttons[0] if suffix == "-support-card-drag-20x9" else game.boss_target_button
			var cancel := InputEventScreenTouch.new()
			cancel.position = root.get_final_transform() * target.get_global_rect().get_center()
			cancel.canceled = true
			Input.parse_input_event(cancel)
			Input.flush_buffered_events()
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.settings_path)
	game.silence()
	await create_timer(0.2).timeout
	quit()
