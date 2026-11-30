extends Control

signal closed()

const UI = preload("res://scripts/ui.gd")
const Arena = preload("res://scripts/arena.gd")

var members: Array
var battle_speed: float
var hero_buttons: Array[Button] = []
var skill_names: Array[Label] = []
var skill_effects: Array[Label] = []
var skill_cooldowns: Array[Label] = []

func configure(area: Rect2, party: Array, focused: int, speed: float) -> void:
	members = party
	battle_speed = speed
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, area)
	UI.panel(self, Rect2(Vector2.ZERO, size))
	UI.label(self, Rect2(28, 8, size.x - 56, 51), "동료 기술", 39, UI.PAPER, true)

	var gap := 12.0
	var card_width := (size.x - 56.0 - (members.size() - 1) * gap) / members.size()
	var group := ButtonGroup.new()
	for index in members.size():
		var hero: Dictionary = members[index]
		var area_card := Rect2(28.0 + index * (card_width + gap), 65, card_width, 83)
		var button := UI.button(self, area_card, "", _show_hero.bind(index))
		button.name = "Hero%d" % index
		button.accessibility_name = "%s, %s" % [hero.name, hero.role]
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_stylebox_override("pressed", UI.frame(Color("#685132"), UI.GOLD, 9, 2))
		var portrait := load("res://assets/portraits/%s.webp" % hero.id) as Texture2D
		UI.texture(button, Rect2(8, 7, 57, 69), portrait)
		UI.label(button, Rect2(76, 8, card_width - 84, 36), hero.name, 28, UI.PAPER, true)
		UI.label(button, Rect2(77, 43, card_width - 85, 31), hero.role, 22, Color.html(hero.tint))
		hero_buttons.append(button)

	var rows: Array = members[focused].skills
	var rows_top := 158.0
	var row_gap := 8.0
	var back_top := size.y - 86.0
	var row_height := (back_top - 12.0 - rows_top - (rows.size() - 1) * row_gap) / rows.size()
	for slot in rows.size():
		var row := Rect2(28, rows_top + slot * (row_height + row_gap), size.x - 56, row_height)
		UI.panel(self, row, UI.PANEL_RAISED, Color("#ad8864"))
		var title := UI.label(self, Rect2(row.position + Vector2(17, 3), Vector2(row.size.x - 244, 36)), "", 28, UI.PAPER, true)
		title.name = "SkillName%d" % slot
		var cooldown := UI.label(self, Rect2(row.end.x - 209, row.position.y + 4, 192, 35), "", 24, UI.GOLD, true)
		cooldown.name = "SkillCooldown%d" % slot
		cooldown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var effect := UI.label(self, Rect2(row.position + Vector2(17, 39), Vector2(row.size.x - 34, row.size.y - 44)), "", 26)
		effect.name = "SkillEffect%d" % slot
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		skill_names.append(title)
		skill_effects.append(effect)
		skill_cooldowns.append(cooldown)
	var back := UI.button(self, Rect2(size.x - 220, back_top, 192, 72), "뒤로", closed.emit, true, 26)
	back.name = "Back"
	_wire_focus(back)
	_show_hero(focused)
	hero_buttons[focused].grab_focus()

func _show_hero(index: int) -> void:
	hero_buttons[index].set_pressed_no_signal(true)
	var hero: Dictionary = members[index]
	var skills: Array = hero.skills
	var can_oath: bool = hero.id == "cain" and members.any(func(member: Dictionary) -> bool: return member.id == "doran")
	for slot in skills.size():
		var skill: Dictionary = skills[slot]
		skill_names[slot].text = skill.name
		skill_effects[slot].text = _effect_copy(skill, can_oath)
		skill_cooldowns[slot].text = "재사용 %.1f초" % (float(skill.cooldown) / battle_speed)

func _effect_copy(skill: Dictionary, can_oath: bool) -> String:
	var power: int = int(skill.damage)
	match skill.kind:
		"dash":
			return "대상 가까이 돌진해 범위 안의 적에게 기본 피해 %d를 줍니다." % power
		"arrow":
			return "멀리 있는 대상과 주변 적에게 기본 피해 %d를 줍니다." % power
		"sweep":
			return "선택한 지점 주변의 적에게 기본 피해 %d를 줍니다." % power
		"guard":
			if can_oath:
				return "범위 안 동료에게 보호막 %d. %.1f초 안에 도란과 가까우면 왕국의 맹세를 쓸 수 있습니다." % [power, Arena.OATH_SECONDS / battle_speed]
			return "범위 안 동료에게 보호막 %d를 겁니다. 더 큰 보호막은 유지됩니다." % power
		"heal":
			return "범위 회복 최대 %d. 짧게 누르면 사거리 안에서 체력 비율이 가장 낮은 동료를 중심으로 씁니다." % power
		"freeze":
			return "기본 피해 %d. 적을 %.1f초간 얼리고 공격 준비를 끊습니다." % [power, Arena.FREEZE_SECONDS / battle_speed]
		"mark":
			return "기본 피해 %d. %.1f초 동안 표식이 붙은 적이 받는 피해가 늘어납니다." % [power, Arena.MARK_SECONDS / battle_speed]
		"disrupt":
			return "기본 피해 %d. 범위 안 적의 공격 준비를 끊습니다." % power
		"hymn":
			return "%.1f초간 원 안에서 침묵을 막고 풉니다. 동료의 체력을 매회 최대 %d 회복합니다." % [Arena.HYMN_SECONDS / battle_speed, power]
	return "기본 피해 %d" % power

func _wire_focus(back: Button) -> void:
	var stops := hero_buttons.duplicate()
	stops.append(back)
	for index in stops.size():
		var button: Button = stops[index]
		button.focus_next = button.get_path_to(stops[(index + 1) % stops.size()])
		button.focus_previous = button.get_path_to(stops[posmod(index - 1, stops.size())])
		button.focus_neighbor_left = button.get_path_to(stops[maxi(index - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(stops[mini(index + 1, stops.size() - 1)])
		button.focus_neighbor_top = NodePath(".")
		button.focus_neighbor_bottom = button.get_path_to(back)
	back.focus_neighbor_top = back.focus_previous

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
