extends Node
## Presentation helpers for The Specimen's Diary (autoload: Stage).
##
## Timelines call these with `do Stage.…`:
##   do Stage.nvl(true)      full-screen narration page (text piles up from the top-left)
##   do Stage.nvl_page()     turn the page: clear the narration that piled up
##   do Stage.nvl(false)     back to the dialogue box at the bottom
##   do Stage.day_card(1)    "DAY 1" title card with the date (awaited)
##   do Stage.end_card(1)    "DAY 1 — END" card (awaited)
##   do Stage.demo_end()     end-of-demo report: the player's results + "DAY 03 coming soon" (awaited, click to leave)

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


## End of the demo: a WARDEN-style observation report built from the
## player's stats and three key choices, then "DAY 03 — coming soon".
## Waits for a click (or a key) before the timeline ends and the title returns.
func demo_end() -> void:
	var fast := _fast()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.02, 0.026)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var rep := DemoReport.new()
	rep.rows = _demo_rows()
	rep.choices = _demo_choices()
	rep.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(rep)
	if has_node(^"/root/Sound"):
		Sound.bgm("rete", 2.5)
	root.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.05 if fast else 0.8)
	t.tween_property(rep, "reveal", 1.0, 0.05 if fast else 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await t.finished
	if fast:
		await get_tree().create_timer(0.3).timeout
	else:
		rep.can_leave = true
		await rep.leave
	var out := create_tween()
	out.tween_property(root, "modulate:a", 0.0, 0.05 if fast else 0.6)
	await out.finished
	root.queue_free()


func _var(name: String) -> int:
	var d := get_node_or_null(^"/root/Dialogic")
	if d == null:
		return 0
	return int(d.VAR.get_variable("{%s}" % name, 0, true))


## [label key, value, value that fills the bar]
func _demo_rows() -> Array:
	return [
		["ui/demo/affection", _var("affection_rete"), 16],
		["ui/demo/suspicion", _var("suspicion"), 14],
		["ui/demo/truth", _var("truth"), 12],
		["ui/demo/research", _var("research"), 18],
		["ui/demo/seth", _var("seth_trust"), 6],
	]


func _demo_choices() -> Array:
	return [
		tr("ui/demo/hand_yes" if _var("d2.hand") == 1 else "ui/demo/hand_no"),
		tr("ui/demo/signed_yes" if _var("d2.signed") == 1 else "ui/demo/signed_no"),
		tr("ui/demo/box_yes" if _var("d2.box") == 1 else "ui/demo/box_no"),
	]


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


class DemoReport extends Control:
	signal leave
	var rows: Array = []
	var choices: Array = []
	var can_leave := false
	var reveal := 0.0:
		set(v):
			reveal = v
			queue_redraw()
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if can_leave and event is InputEventMouseButton and event.pressed:
			can_leave = false
			leave.emit()
			accept_event()

	func _unhandled_input(event: InputEvent) -> void:
		if can_leave and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel")):
			can_leave = false
			leave.emit()
			get_viewport().set_input_as_handled()

	## 0..1 fade for the item that starts at `at` (items appear one after another)
	func _a(at: float) -> float:
		return clampf((reveal - at) / 0.12, 0.0, 1.0)

	func _draw() -> void:
		var loc := get_node_or_null(^"/root/Locale")
		var title_font: Font = loc.display_font if loc and loc.display_font else ThemeDB.fallback_font
		var body_font: Font = loc.body_font if loc and loc.body_font else ThemeDB.fallback_font
		var mono: Font = loc.mono_font if loc and loc.get("mono_font") else ThemeDB.fallback_font
		var c := size / 2.0
		var ivory := Color(0.92, 0.95, 0.97)
		var cyan := Color(0.62, 0.86, 0.93)
		var teal := Color(0.33, 0.92, 0.74)
		var magenta := Color(0.86, 0.30, 0.62)
		var y := 0.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(cyan, 0.02), 1.0)
			y += 4.0
		var r := Rect2(c - Vector2(560, 470), Vector2(1120, 940))
		var a0 := _a(0.0)
		var L := 34.0
		for corner in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
			var p: Vector2 = corner[0]
			var d: Vector2 = corner[1]
			draw_line(p, p + Vector2(L * d.x, 0), Color(cyan, 0.8 * a0), 2.0)
			draw_line(p, p + Vector2(0, L * d.y), Color(cyan, 0.8 * a0), 2.0)
		draw_circle(r.position + Vector2(40, 48), 5, Color(0.96, 0.27, 0.32, a0 * (1.0 if fmod(_t, 1.2) < 0.75 else 0.2)))
		draw_string(mono, r.position + Vector2(56, 54), "SUBJECT-07   //   OBSERVATION REPORT   //   DAY 01-02", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(cyan, 0.7 * a0))
		draw_string(mono, Vector2(r.end.x - 190, r.position.y + 54), "LOG SEALED", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(magenta, 0.85 * a0))
		# heading
		var lx := r.position.x + 80
		var head := tr("ui/demo/heading")
		draw_string(title_font, Vector2(lx, r.position.y + 150), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(ivory, _a(0.05)))
		draw_line(Vector2(lx, r.position.y + 178), Vector2(r.end.x - 80, r.position.y + 178), Color(cyan, 0.4 * _a(0.05)), 1.0)
		# stat rows
		var ry := r.position.y + 240
		var bar_x := lx + 400
		var bar_w := 420.0
		var tiers := ["ui/demo/low", "ui/demo/mid", "ui/demo/high"]
		for i in rows.size():
			var a := _a(0.12 + i * 0.07)
			var row: Array = rows[i]
			var f := clampf(float(row[1]) / float(row[2]), 0.0, 1.0)
			draw_string(body_font, Vector2(lx, ry), tr(row[0]), HORIZONTAL_ALIGNMENT_LEFT, 380, 30, Color(ivory, 0.9 * a))
			var segs := 12
			var sw := bar_w / segs
			for k in segs:
				var on := (k + 0.5) / segs <= f * a
				draw_rect(Rect2(bar_x + k * sw, ry - 20, sw - 5, 18), Color(teal if on else cyan, (0.85 if on else 0.12) * a))
			var tier := tr(tiers[0] if f < 0.34 else (tiers[1] if f < 0.67 else tiers[2]))
			draw_string(mono, Vector2(bar_x + bar_w + 26, ry - 2), tier, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(teal, 0.9 * a))
			ry += 58
		# key choices
		ry += 22
		for i in choices.size():
			var a := _a(0.5 + i * 0.07)
			draw_string(mono, Vector2(lx, ry), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(magenta, a))
			draw_string(body_font, Vector2(lx + 34, ry), String(choices[i]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 200, 28, Color(ivory, 0.85 * a))
			ry += 48
		var ah := _a(0.74)
		draw_string(body_font, Vector2(lx, ry + 18), tr("ui/demo/hint"), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 160, 24, Color(cyan, 0.75 * ah))
		# coming soon
		var a2 := _a(0.84)
		var dy := r.end.y - 150
		draw_line(Vector2(lx, dy - 50), Vector2(r.end.x - 80, dy - 50), Color(cyan, 0.4 * a2), 1.0)
		var end_txt := tr("ui/demo/end")
		var ew := body_font.get_string_size(end_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(body_font, Vector2(c.x - ew / 2, dy), end_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(ivory, 0.8 * a2))
		var next_txt := tr("ui/demo/next")
		var nw := title_font.get_string_size(next_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string(title_font, Vector2(c.x - nw / 2, dy + 56), next_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(magenta, a2))
		if can_leave:
			var ct := tr("ui/demo/click")
			var cw := mono.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var blink := 0.35 + 0.45 * (0.5 + 0.5 * sin(_t * 3.0))
			draw_string(mono, Vector2(c.x - cw / 2, r.end.y + 50), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(cyan, blink))
