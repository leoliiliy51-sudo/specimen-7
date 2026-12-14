extends RefCounted
## Shared palette, fonts and drawing helpers for The Specimen's Diary menus.
## The look is a near-future (2XXX) containment laboratory seen through its
## observation terminals: near-black glass, cold white-cyan readouts, a teal
## specimen-tank glow, monospaced codes and one alarm red. (Constant names are
## kept from the framework so every screen picks the palette up.)
##   const UI := preload("res://scenes/ui/common/amour_ui.gd")

const GOLD := Color(0.62, 0.86, 0.93)          ## primary readout: cold cyan-white
const GOLD_BRIGHT := Color(0.90, 0.98, 1.00)
const GOLD_DIM := Color(0.62, 0.86, 0.93, 0.45)
const IVORY := Color(0.91, 0.95, 0.97)
const IVORY_DIM := Color(0.70, 0.76, 0.80)
const MUTED := Color(0.42, 0.52, 0.58)         ## inactive readout
const MIDNIGHT := Color(0.018, 0.026, 0.034)   ## powered-down glass
const PLUM := Color(0.040, 0.058, 0.072)       ## terminal panel
const CRIMSON := Color(0.96, 0.27, 0.32)       ## alarm red
const FORMALIN := Color(0.33, 0.92, 0.74)      ## specimen-tank teal
const PAPER := Color(0.90, 0.88, 0.82)         ## the rare paper thing (his notebook)
const PAPER_DARK := Color(0.80, 0.77, 0.69)
const INK := Color(0.10, 0.11, 0.12)

const LANGS := [["ko", "한국어", "KOREAN"], ["en", "English", "ENGLISH"], ["ja", "日本語", "JAPANESE"], ["zh", "简体中文", "CHINESE"], ["pt", "Português", "PORTUGUESE"]]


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


## Monospaced terminal face (codes, timestamps, vitals readouts).
static func mono_font() -> Font:
	var l := locale()
	return l.mono_font if l and l.mono_font else ThemeDB.fallback_font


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


## OpenType features for lining (cap-height) numerals.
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


## Instrument-plate frame: square brass border, hairline inner rule, reticle
## corner brackets and a measuring scale along the top edge. (Name kept so
## every menu picks it up; `cut` sets the bracket length.)
static func frame(ci: CanvasItem, r: Rect2, color: Color, cut := 18.0, fill := Color(0, 0, 0, 0)) -> void:
	if fill.a > 0.0:
		ci.draw_rect(r, fill)
	ci.draw_rect(r, Color(color, color.a * 0.55), false, 1.2)
	ci.draw_rect(r.grow(-6.0), Color(color, color.a * 0.22), false, 1.0)
	corner_brackets(ci, r.grow(4.0), maxf(cut, 10.0) + 8.0, color, 2.0)
	scale_bar(ci, Vector2(r.position.x + cut + 30.0, r.position.y), minf(r.size.x * 0.28, 320.0), Color(color, color.a * 0.5), 1)


## L-shaped reticle brackets at the four corners of `r` (microscope / plate mount).
static func corner_brackets(ci: CanvasItem, r: Rect2, len: float, color: Color, width := 1.6) -> void:
	var p := r.position
	var e := r.end
	ci.draw_polyline(PackedVector2Array([p + Vector2(0, len), p, p + Vector2(len, 0)]), color, width, true)
	ci.draw_polyline(PackedVector2Array([Vector2(e.x - len, p.y), Vector2(e.x, p.y), Vector2(e.x, p.y + len)]), color, width, true)
	ci.draw_polyline(PackedVector2Array([Vector2(e.x, e.y - len), e, Vector2(e.x - len, e.y)]), color, width, true)
	ci.draw_polyline(PackedVector2Array([Vector2(p.x + len, e.y), Vector2(p.x, e.y), Vector2(p.x, e.y - len)]), color, width, true)


## A ruler scale: ticks every 8 px, taller every 5th, along +x from `at`.
## `dir` 1 = ticks hang below the line, -1 = rise above it.
static func scale_bar(ci: CanvasItem, at: Vector2, length: float, color: Color, dir := 1) -> void:
	ci.draw_line(at, at + Vector2(length, 0), color, 1.0, true)
	var n := int(length / 8.0)
	for i in n + 1:
		var h := 9.0 if i % 5 == 0 else 4.0
		var x := at.x + i * 8.0
		ci.draw_line(Vector2(x, at.y), Vector2(x, at.y + h * dir), color, 1.0, true)


## Faint graph-paper grid over `r` (fine every `step`, bolder every 5th).
static func grid(ci: CanvasItem, r: Rect2, step: float, color: Color) -> void:
	var nx := int(r.size.x / step)
	var ny := int(r.size.y / step)
	for i in nx + 1:
		var x := r.position.x + i * step
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(color, color.a * (1.0 if i % 5 == 0 else 0.45)), 1.0)
	for j in ny + 1:
		var y := r.position.y + j * step
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(color, color.a * (1.0 if j % 5 == 0 else 0.45)), 1.0)


