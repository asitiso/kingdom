extends Control

const UI = preload("res://scripts/ui.gd")
const Unit = preload("res://scripts/unit.gd")
const HIDDEN := -2
const SILENCED := -1

var plates: Array[Panel] = []
var numbers: Array[Label] = []
var silence_label: Label
var state := HIDDEN - 1
var wave_interrupt_slot := -1
var ready_style := UI.frame(Color("#d6b57c"), Color("#f0d5a1"), 3)
var waiting_style := UI.frame(Color("#202e45"), Color("#606e82"), 3)
var interrupt_style := UI.frame(Color("#a3ead4"), Color("#d9ffef"), 3)

func configure(area: Rect2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, area)
	ready_style.shadow_size = 0
	waiting_style.shadow_size = 0
	interrupt_style.shadow_size = 0
	var width := (area.size.x - 8.0) / 3.0
	for slot in 3:
		var plate := UI.panel(self, Rect2(slot * (width + 4.0), 0, width, area.size.y))
		plate.name = "Skill%d" % (slot + 1)
		var number := UI.label(plate, Rect2(0, 0, width, area.size.y), "", 16)
		number.name = "Text"
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plates.append(plate)
		numbers.append(number)
	silence_label = UI.label(self, Rect2(Vector2.ZERO, area.size), "침묵", 16, Color("#f1bce3"), true)
	silence_label.name = "Silenced"
	silence_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func refresh(hero: Unit, battle_finished: bool, interrupt_slot := -1) -> void:
	var next := HIDDEN
	if hero.hp > 0 and not battle_finished:
		next = SILENCED if hero.mute_left > 0.0 else 0
		if next == 0:
			for slot in plates.size():
				if hero.skill_ready(slot):
					next |= 1 << slot
	if state == next and wave_interrupt_slot == interrupt_slot:
		return
	state = next
	wave_interrupt_slot = interrupt_slot
	visible = state != HIDDEN
	silence_label.visible = state == SILENCED
	var ready_names := PackedStringArray()
	for slot in plates.size():
		plates[slot].visible = state >= 0
		if state >= 0:
			var ready := (state & (1 << slot)) != 0
			var interrupts_wave := ready and wave_interrupt_slot == slot
			plates[slot].add_theme_stylebox_override("panel", interrupt_style if interrupts_wave else (ready_style if ready else waiting_style))
			numbers[slot].text = "%d!" % (slot + 1) if interrupts_wave else (str(slot + 1) if ready else "–")
			numbers[slot].modulate = UI.INK if ready else UI.MUTED
			if ready:
				ready_names.append(hero.info.skills[slot].name)
	var status := "이탈" if hero.hp <= 0 else "전투 종료"
	if state == SILENCED:
		status = "침묵"
	elif state >= 0:
		status = "모든 기술 재사용 대기" if ready_names.is_empty() else "준비된 기술 · " + ", ".join(ready_names)
	var card := get_parent() as Button
	card.accessibility_name = "%s · %s · %s" % [hero.info.name, hero.info.role, status]
