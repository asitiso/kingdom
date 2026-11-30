extends SceneTree

const Unit = preload("res://scripts/unit.gd")
const Equipment = preload("res://scripts/equipment.gd")
const UI = preload("res://scripts/ui.gd")
const SOURCE := "res://art_source/coastal_expansion/"
const OUTPUT := "res://docs/screenshots/coastal-expansion/"
const POSE_NAMES := ["idle", "brace", "launch", "contact", "brake", "recover"]
const RUNNER_CANVAS := Vector2i(196, 152)
const DUST_CANVAS := Vector2i(140, 48)
const RUNNER_START := Vector2(942, 428)
const RUNNER_END := Vector2(530, 428)

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if "--tide-assets" in arguments:
		call_deferred("_prepare_tide_assets")
	elif "--lookout-assets" in arguments:
		call_deferred("_prepare_lookout_assets")
	elif "--ferry-assets" in arguments:
		call_deferred("_prepare_ferry_assets")
	elif "--post-assets" in arguments:
		call_deferred("_prepare_post_assets")
	elif "--equipment-workshop" in arguments:
		call_deferred("_preview_workshop", "--capture" in arguments)
	elif "--starter-equipment-icons" in arguments:
		call_deferred("_preview_equipment", ["courier_sword", "royal_shield"], "starter-equipment-icons")
	elif "--supply-icons" in arguments:
		call_deferred("_preview_equipment", ["bandage", "oil"], "supply-icons", SOURCE + "supplies/",
			preload("res://scripts/arena.gd").COASTAL_SUPPLIES)
	else:
		call_deferred("_preview_equipment" if "--equipment-icons" in arguments else "_preview")

func _prepare_tide_assets() -> void:
	var background := Image.load_from_file(SOURCE + "tide_corridor.png")
	var watcher := _extract(SOURCE + "tide_watcher.png", Vector2i(2, 2), Vector2i(196, 152),
		148.0, false, PackedFloat32Array([0.53, 0.55, 0.54, 0.54]))
	var lamp := _extract(SOURCE + "tide_lamp.png", Vector2i.ONE, Vector2i(128, 128), 125.0)
	if background == null or background.is_empty() or watcher.size() != 4 or lamp.size() != 1:
		push_error("Could not prepare tidal corridor art.")
		quit(1)
		return
	background.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	var result := background.save_webp("res://assets/backdrops/tide_corridor.webp", false, 0.94)
	result |= _save_enemy_poses("tide_watcher", watcher)
	result |= lamp[0].save_png("res://assets/sprites/tide_lamp.png")
	if result == OK:
		print("Prepared the tide corridor backdrop, watcher poses and lamp.")
	quit(int(result != OK))

func _prepare_lookout_assets() -> void:
	var background := Image.load_from_file(SOURCE + "sluice_lookout.png")
	var guard := _extract(SOURCE + "sluice_guard.png", Vector2i(2, 2), Vector2i(204, 152), 148.0,
		false, PackedFloat32Array([0.62, 0.54, 0.56, 0.60]))
	if background == null or background.is_empty() or guard.size() != 4:
		push_error("Could not prepare sluice lookout art.")
		quit(1)
		return
	background.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	var result := background.save_webp("res://assets/backdrops/sluice_lookout.webp", false, 0.94)
	result |= _save_enemy_poses("sluice_guard", guard)
	if result == OK:
		print("Prepared the sluice lookout and four shield guard poses.")
	quit(int(result != OK))

func _save_enemy_poses(id: String, poses: Array[Image]) -> int:
	var result := OK
	var suffixes := ["", "_attack", "_impact", "_recover"]
	for index in poses.size():
		result |= poses[index].save_png("res://assets/sprites/%s%s.png" % [id, suffixes[index]])
	return result

func _prepare_ferry_assets() -> void:
	var keeper := _extract(SOURCE + "ferry_keeper.png", Vector2i(2, 2), Vector2i(300, 250),
		204.0, false, PackedFloat32Array([0.55, 0.58, 0.57, 0.62]))
	var emblem := Image.load_from_file(SOURCE + "sluice_seal.png")
	if keeper.size() != 4 or emblem == null or emblem.is_empty() or not emblem.detect_alpha():
		push_error("Could not prepare the keeper or relic.")
		quit(1)
		return
	emblem = _without_alpha_haze(emblem)
	emblem = emblem.get_region(emblem.get_used_rect())
	var edge := maxi(emblem.get_width(), emblem.get_height())
	var size := Vector2i((Vector2(emblem.get_size()) * 98.0 / edge).round())
	emblem.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var icon := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	icon.blit_rect(emblem, Rect2i(Vector2i.ZERO, size), (icon.get_size() - size) / 2)
	var result := icon.save_png("res://assets/ui/equipment/sluice_seal.png")
	result |= _save_enemy_poses("ferry_keeper", keeper)
	for id in ["last_ferry", "coastal_delivery"]:
		var background := Image.load_from_file(SOURCE + id + ".png")
		if background == null or background.is_empty():
			push_error("Missing coastal backdrop " + id)
			quit(1)
			return
		background.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		result |= background.save_webp("res://assets/backdrops/%s.webp" % id, false, 0.94)
	if result == OK:
		print("Prepared the final ferry, keeper, relic and delivery artwork.")
	quit(int(result != OK))

