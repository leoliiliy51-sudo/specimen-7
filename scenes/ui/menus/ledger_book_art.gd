extends Control
## Draws the observation register: bottle-green cloth boards with brass corner
## caps, catalogue-paper pages on a faint graph grid, index tabs, a ribbon
## bookmark, the cover swinging open and page turns.
## Pure drawing; the ledger controller drives `open_t`, `flip_t`, `spread`.

const UI := preload("res://scenes/ui/common/amour_ui.gd")

const BOOK := Rect2(150, 96, 1620, 904)
const SPINE_X := 960.0
const LEFT_PAGE := Rect2(178, 120, 772, 856)
const RIGHT_PAGE := Rect2(970, 120, 772, 856)
const HEADER_H := 118.0

const LEATHER := Color(0.085, 0.16, 0.13)       ## bottle-green book cloth
const LEATHER_DARK := Color(0.03, 0.06, 0.05)
const LINING := Color(0.55, 0.50, 0.40)          ## marbled-board endpaper tone
const GILT := Color(0.78, 0.66, 0.43)            ## brass
const GILT_DARK := Color(0.46, 0.37, 0.20)
const PAPER := Color(0.91, 0.89, 0.81)
const PAPER_EDGE := Color(0.80, 0.77, 0.67)
const INK := Color(0.13, 0.12, 0.11)
const RED_INK := Color(0.66, 0.15, 0.13)
const RULE := Color(0.30, 0.44, 0.36, 0.20)      ## formalin-green register rules
const GRID := Color(0.30, 0.44, 0.36, 0.07)
const RIBBON := Color(0.46, 0.10, 0.09)

const TAB_COLORS := [
	Color(0.42, 0.13, 0.11), Color(0.16, 0.24, 0.30), Color(0.16, 0.30, 0.22),
	Color(0.46, 0.37, 0.16), Color(0.28, 0.30, 0.30),
]
const TAB_LABELS := ["I", "II", "III", "IV", "A"]
const TAB_W := 64.0
const TAB_H := 100.0
const TAB_TOP := 196.0
const TAB_STEP := 112.0

var open_t := 0.0:          ## 0 = closed book, 1 = open
	set(v): open_t = v; queue_redraw()
var flip_t := 1.0:          ## page-turn progress, 1 = idle
	set(v): flip_t = v; queue_redraw()
var flip_dir := 1           ## +1 forward (right page turns left), -1 back
var spread := 0:
	set(v): spread = v; queue_redraw()
var spread_count := 5
var tab_hover := -1:
	set(v): tab_hover = v; queue_redraw()
var close_hover := false:
	set(v): close_hover = v; queue_redraw()
var cover_title := "Observation Register"
var page_labels := PackedStringArray()
var title_font: Font
var display_font: Font

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()   # ribbon sway


static func tab_rect(i: int, active: bool) -> Rect2:
	var x := BOOK.end.x - 4.0
	return Rect2(x, TAB_TOP + i * TAB_STEP, TAB_W + (12.0 if active else 0.0), TAB_H)


static func close_center() -> Vector2:
	return Vector2(BOOK.end.x - 2.0, BOOK.position.y + 2.0)


func _draw() -> void:
	var flip := _ease_in_out(clampf((open_t - 0.28) / 0.6, 0.0, 1.0))
	var theta := flip * PI

	# Drop shadow under the whole book.
	var sh_rect := Rect2(BOOK.position + Vector2(18, 26), BOOK.size) if flip > 0.5 else Rect2(Vector2(SPINE_X, BOOK.position.y) + Vector2(18, 26), Vector2(BOOK.end.x - SPINE_X, BOOK.size.y))
	_soft_shadow(sh_rect, 0.45 * clampf(open_t * 3.0, 0.0, 1.0))

	# Back cover + right page block (always under everything).
	_leather(Rect2(SPINE_X - 6, BOOK.position.y, BOOK.end.x - SPINE_X + 6, BOOK.size.y), LEATHER)
	for i in spread_count:
		if i != spread:
			_tab(i, false)
	_page_block_edge(RIGHT_PAGE, 1)
	_page(RIGHT_PAGE, 1)
	# Shadow of the rising cover on the right page.
	if theta > 0.0 and theta < PI:
		var s := sin(theta) * 0.35
		_gradient_h(Rect2(RIGHT_PAGE.position.x, RIGHT_PAGE.position.y, 260, RIGHT_PAGE.size.y), Color(0, 0, 0, s), Color(0, 0, 0, 0))

	if flip >= 1.0:
		# Fully open: left cover with the first page on it.
		_leather(Rect2(BOOK.position.x, BOOK.position.y, SPINE_X - BOOK.position.x + 6, BOOK.size.y), LEATHER)
		_page_block_edge(LEFT_PAGE, -1)
		_page(LEFT_PAGE, -1)
		if spread == spread_count - 1:
			_auto_emblem()
		_spine_shadow()
		_ribbon()
		_page_turn()
		_tab(spread, true)
		_close_button()
		_page_numbers()
	else:
		_tab(spread, true)
		_cover(theta)


