extends SceneTree

const ChapterReplay = preload("res://scripts/chapter_replay.gd")
const Game = preload("res://scripts/game.gd")
const HEROES := ["leon", "rian", "edda", "doran"]
const ENEMIES := ["goblin", "archer", "golem"]
const REGIONAL_ENEMIES := ["thorn_hound", "mist_lantern", "astral_scarab"]
const SKILL_SYMBOLS := ["dash", "sweep", "guard", "arrow", "mark", "freeze", "heal", "hymn", "disrupt"]
const VILLAGERS := ["bram", "mira", "orr"]

func _initialize() -> void:
	if "--coastal-harbor" in OS.get_cmdline_user_args():
		var harbor := Image.load_from_file("res://art_source/coastal_expansion/coastal_harbor.png")
		if harbor == null or harbor.is_empty():
			quit(1)
			return
		harbor.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		quit(int(harbor.save_webp("res://assets/backdrops/coastal_harbor.webp", false, 0.94) != OK))
		return
	if "--battle-previews" in OS.get_cmdline_user_args():
		_prepare_battle_previews()
		quit()
		return
	if "--coastal-record-banners" in OS.get_cmdline_user_args():
		quit(int(not _prepare_coastal_record_banners()))
		return
	if "--regional-enemies" in OS.get_cmdline_user_args():
		_prepare_regional_enemies()
		quit()
		return
	if "--skill-icons" in OS.get_cmdline_user_args():
		_prepare_skill_icons()
		quit()
		return
	if "--opening-motion" in OS.get_cmdline_user_args():
		_prepare_opening_motion()
		quit()
		return
	if "--leon-walk" in OS.get_cmdline_user_args():
		_prepare_leon_walk()
		quit()
		return
	if "--party-walk" in OS.get_cmdline_user_args():
		_prepare_party_walk()
		quit()
		return
	if "--leon-combat" in OS.get_cmdline_user_args():
		_prepare_hero_combat("leon")
		quit()
		return
	if "--party-combat" in OS.get_cmdline_user_args():
		for hero in ["rian", "edda"]:
			_prepare_hero_combat(hero)
		quit()
		return
	if "--void-palette" in OS.get_cmdline_user_args():
		_prepare_void_palette()
		quit()
		return
	if "--frost-effect" in OS.get_cmdline_user_args():
		_prepare_frost_effect()
		quit()
		return
	if "--golem-shards" in OS.get_cmdline_user_args():
		_prepare_golem_shards()
		quit()
		return
	for folder in ["assets/sprites", "assets/portraits", "assets/backdrops", "assets/chapter_previews", "assets/ui"]:
		DirAccess.make_dir_recursive_absolute("res://" + folder)
	_prepare_regional_enemies()
	_prepare_skill_icons()
	_prepare_opening_motion()
	_prepare_leon_walk()
	_prepare_party_walk()
	for hero in ["leon", "rian", "edda"]:
		_prepare_hero_combat(hero)
	_prepare_frost_effect()
	_prepare_golem_shards()
	for id in ["title", "village", "forest", "trail", "ruins", "letter", "beacon", "fog_city", "canal", "city_clear",
		"bell_trail", "bell_tower", "chapter_two_end", "fortress_gate", "escort_bridge", "chapter_three_end",
		"lower_chapel", "memory_nave", "chapter_four_end", "star_observatory", "star_chart", "beacon_platform",
		"chapter_five_end", "joint_archive", "sealed_throne", "war_memory", "chapter_six_end",
		"river_waystation", "mother_record", "reunion_crossing", "chapter_seven_end",
		"forgotten_capital", "void_opening", "void_gate", "eightfold_combo", "new_road", "epilogue", "epilogue_departure"]:
		var art := _source(id)
		art.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		_save(art, "backdrops/" + id + ".webp")
	for chapter in ChapterReplay.CHAPTERS:
		var id: String = chapter[0]
		var preview := _source(id)
		preview.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		_save(preview, "chapter_previews/" + id + ".webp")
	_prepare_battle_previews()
	var heroes := _source("heroes")
	var portraits := _source("portraits")
	var attacks := _source("attacks")
	var motions := _source("stride_hit")
	var motion_bounds := [0, 371, 730, 1085, motions.get_width()]
	for i in HEROES.size():
		var id: String = HEROES[i]
		for row in 2:
			var image := heroes.get_region(Rect2i(i * 384, row * 512, 384, 512))
			_sprite(image, id + ("_walk" if row == 1 else ""), 128, 72, true)
		var half := portraits.get_width() / 2
		var photo := portraits.get_region(Rect2i(i % 2 * half, i / 2 * half, half, half))
		photo.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		_save(photo, "portraits/" + id + ".webp")
		var pose := attacks.get_region(Rect2i(i * 543, 0, 543, attacks.get_height()))
		_sprite(pose, id + "_attack", 152, 72, true)
		for row in 2:
			var motion := motions.get_region(Rect2i(motion_bounds[i], row * 512, motion_bounds[i + 1] - motion_bounds[i], 512))
			_sprite(motion, id + ("_stride" if row == 0 else "_hit"), 128, 72, true)
	var foes := _source("enemies")
	var foe_attacks := _source("enemy_attacks")
	var foe_hits := _source("foe_recoil")
	var enemy_bounds := [0, 438, 863, foes.get_width()]
	var attack_bounds := [0, 734, 1437, foe_attacks.get_width()]
	var hit_bounds := [0, 680, 1354, foe_hits.get_width()]
	for i in ENEMIES.size():
		var visual := foes.get_region(Rect2i(enemy_bounds[i], 0, enemy_bounds[i + 1] - enemy_bounds[i], foes.get_height()))
		_sprite(visual, ENEMIES[i], 225 if i == 2 else 125)
		var pose := foe_attacks.get_region(Rect2i(attack_bounds[i], 0, attack_bounds[i + 1] - attack_bounds[i], foe_attacks.get_height()))
		_sprite(pose, ENEMIES[i] + "_attack", 225 if i == 2 else 150)
		var hit := foe_hits.get_region(Rect2i(hit_bounds[i], 0, hit_bounds[i + 1] - hit_bounds[i], foe_hits.get_height()))
		_sprite(hit, ENEMIES[i] + "_hit", 225 if i == 2 else 128)
	_pose_sheet("rear_walk", HEROES, [0, 149, 297, 446, 600], [0, 131, 265, 400], ["_rear", "_rear_walk", "_rear_stride"])
	_pose_sheet("walk_pass", HEROES, [0, 141, 292, 435, 600], [0, 200, 400], ["_pass", "_rear_pass"])
	_pose_sheet("front_action", HEROES, [0, 143, 298, 439, 600], [0, 210, 400], ["_ready", "_recover"])
	_pose_sheet("rear_action", HEROES, [0, 151, 299, 447, 600], [0, 130, 266, 400], ["_rear_ready", "_rear_attack", "_rear_recover"])
	_pose_sheet("rear_foes", ENEMIES, [0, 199, 387, 600], [0, 191, 400], ["_rear", "_rear_ready"], 168)
	_pose_sheet("foe_impact", ENEMIES, [0, 205, 393, 600], [0, 213, 400], ["_impact", "_rear_attack"])
	_pose_sheet("rear_hit", HEROES, [0, 147, 292, 441, 600], [0, 200], ["_rear_hit"], 168)
	_pose_sheet("foe_steps", ENEMIES, [0, 188, 355, 600], [0, 186, 400], ["_walk", "_stride"])
	_pose_sheet("foe_rear_motion", ENEMIES, [0, 192, 383, 600], [0, 154, 283, 400], ["_rear_walk", "_rear_stride", "_rear_hit"])
	_trim_atlas("sera_walk", [0, 142, 296, 446, 600], [0, 200, 400], [
		["sera", "sera_walk", "sera_stride", "sera_hit"],
		["sera_rear", "sera_rear_walk", "sera_rear_stride", "sera_rear_hit"]
	])
	_trim_atlas("sera_action", [0, 180, 409, 600], [0, 205, 400], [
		["sera_ready", "sera_attack", "sera_recover"], ["sera_rear_ready", "sera_rear_attack", "sera_rear_recover"]
	])
	_trim_atlas("city_npcs", [0, 300, 600], [0, 300], [["rowen", "miren"]])
	_trim_atlas("city_foes", [0, 142, 307, 437, 600], [0, 144, 300], [
		["collector", "collector_attack", "canal_archer", "canal_archer_attack"],
		["collector_rear", "collector_rear_ready", "canal_archer_rear", "canal_archer_rear_ready"]
	])
	_trim_atlas("city_foe_motion", [0, 151, 312, 461, 600], [0, 200, 400], [
		["collector_walk", "collector_hit", "canal_archer_walk", "canal_archer_hit"],
		["collector_rear_walk", "collector_rear_hit", "canal_archer_rear_walk", "canal_archer_rear_hit"]
	])
	_trim_atlas("crest_plates", [0, 201, 399, 600], [0, 200], [["crest_wave", "crest_leaf", "crest_moon"]])
	_trim_atlas("bell_keeper", [0, 174, 365, 600], [0, 193, 400], [
		["bell_keeper", "bell_keeper_attack", "bell_keeper_impact"],
		["bell_keeper_rear", "bell_keeper_rear_ready", "bell_keeper_rear_attack"]
	])
	_trim_atlas("bell_keeper_motion", [0, 304, 600], [0, 197, 400], [
		["bell_keeper_walk", "bell_keeper_hit"], ["bell_keeper_rear_walk", "bell_keeper_rear_hit"]
	])
	_sprite(_source("nia"), "nia", 128, 90, true)
	_trim_atlas("cain_walk", [0, 147, 299, 446, 600], [0, 195, 400], [
		["cain", "cain_walk", "cain_stride", "cain_hit"],
		["cain_rear", "cain_rear_walk", "cain_rear_stride", "cain_rear_hit"]
	], 116)
	_trim_atlas("cain_action", [0, 187, 410, 600], [0, 197, 400], [
		["cain_ready", "cain_attack", "cain_recover"],
		["cain_rear_ready", "cain_rear_attack", "cain_rear_recover"]
	], 172)
	_trim_atlas("fortress_foes", [0, 133, 309, 449, 600], [0, 146, 300], [
		["fortress_guard", "fortress_guard_attack", "fortress_archer", "fortress_archer_attack"],
		["fortress_guard_rear", "fortress_guard_rear_ready", "fortress_archer_rear", "fortress_archer_rear_ready"]
	])
	_trim_atlas("fortress_foe_motion", [0, 153, 307, 456, 600], [0, 193, 400], [
		["fortress_guard_walk", "fortress_guard_hit", "fortress_archer_walk", "fortress_archer_hit"],
		["fortress_guard_rear_walk", "fortress_guard_rear_hit", "fortress_archer_rear_walk", "fortress_archer_rear_hit"]
	])
	_trim_atlas("yuna_walk", [0, 143, 290, 446, 600], [0, 198, 400], [
		["yuna", "yuna_walk", "yuna_stride", "yuna_hit"],
		["yuna_rear", "yuna_rear_walk", "yuna_rear_stride", "yuna_rear_hit"]
	], 172)
	_trim_atlas("yuna_action", [0, 182, 390, 600], [0, 198, 400], [
		["yuna_ready", "yuna_attack", "yuna_recover"],
		["yuna_rear_ready", "yuna_rear_attack", "yuna_rear_recover"]
	], 172)
	_trim_atlas("chapel_foe", [0, 190, 388, 600], [0, 198, 400], [
		["chapel_foe", "chapel_foe_attack", "chapel_foe_impact"],
		["chapel_foe_rear", "chapel_foe_rear_ready", "chapel_foe_rear_attack"]
	], 156)
	_trim_atlas("chapel_foe_motion", [0, 304, 600], [0, 198, 400], [
		["chapel_foe_walk", "chapel_foe_hit"], ["chapel_foe_rear_walk", "chapel_foe_rear_hit"]
	], 156)
	_trim_atlas("tio_walk", [0, 139, 288, 442, 600], [0, 197, 400], [
		["tio", "tio_walk", "tio_stride", "tio_hit"],
		["tio_rear", "tio_rear_walk", "tio_rear_stride", "tio_rear_hit"]
	], 178)
	_trim_atlas("tio_action", [0, 181, 393, 600], [0, 197, 400], [
		["tio_ready", "tio_attack", "tio_recover"],
		["tio_rear_ready", "tio_rear_attack", "tio_rear_recover"]
	], 178)
	_trim_atlas("astral_guardian", [0, 192, 383, 600], [0, 195, 400], [
		["astral_guardian", "astral_guardian_attack", "astral_guardian_impact"],
		["astral_guardian_rear", "astral_guardian_rear_ready", "astral_guardian_rear_attack"]
	], 176)
	_trim_atlas("astral_guardian_motion", [0, 301, 600], [0, 194, 400], [
		["astral_guardian_walk", "astral_guardian_hit"], ["astral_guardian_rear_walk", "astral_guardian_rear_hit"]
	], 176)
	_trim_atlas("archive_records", [0, 300, 600], [0, 300], [["war_ledger", "seal_order"]], 164)
	_trim_atlas("war_echo", [0, 184, 354, 600], [0, 193, 400], [
		["war_echo", "war_echo_attack", "war_echo_impact"],
		["war_echo_rear", "war_echo_rear_ready", "war_echo_rear_attack"]
	], 166)
	_trim_atlas("war_echo_motion", [0, 287, 600], [0, 321, 655], [
		["war_echo_walk", "war_echo_hit"], ["war_echo_rear_walk", "war_echo_rear_hit"]
	], 162)
	_prepare_void_palette()
	_sprite(_source("capital_beacon"), "capital_beacon", 152, 145, true)
	_sprite(_source("waystation_letter"), "waystation_letter", 152, 172, true)
	_sprite(_source("escort_wagon"), "escort_wagon", 172, 90, true)
	_sprite(_source("fortress_standard"), "fortress_standard", 150, 90, true)
	var sera_photo := _source("sera_portrait")
	sera_photo.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	_save(sera_photo, "portraits/sera.webp")
	var cain_photo := _source("cain_portrait")
	cain_photo.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	_save(cain_photo, "portraits/cain.webp")
	var yuna_photo := _source("yuna_portrait")
	yuna_photo.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	_save(yuna_photo, "portraits/yuna.webp")
	var tio_photo := _source("tio_portrait")
	tio_photo.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	_save(tio_photo, "portraits/tio.webp")
	var king_photo := _source("nameless_king")
	king_photo.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	_save(king_photo, "portraits/nameless_king.webp")
	var mother_photo := _source("leon_mother")
	mother_photo.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	_save(mother_photo, "portraits/leon_mother.webp")
	var residents := _source("villagers")
	var resident_bounds := [0, 593, 1198, residents.get_width()]
	for i in VILLAGERS.size():
		var visual := residents.get_region(Rect2i(resident_bounds[i], 0, resident_bounds[i + 1] - resident_bounds[i], residents.get_height()))
		_sprite(visual, VILLAGERS[i], 128)
	var icon := _source("beacon").get_region(Rect2i(310, 10, 520, 520))
	icon.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	_save(icon, "ui/icon.webp")
	quit()