func _prepare_post_assets() -> void:
	var background := Image.load_from_file(SOURCE + "far_shore_post.png")
	if background == null or background.is_empty():
		push_error("Missing the far shore post office background.")
		quit(1)
		return
	background.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	var result := background.save_webp("res://assets/backdrops/far_shore_post.webp", false, 0.94)
	for id in ["coastal_mare", "coastal_toren"]:
		var pose := _extract(SOURCE + id + ".png", Vector2i.ONE, Vector2i(128, 152), 150.0)
		if pose.size() != 1:
			push_error("Could not prepare the resident " + id)
			quit(1)
			return
		result |= pose[0].save_png("res://assets/sprites/%s.png" % id)
	if result == OK:
		print("Prepared the far shore post office and both residents.")
	quit(int(result != OK))

func _preview_workshop(capture: bool) -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	var checkpoint := "user://equipment-workshop-%d.cfg" % OS.get_process_id()
	game.save_path = checkpoint
	game.settings_path = checkpoint + "-settings.cfg"
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	game.tree_exiting.connect(func() -> void:
		for path in [checkpoint, checkpoint + "-settings.cfg"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path))
	game.go("epilogue", false, 0, false)
	var backdrop: TextureRect = game.page.get_node("SceneBackdrop")
	backdrop.texture = ImageTexture.create_from_image(Image.load_from_file(SOURCE + "preview/windbreak_dyke.webp"))
	var begin := func(state: Dictionary) -> Dictionary:
		return Equipment.grant_reward(Equipment.grant_reward(state, "coastal_arrival"), "dyke_clear")
	if game._commit_equipment(begin) != OK:
		quit(1)
		return
	UI.button(game.hud, Rect2(110, 110, 260, 66), "전리품", game._open_equipment.bind("dyke_clear"))
	UI.button(game.hud, Rect2(110, 189, 260, 66), "우편항 작업대", game._open_equipment)
	game._open_equipment("dyke_clear")
	if not capture:
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	await create_timer(0.65).timeout
	var panel: Control = game.modal.get_node("EquipmentScreen")
	_click_equipment_button(panel.find_child("guard_shield", true, false))
	if not await _capture_equipment_screen("equipment-reward"):
		quit(1)
		return
	_click_equipment_button(panel.find_child("Equip", true, false))
	if game.equipment_state.equipped.doran.weapon != "guard_shield":
		push_error("The reward did not equip after two inputs.")
		quit(1)
		return
	game._open_equipment()
	panel = game.modal.get_node("EquipmentScreen")
	_click_equipment_button(panel.find_child("dyke_sword", true, false))
	if not await _capture_equipment_screen("equipment-workshop"):
		quit(1)
		return
	game.queue_free()
	await process_frame
	call_deferred("quit")

