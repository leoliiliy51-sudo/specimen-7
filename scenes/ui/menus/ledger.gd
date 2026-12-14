extends Control
## "관찰 기록부" — the observation-record archive terminal used as the save/load menu.
## Opened through Menus: Menus.open(&"save") / Menus.open(&"load").
##
## Volumes 01–04 hold the 24 manual records (6 per volume, 3 per pane), volume
## AUTO holds the auto and quick records. Mouse, wheel and keyboard all work:
##   ← → ↑ ↓  move between entries (past the edge turns the page)
##   Q / E, PageUp / PageDown, wheel   turn pages      1–5  jump to a tab
##   Enter / Space  record (save) or open (load)      Delete  erase
##   Esc / right-click  close (or cancel a confirmation)

signal close_requested

const BookArt := preload("res://scenes/ui/menus/ledger_book_art.gd")
const SlotCard := preload("res://scenes/ui/menus/ledger_slot_card.gd")
const InkStamp := preload("res://scenes/ui/menus/ink_stamp.gd")
const PaperSlip := preload("res://scenes/ui/menus/paper_slip.gd")
const BACKDROP_SHADER := preload("res://scenes/ui/menus/menu_backdrop.gdshader")
const UI := preload("res://scenes/ui/common/amour_ui.gd")

const SPREADS := 5
const PER_SPREAD := 6
const AUTO_SPREAD := 4
const INK := Color(0.91, 0.95, 0.97)          ## readout text
const INK_SOFT := Color(0.50, 0.60, 0.66)
const RED_INK := Color(0.33, 0.92, 0.74)      ## active (teal)
const IVORY := Color(0.91, 0.95, 0.97)
const GILT := Color(0.62, 0.86, 0.93)

var mode := "load"

var _backdrop: ColorRect
var _backdrop_mat: ShaderMaterial
var _stage: Control
var _art: Control
var _cards_root: Control
var _cards: Array = []
var _header := {}
var _hint: Label
var _veil: ColorRect
var _slip: Control
var _stamp: Control

var _spread := 0
var _focus := 0
var _busy := true
var _can_save := false
var _thumb: Image
var _pending_load := ""
var _just_saved := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_build()


# --- Menus contract ---------------------------------------------------------

func open_menu(args: Dictionary) -> void:
	_can_save = SaveService.can_save()
	# Grab the game frame before this menu is ever drawn.
	if _can_save:
		_thumb = SaveService.capture_thumbnail()
	mode = str(args.get("mode", "load"))
	if mode == "save" and not _can_save:
		mode = "load"
	_pick_start()
	_apply_fonts()
	_refresh_header()
	_fill_spread(false)
	_set_cards_alpha(0.0)
	_header_alpha(0.0)
	await _play_open()
	_busy = false


