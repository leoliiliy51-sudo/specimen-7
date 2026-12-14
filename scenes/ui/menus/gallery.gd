extends "res://scenes/ui/menus/amour_menu_base.gd"
## Image records — CG slots shown as archived camera stills on the observation
## terminal (IMG 01…12). Locked records are encrypted static with "NO DATA";
## unlocked ids come from user://gallery.cfg
## ([gallery] unlocked = ["cg_01", ...]) and show
## res://assets/cg/<id>_thumb.webp when that file exists.
##
## Motion: frames cascade in row by row; hover lifts a frame and closes the
## brackets in; clicking a locked record glitches it sideways and shows a note.

const GALLERY_CFG := "user://gallery.cfg"
const COLS := 4
const ROWS := 3
const FRAME := Vector2(244, 150)

var _unlocked: PackedStringArray = []
var _frames: Array[Button] = []
var _count: Label
var _toast: Label
var _toast_tween: Tween


func _init() -> void:
	panel_size = Vector2(1300, 840)
	kicker_text = "IMAGE RECORDS"
	title_key = "ui/menu/gal_title"
	sub_key = "ui/menu/gal_sub"


func _build_content(area: Control) -> void:
	_load_unlocked()
	var gap := Vector2((area.size.x - COLS * FRAME.x) / (COLS - 1), 30)
	for i in COLS * ROWS:
		var id := "cg_%02d" % (i + 1)
		var b := Button.new()
		UI.flat_button(b)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size = FRAME
		b.pivot_offset = FRAME / 2.0
		b.position = Vector2((i % COLS) * (FRAME.x + gap.x), (i / COLS) * (FRAME.y + gap.y) + 4.0)
		b.set_meta(&"id", id)
		b.set_meta(&"index", i)
		b.set_meta(&"hover", 0.0)
		b.set_meta(&"rattle", 0.0)
		b.set_meta(&"base_y", b.position.y)
		if id in _unlocked and ResourceLoader.exists("res://assets/cg/%s_thumb.webp" % id):
			b.set_meta(&"thumb", load("res://assets/cg/%s_thumb.webp" % id))
		b.draw.connect(_draw_frame.bind(b))
		b.pressed.connect(_on_frame_pressed.bind(b))
		for sig in [b.mouse_entered, b.focus_entered]:
			sig.connect(_hover.bind(b, 1.0))
		for sig in [b.mouse_exited, b.focus_exited]:
			sig.connect(_hover.bind(b, 0.0))
		area.add_child(b)
		_frames.append(b)
		stagger(b)

	_count = UI.label("", UI.mono_font(), 26, UI.GOLD, false)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.size = Vector2(300, 40)
	_count.position = Vector2(panel_size.x - 60 - 300 - 110, 96)
	_panel.add_child(_count)

	_toast = UI.label("", UI.body_font(), 26, UI.IVORY)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.size = Vector2(560, 40)
	_toast.position = Vector2((panel_size.x - 560) / 2.0, panel_size.y - 76)
	_toast.modulate.a = 0.0
	_panel.add_child(_toast)


func open_menu(args: Dictionary) -> void:
	super(args)
	await get_tree().process_frame
	if not _frames.is_empty() and is_instance_valid(_frames[0]):
		_frames[0].grab_focus()


func _relabel_content() -> void:
	UI.set_font(_count, UI.mono_font(), 26)
	_count.text = "%02d / %02d" % [_unlocked.size(), COLS * ROWS]
	UI.set_font(_toast, UI.body_font(), 26 if not (UI.code() in ["en", "pt"]) else 29)
	for b in _frames:
		b.queue_redraw()


func _load_unlocked() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(GALLERY_CFG) == OK:
		var v: Variant = cfg.get_value("gallery", "unlocked", PackedStringArray())
		_unlocked = PackedStringArray(v)