func _click_equipment_button(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.position = point
		input.pressed = pressed
		root.push_input(input, true)

func _capture_equipment_screen(name: String) -> bool:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	return image.save_png(OUTPUT + "%s-%d.png" % [name, image.get_width()]) == OK

func _preview_equipment(ids := ["dyke_sword", "guard_shield", "opening_charm"], capture := "equipment-icons",
		directory := SOURCE + "equipment/", names := {}) -> void:
	DirAccess.make_dir_recursive_absolute(directory + "preview/")
	var icons: Dictionary[String, Texture2D] = {}
	for id: String in ids:
		var original := Image.load_from_file(directory + id + ".png")
		if original == null or original.is_empty() or not original.detect_alpha():
			push_error("Missing transparent icon for " + id)
			quit(1)
			return
		original = _without_alpha_haze(original)
		var bounds := original.get_used_rect()
		if not bounds.has_area():
			push_error("Empty icon for " + id)
			quit(1)
			return
		var icon := original.get_region(bounds)
		var dimensions := icon.get_size()
		var size := Vector2i((Vector2(dimensions) * 98.0 / maxi(dimensions.x, dimensions.y)).round())
		icon.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		var canvas := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		canvas.blit_rect(icon, Rect2i(Vector2i.ZERO, size), (canvas.get_size() - size) / 2)
		if canvas.save_png(directory + "preview/" + id + ".png") != OK:
			push_error("Could not save the icon for " + id)
			quit(1)
			return
		icons[id] = ImageTexture.create_from_image(canvas)
	print("Prepared %d transparent equipment icons." % icons.size())
	if DisplayServer.get_name() == "headless":
		quit()
		return

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(800, 450)
	var board := Control.new()
	root.add_child(board)
	UI.fill(board, Rect2(0, 0, 800, 450), UI.INK)
	UI.label(board, Rect2(38, 26, 740, 52), "바람이 닿는 주소 · 장비 아이콘 검수", 29, UI.PAPER, true)
	var x := 38
	for id in icons:
		UI.panel(board, Rect2(x, 96, 224, 152), UI.PANEL)
		UI.panel(board, Rect2(x, 262, 224, 152), UI.PAPER)
		for y in [96, 262]:
			var ink := UI.PAPER if y == 96 else UI.INK
			var label: String = names.get(id, Equipment.ITEMS.get(id, {}).get("name", id))
			UI.label(board, Rect2(x + 14, y + 8, 196, 36), label, 21, ink, true)
			UI.texture(board, Rect2(x + 30, y + 64, 40, 40), icons[id], false)
			UI.texture(board, Rect2(x + 123, y + 51, 64, 64), icons[id], false)
			UI.label(board, Rect2(x + 30, y + 116, 55, 26), "40px", 15, ink)
			UI.label(board, Rect2(x + 136, y + 116, 55, 26), "64px", 15, ink)
		x += 250
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var result := root.get_texture().get_image().save_png(OUTPUT + capture + "-800.png")
	quit(int(result != OK))

func _preview() -> void:
	var backdrop := Image.load_from_file(SOURCE + "windbreak_dyke.png")
	var poses := _extract(SOURCE + "dyke_runner_charge.png", Vector2i(3, 2), RUNNER_CANVAS, 152.0)
	var dust := _extract(SOURCE + "limestone_contact.png", Vector2i(4, 1), DUST_CANVAS, 112.0, true)
	if backdrop == null or backdrop.is_empty() or poses.size() != POSE_NAMES.size() or dust.size() != 4:
		push_error("Could not prepare the coastal artwork.")
		quit(1)
		return
	backdrop.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	var candidate_dir := SOURCE + "preview/"
	DirAccess.make_dir_recursive_absolute(candidate_dir)
	var save_result := backdrop.save_webp(candidate_dir + "windbreak_dyke.webp", false, 0.94)
	for index in poses.size():
		save_result |= poses[index].save_png(candidate_dir + "dyke_runner_" + POSE_NAMES[index] + ".png")
	for index in dust.size():
		save_result |= dust[index].save_png(candidate_dir + "limestone_contact_%d.png" % (index + 1))
	if save_result != OK:
		push_error("Could not save prepared images.")
		quit(1)
		return
	print("Prepared a backdrop, %d runner poses and %d dust frames." % [poses.size(), dust.size()])
	if DisplayServer.get_name() == "headless":
		quit()
		return

	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://coastal-art-preview-%d.cfg" % OS.get_process_id()
	game.settings_path = "user://coastal-art-preview-settings-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.music.stop()
	game.music.stream = null
	game.tracks.clear()
	game.go("forest", false, 0, false)
	game.arena.set_process(false)
	var plate: TextureRect = game.page.get_node("SceneBackdrop")
	plate.texture = ImageTexture.create_from_image(backdrop)
	(plate.material as ShaderMaterial).set_shader_parameter("scene_grade", 0)
	for node in game.hud.get_children():
		if node is Label and node.text == "사라진 숲길":
			node.text = "바람막이 제방"
		elif node is Label and node.text == "제1장 · 존재하지 않는 마을":
			node.text = "바람이 닿는 주소 · 아트 검수"
	var runner := Unit.new({"id": "dyke_runner", "name": "제방 달음꾼", "hp": 120, "height": 110, "tint": "#efc477"}, RUNNER_START, false)
	game.arena.foes.assign([runner])
	var lineup := [Vector2(448, 428), Vector2(305, 347), Vector2(310, 488), Vector2(405, 511)]
	for index in game.arena.heroes.size():
		game.arena.heroes[index].at = lineup[index]

	# Stage a fixed warning and contact sequence for visual comparison.
	var warning := Polygon2D.new()
	warning.polygon = PackedVector2Array([Vector2(411, 393), Vector2(950, 393), Vector2(950, 462), Vector2(411, 462)])
	warning.color = Color(0.64, 0.07, 0.12, 0.39)
	var edge := Line2D.new()
	edge.points = warning.polygon
	edge.closed = true
	edge.width = 4
	edge.default_color = Color("#98273c")
	warning.add_child(edge)
	for x in [575, 690, 805]:
		var arrow := Line2D.new()
		arrow.points = PackedVector2Array([Vector2(x + 15, 413), Vector2(x, 428), Vector2(x + 15, 443)])
		arrow.width = 5
		arrow.joint_mode = Line2D.LINE_JOINT_ROUND
		arrow.default_color = Color("#fff0cf")
		warning.add_child(arrow)
	game.page.add_child(warning)
	game.page.move_child(warning, game.arena.get_index())
	var contact := Sprite2D.new()
	contact.texture = ImageTexture.create_from_image(dust[0])
	contact.position = RUNNER_END + Vector2(-10, -DUST_CANVAS.y * 0.5 + 5)
	game.arena.add_child(contact)
	var positions := [RUNNER_START, RUNNER_START, Vector2(798, 428), RUNNER_END, Vector2(500, 428), Vector2(500, 428)]
	var frame_names := POSE_NAMES + ["settled"]
	for index in frame_names.size():
		var pose_index := mini(index, poses.size() - 1)
		runner.front_art[Unit.Pose.IDLE] = ImageTexture.create_from_image(poses[pose_index])
		runner.at = positions[pose_index]
		if index >= 3:
			game.arena.heroes[0].at = Vector2(607, 503)
		warning.visible = index in [1, 2]
		contact.visible = index >= 3
		if contact.visible:
			contact.texture = ImageTexture.create_from_image(dust[index - 3])
		game._notice("붉은 돌진 경로 밖으로 이동하세요." if warning.visible else
			("제방 달음꾼이 자세를 가다듬습니다." if index >= 3 else "제방 달음꾼을 살피세요."))
		game.arena.queue_redraw()
		var hold := 0.65 if index in [0, 1] else 0.10
		await create_timer(hold).timeout
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := OUTPUT + "dyke-%d-%s.png" % [image.get_width(), frame_names[index]]
		if image.save_png(path) != OK:
			push_error("Could not capture " + path)
			quit(1)
			return
	for filename in [game.save_path, game.settings_path]:
		if FileAccess.file_exists(filename):
			DirAccess.remove_absolute(filename)
	game.queue_free()
	await process_frame
	await process_frame
	call_deferred("quit")

func _extract(path: String, grid: Vector2i, canvas: Vector2i, first_frame_size: float, by_width := false,
		foot_anchors := PackedFloat32Array()) -> Array[Image]:
	var sheet := Image.load_from_file(path)
	var frames: Array[Image] = []
	if sheet == null or sheet.is_empty() or not sheet.detect_alpha():
		return frames
	sheet = _without_alpha_haze(sheet)
	var scale_factor := 1.0
	for row in grid.y:
		for column in grid.x:
			var cell := Vector2i(column, row)
			var start := sheet.get_size() * cell / grid
			var end := sheet.get_size() * (cell + Vector2i.ONE) / grid
			var frame := sheet.get_region(Rect2i(start, end - start))
			var used := frame.get_used_rect()
			if not used.has_area():
				return []
			if frames.is_empty():
				scale_factor = first_frame_size / (used.size.x if by_width else used.size.y)
			var size := Vector2i((Vector2(used.size) * scale_factor).round())
			if size.x > canvas.x or size.y > canvas.y or size.x == 0 or size.y == 0:
				push_error("Frame %s in %s has invalid bounds %s." % [cell, path, size])
				return []
			var x := (canvas.x - size.x) / 2
			if not foot_anchors.is_empty():
				var foot_x := (frame.get_width() * foot_anchors[frames.size()] - used.position.x) * scale_factor
				x = clampi(roundi(canvas.x * 0.5 - foot_x), 0, canvas.x - size.x)
			frame = frame.get_region(used)
			frame.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			var aligned := Image.create_empty(canvas.x, canvas.y, false, Image.FORMAT_RGBA8)
			aligned.blit_rect(frame, Rect2i(Vector2i.ZERO, size), Vector2i(x, canvas.y - size.y))
			frames.append(aligned)
	return frames

func _without_alpha_haze(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var rgba := image.get_data()
	for alpha in range(3, rgba.size(), 4):
		if rgba[alpha] < 128:
			rgba[alpha] = 0
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, rgba)
