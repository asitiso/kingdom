extends RefCounted

const BACKDROP_PALETTE = preload("res://scripts/backdrop_palette.gdshader")
enum BackdropGrade { DEFAULT, VOID_GATE, FOREST }
const INK := Color("#211a32")
const PANEL := Color("#242039")
const PANEL_RAISED := Color("#322c4d")
const GOLD := Color("#dfb06a")
const PAPER := Color("#fff1d4")
const MUTED := Color("#ddd4e3")

static var HEADING := _with_symbol_fallback(preload("res://assets/fonts/Maplestory-Bold.ttf"))
static var BODY := _with_symbol_fallback(preload("res://assets/fonts/Maplestory-Light.ttf"))

static func _with_symbol_fallback(font: Font) -> FontVariation:
	var variation := FontVariation.new()
	variation.base_font = font
	variation.fallbacks = [ThemeDB.fallback_font]
	return variation

static func frame(tint: Color, edge: Color, radius := 9, width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.04, 0.06, 0.1, 0.38)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0, 2)
	return box

static func place(node: Control, area: Rect2) -> void:
	node.position = area.position
	node.size = area.size

static func panel(parent: Node, area: Rect2, tint := PANEL, edge := GOLD) -> Panel:
	var node := Panel.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", frame(tint, edge))
	parent.add_child(node)
	place(node, area)
	return node

static func label(parent: Node, area: Rect2, copy: String, px: int, color := PAPER, bold := false) -> Label:
	var node := Label.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.text = copy
	node.add_theme_font_override("font", HEADING if bold else BODY)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", color)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(node)
	place(node, area)
	return node

static func button(parent: Node, area: Rect2, copy: String, action: Callable, primary := false, px := 22) -> Button:
	var node := Button.new()
	node.text = copy
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", BODY)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", INK if primary else PAPER)
	node.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	node.add_theme_color_override("font_focus_color", INK if primary else PAPER)
	node.add_theme_color_override("font_pressed_color", PAPER)
	node.add_theme_color_override("font_disabled_color", Color("#a6a0b4"))
	node.add_theme_stylebox_override("normal", frame(Color("#f1c478") if primary else PANEL_RAISED, GOLD))
	node.add_theme_stylebox_override("hover", frame(Color("#ffdda0") if primary else Color("#484569"), Color("#ffe3a2"), 9, 2))
	node.add_theme_stylebox_override("pressed", frame(Color("#53436d"), Color("#ffe3a2"), 9, 2))
	node.add_theme_stylebox_override("disabled", frame(Color("#29263d"), Color("#6a6178")))
	var focus := frame(Color.TRANSPARENT, Color("#ffdf94"), 9, 2)
	focus.draw_center = false
	node.add_theme_stylebox_override("focus", focus)
	parent.add_child(node)
	place(node, area)
	if action.is_valid():
		node.pressed.connect(action)
	return node

static func texture(parent: Node, area: Rect2, art: Texture2D, cover := true) -> TextureRect:
	var node := TextureRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture = art
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_SCALE
	parent.add_child(node)
	place(node, area)
	return node

static func backdrop(parent: Node, area: Rect2, art: Texture2D, scene_grade := BackdropGrade.DEFAULT) -> TextureRect:
	var node := texture(parent, area, art)
	var grade := ShaderMaterial.new()
	grade.shader = BACKDROP_PALETTE
	if scene_grade != BackdropGrade.DEFAULT:
		grade.set_shader_parameter("scene_grade", scene_grade)
	node.material = grade
	return node

static func fill(parent: Node, area: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.color = color
	parent.add_child(node)
	place(node, area)
	return node

static func draw_contact_shadow(canvas: CanvasItem, point: Vector2, radius: float, opacity := 1.0) -> void:
	canvas.draw_set_transform(point, 0.0, Vector2(1.0, 0.32))
	canvas.draw_circle(Vector2.ZERO, radius, Color(0.13, 0.13, 0.18, 0.25 * opacity), true, -1.0, true)
	canvas.draw_circle(Vector2(-1.0, -1.0), radius * 0.70, Color(0.09, 0.09, 0.13, 0.31 * opacity), true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)

static func exploration_sprite_scale(foot_y: float) -> float:
	return lerpf(0.78, 1.08, clampf(inverse_lerp(260.0, 580.0, foot_y), 0.0, 1.0))

static func draw_move_destination(canvas: CanvasItem, at: Vector2) -> void:
	var edge := Color("#c6ebff")
	var rim := PackedVector2Array()
	for index in 49:
		var angle := TAU * float(index) / 48.0
		rim.append(at + Vector2(cos(angle) * 22.0, sin(angle) * 9.0))
	canvas.draw_colored_polygon(rim, Color(0.06, 0.14, 0.22, 0.86))
	canvas.draw_polyline(rim, edge, 2.2, true)
	canvas.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -5), at + Vector2(8, 0), at + Vector2(0, 5), at + Vector2(-8, 0)
	]), edge)

static func lerp_gradient(parent: Node, area: Rect2, from: Color, to: Color, vertical: bool) -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([from, to])
	var art := GradientTexture2D.new()
	art.gradient = gradient
	art.width = 8 if vertical else 256
	art.height = 256 if vertical else 8
	art.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	texture(parent, area, art, false)