func _prepare_battle_previews() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/battle_previews")
	for entry: String in ChapterReplay.BATTLES:
		var preview := _source("ruins" if entry == "boss" else entry)
		preview.resize(240, 135, Image.INTERPOLATE_LANCZOS)
		_save(preview, "battle_previews/" + entry + ".webp")

func _prepare_coastal_record_banners() -> bool:
	var destination := "res://assets/battle_previews"
	DirAccess.make_dir_recursive_absolute(destination)
	for area: String in Game.COASTAL_BATTLE_REWARDS:
		var source := Image.new()
		var bytes := FileAccess.get_file_as_bytes("res://assets/backdrops/%s.webp" % area)
		if bytes.is_empty() or source.load_webp_from_buffer(bytes) != OK:
			push_error("Could not open coastal battle art: " + area)
			return false
		var width := source.get_width()
		var height := source.get_height()
		# Match the center crop of the original 476 × 50 record banner.
		var strip_top := floori(height * 0.11)
		var strip_height := floori(height * 0.27)
		var banner_height := roundi(width * 50.0 / 476.0)
		var top := strip_top + floori((strip_height - banner_height) * 0.5)
		var banner := source.get_region(Rect2i(0, top, width, banner_height))
		banner.resize(952, 100, Image.INTERPOLATE_LANCZOS)
		if banner.save_webp(Game._coastal_record_banner_path(area), true) != OK:
			push_error("Could not save coastal record banner: " + area)
			return false
	return true