func _cover(theta: float) -> void:
	var cy := BOOK.get_center().y
	var c := cos(theta)
	var lift := 1.0 + 0.035 * sin(theta)
	var xf := Transform2D(0.0, Vector2(absf(c), lift), 0.0, Vector2.ZERO)
	xf = Transform2D(0.0, Vector2(SPINE_X, cy)) * xf * Transform2D(0.0, Vector2(-SPINE_X, -cy))
	if c >= 0.0:
		draw_set_transform_matrix(xf)
		var r := Rect2(SPINE_X - 6, BOOK.position.y, BOOK.end.x - SPINE_X + 6, BOOK.size.y)
		_leather(r, LEATHER.darkened(0.25 * sin(theta)))
		_cover_face(r)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		# Inside of the cover landing on the left, carrying the first page.
		var mirror := Transform2D(0.0, Vector2(SPINE_X, cy)) * Transform2D(0.0, Vector2(-c, lift), 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(-SPINE_X, -cy))
		draw_set_transform_matrix(mirror)
		var r := Rect2(BOOK.position.x, BOOK.position.y, SPINE_X - BOOK.position.x + 6, BOOK.size.y)
		_leather(r, LINING.darkened(0.3 * sin(theta)))
		_page(LEFT_PAGE, -1)
		draw_rect(LEFT_PAGE, Color(0, 0, 0, 0.3 * sin(theta)))
		draw_set_transform_matrix(Transform2D.IDENTITY)


func _cover_face(r: Rect2) -> void:
	# brass corner caps on the fore-edge corners
	for corner in [Vector2(r.end.x, r.position.y), r.end]:
		var dy := 1.0 if corner.y == r.position.y else -1.0
		draw_colored_polygon(PackedVector2Array([corner, corner + Vector2(-86, 0), corner + Vector2(0, 86 * dy)]), GILT_DARK)
		draw_polyline(PackedVector2Array([corner + Vector2(-86, 0), corner + Vector2(0, 86 * dy)]), GILT, 2.0, true)
	var cx := r.get_center().x + 10.0
	var top := r.position.y + r.size.y * 0.24
	# a recessed paper label on the board, like a laboratory register
	var lbl := Rect2(cx - 250, top - 70, 500, 300)
	draw_rect(lbl.grow(6), Color(0, 0, 0, 0.35))
	draw_rect(lbl, PAPER.darkened(0.08))
	draw_rect(lbl.grow(-10), Color(INK, 0.7), false, 2.0)
	draw_rect(lbl.grow(-16), Color(INK, 0.35), false, 1.0)
	if display_font:
		_text_centered(display_font, "ASHFORD INSTITUTE", Vector2(cx, lbl.position.y + 62), 24, Color(INK, 0.75))
		_text_centered(display_font, "OF NATURAL HISTORY", Vector2(cx, lbl.position.y + 92), 18, Color(INK, 0.6))
	if title_font:
		_text_centered(title_font, cover_title, Vector2(cx, lbl.position.y + 178), 54, INK)
	draw_line(Vector2(cx - 160, lbl.position.y + 206), Vector2(cx + 160, lbl.position.y + 206), Color(RED_INK, 0.8), 1.5)
	if display_font:
		_text_centered(display_font, "SPECIMEN No. 7  ·  MDCCCXCI", Vector2(cx, lbl.position.y + 246), 18, Color(INK, 0.6))
	_flask_seal(Vector2(cx, lbl.end.y + 190), 58.0, GILT)


