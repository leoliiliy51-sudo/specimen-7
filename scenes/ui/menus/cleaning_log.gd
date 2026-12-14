extends Control
## "관찰 기록" — the backlog, drawn as the observation terminal's transcript
## console (dark glass, hairline frame, numbered mono lines, scanlines).
## Opened through Menus: Menus.open(&"backlog") (also wheel-up in game).
##
## Entries come from LogBook (Dialogic simple history, tagged with ids), shown
## in the current language. Inertial wheel/drag scrolling; scrolling past the
## end closes the log, like most visual novels.

signal close_requested

const BACKDROP_SHADER := preload("res://scenes/ui/menus/menu_backdrop.gdshader")

const COVER := Rect2(296, 34, 1328, 1004)
const PAPER := Rect2(380, 54, 1214, 966)
const VIEW := Rect2(380, 226, 1214, 776)
const NAME_W := 176.0
const TEXT_W := 900.0
const ROW_PAD := 14.0
const MARGIN_X := 34.0 + NAME_W + 12.0   ## red margin line, relative to VIEW

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const CLOTH := Color(0.024, 0.036, 0.046, 0.97)  ## console housing
const PAPER_COL := Color(0.034, 0.052, 0.064)    ## transcript pane
const INK := Color(0.91, 0.95, 0.97)             ## transcript text
const INK_SOFT := Color(0.52, 0.62, 0.68)
const RED_INK := Color(0.33, 0.92, 0.74)         ## selected choices (teal)
const GILT := Color(0.62, 0.86, 0.93)            ## readout cyan-white
const IVORY := Color(0.91, 0.95, 0.97)
const GRID := Color(0.62, 0.86, 0.93)
const ALARM := Color(0.96, 0.27, 0.32)

var _backdrop_mat: ShaderMaterial
var _stage: Control
var _art: Control
var _view: Control
var _list: VBoxContainer
var _title: Label
var _subtitle: Label
var _clock: Label
var _status: Label
var _empty: Label
var _end_mark: Label
var _hint: Label

var _scroll := 0.0
var _vel := 0.0
var _dragging := false
var _bar_drag := false
var _overscroll := 0
var _overscroll_timer := 0.0
var _ready_to_scroll := false
var _busy := true


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


# --- Menus contract -------------------------------------------------------------