func close_menu() -> void:
	_busy = true
	if _slip:
		_slip.queue_free()
	if _pending_load != "":
		# Straight to black; SaveService takes over from a black screen.
		var t := create_tween()
		t.tween_property(_veil, "color:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
		await t.finished
		SaveService.load_slot.call_deferred(_pending_load, true, true)
		return
	var t2 := create_tween().set_parallel(true)
	t2.tween_method(_set_cards_alpha, 1.0, 0.0, 0.14)
	t2.tween_method(_header_alpha, 1.0, 0.0, 0.14)
	t2.chain().tween_property(_art, "open_t", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t2.parallel().tween_property(_stage, "position:y", 24.0, 0.42).set_delay(0.14)
	t2.chain().set_parallel(true)
	t2.tween_property(_stage, "modulate:a", 0.0, 0.18)
	t2.tween_method(_set_backdrop, 1.0, 0.0, 0.22)
	await t2.finished


# --- construction -------------------------------------------------------------

func _build() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = BACKDROP_SHADER
	_backdrop.material = _backdrop_mat
	add_child(_backdrop)

	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.pivot_offset = Vector2(960, 540)
	add_child(_stage)

	_art = BookArt.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.spread_count = SPREADS
	_stage.add_child(_art)

	for key in ["title", "subtitle", "mode_save", "mode_load", "spread", "auto_note"]:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(l)
		_header[key] = l
	var lp: Rect2 = BookArt.LEFT_PAGE
	var rp: Rect2 = BookArt.RIGHT_PAGE
	_header.title.position = lp.position + Vector2(40, 14)
	_header.title.size = Vector2(lp.size.x - 80, 66)
	_header.subtitle.position = lp.position + Vector2(42, 78)
	_header.subtitle.size = Vector2(lp.size.x - 80, 30)
	_header.mode_save.position = rp.position + Vector2(48, 30)
	_header.mode_save.size = Vector2(210, 56)
	_header.mode_load.position = rp.position + Vector2(268, 30)
	_header.mode_load.size = Vector2(210, 56)
	for k in ["mode_save", "mode_load"]:
		_header[k].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header.spread.position = rp.position + Vector2(rp.size.x - 230, 40)
	_header.spread.size = Vector2(190, 40)
	_header.spread.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_header.auto_note.position = rp.position + Vector2(120, 580)
	_header.auto_note.size = Vector2(rp.size.x - 240, 160)
	_header.auto_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header.auto_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_cards_root = Control.new()
	_cards_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_cards_root)
	for i in PER_SPREAD:
		var card := SlotCard.new()
		_cards_root.add_child(card)
		card.position = _card_pos(i)
		card.activated.connect(func(c: Control) -> void: _on_card_activated(_cards.find(c)))
		card.delete_requested.connect(func(c: Control) -> void: _request_delete(_cards.find(c)))
		card.hovered.connect(_on_card_hovered)
		_cards.append(card)

	_stamp = InkStamp.new()
	_stamp.visible = false
	_stage.add_child(_stamp)

	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(150, 1018)
	_hint.size = Vector2(760, 40)
	_stage.add_child(_hint)

	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(0.0, 0.008, 0.012, 0.0)
	add_child(_veil)


func _on_card_hovered(c: Control) -> void:
	if not _busy:
		_set_focus(_cards.find(c))


## Row r (0..2) on the left page for i < 3, right page otherwise.
func _card_pos(i: int) -> Vector2:
	var page: Rect2 = BookArt.LEFT_PAGE if i < 3 else BookArt.RIGHT_PAGE
	var row := i % 3
	var x := page.position.x + (30.0 if i < 3 else 46.0)
	return Vector2(x, page.position.y + BookArt.HEADER_H + 22.0 + row * (SlotCard.SIZE.y + 12.0))


func _apply_fonts() -> void:
	var body: Font = Locale.body_font
	var title: Font = Locale.title_font
	var display: Font = Locale.display_font
	var code: String = Locale.code
	var bsize := 26 if (code in ["en", "pt"]) else 23
	_art.title_font = title
	_art.display_font = display
	_art.cover_title = tr("ui/ledger/title")
	_style(_header.title, title, 54 if not (code in ["en", "pt"]) else 58, INK)
	_style(_header.subtitle, UI.mono_font(), 18, Color(INK_SOFT, 0.95))
	_header.subtitle.text = "ASHFORD INSTITUTE OF LIFE SCIENCES  ·  OBSERVATION RECORDS"
	_style(_header.spread, UI.mono_font(), 22, Color(INK, 0.7))
	for k in ["mode_save", "mode_load"]:
		_style(_header[k], title, 29 if not (code in ["en", "pt"]) else 33, INK_SOFT)
	_style(_header.auto_note, body, 22 if not (code in ["en", "pt"]) else 25, Color(INK_SOFT, 0.85))
	_header.auto_note.text = Locale.keep_words(tr("ui/ledger/auto_note"))
	_style(_hint, body, 21 if not (code in ["en", "pt"]) else 23, Color(IVORY, 0.72))
	_hint.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
	_hint.add_theme_constant_override(&"shadow_offset_y", 2)
	_hint.text = tr("ui/ledger/hint")
	for card in _cards:
		card.apply_fonts(body, display, bsize)
	_stamp.font = title
	_stamp.small_font = display


func _style(l: Label, f: Font, sz: int, col: Color) -> void:
	l.add_theme_font_override(&"font", f)
	l.add_theme_font_size_override(&"font_size", sz)
	l.add_theme_color_override(&"font_color", col)


# --- state ----------------------------------------------------------------------

func _slot_for(spread: int, i: int) -> String:
	if spread == AUTO_SPREAD:
		return [SaveService.AUTO, SaveService.QUICK][i] if i < 2 else ""
	return SaveService.slot_name(spread * PER_SPREAD + i)


func _pick_start() -> void:
	var latest := SaveService.latest_slot()
	if mode == "save":
		# Most recent manual room, else the first vacant one.
		var best := ""
		var best_t := -1
		for i in SaveService.SLOT_COUNT:
			var info := SaveService.get_info(SaveService.slot_name(i))
			if not info.is_empty() and int(info.time) > best_t:
				best_t = int(info.time)
				best = SaveService.slot_name(i)
		if best == "":
			best = SaveService.slot_name(0)
		latest = best
	if latest == "":
		_spread = 0
		_focus = 0
		return
	for s in SPREADS:
		for i in PER_SPREAD:
			if _slot_for(s, i) == latest:
				_spread = s
				_focus = i
				return


func _fill_spread(keep_develop := true) -> void:
	_art.spread = _spread
	var labels := PackedStringArray()
	if _spread == AUTO_SPREAD:
		labels = PackedStringArray(["A-1", "A-2"])
	else:
		labels = PackedStringArray(["%02d" % (_spread * 2 + 1), "%02d" % (_spread * 2 + 2)])
	_art.page_labels = labels
	_header.spread.text = "VOL " + (["01", "02", "03", "04", "AUTO"][_spread]) + " / 04"
	_header.auto_note.visible = _spread == AUTO_SPREAD
	for i in PER_SPREAD:
		var card = _cards[i]
		var slot := _slot_for(_spread, i)
		card.visible = slot != ""
		if slot == "":
			continue
		card.slot = slot
		card.info = SaveService.get_info(slot)
		card.thumb = SaveService.get_thumbnail(slot) if not card.info.is_empty() else null
		card.deletable = true
		var writable := slot != SaveService.AUTO and slot != SaveService.QUICK
		card.enabled = (writable and _can_save) if mode == "save" else not card.info.is_empty()
		if not keep_develop:
			card.develop = 0.0
		card.set_content(_card_texts(slot, card.info))
		card.focused = i == _focus and not _busy
	_refresh_focus()


func _card_texts(slot: String, info: Dictionary) -> Dictionary:
	var out := {}
	match slot:
		SaveService.AUTO: out.room = "AUTO"
		SaveService.QUICK: out.room = "QUICK"
		_: out.room = "REC_%s" % slot.trim_prefix("slot_")
	if info.is_empty():
		var writable := slot != SaveService.AUTO and slot != SaveService.QUICK
		out.vacant = Locale.keep_words(tr("ui/ledger/vacant_hint") if mode == "save" and writable and _can_save else tr("ui/ledger/vacant"))
		return out
	var state: Dictionary = info.get("state", {})
	var in_wonderland: bool = state.get("is_wonderland", false)
	if in_wonderland or int(info.get("minute", 0)) > 0:
		out.clock = "%s" % str(info.get("clock", "00:00"))
	else:
		out.clock = tr("ui/ledger/before_midnight")
		out.clock_small = true
	var timeline := str(info.get("timeline", ""))
	var key := "ui/ledger/chapter/" + timeline
	var chapter := tr(key)
	if chapter == key:
		chapter = timeline.capitalize()
	var place := tr("ui/ledger/wonderland") if in_wonderland else tr("ui/ledger/reality")
	out.chapter = "%s  ·  %s" % [chapter, place]
	out.date = _format_date(int(info.get("time", 0)))
	var ex := SaveService.excerpt(info)
	var speaker := str(ex.speaker)
	out.speaker = speaker if speaker != "" else "—"
	out.speaker_color = _ink_tone(ex.color) if speaker != "" else INK_SOFT
	out.excerpt = Locale.keep_words(_strip_bbcode(str(ex.text)))
	return out


static func _strip_bbcode(s: String) -> String:
	var re := RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	return re.sub(s, "", true)


## Character colours are tuned for the dark textbox; keep them bright on the dark terminal.
static func _ink_tone(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 0.8, 0.0, 1.0), maxf(c.v, 0.78))


