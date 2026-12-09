extends RefCounted

const INK := Color("#141627")
const PANEL := Color("#202239")
const EDGE := Color("#454965")
const CREAM := Color("#fff3cf")
const GOLD := Color("#ffd183")
const LIGHT := Color("#efedf7")
const SOFT := Color("#c5c6da")

static func box(fill: Color, border: Color, radius: int = 7, pad: int = 13) -> StyleBoxFlat:
	var paint := StyleBoxFlat.new()
	paint.bg_color = fill
	paint.border_color = border
	paint.set_border_width_all(1)
	paint.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		paint.set_content_margin(side, pad if side in [SIDE_LEFT, SIDE_RIGHT] else mini(pad, 7))
	return paint

static func label(value: String, point_size: int = 18, color: Color = LIGHT) -> Label:
	var text := Label.new()
	text.text = value
	text.add_theme_font_size_override("font_size", point_size)
	text.add_theme_color_override("font_color", color)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return text

static func button(value: String, action: Callable, accent: bool = false) -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size.y = 34
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_stylebox_override("normal", box(Color("#34314d") if accent else PANEL, GOLD if accent else EDGE))
	item.add_theme_stylebox_override("hover", box(Color("#383650"), GOLD))
	item.add_theme_stylebox_override("pressed", box(Color("#54405a"), GOLD))
	item.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD))
	item.add_theme_color_override("font_focus_color", CREAM)
	item.pressed.connect(func():
		Global.play(&"select")
		action.call())
	item.focus_entered.connect(func(): Global.play(&"nav"))
	return item
