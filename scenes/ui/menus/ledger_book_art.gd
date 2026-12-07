extends Control
## Draws the observation-record archive terminal: a dark glass console split
## into two record panes, volume tabs down the right edge, a power-on that
## opens the screen out of a single scan line, and a scan wipe between volumes.
## Pure drawing; the ledger controller drives `open_t`, `flip_t`, `spread`.
## (Field names are kept from the old register so the controller is unchanged.)

const UI := preload("res://scenes/ui/common/amour_ui.gd")

const BOOK := Rect2(150, 96, 1620, 904)
const SPINE_X := 960.0
const LEFT_PAGE := Rect2(178, 120, 772, 856)
const RIGHT_PAGE := Rect2(970, 120, 772, 856)
const HEADER_H := 118.0

const PANEL := Color(0.030, 0.045, 0.056, 0.97)
const PANE := Color(0.040, 0.060, 0.074, 0.96)
const LINE := Color(0.62, 0.86, 0.93)          ## readout cyan-white
const TEAL := Color(0.33, 0.92, 0.74)
const ALARM := Color(0.96, 0.27, 0.32)
const DIM := Color(0.42, 0.52, 0.58)

const TAB_LABELS := ["01", "02", "03", "04", "AUTO"]
const TAB_W := 64.0
const TAB_H := 100.0
const TAB_TOP := 196.0
const TAB_STEP := 112.0

var open_t := 0.0:          ## 0 = screen off, 1 = on
	set(v): open_t = v; queue_redraw()
var flip_t := 1.0:          ## volume-change scan progress, 1 = idle
	set(v): flip_t = v; queue_redraw()
var flip_dir := 1
var spread := 0:
	set(v): spread = v; queue_redraw()
var spread_count := 5
var tab_hover := -1:
	set(v): tab_hover = v; queue_redraw()
var close_hover := false:
	set(v): close_hover = v; queue_redraw()
var cover_title := "Observation Records"
var page_labels := PackedStringArray()
var title_font: Font
var display_font: Font

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()   # REC blink, scan drift


static func tab_rect(i: int, active: bool) -> Rect2:
	var x := BOOK.end.x - 4.0
	return Rect2(x, TAB_TOP + i * TAB_STEP, TAB_W + (12.0 if active else 0.0), TAB_H)


static func close_center() -> Vector2:
	return Vector2(BOOK.end.x - 2.0, BOOK.position.y + 2.0)


func _draw() -> void:
	# Power-on: a bright scan line opens vertically into the full console.
	var line_t := clampf(open_t / 0.25, 0.0, 1.0)
	var open_v := _ease_out(clampf((open_t - 0.2) / 0.55, 0.0, 1.0))
	var content := clampf((open_t - 0.6) / 0.4, 0.0, 1.0)
	if open_t <= 0.0:
		return
	var cy := BOOK.get_center().y
	var h := maxf(2.0, BOOK.size.y * open_v)
	var w := BOOK.size.x * _ease_out(line_t)
	var r := Rect2(Vector2(BOOK.get_center().x - w * 0.5, cy - h * 0.5), Vector2(w, h))
	# glow + panel
	for i in 5:
		draw_rect(r.grow(4.0 + i * 6.0), Color(TEAL, 0.018 * (5 - i) * content))
	draw_rect(r, PANEL)
	if open_v < 1.0:
		draw_rect(Rect2(r.position.x, cy - 1.5, r.size.x, 3.0), Color(LINE, 0.9 * (1.0 - open_v)))
	if content <= 0.0:
		draw_rect(r, Color(LINE, 0.25), false, 1.0)
		return
	var a := content
	# frame, brackets, ticks
	draw_rect(BOOK, Color(LINE, 0.28 * a), false, 1.0)
	UI.corner_brackets(self, BOOK.grow(6.0), 34.0, Color(LINE, 0.85 * a), 2.0)
	UI.scale_bar(self, Vector2(BOOK.position.x + 60, BOOK.end.y), 360.0, Color(LINE, 0.3 * a), -1)
	# two record panes
	for p in [LEFT_PAGE, RIGHT_PAGE]:
		_pane(p, a)
	# divider: a thin vertical rule with a scale
	draw_line(Vector2(SPINE_X, LEFT_PAGE.position.y + 20), Vector2(SPINE_X, LEFT_PAGE.end.y - 20), Color(LINE, 0.18 * a), 1.0)
	# tabs + close
	for i in spread_count:
		_tab(i, i == spread, a)
	_close_button(a)
	if spread == spread_count - 1:
		_auto_emblem(a)
	_status_line(a)
	_page_numbers(a)
	# scanlines over everything
	UI.scanlines(self, BOOK, Color(0, 0, 0, 0.16 * a), 3.0)
	# a slow bright band drifting down the glass
	var band_y := BOOK.position.y + fposmod(_time * 90.0, BOOK.size.y + 200.0) - 100.0
	_gradient_v(Rect2(BOOK.position.x, band_y, BOOK.size.x, 100), Color(LINE, 0.0), Color(LINE, 0.025 * a))
	_volume_scan()


func _pane(r: Rect2, a: float) -> void:
	draw_rect(r, PANE)
	UI.grid(self, r.grow(-12.0), 24.0, Color(LINE, 0.022 * a))
	draw_rect(r, Color(LINE, 0.14 * a), false, 1.0)
	var hy := r.position.y + HEADER_H
	draw_line(Vector2(r.position.x + 30, hy), Vector2(r.end.x - 30, hy), Color(LINE, 0.45 * a), 1.0)
	for i in int((r.size.x - 60) / 12.0) + 1:
		var x := r.position.x + 30 + i * 12.0
		draw_line(Vector2(x, hy), Vector2(x, hy + (6.0 if i % 5 == 0 else 3.0)), Color(LINE, 0.25 * a), 1.0)