func _leather(r: Rect2, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(14)
	sb.border_color = col.darkened(0.45)
	sb.set_border_width_all(3)
	draw_style_box(sb, r)
	# book-cloth weave: fine crossing threads
	var y := r.position.y + 6.0
	while y < r.end.y - 6.0:
		draw_line(Vector2(r.position.x + 6, y), Vector2(r.end.x - 6, y), Color(1, 1, 1, 0.016), 1.0)
		y += 5.0
	var x := r.position.x + 6.0
	while x < r.end.x - 6.0:
		draw_line(Vector2(x, r.position.y + 6), Vector2(x, r.end.y - 6), Color(0, 0, 0, 0.05), 1.0)
		x += 7.0
	draw_rect(r.grow(-10), Color(GILT, 0.22), false, 1.0)


func _page(r: Rect2, side: int) -> void:
	# Paper darkens towards the gutter.
	var gutter := r.position.x if side > 0 else r.end.x
	var outer := r.end.x if side > 0 else r.position.x
	var shade := PAPER.darkened(0.16)
	var pts := PackedVector2Array([Vector2(gutter, r.position.y), Vector2(outer, r.position.y), Vector2(outer, r.end.y), Vector2(gutter, r.end.y)])
	var mid := lerpf(gutter, outer, 0.14)
	draw_polygon(pts, PackedColorArray([shade, PAPER, PAPER, shade]))
	draw_polygon(PackedVector2Array([Vector2(gutter, r.position.y), Vector2(mid, r.position.y), Vector2(mid, r.end.y), Vector2(gutter, r.end.y)]),
		PackedColorArray([shade, Color(PAPER, 0.0), Color(PAPER, 0.0), shade]))
	# faint graph-paper grid across the page
	var gx := r.position.x + 30.0
	while gx < r.end.x - 30.0:
		draw_line(Vector2(gx, r.position.y + 20), Vector2(gx, r.end.y - 20), GRID, 1.0)
		gx += 19.0
	# Header double rule in red ink, faint green register rules below.
	var hy := r.position.y + HEADER_H
	draw_line(Vector2(r.position.x + 30, hy), Vector2(r.end.x - 30, hy), Color(RED_INK, 0.75), 2.0)
	draw_line(Vector2(r.position.x + 30, hy + 5), Vector2(r.end.x - 30, hy + 5), Color(RED_INK, 0.5), 1.0)
	var y := hy + 34.0
	while y < r.end.y - 30:
		draw_line(Vector2(r.position.x + 30, y), Vector2(r.end.x - 30, y), RULE, 1.0)
		y += 38.0


func _page_block_edge(r: Rect2, side: int) -> void:
	# Stacked page edges peeking out at the outer side and bottom.
	for i in 5:
		var off := float(5 - i) * 2.2
		var er := Rect2(r.position + Vector2(off * side, off), r.size)
		draw_rect(er, PAPER_EDGE.darkened(0.05 * (5 - i)))


func _spine_shadow() -> void:
	_gradient_h(Rect2(SPINE_X - 70, LEFT_PAGE.position.y, 70, LEFT_PAGE.size.y), Color(0, 0, 0, 0), Color(0.15, 0.08, 0.05, 0.34))
	_gradient_h(Rect2(SPINE_X, RIGHT_PAGE.position.y, 60, RIGHT_PAGE.size.y), Color(0.15, 0.08, 0.05, 0.30), Color(0, 0, 0, 0))
	draw_line(Vector2(SPINE_X, LEFT_PAGE.position.y), Vector2(SPINE_X, LEFT_PAGE.end.y), Color(0.3, 0.2, 0.15, 0.5), 1.5)


func _ribbon() -> void:
	var top := Vector2(SPINE_X + 18, BOOK.position.y + 8)
	var length := BOOK.size.y + 46
	var ang := sin(_time * 1.25) * 0.010 + sin(_time * 0.53) * 0.006
	draw_set_transform(top, ang, Vector2.ONE)
	var w := 22.0
	var pts := PackedVector2Array([Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, length), Vector2(0, length - 16), Vector2(-w * 0.5, length)])
	draw_colored_polygon(pts, RIBBON)
	draw_line(Vector2(-w * 0.18, 0), Vector2(-w * 0.18, length - 8), Color(1, 0.6, 0.6, 0.18), 3.0)
	draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, length), Color(0, 0, 0, 0.25), 2.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _tab(i: int, active: bool) -> void:
	if i >= spread_count:
		return
	var r := tab_rect(i, active or i == tab_hover)
	var col: Color = TAB_COLORS[i % TAB_COLORS.size()]
	if not active:
		col = col.darkened(0.25)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.border_color = col.darkened(0.4)
	sb.set_border_width_all(2)
	sb.border_width_left = 0
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(3, 3)
	draw_style_box(sb, r)
	if active:
		draw_rect(Rect2(r.position + Vector2(4, 8), Vector2(3, r.size.y - 16)), GILT)
	if display_font:
		var label: String = TAB_LABELS[i]
		var size := 34 if label.length() < 3 else 28
		var tw := display_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var tc := GILT if active else Color(GILT, 0.65)
		draw_string(display_font, Vector2(r.position.x + 10 + (TAB_W - 10 - tw) * 0.5, r.get_center().y + size * 0.32), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tc)