func _hover(b: Button, to: float) -> void:
	var t := create_tween().set_parallel(true)
	t.tween_method(func(v: float) -> void:
		b.set_meta(&"hover", v)
		b.queue_redraw(), float(b.get_meta(&"hover")), to, 0.25).set_trans(Tween.TRANS_SINE)
	t.tween_property(b, "position:y", float(b.get_meta(&"base_y")) - 6.0 * to, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_frame_pressed(b: Button) -> void:
	var id: String = b.get_meta(&"id")
	if id in _unlocked:
		_view_cg(id)
		return
	var t := create_tween()
	for k in [1.0, -0.8, 0.55, -0.3, 0.0]:
		t.tween_method(func(v: float) -> void:
			b.set_meta(&"rattle", v)
			b.queue_redraw(), float(b.get_meta(&"rattle")), k, 0.06)
	_toast.text = UI.keep(tr("ui/menu/gal_locked"))
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(1.4)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _draw_frame(b: Button) -> void:
	var hv: float = b.get_meta(&"hover")
	var rattle: float = b.get_meta(&"rattle")
	var i: int = b.get_meta(&"index")
	var r := Rect2(Vector2(3, 3), b.size - Vector2(6, 6))
	# a locked record glitches sideways instead of tilting
	b.draw_set_transform(r.get_center() + Vector2(rattle * 10.0, 0), 0.0, Vector2.ONE)
	r.position -= r.get_center()
	var got := b.has_meta(&"thumb")
	var mono := UI.mono_font()
	var bar_h := 26.0
	var win := Rect2(r.position, Vector2(r.size.x, r.size.y - bar_h))
	# glow + frame
	if hv > 0.01:
		b.draw_rect(r.grow(6.0), Color(UI.FORMALIN, 0.05 * hv))
	b.draw_rect(r, Color(0.02, 0.03, 0.038, 0.96))
	if got:
		b.draw_texture_rect(b.get_meta(&"thumb"), win, false, Color(0.85, 0.96, 1.0))
		b.draw_circle(win.position + Vector2(12, 13), 4.0, UI.CRIMSON)
		b.draw_string(mono, win.position + Vector2(22, 18), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(UI.IVORY, 0.85))
	else:
		# encrypted static: short horizontal noise dashes, fixed per slot
		var rng := RandomNumberGenerator.new()
		rng.seed = 9100 + i
		for k in 160:
			var p := win.position + Vector2(rng.randf() * win.size.x, rng.randf() * win.size.y)
			b.draw_rect(Rect2(p, Vector2(rng.randf_range(2.0, 9.0), 1.0)), Color(UI.GOLD, rng.randf_range(0.03, 0.10) + 0.04 * hv))
		var nd := "NO DATA"
		var w0 := mono.get_string_size(nd, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		b.draw_string(mono, win.get_center() + Vector2(-w0 * 0.5, 2), nd, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(UI.GOLD, 0.35 + 0.35 * hv))
		var enc := "ENCRYPTED"
		var w1 := mono.get_string_size(enc, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		b.draw_string(mono, win.get_center() + Vector2(-w1 * 0.5, 22), enc, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UI.CRIMSON, 0.45 + 0.3 * hv))
	UI.scanlines(b, win, Color(0, 0, 0, 0.2), 3.0)
	# centre reticle
	var c := win.get_center() + Vector2(0, -16 if not got else 0)
	if got:
		var rc := Color(UI.GOLD, 0.2 + 0.4 * hv)
		b.draw_line(c - Vector2(12, 0), c - Vector2(5, 0), rc, 1.0)
		b.draw_line(c + Vector2(5, 0), c + Vector2(12, 0), rc, 1.0)
		b.draw_line(c - Vector2(0, 12), c - Vector2(0, 5), rc, 1.0)
		b.draw_line(c + Vector2(0, 5), c + Vector2(0, 12), rc, 1.0)
	b.draw_rect(win, Color(UI.GOLD, 0.18 + 0.3 * hv), false, 1.0)
	UI.corner_brackets(b, win.grow(4.0 + 3.0 * (1.0 - hv)), 12.0, Color(UI.GOLD, 0.45 + 0.5 * hv), 1.4)
	# record bar: IMG number left, title or ??? right
	var ly := r.end.y - 7.0
	b.draw_line(Vector2(r.position.x, win.end.y), Vector2(r.end.x, win.end.y), Color(UI.GOLD, 0.25), 1.0)
	b.draw_string(mono, Vector2(r.position.x + 8, ly), "IMG %02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UI.GOLD.lerp(UI.GOLD_BRIGHT, hv), 0.7 + 0.3 * hv))
	var q := "CAM-07" if got else tr("ui/menu/gal_unknown")
	var bf := mono if got else UI.body_font()
	var w := bf.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	b.draw_string(bf, Vector2(r.end.x - 8 - w, ly), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UI.MUTED, 0.85))
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Full-screen viewer for an unlocked CG: fades in over the gallery, any click,
## key or Esc closes it.
func _view_cg(id: String) -> void:
	var path := "res://assets/cg/%s.webp" % id
	if not ResourceLoader.exists(path):
		return
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	var img := TextureRect.new()
	img.texture = load(path)
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.modulate.a = 0.0
	img.pivot_offset = get_viewport_rect().size / 2.0
	img.scale = Vector2.ONE * 1.04
	shade.add_child(img)
	add_child(shade)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(shade, "color:a", 1.0, 0.3)
	t.tween_property(img, "modulate:a", 1.0, 0.45)
	t.tween_property(img, "scale", Vector2.ONE, 0.8)
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed):
			shade.accept_event()
			var out := create_tween()
			out.tween_property(shade, "modulate:a", 0.0, 0.25)
			out.tween_callback(shade.queue_free))
	shade.grab_focus()