func open_menu(_args: Dictionary) -> void:
	_apply_fonts()
	_populate()
	await get_tree().process_frame
	await get_tree().process_frame
	var target := _max_scroll()
	_scroll = target + 90.0
	_apply_scroll()
	_ready_to_scroll = true
	_stage.modulate.a = 0.0
	_stage.position = Vector2(0, 24)
	_stage.rotation = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_method(_set_backdrop, 0.0, 1.0, 0.32)
	t.tween_property(_stage, "modulate:a", 1.0, 0.22)
	t.tween_property(_stage, "position", Vector2.ZERO, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_scroll", target, 0.7).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await t.finished
	_busy = false


func close_menu() -> void:
	_busy = true
	var t := create_tween().set_parallel(true)
	t.tween_property(_stage, "position:y", 56.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(_stage, "modulate:a", 0.0, 0.22)
	t.tween_method(_set_backdrop, 1.0, 0.0, 0.26)
	await t.finished


# --- construction --------------------------------------------------------------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = BACKDROP_SHADER
	backdrop.material = _backdrop_mat
	add_child(backdrop)

	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.pivot_offset = Vector2(960, 540)
	add_child(_stage)

	_art = NotebookArt.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.owner_log = self
	_stage.add_child(_art)

	_title = _label(Vector2(PAPER.position.x + 96, PAPER.position.y + 26), Vector2(640, 70))
	_subtitle = _label(Vector2(PAPER.position.x + 100, PAPER.position.y + 100), Vector2(640, 30))
	_clock = _label(Vector2(PAPER.end.x - 420, PAPER.position.y + 30), Vector2(360, 56))
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status = _label(Vector2(PAPER.end.x - 420, PAPER.position.y + 94), Vector2(360, 34))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_view = Control.new()
	_view.position = VIEW.position
	_view.size = VIEW.size
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_PASS
	_stage.add_child(_view)

	_list = VBoxContainer.new()
	_list.position = Vector2(0, 0)
	_list.size = Vector2(VIEW.size.x - 40, 10)
	_list.add_theme_constant_override(&"separation", 0)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_list)

	var fade := EdgeFade.new()
	fade.position = VIEW.position
	fade.size = VIEW.size
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(fade)

	_empty = _label(VIEW.position + Vector2(0, VIEW.size.y * 0.4), Vector2(VIEW.size.x, 60))
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_mark = _label(Vector2(VIEW.position.x, VIEW.end.y - 4), Vector2(VIEW.size.x, 26))
	_end_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_hint = _label(Vector2(COVER.position.x, COVER.end.y + 6), Vector2(COVER.size.x, 34))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _label(pos: Vector2, sz: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(l)
	return l


func _apply_fonts() -> void:
	var code: String = Locale.code
	_style(_title, Locale.title_font, 56 if not (code in ["en", "pt"]) else 60, INK)
	_title.text = tr("ui/ledger/log_title")
	_style(_subtitle, UI.mono_font(), 18, Color(INK_SOFT, 0.95))
	_subtitle.text = "OBSERVATION TRANSCRIPT  ·  SUBJECT-07"
	_style(_clock, Locale.body_font, 28 if not (code in ["en", "pt"]) else 30, GILT)
	_clock.text = _date_line()
	_style(_status, Locale.body_font, 22 if not (code in ["en", "pt"]) else 25, INK_SOFT)
	_status.text = tr("ui/ledger/wonderland") if GameState.is_wonderland else tr("ui/ledger/reality")
	_style(_empty, Locale.body_font, 30, Color(INK_SOFT, 0.8))
	_empty.text = tr("ui/ledger/log_empty")
	_style(_end_mark, UI.mono_font(), 18, Color(INK_SOFT, 0.0))
	_end_mark.text = "— END OF TRANSCRIPT —"
	_style(_hint, Locale.body_font, 20 if not (code in ["en", "pt"]) else 22, Color(IVORY, 0.7))
	_hint.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.85))
	_hint.add_theme_constant_override(&"shadow_offset_y", 2)
	_hint.text = tr("ui/ledger/log_hint")


## Date of the day being observed: "2XXX년 10월 3일 · 토요일" from ui/day/<n>,
## where n comes from the running timeline name (day1, day2 …).
func _date_day() -> int:
	var n := 1
	var d := get_node_or_null(^"/root/Dialogic")
	if d and d.current_timeline:
		var path: String = d.current_timeline.resource_path.get_file().get_basename()
		var digits := path.trim_prefix("day").split("_")[0]
		if digits.is_valid_int():
			n = int(digits)
	return n


func _date_line() -> String:
	var n := _date_day()
	var key := "ui/day/%d" % n
	var t := tr(key)
	return ("DAY %d" % n) if t == key else t


func _style(l: Label, f: Font, sz: int, col: Color) -> void:
	l.add_theme_font_override(&"font", f)
	l.add_theme_font_size_override(&"font_size", sz)
	l.add_theme_color_override(&"font_color", col)


func _populate() -> void:
	for c in _list.get_children():
		c.queue_free()
	var entries: Array[Dictionary] = LogBook.entries()
	_empty.visible = entries.is_empty()
	var code: String = Locale.code
	var text_size := 29 if (code in ["en", "pt"]) else 27
	var name_size := 25 if (code in ["en", "pt"]) else 23
	var last_speaker := "<none>"
	var line_no := 0
	for e in entries:
		line_no += 1
		var row := LogRow.new()
		row.line_no = line_no
		var kind := str(e.get("event_type", ""))
		row.kind = kind
		row.suit = int(e.get("suit", -1))
		var speaker := LogBook.speaker_name(e) if kind == "Text" else ""
		var body := LogBook.keep_hangul_words(LogBook.entry_text(e))
		if kind == "Choice":
			row.setup(tr("ui/ledger/log_chose"), RED_INK, body, RED_INK, name_size - 4, text_size, true)
		elif speaker != "":
			var col := _ink_tone(LogBook.speaker_color(e))
			# Repeat lines from the same speaker get a lighter name.
			var same := speaker == last_speaker
			row.setup(speaker, Color(col, 0.55) if same else col, body, INK, name_size, text_size, false)
		else:
			row.setup("", INK_SOFT, body, INK_SOFT, name_size, text_size, false)
		last_speaker = speaker if kind == "Text" else "<none>"
		_list.add_child(row)


