extends Control
## "관찰 기록" — the backlog, drawn as the researcher's bound laboratory notebook
## (bookcloth cover, sewn spine, graph-ruled page).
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

const CLOTH := Color(0.07, 0.13, 0.11)          ## bottle-green bookcloth
const PAPER_COL := Color(0.93, 0.91, 0.83)
const INK := Color(0.17, 0.12, 0.10)
const INK_SOFT := Color(0.42, 0.35, 0.30)
const RED_INK := Color(0.62, 0.11, 0.16)
const GILT := Color(0.78, 0.66, 0.43)
const IVORY := Color(0.96, 0.93, 0.88)
const GRID := Color(0.30, 0.48, 0.50)            ## graph-paper ruling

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
	_stage.position = Vector2(0, 70)
	_stage.rotation = deg_to_rad(-1.2)
	var t := create_tween().set_parallel(true)
	t.tween_method(_set_backdrop, 0.0, 1.0, 0.32)
	t.tween_property(_stage, "modulate:a", 1.0, 0.22)
	t.tween_property(_stage, "position", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_stage, "rotation", 0.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	_style(_title, Locale.title_font, 56 if code != "en" else 60, INK)
	_title.text = tr("ui/ledger/log_title")
	_style(_subtitle, Locale.display_font, 19, Color(INK_SOFT, 0.9))
	_subtitle.text = "FIELD  NOTES   ·   SPECIMEN  No. 7"
	_style(_clock, Locale.body_font, 30 if code != "en" else 32, RED_INK)
	_clock.text = _date_line()
	_style(_status, Locale.body_font, 22 if code != "en" else 25, INK_SOFT)
	_status.text = tr("ui/ledger/wonderland") if GameState.is_wonderland else tr("ui/ledger/reality")
	_style(_empty, Locale.body_font, 30, Color(INK_SOFT, 0.8))
	_empty.text = tr("ui/ledger/log_empty")
	_style(_end_mark, Locale.display_font, 20, Color(INK_SOFT, 0.0))
	_end_mark.text = "—   ·   —"
	_style(_hint, Locale.body_font, 20 if code != "en" else 22, Color(IVORY, 0.7))
	_hint.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.85))
	_hint.add_theme_constant_override(&"shadow_offset_y", 2)
	_hint.text = tr("ui/ledger/log_hint")


## Date of the day being observed: "1891년 10월 3일 · 토요일" from ui/day/<n>,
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
	var text_size := 29 if code == "en" else 27
	var name_size := 25 if code == "en" else 23
	var last_speaker := "<none>"
	for e in entries:
		var row := LogRow.new()
		var kind := str(e.get("event_type", ""))
		row.kind = kind
		row.suit = int(e.get("suit", -1))
		var speaker := LogBook.speaker_name(e) if kind == "Text" else ""
		var body := LogBook.keep_hangul_words(LogBook.entry_text(e))
		if kind == "Choice":
			row.setup(tr("ui/ledger/log_chose"), RED_INK.darkened(0.1), body, RED_INK, name_size - 4, text_size, true)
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
	return Color.from_hsv(c.h, clampf(c.s * 1.15 + 0.1, 0.0, 1.0), minf(c.v, 0.52))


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

## One logged line: name column + text (choices get a red-ink tick on the margin).
class LogRow extends Control:
	var kind := "Text"
	var suit := -1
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
		var x := 34.0
		while x < size.x:
			draw_line(Vector2(x, y), Vector2(x + 5, y), Color(INK, 0.16), 1.0)
			x += 11.0
		if _is_choice:
			# a red-ink tick box sitting on the margin line
			var c := Vector2(MARGIN_X, ROW_PAD + 20)
			var box := Rect2(c - Vector2(11, 11), Vector2(22, 22))
			draw_rect(box.grow(4), PAPER_COL)
			draw_rect(box, Color(RED_INK, 0.85), false, 1.6)
			draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(10, -10)]), RED_INK, 2.6, true)


## Paper-coloured fades so rows melt into the header rule and page bottom.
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


