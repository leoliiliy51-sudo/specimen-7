class_name PhoneOverlay
extends Control
## A smartphone that slides up when a line is a text message.
##
## Timeline lines written as `〈Sender〉 message` (optionally several in one line:
## `〈앨리〉 오!!! 〈나〉 비밀.`) are shown as chat bubbles instead of in the
## textbox: other people on the left, the heroine (나 / Me / 私) on the right.
## Each contact has its own chat room: a message from someone else switches
## the screen to that person's room; her replies go to the room that is open.
## Incoming bubbles get a short "typing…" beat first. The amour textbox layer
## owns this node (so choice cards draw above it) and feeds it lines.

const SIZE := Vector2(400, 730)
const BUBBLE_MAX_W := 280.0
const FONT_PX := 22
## The quick menu sits this far above the bottom edge (quick_menu_layer.gd);
## the phone stays above it.
const QUICK_BAR_FROM_BOTTOM := 274.0

## Where the phone is while it is open (empty when closed). The choice layer
## reads this to lay reply cards out beside the phone instead of over it.
static var active_rect := Rect2()
const ME := ["나", "Me", "私"]
const MARK_RE := "〈([^〉]+)〉\\s*"
const TAG_RE := "\\[/?[a-zA-Z_]+[^\\]]*\\]"

const BEZEL := Color(0.05, 0.045, 0.08)
const SCREEN := Color(0.09, 0.085, 0.13)
const THEM := Color(0.20, 0.19, 0.27)
const MINE := Color(0.86, 0.69, 0.38)
const IVORY := Color(0.96, 0.93, 0.88)
const INK := Color(0.10, 0.08, 0.10)
const MUTED := Color(0.96, 0.93, 0.88, 0.55)

var is_open := false

var _list: VBoxContainer
var _scroll: ScrollContainer
var _title: Label
var _thread := ""   # whose chat room is on screen
var _tween: Tween
var _mark := RegEx.new()
var _tags := RegEx.new()


func _init() -> void:
	_mark.compile(MARK_RE)
	_tags.compile(TAG_RE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	modulate.a = 0.0
	visible = false


func _ready() -> void:
	var body := Panel.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size = SIZE
	body.add_theme_stylebox_override(&"panel", _box(BEZEL, 56, Color(0.86, 0.69, 0.38, 0.55), 2))
	add_child(body)

	var screen := Panel.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.position = Vector2(16, 16)
	screen.size = SIZE - Vector2(32, 32)
	screen.clip_contents = true
	screen.add_theme_stylebox_override(&"panel", _box(SCREEN, 42))
	add_child(screen)

	# camera notch
	var notch := Panel.new()
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notch.size = Vector2(110, 26)
	notch.position = Vector2((SIZE.x - 110) / 2.0, 24)
	notch.add_theme_stylebox_override(&"panel", _box(BEZEL, 13))
	add_child(notch)

	_title = _label("", 24, IVORY)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, 52)
	_title.size = Vector2(screen.size.x, 36)
	screen.add_child(_title)
	var rule := ColorRect.new()
	rule.color = Color(1, 1, 1, 0.08)
	rule.position = Vector2(24, 98)
	rule.size = Vector2(screen.size.x - 48, 1)
	screen.add_child(rule)

	_scroll = ScrollContainer.new()
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.position = Vector2(18, 110)
	_scroll.size = Vector2(screen.size.x - 36, screen.size.y - 140)
	screen.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.custom_minimum_size.x = _scroll.size.x
	_list.alignment = BoxContainer.ALIGNMENT_END
	_list.add_theme_constant_override(&"separation", 10)
	_scroll.add_child(_list)


## True when this textbox line is a text message (starts with 〈Sender〉).
func is_message(text: String) -> bool:
	return _strip(text).begins_with("〈")


## Show one textbox line (may hold several messages). `instant` skips the typing beat.
func show_line(text: String, instant := false) -> void:
	if not is_open:
		_open()
	var parts := _split(_strip(text))
	for p in parts:
		var mine: bool = p[0] in ME
		if not mine and p[0] != _thread:
			await _switch_thread(p[0], instant)
		if not mine and not instant:
			var dots := _bubble("•••", false, "")
			await get_tree().create_timer(0.45).timeout
			if not is_instance_valid(dots):
				return
			dots.queue_free()
		_bubble(p[1], mine, "")
		var snd := get_node_or_null(^"/root/Sound")
		if snd:
			snd.ui("hover", -8.0 if mine else -4.0)


