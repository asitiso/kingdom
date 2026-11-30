extends Control

signal closed()

const UI = preload("res://scripts/ui.gd")
const Arena = preload("res://scripts/arena.gd")
const FINAL_COMBO := {
	"title": "여덟의 합동기", "pair": "최종전 · 1회", "color": Color("#f4ce89"),
	"condition": "핵의 체력이 절반이 되어 장막이 생기면 전장 위의 여덟의 합동기를 누르세요.",
	"effect": "장막을 깨고 핵에 피해를 줍니다. 공격을 끊고 생존 동료에게 회복과 보호막을 줍니다."
}

func configure(area: Rect2, arena: Arena) -> void:
	var ids := arena.party_combo_ids()
	var count := ids.size() + (1 if arena.is_final else 0)
	var rows := maxi(1, count)
	var height := minf(area.size.y, 176.0 + rows * 119.0 + (rows - 1) * 8.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, Rect2(Vector2(area.position.x, area.get_center().y - height * 0.5), Vector2(area.size.x, height)))
	UI.panel(self, Rect2(Vector2.ZERO, size))
	UI.label(self, Rect2(28, 15, 450, 53), "합동기 안내", 39, UI.PAPER, true)
	if not ids.is_empty():
		var shared := UI.label(self, Rect2(size.x - 475, 23, 447, 39),
			"일반 합동기 공통 재사용 %.1f초" % arena.real_seconds(Arena.COMBO_REUSE_SECONDS), 21, UI.GOLD)
		shared.name = "ComboCooldown"
		shared.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var gap := 8.0
	var row_height := (size.y - 160.0 - (rows - 1) * gap) / rows
	for index in ids.size():
		var id := ids[index]
		var box := Rect2(28, 79 + index * (row_height + gap), size.x - 56, row_height)
		var definition: Dictionary = Arena.COMBOS[id]
		var condition: String = definition.condition
		if id == "oath":
			condition %= arena.real_seconds(Arena.OATH_SECONDS)
		_add_card(box, id, definition, condition, _ordinary_status(arena, id))
	if arena.is_final:
		var box := Rect2(28, 79 + ids.size() * (row_height + gap), size.x - 56, row_height)
		_add_card(box, "final", FINAL_COMBO, FINAL_COMBO.condition, _final_status(arena))
	if count == 0:
		UI.label(self, Rect2(28, 88, size.x - 56, 60), "현재 편성에서 쓸 수 있는 합동기가 없습니다.", 23, UI.MUTED)
	if not ids.is_empty():
		UI.label(self, Rect2(29, size.y - 59, size.x - 225, 45),
			"여러 합동기가 준비되면 조작 동료를 바꿔 하단 기술을 고르세요.", 19, UI.MUTED)
	var back := UI.button(self, Rect2(size.x - 180, size.y - 61, 152, 47), "뒤로", closed.emit, true, 20)
	back.name = "Back"
	back.focus_next = NodePath(".")
	back.focus_previous = NodePath(".")
	back.focus_neighbor_top = NodePath(".")
	back.focus_neighbor_bottom = NodePath(".")
	back.focus_neighbor_left = NodePath(".")
	back.focus_neighbor_right = NodePath(".")
	back.grab_focus()

func _add_card(area: Rect2, id: String, combo: Dictionary, condition_copy: String, status: String) -> void:
	var card := UI.panel(self, area, UI.PANEL_RAISED, Color("#ad8864"))
	card.name = "Combo_" + id
	var width := area.size.x
	UI.label(card, Rect2(17, 6, 236, 34), combo.title, 26, UI.PAPER, true)
	UI.label(card, Rect2(255, 7, width - 470, 33), combo.pair, 20, combo.color)
	var tint := Color("#bcebad") if status == "발동 가능" else UI.GOLD
	var badge := UI.label(card, Rect2(width - 203, 6, 186, 34), status, 20, tint)
	badge.name = "Status"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.label(card, Rect2(17, 45, 58, 28), "조건", 19, UI.GOLD)
	var condition := UI.label(card, Rect2(84, 45, width - 101, 28), condition_copy, 21)
	condition.name = "Condition"
	UI.label(card, Rect2(17, 77, 58, 28), "효과", 19, UI.GOLD)
	var effect := UI.label(card, Rect2(84, 77, width - 101, 28), combo.effect, 21)
	effect.name = "Effect"

func _ordinary_status(arena: Arena, id: String) -> String:
	if arena.resolved:
		return "전투 종료"
	if arena.combo_wait > 0.0:
		return "재사용 %.1f초" % arena.real_seconds(arena.combo_wait)
	if arena.combo_target(id) != null:
		return "발동 가능"
	for actor in Arena.COMBOS[id].actors:
		var unit := arena.heroes_by_id[actor]
		if unit.hp <= 0:
			return "동료 이탈"
		if unit.mute_left > 0.0:
			return "침묵 상태"
	return "조건 필요"

func _final_status(arena: Arena) -> String:
	if arena.final_combo_used:
		return "사용 완료"
	if arena.resolved:
		return "전투 종료"
	if arena.final_barrier_active():
		return "발동 가능" if arena.final_combo_ready() else "동료 이탈"
	return "장막 필요"

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
