extends RefCounted

const Equipment = preload("res://scripts/equipment.gd")
const CoastalPost = preload("res://scripts/coastal_post.gd")
const ChapterTwo = preload("res://scripts/chapter_two.gd")
const ChapterThree = preload("res://scripts/chapter_three.gd")
const ChapterFour = preload("res://scripts/chapter_four.gd")
const ChapterFive = preload("res://scripts/chapter_five.gd")
const ChapterSix = preload("res://scripts/chapter_six.gd")
const ChapterSeven = preload("res://scripts/chapter_seven.gd")
const ChapterEight = preload("res://scripts/chapter_eight.gd")
const LOCATIONS := [
	["제1장 · 존재하지 않는 마을", {
		"village": "황혼의 마을", "forest": "사라진 숲길", "trail": "사라지는 길",
		"boss": "고대의 석조 유적", "beacon": "첫 기억의 봉화"}],
	[ChapterTwo.CAPTION, {
		"fog_city": "안개 도시", "canal": "안개 도시의 운하", "city_clear": "되찾은 통행 장부",
		"city_return": "안개 도시 · 장부 반환", "bell_trail": "옛 종탑 회랑", "bell_tower": "기억 종탑",
		"chapter_two_end": "돌아온 이름들"}],
	[ChapterThree.CAPTION, {
		"fortress_gate": "옛 근위대 성채", "escort_bridge": "성채의 돌다리", "chapter_three_end": "마지막 피난대"}],
	[ChapterFour.CAPTION, {
		"lower_chapel": "아래 성가당", "memory_nave": "기억의 예배실", "chapter_four_end": "다시 함께 부르는 노래"}],
	[ChapterFive.CAPTION, {
		"star_observatory": "별의 천문대", "star_chart": "기억의 나침반", "beacon_platform": "별빛 봉화대",
		"chapter_five_end": "다섯 갈래의 빛"}],
	[ChapterSix.CAPTION, {
		"joint_archive": "공동 기록소", "sealed_throne": "왕좌의 홀", "war_memory": "전쟁의 기억", "chapter_six_end": "갈라진 길"}],
	[ChapterSeven.CAPTION, {
		"river_waystation": "강가의 작은 역참", "mother_record": "어머니의 마지막 편지", "reunion_crossing": "역참의 돌여울",
		"chapter_seven_end": "다시 모인 여덟 동료"}],
	[ChapterEight.CAPTION, {
		"forgotten_capital": "잊혀진 수도", "void_opening": "열린 공허의 문", "void_gate": "공허의 문",
		"new_road": "다시 이어지는 길", "epilogue": "에필로그"}],
	["바람이 닿는 주소", {"coastal_harbor": "바람장 우편항", "windbreak_dyke": "바람막이 제방",
		"tide_corridor": "밀물 회랑", "sluice_lookout": "수문 전망대", "last_ferry": "마지막 나루",
		"coastal_delivery": "두 마을의 답장", "far_shore_post": "건너편 우편소"}]
]
const CLUE_IDS := ["tracks", "rune", "ward"]
const CITY_IDS := ["rowen", "miren", "sera", "returned", "crest"]
const OPENING_BRAM := 0
const OPENING_ORR := 1
const OPENING_FOREST := 2

static func read(path: String) -> String:
	return progress(path).get("stage", "")

static func main_story_completed(stage: String) -> bool:
	return stage in ["epilogue", "coastal_harbor", "windbreak_dyke", "tide_corridor", "sluice_lookout",
		"last_ferry", "coastal_delivery", "far_shore_post"]

static func describe(stage: String) -> Dictionary:
	for index in LOCATIONS.size():
		var group: Array = LOCATIONS[index]
		if group[1].has(stage):
			return {"chapter": group[0], "place": group[1][stage], "chapter_index": index}
	return {}