func close() -> void:
	if not is_open:
		return
	is_open = false
	active_rect = Rect2()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.tween_property(self, "position:y", _rest_y() + 60.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(func() -> void:
		visible = false
		for c in _list.get_children():
			c.queue_free()
		_thread = ""
		_title.text = "")


## Leave the current chat room for `contact`'s: the old messages slide away.
func _switch_thread(contact: String, instant: bool) -> void:
	var had_room := _thread != "" and _list.get_child_count() > 0
	_thread = contact
	if had_room and not instant:
		var out := create_tween().set_parallel(true)
		out.tween_property(_list, "modulate:a", 0.0, 0.18)
		out.tween_property(_title, "modulate:a", 0.0, 0.18)
		await out.finished
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_title.text = contact
	_list.modulate.a = 1.0
	if had_room and not instant:
		_title.modulate.a = 0.0
		create_tween().tween_property(_title, "modulate:a", 1.0, 0.2)
	else:
		_title.modulate.a = 1.0


func _open() -> void:
	is_open = true
	visible = true
	_place()
	active_rect = Rect2(Vector2(position.x, _rest_y()), SIZE)
	position.y = _rest_y() + 120.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.3)
	_tween.tween_property(self, "position:y", _rest_y(), 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


## Centre of the (possibly widened) stage, in the space above the quick menu.
func _place() -> void:
	var area := get_parent_area_size() if get_parent() else Vector2(1920, 1080)
	position.x = (area.x - SIZE.x) / 2.0


func _rest_y() -> float:
	var area := get_parent_area_size() if get_parent() else Vector2(1920, 1080)
	var free_h := area.y - QUICK_BAR_FROM_BOTTOM - 16.0
	return maxf(24.0, (free_h - SIZE.y) / 2.0)


func _bubble(text: String, mine: bool, sender: String) -> Control:
	var row := VBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 4)
	if sender != "":
		var who := _label(sender, 20, MUTED)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(who)
	var holder := HBoxContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.alignment = BoxContainer.ALIGNMENT_END if mine else BoxContainer.ALIGNMENT_BEGIN
	row.add_child(holder)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _box(MINE if mine else THEM, 22)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override(&"panel", sb)
	holder.add_child(panel)
	var l := _label(text, FONT_PX, INK if mine else IVORY)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# wrap only long messages; short ones hug their text
	var font: Font = l.get_theme_font(&"font")
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x if font else BUBBLE_MAX_W
	l.custom_minimum_size.x = minf(w + 2.0, BUBBLE_MAX_W)
	panel.add_child(l)
	_list.add_child(row)
	row.modulate.a = 0.0
	row.scale = Vector2(0.92, 0.92)
	var t := create_tween().set_parallel(true)
	t.tween_property(row, "modulate:a", 1.0, 0.18)
	t.tween_property(row, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# keep the newest message in view
	(func() -> void: _scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)).call_deferred()
	return row


func _label(text: String, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size_px)
	l.add_theme_color_override(&"font_color", col)
	var locale := get_node_or_null(^"/root/Locale")
	if locale and locale.body_font:
		l.add_theme_font_override(&"font", locale.body_font)
	return l


func _box(col: Color, radius: int, border := Color(0, 0, 0, 0), border_w := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	return sb


func _strip(text: String) -> String:
	return _tags.sub(text, "", true).strip_edges()


## "〈A〉 x 〈B〉 y" -> [["A", "x"], ["B", "y"]]
func _split(text: String) -> Array:
	var out := []
	var matches := _mark.search_all(text)
	for i in matches.size():
		var m: RegExMatch = matches[i]
		var end: int = matches[i + 1].get_start() if i + 1 < matches.size() else text.length()
		var body := text.substr(m.get_end(), end - m.get_end()).strip_edges()
		if body != "":
			out.append([m.get_string(1), body])
	return out