static func _format_date(unix: int) -> String:
	if unix <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%04d.%02d.%02d   %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute]


func _refresh_header() -> void:
	_header.title.text = tr("ui/ledger/title")
	_header.mode_save.text = tr("ui/ledger/tab_save")
	_header.mode_load.text = tr("ui/ledger/tab_load")
	# lay the two mode words out by their real widths
	var x: float = BookArt.RIGHT_PAGE.position.x + 48.0
	for k in ["mode_save", "mode_load"]:
		var l: Label = _header[k]
		var f: Font = l.get_theme_font(&"font")
		var w: float = f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size(&"font_size")).x + 12.0
		l.position.x = x
		l.size.x = w
		x += w + 26.0
	var on := RED_INK
	var off := Color(INK_SOFT, 0.55 if _can_save else 0.3)
	_header.mode_save.add_theme_color_override(&"font_color", on if mode == "save" else off)
	_header.mode_load.add_theme_color_override(&"font_color", on if mode == "load" else Color(INK_SOFT, 0.55))
	queue_redraw()


func _set_focus(i: int) -> void:
	if i < 0 or i >= PER_SPREAD or not _cards[i].visible:
		return
	_focus = i
	_refresh_focus()


func _refresh_focus() -> void:
	for i in PER_SPREAD:
		_cards[i].focused = (i == _focus) and not _busy and _cards[i].visible


