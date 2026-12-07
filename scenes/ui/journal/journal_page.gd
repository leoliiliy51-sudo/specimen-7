extends Control
## One page of the researcher's private journal: a sheet of real paper among
## the terminal screens. Used by the Journal overlay (written line by line while
## the player chooses) and by the journal viewer menu (shown filled in).
##
##   page.day = 1
##   page.entries = {"rete": "d1p8_c50", "kept": "x", ...}   # "" = not written yet, "x" = refused
##   await page.ink("rete", "d1p8_c50")                        # writes one line with a pen reveal

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const PAGE_SIZE := Vector2(720, 700)
const PAD := Vector2(64, 58)
const SKIP := "x"

var day := 1
var entries := {}

var _box: VBoxContainer
var _lines := {}      # field -> Label
var _marks := {}      # field -> Scribble
var _header: Label
var _date: Label


func _init() -> void:
	size = PAGE_SIZE
	custom_minimum_size = PAGE_SIZE
	pivot_offset = PAGE_SIZE / 2.0
	rotation_degrees = -1.2
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build()
	if has_node(^"/root/Locale"):
		Locale.locale_changed.connect(func(_c: String) -> void: _relabel())


func _build() -> void:
	_header = UI.label("", UI.body_font(), 22, Color(UI.INK, 0.55), false)
	_header.position = Vector2(PAD.x, 24)
	add_child(_header)
	_date = UI.label("", UI.body_font(), 22, Color(UI.INK, 0.55), false)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_date.position = Vector2(PAD.x, 24)
	_date.size = Vector2(PAGE_SIZE.x - PAD.x * 2, 30)
	add_child(_date)

	_box = VBoxContainer.new()
	_box.position = Vector2(PAD.x, PAD.y + 40)
	_box.size = Vector2(PAGE_SIZE.x - PAD.x * 2, PAGE_SIZE.y - PAD.y * 2 - 40)
	_box.add_theme_constant_override(&"separation", 6)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	for f in Journal.DAYS.get(day, []):
		var head := UI.label("", UI.body_font(), 21, Color(UI.INK, 0.5), false)
		head.set_meta(&"field", f)
		_box.add_child(head)
		var line := UI.label("", UI.body_font(), 28, Color(UI.INK, 0.92), false)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(_box.size.x - 20, 40)
		line.visible_ratio = 0.0
		var indent := MarginContainer.new()
		indent.add_theme_constant_override(&"margin_left", 20)
		indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		indent.add_child(line)
		var mark := Scribble.new()
		mark.position = Vector2(0, 8)
		mark.size = Vector2(minf(380.0, _box.size.x - 40), 26)
		line.add_child(mark)
		_box.add_child(indent)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 14)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(gap)
		_lines[f] = line
		_marks[f] = mark
	_relabel()
	for f in _lines:
		var v := str(entries.get(f, ""))
		if v == SKIP:
			_marks[f].progress = 1.0
		elif v != "":
			_lines[f].visible_ratio = 1.0


func _relabel() -> void:
	_header.text = tr("ui/journal/page") % day
	_date.text = tr("ui/day/%d" % day)
	for c in _box.get_children():
		if c.has_meta(&"field"):
			c.text = tr("ui/journal/f/" + str(c.get_meta(&"field")))
	for f in _lines:
		_lines[f].text = line_text(str(entries.get(f, "")))
	UI.set_font(_header, UI.body_font(), 22)
	UI.set_font(_date, UI.body_font(), 22)


static func line_text(id: String) -> String:
	if id == "" or id == SKIP:
		return ""
	var t := TranslationServer.translate("Choice/%s/text" % id)
	if Engine.get_main_loop().root.has_node(^"Pronouns"):
		t = Engine.get_main_loop().root.get_node(^"Pronouns").parse(t)
	return t


## Write one line onto the page: the pen reveals it left to right, or, for a
## refused entry, a dense scribble crosses the space where it would go.
func ink(field: String, id: String, fast := false) -> void:
	entries[field] = id
	if not _lines.has(field):
		return
	var t := create_tween()
	if id == SKIP:
		t.tween_property(_marks[field], "progress", 1.0, 0.05 if fast else 0.9).set_trans(Tween.TRANS_SINE)
	else:
		var line: Label = _lines[field]
		line.text = line_text(id)
		var secs := 0.05 if fast else clampf(line.text.length() * 0.045, 0.8, 2.4)
		t.tween_property(line, "visible_ratio", 1.0, secs)
	await t.finished


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# drop shadow, sheet, ruled lines, margin rule, punch holes
	draw_rect(Rect2(r.position + Vector2(10, 14), r.size), Color(0, 0, 0, 0.45))
	draw_rect(r, UI.PAPER)
	draw_rect(Rect2(0, 0, r.size.x, 6), UI.PAPER_DARK)
	var y := PAD.y + 40.0 + 40.0
	while y < r.size.y - 30.0:
		draw_line(Vector2(24, y), Vector2(r.size.x - 24, y), Color(0.45, 0.58, 0.68, 0.22), 1.0)
		y += 38.0
	draw_line(Vector2(PAD.x - 14, 12), Vector2(PAD.x - 14, r.size.y - 12), Color(0.7, 0.25, 0.25, 0.28), 1.0)
	for k in 3:
		draw_circle(Vector2(24, r.size.y * (0.2 + 0.3 * k)), 7.0, Color(0.05, 0.06, 0.07, 0.75))
	draw_rect(r, Color(0, 0, 0, 0.12), false, 1.0)


## Pen strokes that blot out a line the researcher chose not to write.
class Scribble extends Control:
	var progress := 0.0:
		set(v):
			progress = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if progress <= 0.0:
			return
		# two loose passes of uneven loops, like a pen pressed hard and fast
		for pass_i in 2:
			var pts := PackedVector2Array()
			var n := 22 + pass_i * 5
			var upto := int(n * progress)
			for i in upto + 1:
				var x := size.x * float(i) / n + sin(i * 2.3 + pass_i) * 4.0
				var amp := 0.75 + 0.25 * sin(i * 1.3 + pass_i * 2.0)
				var mid := size.y / 2.0 + pass_i * 3.0
				var yy := mid + (size.y / 2.0) * amp * (1.0 if i % 2 == 0 else -1.0)
				pts.append(Vector2(x, yy))
			if pts.size() >= 2:
				draw_polyline(pts, Color(0.08, 0.09, 0.1, 0.85 - pass_i * 0.2), 2.6 - pass_i * 0.6, true)