## Notebook body: cloth cover, sewn spine, graph paper, header rules, margin line,
## scrollbar and the row-hover wash.
class NotebookArt extends Control:
	var owner_log: Control
	var hover_y := -1.0:
		set(v): hover_y = v; queue_redraw()

	func _draw() -> void:
		# shadow + cover
		for i in 6:
			draw_rect(Rect2(COVER.position + Vector2(16, 22), COVER.size).grow(i * 6.0), Color(0, 0, 0, 0.07))
		var sb := StyleBoxFlat.new()
		sb.bg_color = CLOTH
		sb.set_corner_radius_all(4)
		sb.border_color = CLOTH.darkened(0.5)
		sb.set_border_width_all(3)
		draw_style_box(sb, COVER)
		var x := COVER.position.x + 10
		while x < COVER.end.x - 10:
			draw_line(Vector2(x, COVER.position.y + 8), Vector2(x, COVER.end.y - 8), Color(1, 1, 1, 0.02), 1.0)
			x += 6.0
		# page stack edge + paper
		for i in 4:
			draw_rect(Rect2(PAPER.position + Vector2(4 + i * 2.5, 4 + i * 2.5), PAPER.size), PAPER_COL.darkened(0.08 + i * 0.03))
		draw_rect(PAPER, PAPER_COL)
		var shade := PAPER_COL.darkened(0.12)
		draw_polygon(PackedVector2Array([PAPER.position, PAPER.position + Vector2(70, 0), Vector2(PAPER.position.x + 70, PAPER.end.y), Vector2(PAPER.position.x, PAPER.end.y)]),
			PackedColorArray([shade, Color(PAPER_COL, 0), Color(PAPER_COL, 0), shade]))
		# graph ruling (fine 0.5 cm grid, bold every 5)
		var g0 := PAPER.position + Vector2(56, 14)
		var gx := g0.x
		var gi := 0
		while gx < PAPER.end.x - 12:
			draw_line(Vector2(gx, g0.y), Vector2(gx, PAPER.end.y - 12), Color(GRID, 0.16 if gi % 5 == 0 else 0.07), 1.0)
			gx += 22.0
			gi += 1
		var gy := g0.y
		gi = 0
		while gy < PAPER.end.y - 12:
			draw_line(Vector2(g0.x, gy), Vector2(PAPER.end.x - 12, gy), Color(GRID, 0.16 if gi % 5 == 0 else 0.07), 1.0)
			gy += 22.0
			gi += 1
		# header rules
		var hy := VIEW.position.y - 12
		draw_line(Vector2(PAPER.position.x + 60, hy), Vector2(PAPER.end.x - 30, hy), Color(RED_INK, 0.75), 2.0)
		draw_line(Vector2(PAPER.position.x + 60, hy + 5), Vector2(PAPER.end.x - 30, hy + 5), Color(RED_INK, 0.45), 1.0)
		# margin line between names and text
		var mx := VIEW.position.x + MARGIN_X
		draw_line(Vector2(mx, hy + 8), Vector2(mx, PAPER.end.y - 6), Color(RED_INK, 0.28), 1.5)
		# hover wash on the row under the mouse
		if hover_y >= 0.0 and owner_log:
			var list: Control = owner_log._list
			for row in list.get_children():
				var r := Rect2(VIEW.position + row.position + list.position, row.size)
				if r.position.y <= hover_y and r.end.y > hover_y:
					var clip := r.intersection(VIEW)
					draw_rect(clip.grow_individual(-24, 0, -36, 0), Color(0.62, 0.72, 0.44, 0.12))
					break
		# scrollbar
		if owner_log:
			var tr: Rect2 = owner_log._track_rect()
			var sr: Vector2 = owner_log.scroll_ratio()
			if sr.y < 1.0:
				draw_rect(Rect2(tr.position.x + 4, tr.position.y, 2, tr.size.y), Color(INK, 0.15))
				var th := Rect2(tr.position.x, tr.position.y + sr.x * tr.size.y, tr.size.x, sr.y * tr.size.y)
				var tsb := StyleBoxFlat.new()
				tsb.bg_color = Color(GILT, 0.85)
				tsb.set_corner_radius_all(5)
				draw_style_box(tsb, th)
		# sewn spine: dark leather strip with stitch marks and a brass corner
		var spine := Rect2(COVER.position.x, COVER.position.y, PAPER.position.x - COVER.position.x - 6, COVER.size.y)
		draw_rect(spine.grow_individual(0, -2, 0, -2), CLOTH.darkened(0.45))
		draw_line(Vector2(spine.end.x, COVER.position.y + 10), Vector2(spine.end.x, COVER.end.y - 10), Color(0, 0, 0, 0.5), 3.0)
		var y := PAPER.position.y + 30
		while y < PAPER.end.y - 20:
			draw_line(Vector2(PAPER.position.x + 10, y), Vector2(PAPER.position.x + 10, y + 14), Color(INK, 0.35), 1.4)
			draw_circle(Vector2(PAPER.position.x + 10, y), 1.6, Color(INK, 0.4))
			y += 38.0
		for i in 3:
			var by := COVER.position.y + 140 + i * (COVER.size.y - 280) / 2.0
			draw_line(Vector2(spine.position.x + 14, by), Vector2(spine.end.x - 14, by), Color(GILT, 0.55), 2.0)
		# brass corner protectors on the cover
		for cc in [Vector2(COVER.end.x, COVER.position.y), COVER.end]:
			var sx := -1.0
			var sy := 1.0 if cc.y == COVER.position.y else -1.0
			draw_colored_polygon(PackedVector2Array([cc, cc + Vector2(36 * sx, 0), cc + Vector2(0, 36 * sy)]), Color(GILT, 0.75))
		# paper label on the cover (accession number of the volume)
		var tag := Rect2(COVER.end.x - 214, COVER.position.y - 8, 154, 44)
		draw_rect(tag, PAPER_COL.darkened(0.06))
		draw_rect(tag.grow(-3), Color(INK, 0.5), false, 1.0)
		if Locale.display_font:
			var s := "VOL. %s" % ["I", "II", "III", "IV", "V", "VI", "VII"][clampi(int(owner_log._date_day()) - 1, 0, 6)] if owner_log else "VOL. I"
			var w := Locale.display_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(Locale.display_font, Vector2(tag.get_center().x - w * 0.5, tag.end.y - 13), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
