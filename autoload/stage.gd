extends Node
## Presentation helpers for The Specimen's Diary (autoload: Stage).
##
## Timelines call these with `do Stage.…`:
##   do Stage.nvl(true)      full-screen narration page (text piles up from the top-left)
##   do Stage.nvl_page()     turn the page: clear the narration that piled up
##   do Stage.nvl(false)     back to the dialogue box at the bottom
##   do Stage.day_card(1)    "DAY 1" title card with the date (awaited)
##   do Stage.end_card(1)    "DAY 1 — END" card (awaited)

signal nvl_changed(on: bool)
signal nvl_page_turned(fast: bool)

var nvl_on := false
var _layer: CanvasLayer


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	var d := get_node_or_null(^"/root/Dialogic")
	if d:
		d.timeline_ended.connect(func() -> void: nvl(false))


func nvl(on := true) -> void:
	if on == nvl_on:
		return
	nvl_on = on
	nvl_changed.emit(on)


func nvl_page() -> void:
	nvl_page_turned.emit(_fast())
	# hold the timeline until the old page has faded out, so the next line
	# starts on a clean page instead of being wiped mid-reveal
	await get_tree().create_timer(0.05 if _fast() else 1.05).timeout


## Title card for a new day. Waits until it has faded out again.
func day_card(day: int) -> void:
	await _card("DAY %02d" % day, tr("ui/day/%d" % day), 2.4)


func end_card(day: int) -> void:
	await _card("DAY %02d" % day, tr("ui/day_end"), 2.4)


func _card(big: String, small: String, hold: float) -> void:
	var fast := _fast()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.02, 0.026)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var card := DayCard.new()
	card.big = big
	card.small = small
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(card)
	root.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.05 if fast else 0.7)
	t.tween_property(card, "reveal", 1.0, 0.05 if fast else 1.1).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.05 if fast else hold)
	t.tween_property(root, "modulate:a", 0.0, 0.05 if fast else 0.8)
	await t.finished
	root.queue_free()


func _fast() -> bool:
	var d := get_node_or_null(^"/root/Dialogic")
	return d != null and (bool(d.Inputs.auto_advance.enabled_forced) or bool(d.Inputs.auto_skip.enabled))


## Terminal title card: corner brackets, a "SUBJECT-07 / B2 OBSERVATION WARD"
## header strip, "DAY 01" in a clean sans with a typing caret, a scan line
## sweeping down, and the date underneath.
class DayCard extends Control:
	var big := ""
	var small := ""
	var reveal := 0.0:
		set(v):
			reveal = v
			queue_redraw()
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var loc := get_node_or_null(^"/root/Locale")
		var title_font: Font = loc.display_font if loc and loc.display_font else ThemeDB.fallback_font
		var body_font: Font = loc.body_font if loc and loc.body_font else ThemeDB.fallback_font
		var mono: Font = loc.mono_font if loc and loc.get("mono_font") else ThemeDB.fallback_font
		var c := size / 2.0
		var a := reveal
		var ivory := Color(0.92, 0.95, 0.97, a)
		var cyan := Color(0.62, 0.86, 0.93, a)
		var teal := Color(0.33, 0.92, 0.74, a)
		# scanlines
		var y := 0.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(cyan, 0.02 * a), 1.0)
			y += 4.0
		# frame brackets around the card
		var r := Rect2(c - Vector2(470, 190), Vector2(940, 380))
		var L := 34.0 * a
		for corner in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
			var p: Vector2 = corner[0]
			var d: Vector2 = corner[1]
			draw_line(p, p + Vector2(L * d.x, 0), Color(cyan, 0.8 * a), 2.0)
			draw_line(p, p + Vector2(0, L * d.y), Color(cyan, 0.8 * a), 2.0)
		# header strip
		draw_circle(r.position + Vector2(34, 44), 5, Color(0.96, 0.27, 0.32, a * (1.0 if fmod(_t, 1.2) < 0.75 else 0.2)))
		draw_string(mono, r.position + Vector2(50, 50), "SUBJECT-07   //   B2 OBSERVATION WARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(cyan, 0.7 * a))
		draw_string(mono, Vector2(r.end.x - 200, r.position.y + 50), "LOG OPEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(teal, 0.8 * a))
		# rule with ticks
		var w := 760.0 * a
		var ry := c.y + 70
		draw_line(Vector2(c.x - w / 2, ry), Vector2(c.x + w / 2, ry), Color(cyan, 0.5 * a), 1.0)
		var n := int(w / 19.0)
		for i in n + 1:
			var x := c.x - w / 2 + i * 19.0
			draw_line(Vector2(x, ry), Vector2(x, ry - (8 if i % 5 == 0 else 4)), Color(cyan, 0.35 * a), 1.0)
		# DAY 01 + caret
		var fs := 120
		var tw := title_font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var shown := big.substr(0, int(ceil(big.length() * clampf(a * 1.4, 0.0, 1.0))))
		draw_string(title_font, Vector2(c.x - tw / 2, c.y + 36), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ivory)
		var sw := title_font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if fmod(_t, 0.9) < 0.55:
			draw_rect(Rect2(Vector2(c.x - tw / 2 + sw + 12, c.y + 22), Vector2(34, 8)), Color(teal, a))
		# date
		var dw := body_font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_string(body_font, Vector2(c.x - dw / 2, c.y + 132), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(ivory, 0.8 * a))
		# a scan line sweeping down the card once as it appears
		var sy := r.position.y + r.size.y * clampf(a, 0.0, 1.0)
		if a < 0.999:
			draw_line(Vector2(r.position.x, sy), Vector2(r.end.x, sy), Color(teal, 0.5), 2.0)