func _source(id: String) -> Image:
	var art := Image.new()
	var bytes := FileAccess.get_file_as_bytes("res://art_source/" + id + ".png")
	assert(art.load_png_from_buffer(bytes) == OK, "Missing original: " + id)
	return art

func _pose_sheet(id: String, members: Array, columns: Array, rows: Array, suffixes: Array, cutoff := 90) -> void:
	var frames := []
	for suffix in suffixes:
		var row := []
		for member in members:
			row.append(member + suffix)
		frames.append(row)
	_trim_atlas(id, columns, rows, frames, cutoff)

func _trim_atlas(id: String, columns: Array, rows: Array, frames: Array, cutoff := 90,
		grade := Callable()) -> void:
	var sheet := _source(id)
	var scale := float(sheet.get_width()) / 600.0
	for row in frames.size():
		for col in frames[row].size():
			var left := maxi(0, roundi((columns[col] - 13.0) * scale))
			var right := mini(sheet.get_width(), roundi((columns[col + 1] + 13.0) * scale))
			var top := maxi(0, roundi(rows[row] * scale))
			var bottom := mini(sheet.get_height(), roundi(rows[row + 1] * scale))
			var cell := sheet.get_region(Rect2i(left, top, right - left, bottom - top))
			var key: String = frames[row][col]
			var height := 225 if key.begins_with("golem") else 152
			_sprite(cell, key, height, cutoff, true, grade)