static func _ink_tone(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 0.8, 0.0, 1.0), maxf(c.v, 0.8))


# --- scrolling ------------------------------------------------------------------

func _max_scroll() -> float:
	return maxf(0.0, _list.get_combined_minimum_size().y + 24.0 - VIEW.size.y)


func _process(delta: float) -> void:
	if not _ready_to_scroll:
		return
	var max_s := _max_scroll()
	if not _dragging and not _bar_drag:
		_scroll += _vel * delta
		_vel *= exp(-7.5 * delta)
		if absf(_vel) < 4.0:
			_vel = 0.0
		# rubber band at the ends
		if _scroll < 0.0:
			_scroll = lerpf(_scroll, 0.0, 1.0 - exp(-14.0 * delta))
			_vel *= 0.6
		elif _scroll > max_s and not _busy:
			_scroll = lerpf(_scroll, max_s, 1.0 - exp(-14.0 * delta))
			_vel *= 0.6
	if _overscroll_timer > 0.0:
		_overscroll_timer -= delta
		if _overscroll_timer <= 0.0:
			_overscroll = 0
	_apply_scroll()


func _apply_scroll() -> void:
	_list.position.y = -roundf(_scroll)
	_list.size.x = VIEW.size.x - 40
	var max_s := _max_scroll()
	var at_end := _scroll >= max_s - 2.0
	var a := 0.75 if at_end and max_s > 0.0 else 0.0
	_end_mark.add_theme_color_override(&"font_color", Color(INK_SOFT, lerpf(_end_mark.get_theme_color(&"font_color").a, a, 0.2)))
	_art.queue_redraw()


func scroll_ratio() -> Vector2:
	## (thumb start, thumb length) as fractions of the track
	var total := _list.get_combined_minimum_size().y + 24.0
	if total <= VIEW.size.y:
		return Vector2(0, 1)
	var length := clampf(VIEW.size.y / total, 0.08, 1.0)
	var pos := clampf(_scroll / maxf(total - VIEW.size.y, 1.0), 0.0, 1.0) * (1.0 - length)
	return Vector2(pos, length)


func _wheel(dir: float) -> void:
	var max_s := _max_scroll()
	if dir > 0.0 and _scroll >= max_s - 2.0 and not _busy:
		_overscroll += 1
		_overscroll_timer = 0.6
		_vel += 260.0
		if _overscroll >= 2:
			close_requested.emit()
		return
	_overscroll = 0
	_vel += dir * 1700.0
	_vel = clampf(_vel, -5200.0, 5200.0)


func _track_rect() -> Rect2:
	return Rect2(PAPER.end.x - 30, VIEW.position.y + 8, 10, VIEW.size.y - 16)


# --- input -----------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					_wheel(-1.0)
				MOUSE_BUTTON_WHEEL_DOWN:
					_wheel(1.0)
				MOUSE_BUTTON_RIGHT:
					if not _busy:
						close_requested.emit()
				MOUSE_BUTTON_LEFT:
					var p: Vector2 = event.position
					if _track_rect().grow(14).has_point(p):
						_bar_drag = true
						_bar_to(p.y)
					elif VIEW.has_point(p):
						_dragging = true
						_vel = 0.0
					elif not COVER.grow(30).has_point(p) and not _busy:
						close_requested.emit()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = false
			_bar_drag = false
	elif event is InputEventMouseMotion:
		if _bar_drag:
			_bar_to(event.position.y)
		elif _dragging:
			_scroll -= event.relative.y
			_vel = -event.velocity.y
		_art.hover_y = event.position.y if VIEW.has_point(event.position) else -1.0