## Horizontal rule with a small crosshair in the middle, drawn from the middle out (`t` 0..1).
static func rule(ci: CanvasItem, center: Vector2, half_width: float, color: Color, t := 1.0) -> void:
	var w := half_width * t
	if w <= 0.5:
		return
	ci.draw_line(center - Vector2(w, 0), center - Vector2(9, 0), color, 1.2, true)
	ci.draw_line(center + Vector2(9, 0), center + Vector2(w, 0), color, 1.2, true)
	ci.draw_arc(center, 4.5 * t, 0.0, TAU, 20, color, 1.2, true)
	ci.draw_line(center - Vector2(0, 8) * t, center + Vector2(0, 8) * t, color, 1.0, true)
	ci.draw_line(center - Vector2(w, 4), center - Vector2(w, -4), color, 1.0, true)
	ci.draw_line(center + Vector2(w, -4), center + Vector2(w, 4), color, 1.0, true)


## Round-bottomed flask (laboratory emblem) centred on `c`, `s` ≈ half height.
static func flask_icon(ci: CanvasItem, c: Vector2, s: float, color: Color, width := 1.6, fill := 0.0) -> void:
	var neck_w := s * 0.22
	var bulb_c := c + Vector2(0, s * 0.35)
	var bulb_r := s * 0.62
	if fill > 0.0:
		ci.draw_circle(bulb_c, bulb_r * 0.92, Color(FORMALIN, 0.35 * fill))
	var a0 := -PI / 2.0 + asin(clampf(neck_w / bulb_r, 0.0, 1.0))
	ci.draw_arc(bulb_c, bulb_r, a0, a0 + TAU - 2.0 * (a0 + PI / 2.0), 40, color, width, true)
	var top := c.y - s
	ci.draw_line(Vector2(c.x - neck_w, top), Vector2(c.x - neck_w, bulb_c.y - sqrt(maxf(bulb_r * bulb_r - neck_w * neck_w, 0.0))), color, width, true)
	ci.draw_line(Vector2(c.x + neck_w, top), Vector2(c.x + neck_w, bulb_c.y - sqrt(maxf(bulb_r * bulb_r - neck_w * neck_w, 0.0))), color, width, true)
	ci.draw_line(Vector2(c.x - neck_w * 1.6, top), Vector2(c.x + neck_w * 1.6, top), color, width, true)


## Magnifying lens icon.
static func lens_icon(ci: CanvasItem, c: Vector2, s: float, color: Color, width := 1.6) -> void:
	var lc := c + Vector2(-s * 0.15, -s * 0.15)
	ci.draw_arc(lc, s * 0.55, 0.0, TAU, 32, color, width, true)
	var d := Vector2(1, 1).normalized()
	ci.draw_line(lc + d * s * 0.55, lc + d * s * 1.15, color, width * 1.8, true)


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


## Bell icon (kept for compatibility; menus now use flask_icon / lens_icon).
static func bell_icon(ci: CanvasItem, c: Vector2, s: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		pts.append(c + Vector2(cos(a) * s * 0.62, sin(a) * s * 0.62 + s * 0.22))
	ci.draw_colored_polygon(pts, color)
	ci.draw_line(c + Vector2(-s * 0.8, s * 0.3), c + Vector2(s * 0.8, s * 0.3), color, 2.0, true)
	ci.draw_circle(c + Vector2(0, -s * 0.48), s * 0.12, color)


## Horizontal scanlines over `r` (CRT / camera-feed texture).
static func scanlines(ci: CanvasItem, r: Rect2, color: Color, step := 4.0) -> void:
	var y := r.position.y
	while y < r.end.y:
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), color, 1.0)
		y += step


## Observation eye: almond outline with an iris ring and pupil.
static func eye_icon(ci: CanvasItem, c: Vector2, s: float, color: Color, width := 1.6) -> void:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		var x := lerpf(-s, s, t)
		var y := sin(t * PI) * s * 0.55
		top.append(c + Vector2(x, -y))
		bot.append(c + Vector2(x, y))
	ci.draw_polyline(top, color, width, true)
	ci.draw_polyline(bot, color, width, true)
	ci.draw_arc(c, s * 0.38, 0.0, TAU, 28, color, width, true)
	ci.draw_circle(c, s * 0.15, color)


## A small blinking-style "REC" / status dot with a label, drawn left-aligned at `at`.
static func status_tag(ci: CanvasItem, at: Vector2, text: String, color: Color, size := 16) -> void:
	ci.draw_circle(at + Vector2(5, -size * 0.32), 4.0, color)
	ci.draw_string(mono_font(), at + Vector2(16, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