func _prepare_void_palette() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/sprites")
	var stone := _grade_void_sprite.bind(Color(0.10, 0.17, 0.21), Color("#a7c2e8"))
	var cloth := _grade_void_sprite.bind(Color(0.16, 0.18, 0.17), Color("#c6b9d5"))
	_trim_atlas("void_herald", [0, 177, 335, 600], [0, 197, 400], [
		["void_herald", "void_herald_attack", "void_herald_impact"],
		["void_herald_rear", "void_herald_rear_ready", "void_herald_rear_attack"]
	], 172, cloth)
	_trim_atlas("void_herald_motion", [0, 304, 600], [0, 305, 608], [
		["void_herald_walk", "void_herald_hit"], ["void_herald_rear_walk", "void_herald_rear_hit"]
	], 172, cloth)
	_trim_atlas("void_core", [0, 192, 350, 600], [0, 195, 400], [
		["void_core", "void_core_attack", "void_core_impact"],
		["void_core_rear", "void_core_rear_ready", "void_core_rear_attack"]
	], 188, stone)
	_trim_atlas("void_core_motion", [0, 298, 600], [0, 287, 578], [
		["void_core_walk", "void_core_hit"], ["void_core_rear_walk", "void_core_rear_hit"]
	], 188, stone)

func _grade_void_sprite(sprite: Image, midtone: Color, rim: Color) -> void:
	for y in sprite.get_height():
		for x in sprite.get_width():
			var pixel := sprite.get_pixel(x, y)
			if pixel.a == 0.0:
				continue
			var luminance := pixel.get_luminance()
			var weight := smoothstep(0.045, 0.29, luminance) * (1.0 - smoothstep(0.46, 0.76, luminance))
			var neutral := Color(luminance, luminance, luminance)
			var colored := pixel.lerp(neutral, weight * 0.24) + midtone * weight
			# Light falls from the upper left. Keep the new rim inside the original alpha.
			if pixel.a > 0.82 and (x == 0 or y == 0
					or sprite.get_pixel(x - 1, y).a < 0.3 or sprite.get_pixel(x, y - 1).a < 0.3):
				colored = colored.lerp(rim, 0.22)
			colored.a = pixel.a
			sprite.set_pixel(x, y, colored.clamp())