func _bar_to(y: float) -> void:
	var tr := _track_rect()
	var r := scroll_ratio()
	var f := clampf((y - tr.position.y - r.y * tr.size.y * 0.5) / maxf(tr.size.y * (1.0 - r.y), 1.0), 0.0, 1.0)
	_scroll = f * _max_scroll()
	_vel = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or _busy:
		return
	var handled := true
	if event.is_action_pressed(&"ui_up"):
		_vel -= 900.0
	elif event.is_action_pressed(&"ui_down"):
		_vel += 900.0
	elif event.is_action_pressed(&"ui_page_up"):
		_scroll -= VIEW.size.y * 0.85
	elif event.is_action_pressed(&"ui_page_down"):
		_scroll += VIEW.size.y * 0.85
	elif event.is_action_pressed(&"ui_home"):
		_scroll = 0.0
	elif event.is_action_pressed(&"ui_end"):
		_scroll = _max_scroll()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _set_backdrop(v: float) -> void:
	_backdrop_mat.set_shader_parameter(&"amount", v)


# --- pieces -----------------------------------------------------------------------

## One logged line: line number, name column + text (choices are marked ▶ in teal).
class LogRow extends Control:
	var kind := "Text"
	var suit := -1
	var line_no := 0
	var _name: Label
	var _text: RichTextLabel
	var _is_choice := false

	func setup(speaker: String, name_col: Color, body: String, body_col: Color, name_size: int, text_size: int, is_choice: bool) -> void:
		_is_choice = is_choice
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name = Label.new()
		_name.text = speaker
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_name.add_theme_font_override(&"font", Locale.title_font if not is_choice else Locale.body_font)
		_name.add_theme_font_size_override(&"font_size", name_size)
		_name.add_theme_color_override(&"font_color", name_col)
		_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name.max_lines_visible = 2
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_name)
		_text = RichTextLabel.new()
		_text.bbcode_enabled = true
		_text.fit_content = true
		_text.scroll_active = false
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Locale.apply_rich_fonts(_text, text_size)
		_text.add_theme_color_override(&"default_color", body_col)
		_text.add_theme_constant_override(&"line_separation", 4)
		_text.text = body
		add_child(_text)
		_layout()

	func _layout() -> void:
		var left := 34.0 + NAME_W
		_name.position = Vector2(30, ROW_PAD + 2)
		_name.custom_minimum_size = Vector2(NAME_W - 8, 0)
		_name.size = Vector2(NAME_W - 8, 40)
		_text.position = Vector2(left + 26, ROW_PAD)
		_text.size = Vector2(TEXT_W, 10)
		_text.custom_minimum_size = Vector2(TEXT_W, 0)
		var h := maxf(maxf(_text.get_content_height(), 38.0), _name.get_minimum_size().y - 2.0)
		custom_minimum_size = Vector2(left + 26 + TEXT_W, h + ROW_PAD * 2)
		_text.size.y = h

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_READY:
			if _text:
				_layout.call_deferred()

	func _draw() -> void:
		var y := size.y - 1
		draw_line(Vector2(34, y), Vector2(size.x, y), Color(GILT, 0.07), 1.0)
		var mono := UI.mono_font()
		draw_string(mono, Vector2(2, ROW_PAD + 20), "%04d" % line_no, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(GILT, 0.3))
		if _is_choice:
			# a teal selection marker on the margin line and a faint row wash
			draw_rect(Rect2(Vector2(34, 2), Vector2(size.x - 34, size.y - 4)), Color(RED_INK, 0.05))
			var c := Vector2(MARGIN_X, ROW_PAD + 20)
			draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), PAPER_COL)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -7), c + Vector2(7, 0), c + Vector2(-5, 7)]), RED_INK)


## Pane-coloured fades so rows melt into the header rule and pane bottom.
class EdgeFade extends Control:
	func _draw() -> void:
		var w := size.x - 46.0
		var top := 26.0
		var bottom := 34.0
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, top), Vector2(0, top)]),
			PackedColorArray([PAPER_COL, PAPER_COL, Color(PAPER_COL, 0), Color(PAPER_COL, 0)]))
		var y := size.y - bottom
		draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(w, y), Vector2(w, size.y), Vector2(0, size.y)]),
			PackedColorArray([Color(PAPER_COL, 0), Color(PAPER_COL, 0), PAPER_COL, PAPER_COL]))