func _tab(i: int, active: bool, a: float) -> void:
	if i >= spread_count:
		return
	var r := tab_rect(i, active or i == tab_hover)
	draw_rect(r, Color(0.04, 0.07, 0.085, 0.96) if active else Color(0.025, 0.04, 0.05, 0.92))
	draw_rect(r, Color(LINE, (0.75 if active else 0.3) * a), false, 1.0)
	if active:
		draw_rect(Rect2(r.position + Vector2(0, 10), Vector2(3, r.size.y - 20)), Color(TEAL, a))
	var f := UI.mono_font()
	var label: String = TAB_LABELS[i]
	var size := 26 if label.length() < 3 else 18
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var tc := Color(TEAL if active else LINE, (1.0 if active else 0.55) * a)
	draw_string(f, Vector2(r.position.x + 6 + (TAB_W - 6 - tw) * 0.5, r.get_center().y + size * 0.34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tc)
	draw_string(f, Vector2(r.position.x + 10, r.position.y + 18), "VOL", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(LINE, 0.35 * a))


func _close_button(a: float) -> void:
	var c := close_center()
	var col := Color(ALARM if close_hover else LINE, a)
	var r := Rect2(c - Vector2(24, 24), Vector2(48, 48))
	draw_rect(r, Color(0.03, 0.045, 0.056, 0.98))
	draw_rect(r, col, false, 1.5)
	var k := 9.0
	draw_line(c + Vector2(-k, -k), c + Vector2(k, k), col, 2.0, true)
	draw_line(c + Vector2(-k, k), c + Vector2(k, -k), col, 2.0, true)


func _status_line(a: float) -> void:
	var f := UI.mono_font()
	var y := BOOK.position.y - 12.0
	# blinking REC dot + feed id above the console
	var blink := 1.0 if fmod(_time, 1.2) < 0.75 else 0.25
	draw_circle(Vector2(BOOK.position.x + 8, y - 6), 5.0, Color(ALARM, blink * a))
	draw_string(f, Vector2(BOOK.position.x + 22, y), "REC  ·  ARCHIVE TERMINAL  ·  B2 OBSERVATION WARD  ·  SUBJECT-07", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(LINE, 0.55 * a))
	var ts := "2XXX.10.03  %s" % _clock()
	var tw := f.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(f, Vector2(BOOK.end.x - 70 - tw, y), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(LINE, 0.55 * a))


func _clock() -> String:
	var s := int(_time) + 40 * 60 + 11 * 3600
	return "%02d:%02d:%02d" % [s / 3600 % 24, s / 60 % 60, s % 60]


func _page_numbers(a: float) -> void:
	if page_labels.size() < 2:
		return
	var f := UI.mono_font()
	for i in 2:
		var p: Rect2 = LEFT_PAGE if i == 0 else RIGHT_PAGE
		var s := "PANE %s" % page_labels[i]
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(f, Vector2(p.end.x - 30 - w, p.end.y - 14), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(LINE, 0.4 * a))


## Changing volume: a bright scan line sweeps across both panes.
func _volume_scan() -> void:
	if flip_t >= 1.0:
		return
	var p := _ease_in_out(flip_t)
	var x := lerpf(LEFT_PAGE.position.x, RIGHT_PAGE.end.x, p if flip_dir > 0 else 1.0 - p)
	var r := Rect2(LEFT_PAGE.position.x, LEFT_PAGE.position.y, RIGHT_PAGE.end.x - LEFT_PAGE.position.x, LEFT_PAGE.size.y)
	var fade := sin(p * PI)
	if flip_dir > 0:
		_gradient_h(Rect2(x - 220, r.position.y, 220, r.size.y), Color(TEAL, 0.0), Color(TEAL, 0.10 * fade))
	else:
		_gradient_h(Rect2(x, r.position.y, 220, r.size.y), Color(TEAL, 0.10 * fade), Color(TEAL, 0.0))
	draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(LINE, 0.85 * fade), 2.0)


## Volume AUTO has only two records; the right pane shows an idle eye mark.
func _auto_emblem(a: float) -> void:
	var c := Vector2(RIGHT_PAGE.get_center().x, RIGHT_PAGE.position.y + 420)
	draw_arc(c, 96.0, 0, TAU, 72, Color(LINE, 0.25 * a), 1.0, true)
	for i in 48:
		var ang := TAU * i / 48.0
		var d := Vector2(cos(ang), sin(ang))
		draw_line(c + d * 88.0, c + d * (96.0 if i % 4 else 80.0), Color(LINE, 0.25 * a), 1.0)
	UI.eye_icon(self, c, 46.0, Color(TEAL, 0.55 * a), 1.6)
	for s in [-1.0, 1.0]:
		draw_line(c + Vector2(s * 120, 0), c + Vector2(s * 250, 0), Color(LINE, 0.25 * a), 1.0)
	var f := UI.mono_font()
	var t := "ASHFORD INSTITUTE OF LIFE SCIENCES  ·  2XXX"
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(f, c + Vector2(-w * 0.5, 150), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(LINE, 0.45 * a))


func _gradient_h(r: Rect2, from: Color, to: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([from, to, to, from]))


func _gradient_v(r: Rect2, from: Color, to: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([from, from, to, to]))


static func _ease_in_out(x: float) -> float:
	return 0.5 - 0.5 * cos(PI * clampf(x, 0.0, 1.0))


static func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)