func _prepare_opening_motion() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/sprites")
	for entry in [
		["leon_return_step", ["leon_pass_alt", "leon_rear_pass_alt"], 152],
		["golem_recovery", ["golem_recover", "golem_rear_recover"], 225]
	]:
		var sheet := _source(entry[0])
		var half := sheet.get_width() / 2
		for index in 2:
			var cell := sheet.get_region(Rect2i(half * index, 0, half, sheet.get_height()))
			_sprite(cell, entry[1][index], entry[2], 100, true)

func _prepare_leon_walk() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/sprites")
	var first := _source("leon_walk_settle_one")
	var second := _source("leon_walk_settle_two")
	var first_cell := first.get_size() / 2
	var second_cell := Vector2i(second.get_width() / 2, second.get_height())
	for angle in 2:
		var id := "leon" if angle == 0 else "leon_rear"
		var first_pose := first.get_region(Rect2i(Vector2i(0, angle * first_cell.y), first_cell))
		var second_pose := second.get_region(Rect2i(Vector2i(angle * second_cell.x, 0), second_cell))
		if angle == 0:
			_sprite(first_pose, id + "_settle_one", 152, 100, true)
			_sprite(second_pose, id + "_settle_two", 152, 100, true)
		else:
			# Match the established rear silhouette and keep the head from snapping sideways.
			var first_cut := _sprite_shape(first_pose, id + "_settle_one", 100, true)
			first_cut.resize(121, 152, Image.INTERPOLATE_LANCZOS)
			_save(first_cut, "sprites/" + id + "_settle_one.png")
			var second_cut := _sprite_shape(second_pose, id + "_settle_two", 100, true)
			second_cut.resize(124, 152, Image.INTERPOLATE_LANCZOS)
			var aligned := Image.create_empty(138, 152, false, Image.FORMAT_RGBA8)
			aligned.blit_rect(second_cut, Rect2i(Vector2i.ZERO, second_cut.get_size()), Vector2i.ZERO)
			_save(aligned, "sprites/" + id + "_settle_two.png")