## Console body: housing with brackets, transcript pane with a faint grid,
## header rule with ticks, margin line, scrollbar, REC line and scanlines.
class NotebookArt extends Control:
	var owner_log: Control
	var hover_y := -1.0:
		set(v): hover_y = v; queue_redraw()
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		for i in 5:
			draw_rect(COVER.grow(4.0 + i * 6.0), Color(0.33, 0.92, 0.74, 0.016 * (5 - i)))
		draw_rect(COVER, CLOTH)
		draw_rect(COVER, Color(GILT, 0.25), false, 1.0)
		UI.corner_brackets(self, COVER.grow(6.0), 34.0, Color(GILT, 0.85), 2.0)
		draw_rect(PAPER, PAPER_COL)
		draw_rect(PAPER, Color(GILT, 0.14), false, 1.0)
		UI.grid(self, PAPER.grow(-10.0), 24.0, Color(GRID, 0.02))
		# left rail: vertical scale with ticks
		var rail_x := (COVER.position.x + PAPER.position.x) * 0.5
		draw_line(Vector2(rail_x, PAPER.position.y + 20), Vector2(rail_x, PAPER.end.y - 20), Color(GILT, 0.25), 1.0)
		var ty := PAPER.position.y + 20.0
		var ti := 0
		while ty < PAPER.end.y - 20:
			draw_line(Vector2(rail_x, ty), Vector2(rail_x + (12.0 if ti % 5 == 0 else 5.0), ty), Color(GILT, 0.25), 1.0)
			ty += 12.0
			ti += 1
		# header rule with ticks
		var hy := VIEW.position.y - 12
		draw_line(Vector2(PAPER.position.x + 30, hy), Vector2(PAPER.end.x - 30, hy), Color(GILT, 0.5), 1.0)
		var tx := PAPER.position.x + 30.0
		ti = 0
		while tx < PAPER.end.x - 30:
			draw_line(Vector2(tx, hy), Vector2(tx, hy + (6.0 if ti % 5 == 0 else 3.0)), Color(GILT, 0.25), 1.0)
			tx += 12.0
			ti += 1
		# margin line between names and text
		var mx := VIEW.position.x + MARGIN_X
		draw_line(Vector2(mx, hy + 8), Vector2(mx, PAPER.end.y - 6), Color(GILT, 0.16), 1.0)
		# hover wash on the row under the mouse
		if hover_y >= 0.0 and owner_log:
			var list: Control = owner_log._list
			for row in list.get_children():
				var r := Rect2(VIEW.position + row.position + list.position, row.size)
				if r.position.y <= hover_y and r.end.y > hover_y:
					var clip := r.intersection(VIEW)
					draw_rect(clip.grow_individual(-24, 0, -36, 0), Color(GILT, 0.06))
					draw_rect(Rect2(clip.position.x + 24, clip.position.y, 2, clip.size.y), Color(GILT, 0.6))
					break
		# scrollbar
		if owner_log:
			var tr: Rect2 = owner_log._track_rect()
			var sr: Vector2 = owner_log.scroll_ratio()
			if sr.y < 1.0:
				draw_rect(Rect2(tr.position.x + 4, tr.position.y, 1, tr.size.y), Color(GILT, 0.2))
				var th := Rect2(tr.position.x + 2, tr.position.y + sr.x * tr.size.y, tr.size.x - 4, sr.y * tr.size.y)
				draw_rect(th, Color(GILT, 0.75))
		# status line above the console: REC dot, feed id, live clock
		var mono := UI.mono_font()
		var y := COVER.position.y - 10.0
		var blink := 1.0 if fmod(_time, 1.2) < 0.75 else 0.25
		draw_circle(Vector2(COVER.position.x + 8, y - 6), 5.0, Color(ALARM, blink))
		draw_string(mono, Vector2(COVER.position.x + 22, y), "REC  ·  TRANSCRIPT  ·  B2 OBSERVATION WARD  ·  CAM-07", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(GILT, 0.55))
		var sec := int(_time) + 40 * 60 + 11 * 3600
		var ts := "2XXX.10.03  %02d:%02d:%02d" % [sec / 3600 % 24, sec / 60 % 60, sec % 60]
		var tw := mono.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(mono, Vector2(COVER.end.x - tw, y), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(GILT, 0.55))
		UI.scanlines(self, COVER, Color(0, 0, 0, 0.12), 3.0)
