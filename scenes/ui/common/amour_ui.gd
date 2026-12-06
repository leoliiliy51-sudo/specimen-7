extends RefCounted
## Shared palette, fonts and drawing helpers for Hotel Amour's menus
## (title, front desk, gallery, quick menu). Preload it as a const:
##   const UI := preload("res://scenes/ui/common/amour_ui.gd")

const GOLD := Color(0.86, 0.69, 0.38)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.62)
const GOLD_DIM := Color(0.86, 0.69, 0.38, 0.45)
const IVORY := Color(0.96, 0.93, 0.88)
const IVORY_DIM := Color(0.78, 0.74, 0.72)
const MUTED := Color(0.6, 0.56, 0.64)
const MIDNIGHT := Color(0.035, 0.025, 0.08)
const PLUM := Color(0.11, 0.07, 0.19)
const CRIMSON := Color(0.78, 0.2, 0.28)

const LANGS := [["ko", "한국어", "KOREAN"], ["en", "English", "ENGLISH"], ["ja", "日本語", "JAPANESE"]]


static func locale() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"/root/Locale")


static func body_font() -> Font:
	var l := locale()
	return l.body_font if l else ThemeDB.fallback_font


static func title_font() -> Font:
	var l := locale()
	return l.title_font if l else ThemeDB.fallback_font


static func display_font() -> Font:
	var l := locale()
	return l.display_font if l else ThemeDB.fallback_font


static func code() -> String:
	var l := locale()
	return l.code if l else "en"


## Korean keep-all wrapping for short UI strings.
static func keep(text: String) -> String:
	var l := locale()
	return l.keep_words(text) if l else text


## A letter-spaced variation of `font` (Latin kickers like "FRONT DESK").
static func spaced(font: Font, spacing: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = font
	fv.spacing_glyph = spacing
	return fv


## OpenType features for lining (cap-height) numerals in Cormorant.
static func lining_figures() -> Dictionary:
	var ts := TextServerManager.get_primary_interface()
	return {ts.name_to_tag("lnum"): 1, ts.name_to_tag("pnum"): 1}


## Display face with lining numerals (values, plate numbers, counters).
static func figures_font(spacing := 0) -> FontVariation:
	var fv := spaced(display_font(), spacing)
	fv.opentype_features = lining_figures()
	return fv


static func label(text: String, font: Font, size: int, color: Color, shadow := true) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	if shadow:
		l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.65))
		l.add_theme_constant_override(&"shadow_offset_y", 2)
		l.add_theme_constant_override(&"shadow_outline_size", 4)
	return l


static func set_font(l: Control, font: Font, size: int) -> void:
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)


static func flat_button(b: BaseButton) -> void:
	var empty := StyleBoxEmpty.new()
	for s in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		b.add_theme_stylebox_override(s, empty)


static func diamond(ci: CanvasItem, c: Vector2, r: float, color: Color, filled := true, width := 1.5) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	if filled:
		ci.draw_colored_polygon(pts, color)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, color, width, true)


## Rectangle with chamfered (cut) corners — the art-deco panel outline.
static func chamfer_points(r: Rect2, cut: float) -> PackedVector2Array:
	var p := r.position
	var e := r.end
	return PackedVector2Array([
		Vector2(p.x + cut, p.y), Vector2(e.x - cut, p.y), Vector2(e.x, p.y + cut),
		Vector2(e.x, e.y - cut), Vector2(e.x - cut, e.y), Vector2(p.x + cut, e.y),
		Vector2(p.x, e.y - cut), Vector2(p.x, p.y + cut), Vector2(p.x + cut, p.y)])


## Double gold frame with cut corners and corner diamonds.
static func frame(ci: CanvasItem, r: Rect2, color: Color, cut := 18.0, fill := Color(0, 0, 0, 0)) -> void:
	if fill.a > 0.0:
		var pts := chamfer_points(r, cut)
		pts.remove_at(pts.size() - 1)
		ci.draw_colored_polygon(pts, fill)
	ci.draw_polyline(chamfer_points(r, cut), color, 1.6, true)
	var inner := r.grow(-7.0)
	ci.draw_polyline(chamfer_points(inner, maxf(cut - 5.0, 2.0)), Color(color, color.a * 0.45), 1.0, true)
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var toward: Vector2 = (r.get_center() - c).normalized()
		diamond(ci, c + toward * cut * 0.5, 4.0, color)


## Horizontal gold rule with a centre diamond, drawn from the middle out (`t` 0..1).
static func rule(ci: CanvasItem, center: Vector2, half_width: float, color: Color, t := 1.0) -> void:
	var w := half_width * t
	if w <= 0.5:
		return
	ci.draw_line(center - Vector2(w, 0), center - Vector2(10, 0), color, 1.4, true)
	ci.draw_line(center + Vector2(10, 0), center + Vector2(w, 0), color, 1.4, true)
	diamond(ci, center, 5.0 * t, color)
	diamond(ci, center - Vector2(w, 0), 2.5, color)
	diamond(ci, center + Vector2(w, 0), 2.5, color)


static func radial_texture(size := 64, inner := Color(1, 1, 1, 1), outer := Color(1, 1, 1, 0)) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([inner, outer])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t


static func linear_texture(colors: PackedColorArray, offsets: PackedFloat32Array, horizontal := true) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = offsets
	g.colors = colors
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	t.width = 256 if horizontal else 4
	t.height = 4 if horizontal else 256
	return t


## Bell icon (front desk), used for settings buttons.
static func bell_icon(ci: CanvasItem, c: Vector2, s: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		pts.append(c + Vector2(cos(a) * s * 0.62, sin(a) * s * 0.62 + s * 0.22))
	ci.draw_colored_polygon(pts, color)
	ci.draw_line(c + Vector2(-s * 0.8, s * 0.3), c + Vector2(s * 0.8, s * 0.3), color, 2.0, true)
	ci.draw_circle(c + Vector2(0, -s * 0.48), s * 0.12, color)