func _prepare_party_walk() -> void:
	for hero in ["rian", "edda"]:
		_prepare_hero_poses(hero, hero + "_walk_transitions", ["_settle_one", "_pass_alt", "_settle_two"])

func _prepare_hero_combat(hero: String) -> void:
	_prepare_hero_poses(hero, hero + "_combat_transitions", ["_attack_release", "_attack_follow", "_hit_settle"])

func _prepare_hero_poses(hero: String, source: String, suffixes: Array[String]) -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/sprites")
	var sheet := _source(source)
	var cell := Vector2i(sheet.get_width() / suffixes.size(), sheet.get_height() / 2)
	for angle in 2:
		var id := hero if angle == 0 else hero + "_rear"
		for phase in suffixes.size():
			var bounds := Rect2i(Vector2i(phase * cell.x, angle * cell.y), cell)
			_sprite(sheet.get_region(bounds), id + suffixes[phase], 152, 100, true)

func _prepare_skill_icons() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui/skills")
	var sheet := _source("skill_symbols")
	var cell := sheet.get_size() / 3
	for index in SKILL_SYMBOLS.size():
		var key: String = SKILL_SYMBOLS[index]
		var offset := Vector2i(index % 3, index / 3) * cell
		var cut := _sprite_shape(sheet.get_region(Rect2i(offset, cell)), key, 80, false)
		var ratio := 60.0 / maxi(cut.get_width(), cut.get_height())
		var size := Vector2i((Vector2(cut.get_size()) * ratio).round())
		cut.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		var icon := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		icon.blit_rect(cut, Rect2i(Vector2i.ZERO, size), (Vector2i(64, 64) - size) / 2)
		_save(icon, "ui/skills/" + key + ".png")

func _prepare_frost_effect() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/effects")
	var cut := _sprite_shape(_source("frost_footing"), "frost_footing", 28, false)
	var width := 208
	cut.resize(width, roundi(float(cut.get_height()) * width / cut.get_width()), Image.INTERPOLATE_LANCZOS)
	_save(cut, "effects/frost_footing.png")

func _prepare_golem_shards() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/effects")
	var sheet := _source("golem_armor_shards")
	var cell := sheet.get_size() / 2
	for index in 4:
		var offset := Vector2i(index % 2, index / 2) * cell
		var name := "golem_shard_%d" % (index + 1)
		var cut := _sprite_shape(sheet.get_region(Rect2i(offset, cell)), name, 45, true)
		var size := Vector2i((Vector2(cut.get_size()) * (64.0 / maxi(cut.get_width(), cut.get_height()))).round())
		cut.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		_save(cut, "effects/" + name + ".png")