# --- animation --------------------------------------------------------------

func _play_open() -> void:
	_stage.modulate.a = 0.0
	_stage.position.y = 36.0
	_stage.scale = Vector2(0.94, 0.94)
	_art.open_t = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_method(_set_backdrop, 0.0, 1.0, 0.35)
	t.tween_property(_stage, "modulate:a", 1.0, 0.25)
	t.tween_property(_stage, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_stage, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_art, "open_t", 1.0, 1.0).set_trans(Tween.TRANS_LINEAR)
	await t.finished
	await _reveal_cards()


func _reveal_cards() -> void:
	_cards_root.modulate.a = 1.0
	var t := create_tween().set_parallel(true)
	t.tween_method(_header_alpha, 0.0, 1.0, 0.25)
	for i in PER_SPREAD:
		var card: Control = _cards[i]
		var target := card.modulate.a
		var base := _card_pos(i)
		card.modulate.a = 0.0
		card.position = base + Vector2(0, 10)
		var d := 0.04 * i
		t.tween_property(card, "modulate:a", target, 0.22).set_delay(d)
		t.tween_property(card, "position", base, 0.32).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await t.finished
	_refresh_focus()


func _set_backdrop(v: float) -> void:
	_backdrop_mat.set_shader_parameter(&"amount", v)


func _set_cards_alpha(a: float) -> void:
	_cards_root.modulate.a = a


func _header_alpha(a: float) -> void:
	for k in _header:
		_header[k].modulate.a = a
	_hint.modulate.a = a


func _turn_to(spread: int) -> void:
	spread = wrapi(spread, 0, SPREADS)
	if spread == _spread or _busy:
		return
	_busy = true
	_stamp.visible = false
	var dir := 1 if spread > _spread else -1
	_art.flip_dir = dir
	var t := create_tween()
	t.tween_method(_set_cards_alpha, 1.0, 0.0, 0.1)
	t.tween_property(_art, "flip_t", 1.0, 0.55).from(0.0).set_trans(Tween.TRANS_LINEAR)
	t.parallel().tween_callback(func() -> void:
		_spread = spread
		_fill_spread(false)
		if not _cards[_focus].visible:
			_focus = 0
		_refresh_focus()
	).set_delay(0.3)
	await t.finished
	_cards_root.modulate.a = 1.0
	_busy = false
	await _reveal_cards()


# --- actions -------------------------------------------------------------------

func _on_card_activated(i: int) -> void:
	if _busy or i < 0:
		return
	_set_focus(i)
	var card = _cards[i]
	if not card.enabled:
		_nudge(card)
		return
	if mode == "save":
		if card.info.is_empty():
			_do_save(i)
		elif await _confirm(tr("ui/ledger/confirm_overwrite") % card.index_room()):
			_do_save(i)
	else:
		if not _can_save or await _confirm(tr("ui/ledger/confirm_load")):
			_pending_load = card.slot
			close_requested.emit()


func _do_save(i: int) -> void:
	var card = _cards[i]
	var err := SaveService.save_slot(card.slot, _thumb)
	if err != OK:
		_nudge(card)
		return
	_just_saved = card.slot
	card.info = SaveService.get_info(card.slot)
	card.thumb = SaveService.get_thumbnail(card.slot)
	card.set_content(_card_texts(card.slot, card.info))
	card.develop = 1.0
	var t := create_tween()
	t.tween_property(card, "develop", 0.0, 0.9).set_delay(0.12).set_trans(Tween.TRANS_SINE)
	_stamp.text = tr("ui/ledger/stamp")
	_stamp.subtext = card.index_room()
	_stamp.visible = true
	_stamp.slam(card.position + SlotCard.THUMB.get_center())
	await get_tree().create_timer(0.2).timeout
	_impact(card)