func _close_button() -> void:
	var c := close_center()
	var col := GILT.lightened(0.25) if close_hover else GILT
	draw_circle(c, 27.0, LEATHER_DARK)
	draw_arc(c, 27.0, 0, TAU, 48, col, 2.5, true)
	draw_arc(c, 21.0, 0, TAU, 48, Color(col, 0.4), 1.0, true)
	var k := 8.5
	draw_line(c + Vector2(-k, -k), c + Vector2(k, k), col, 3.0, true)
	draw_line(c + Vector2(-k, k), c + Vector2(k, -k), col, 3.0, true)


func _page_numbers() -> void:
	if display_font == null or page_labels.size() < 2:
		return
	_text_centered(display_font, page_labels[0], Vector2(LEFT_PAGE.get_center().x, LEFT_PAGE.end.y - 16), 22, Color(INK, 0.55))
	_text_centered(display_font, page_labels[1], Vector2(RIGHT_PAGE.get_center().x, RIGHT_PAGE.end.y - 16), 22, Color(INK, 0.55))


## A page sweeping across the spread (flip_t 0 -> 1).
func _page_turn() -> void:
	if flip_t >= 1.0:
		return
	var p := _ease_in_out(flip_t)
	var theta := p * PI
	var cy := RIGHT_PAGE.get_center().y
	var c := cos(theta) if flip_dir > 0 else -cos(theta)
	var lift := 1.0 + 0.02 * sin(theta)
	# Shadow under the turning page.
	var shadow_x := SPINE_X + 772.0 * c
	var sa := 0.28 * sin(theta)
	if c > 0:
		_gradient_h(Rect2(shadow_x, RIGHT_PAGE.position.y, 120, RIGHT_PAGE.size.y), Color(0, 0, 0, sa), Color(0, 0, 0, 0))
	else:
		_gradient_h(Rect2(shadow_x - 120, LEFT_PAGE.position.y, 120, LEFT_PAGE.size.y), Color(0, 0, 0, 0), Color(0, 0, 0, sa))
	var xf := Transform2D(0.0, Vector2(SPINE_X, cy)) * Transform2D(0.0, Vector2(absf(c), lift), 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(-SPINE_X, -cy))
	draw_set_transform_matrix(xf)
	var r := RIGHT_PAGE if c >= 0.0 else Rect2(LEFT_PAGE.position.x, LEFT_PAGE.position.y, LEFT_PAGE.size.x, LEFT_PAGE.size.y)
	var src := RIGHT_PAGE if c >= 0.0 else LEFT_PAGE
	# The turning sheet: lit on the way up, shaded on the way down.
	if c >= 0.0:
		_page(src, 1)
	else:
		_page(src, -1)
	draw_rect(r, Color(0, 0, 0, 0.18 * sin(theta)))
	draw_rect(r, Color(1, 0.97, 0.9, 0.10 * sin(theta) * (1.0 if c >= 0.0 else 0.0)))
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Spread A has only two records; the right page carries the institute seal.
func _auto_emblem() -> void:
	var c := Vector2(RIGHT_PAGE.get_center().x, RIGHT_PAGE.position.y + 420)
	_flask_seal(c, 96.0, Color(GILT_DARK, 0.6))
	for s in [-1.0, 1.0]:
		draw_line(c + Vector2(s * 130, 0), c + Vector2(s * 250, 0), Color(GILT_DARK, 0.4), 1.0)
		draw_arc(c + Vector2(s * 256, 0), 4.0, 0, TAU, 16, Color(GILT_DARK, 0.5), 1.2, true)
	if display_font:
		_text_centered(display_font, "ASHFORD INSTITUTE  ·  1891", c + Vector2(0, 150), 20, Color(GILT_DARK, 0.6))


## Round seal: graduated ring with a round-bottomed flask in the middle.
func _flask_seal(c: Vector2, r: float, col: Color) -> void:
	draw_arc(c, r, 0, TAU, 72, Color(col, 0.75), 2.0, true)
	draw_arc(c, r - 12.0, 0, TAU, 72, Color(col, 0.45), 1.0, true)
	for i in 48:
		var a := TAU * i / 48.0
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * (r - 12.0), c + d * (r - (4.0 if i % 4 else 0.0)), Color(col, 0.5), 1.0)
	UI.flask_icon(self, c + Vector2(0, -r * 0.08), r * 0.5, col, 2.0, 0.6)


func _soft_shadow(r: Rect2, a: float) -> void:
	for i in 6:
		var g := float(i) * 7.0
		draw_rect(r.grow(g), Color(0, 0, 0, a * 0.16 * (1.0 - float(i) / 6.0)))


func _gradient_h(r: Rect2, from: Color, to: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([from, to, to, from]))


func _text_centered(font: Font, s: String, pos: Vector2, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(pos.x - w * 0.5, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func _ease_in_out(x: float) -> float:
	return 0.5 - 0.5 * cos(PI * clampf(x, 0.0, 1.0))