func _prepare_regional_enemies() -> void:
	var walking := _source("regional_foe_walk")
	var walk_cell := Vector2i(walking.get_width() / 3, walking.get_height() / 2)
	var suffixes := ["", "_attack", "_impact", "_recover", "_walk", "_stride"]
	for column in REGIONAL_ENEMIES.size():
		var id: String = REGIONAL_ENEMIES[column]
		var sheet := _source(id)
		var cell := sheet.get_size() / 2
		var frames: Array[Image] = []
		for index in 4:
			var origin := Vector2i(index % 2, index / 2) * cell
			frames.append(_sprite_shape(sheet.get_region(Rect2i(origin, cell)), id + suffixes[index], 100, true))
		for row in 2:
			var origin := Vector2i(column, row) * walk_cell
			frames.append(_sprite_shape(walking.get_region(Rect2i(origin, walk_cell)), id + suffixes[row + 4], 235, true))
		var attack_scale := 144.0 / frames[0].get_height()
		var walk_scale := 288.0 / (frames[4].get_height() + frames[5].get_height())
		var frame_size := Vector2i.ZERO
		for index in frames.size():
			var frame := frames[index]
			var size := Vector2i((Vector2(frame.get_size()) * (attack_scale if index < 4 else walk_scale)).round())
			frame.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			frame_size = frame_size.max(size)
		# The battle renderer anchors sprite canvases at the feet, even when a pose crouches.
		for index in frames.size():
			var frame := frames[index]
			var canvas := Image.create_empty(frame_size.x, frame_size.y, false, Image.FORMAT_RGBA8)
			var origin := Vector2i((frame_size.x - frame.get_width()) / 2, frame_size.y - frame.get_height())
			canvas.blit_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), origin)
			_save(canvas, "sprites/" + id + suffixes[index] + ".png")

func _sprite(art: Image, id: String, height: int, cutoff := 72, isolate := false,
		grade := Callable()) -> void:
	var cut := _sprite_shape(art, id, cutoff, isolate)
	cut.resize(roundi(float(cut.get_width()) * height / cut.get_height()), height, Image.INTERPOLATE_LANCZOS)
	if grade.is_valid():
		grade.call(cut)
	_save(cut, "sprites/" + id + ".png")

func _sprite_shape(art: Image, id: String, cutoff: int, isolate: bool) -> Image:
	art.convert(Image.FORMAT_RGBA8)
	var pixels := art.get_data()
	for index in range(0, pixels.size(), 4):
		if pixels[index + 3] < cutoff:
			pixels[index + 3] = 0
	if isolate:
		pixels = _main_shape(pixels, art.get_width(), art.get_height())
	art = Image.create_from_data(art.get_width(), art.get_height(), false, Image.FORMAT_RGBA8, pixels)
	var bounds := art.get_used_rect()
	assert(bounds.size.x > 0 and bounds.size.y > 0, "Empty sprite: " + id)
	return art.get_region(bounds)

# Isolate the central figure when a weapon extends into an adjacent column's margin.
func _main_shape(pixels: PackedByteArray, width: int, height: int) -> PackedByteArray:
	var marks := PackedInt32Array()
	marks.resize(width * height)
	var best_size := 0
	var main_group := 0
	var group := 0
	for start in marks.size():
		if marks[start] != 0 or pixels[start * 4 + 3] == 0:
			continue
		group += 1
		var pending := PackedInt32Array([start])
		marks[start] = group
		var next := 0
		while next < pending.size():
			var pixel := pending[next]
			next += 1
			var x := pixel % width
			var y := pixel / width
			for row in range(maxi(0, y - 1), mini(height, y + 2)):
				for col in range(maxi(0, x - 1), mini(width, x + 2)):
					var neighbour := row * width + col
					if marks[neighbour] == 0 and pixels[neighbour * 4 + 3] > 0:
						marks[neighbour] = group
						pending.append(neighbour)
		if pending.size() > best_size:
			best_size = pending.size()
			main_group = group
	for index in marks.size():
		if marks[index] != main_group:
			pixels[index * 4 + 3] = 0
	return pixels

func _save(art: Image, file: String) -> void:
	var path := "res://assets/" + file
	var result := art.save_webp(path, true, 0.89) if file.ends_with(".webp") else art.save_png(path)
	assert(result == OK, "Unable to write: " + path)