func _request_delete(i: int) -> void:
	if _busy or i < 0:
		return
	var card = _cards[i]
	if card.info.is_empty():
		return
	if not await _confirm(tr("ui/ledger/confirm_delete") % card.index_room()):
		return
	SaveService.delete_slot(card.slot)
	var t := create_tween()
	t.tween_property(card, "modulate:a", 0.0, 0.2)
	await t.finished
	_stamp.visible = false
	_fill_spread(false)
	var t2 := create_tween()
	var target: float = card.modulate.a
	card.modulate.a = 0.0
	t2.tween_property(card, "modulate:a", target, 0.25)


func _confirm(message: String) -> bool:
	_busy = true
	_refresh_focus()
	_slip = PaperSlip.new()
	_slip.body_font = Locale.body_font
	_slip.body_size = 32 if (Locale.code in ["en", "pt"]) else 29
	add_child(_slip)
	move_child(_slip, _veil.get_index())
	_slip.ask(Locale.keep_words(message), tr("ui/ledger/yes"), tr("ui/ledger/no"))
	var yes: bool = await _slip.answered
	_slip = null
	_busy = false
	_refresh_focus()
	return yes


func _nudge(card: Control) -> void:
	var base := card.position
	var t := create_tween()
	for k in [10.0, -8.0, 5.0, -2.0, 0.0]:
		t.tween_property(card, "position:x", base.x + k, 0.045)


func _impact(card: Control) -> void:
	var base := card.position
	var t := create_tween()
	for k in [Vector2(0, 4), Vector2(0, -2), Vector2.ZERO]:
		t.tween_property(card, "position", base + k, 0.05)
	var st := _stage.create_tween()
	st.tween_property(_stage, "scale", Vector2(1.006, 1.006), 0.05)
	st.tween_property(_stage, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_SINE)


func _toggle_mode(new_mode: String) -> void:
	if new_mode == mode or _busy:
		return
	if new_mode == "save" and not _can_save:
		return
	mode = new_mode
	_stamp.visible = false
	_refresh_header()
	_fill_spread()


# --- input -----------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var p: Vector2 = event.position
		var hover := -1
		for i in SPREADS:
			if BookArt.tab_rect(i, i == _spread).has_point(p):
				hover = i
		_art.tab_hover = hover
		_art.close_hover = p.distance_to(BookArt.close_center()) < 30.0
	elif event is InputEventMouseButton and event.pressed:
		accept_event()
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				if not _busy:
					close_requested.emit()
			MOUSE_BUTTON_WHEEL_DOWN:
				_turn_to(_spread + 1)
			MOUSE_BUTTON_WHEEL_UP:
				_turn_to(_spread - 1)
			MOUSE_BUTTON_LEFT:
				_click(event.position)


func _click(p: Vector2) -> void:
	if _busy:
		return
	if p.distance_to(BookArt.close_center()) < 30.0:
		close_requested.emit()
		return
	for i in SPREADS:
		if BookArt.tab_rect(i, i == _spread).has_point(p):
			_turn_to(i)
			return
	for k in ["mode_save", "mode_load"]:
		var l: Label = _header[k]
		if Rect2(l.position, l.size).grow(6).has_point(p):
			_toggle_mode("save" if k == "mode_save" else "load")
			return
	if not Rect2(BookArt.BOOK).grow(40).has_point(p):
		close_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if _slip:
		if _slip.handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if _busy:
		if not event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
		return
	var handled := true
	var col := 0 if _focus < 3 else 1
	var row := _focus % 3
	if event.is_action_pressed(&"ui_left"):
		if col == 1:
			_set_focus(row)
		else:
			_focus = row + 3
			_turn_to(_spread - 1)
	elif event.is_action_pressed(&"ui_right"):
		if col == 0 and _cards[row + 3].visible:
			_set_focus(row + 3)
		else:
			_focus = row
			_turn_to(_spread + 1)
	elif event.is_action_pressed(&"ui_up"):
		_set_focus(col * 3 + maxi(row - 1, 0))
	elif event.is_action_pressed(&"ui_down"):
		_set_focus(col * 3 + mini(row + 1, 2))
	elif event.is_action_pressed(&"ui_accept"):
		_on_card_activated(_focus)
	elif event.is_action_pressed(&"ui_page_up") or event.keycode == KEY_Q:
		_turn_to(_spread - 1)
	elif event.is_action_pressed(&"ui_page_down") or event.keycode == KEY_E:
		_turn_to(_spread + 1)
	elif event.keycode == KEY_DELETE or event.keycode == KEY_BACKSPACE:
		_request_delete(_focus)
	elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
		_turn_to(event.keycode - KEY_1)
	elif event.keycode == KEY_TAB:
		_toggle_mode("load" if mode == "save" else "save")
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