static func progress(path: String, promote_recovery := false) -> Dictionary:
	for candidate in [path, path + ".tmp"]:
		var checkpoint := _read_checkpoint(candidate)
		if checkpoint == null:
			continue
		if promote_recovery and candidate != path:
			# The loaded checkpoint remains usable if the rename is blocked.
			DirAccess.rename_absolute(candidate, path)
		var stage := str(checkpoint.get_value("progress", "stage", ""))
		var description := describe(stage)
		var star_progress: Variant = checkpoint.get_value("progress", "star_progress", -1)
		var opening: Variant = checkpoint.get_value("progress", "opening_step", OPENING_BRAM)
		return {
			"stage": stage,
			"chapter": description.chapter,
			"place": description.place,
			"opening_step": opening if stage == "village" and opening is int
				and opening in [OPENING_ORR, OPENING_FOREST] else OPENING_BRAM,
			"prepared": _flags(checkpoint, "prepared", CLUE_IDS),
			"city_notes": _flags(checkpoint, "city_notes", CITY_IDS),
			"fortress_ready": checkpoint.get_value("progress", "fortress_ready", false) == true,
			"chapel_ready": checkpoint.get_value("progress", "chapel_ready", false) == true,
			"star_progress": clampi(star_progress, -1, ChapterFive.ALIGNMENT.size()) if star_progress is int else -1,
			"archive_records": _flags(checkpoint, "archive_records", ChapterSix.RECORD_IDS),
			"coastal_post_visits": _flags(checkpoint, "coastal_post_visits", CoastalPost.RESIDENT_IDS),
			"final_party": ChapterEight.formation_id(checkpoint.get_value("progress", "final_party", "standard")),
			"equipment": Equipment.normalize(checkpoint.get_value("progress", "equipment", {}))
		}
	return {}

static func _read_checkpoint(path: String) -> ConfigFile:
	var checkpoint := ConfigFile.new()
	if checkpoint.load(path) != OK or describe(str(checkpoint.get_value("progress", "stage", ""))).is_empty():
		return null
	return checkpoint

static func _flags(checkpoint: ConfigFile, key: String, known: Array) -> Array[String]:
	var stored: Variant = checkpoint.get_value("progress", key, [])
	var found: Array[String] = []
	if stored is Array or stored is PackedStringArray:
		for id in known:
			if id in stored:
				found.append(id)
	return found

static func save(path: String, stage: String, prepared: Array[String] = [], city_notes: Array[String] = [],
		fortress_ready := false, chapel_ready := false, star_progress := -1, archive_records: Array[String] = [],
		final_party := "standard", opening_step := OPENING_BRAM, equipment: Dictionary = {},
		coastal_post_visits: Array[String] = [], skip_unchanged := false) -> Error:
	var checkpoint := ConfigFile.new()
	checkpoint.set_value("progress", "stage", stage)
	if stage == "village":
		checkpoint.set_value("progress", "opening_step", opening_step)
	checkpoint.set_value("progress", "prepared", prepared)
	checkpoint.set_value("progress", "city_notes", city_notes)
	checkpoint.set_value("progress", "fortress_ready", fortress_ready)
	checkpoint.set_value("progress", "chapel_ready", chapel_ready)
	checkpoint.set_value("progress", "star_progress", star_progress)
	checkpoint.set_value("progress", "archive_records", archive_records)
	checkpoint.set_value("progress", "final_party", ChapterEight.formation_id(final_party))
	var equipment_state := Equipment.normalize(equipment)
	if not equipment_state.is_empty():
		checkpoint.set_value("progress", "equipment", equipment_state)
	if not coastal_post_visits.is_empty():
		checkpoint.set_value("progress", "coastal_post_visits", coastal_post_visits)
	if skip_unchanged and FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == checkpoint.encode_to_text():
		return OK
	var temporary := path + ".tmp"
	# Commit the only valid copy before using its path for the next transaction.
	if FileAccess.file_exists(temporary) and _read_checkpoint(path) == null and _read_checkpoint(temporary) != null:
		var recovery := DirAccess.rename_absolute(temporary, path)
		if recovery != OK:
			return recovery
	return commit_config(checkpoint, path)

static func commit_config(config: ConfigFile, path: String) -> Error:
	var result := config.save(path + ".tmp")
	if result != OK:
		return result
	return _commit_written_config(config.encode_to_text(), path)

static func _commit_written_config(expected: String, path: String) -> Error:
	var temporary := path + ".tmp"
	# A successful open does not prove that storage accepted the entire write.
	if FileAccess.get_file_as_string(temporary) != expected:
		DirAccess.remove_absolute(temporary)
		return ERR_FILE_CANT_WRITE
	var result := DirAccess.rename_absolute(temporary, path)
	if result != OK:
		# A rejected transaction must not be loaded as a recovery checkpoint.
		DirAccess.remove_absolute(temporary)
	return result
