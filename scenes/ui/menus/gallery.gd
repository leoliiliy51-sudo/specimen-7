extends "res://scenes/ui/menus/amour_menu_base.gd"
## Gallery shell — a corridor of framed CG slots. Locked frames show a gilt
## keyhole and a card suit; unlocked ids come from user://gallery.cfg
## ([gallery] unlocked = ["cg_01", ...]) and show
## res://assets/cg/<id>_thumb.webp when that file exists.
##
## Motion: frames cascade in row by row; hover lifts a frame and brightens
## its border; clicking a locked frame rattles the keyhole and shows a note.

const GALLERY_CFG := "user://gallery.cfg"
const COLS := 4
const ROWS := 3
const FRAME := Vector2(244, 150)
const SUITS := ["heart", "spade", "diamond", "club"]

var _unlocked: PackedStringArray = []
var _frames: Array[Button] = []
var _count: Label
var _toast: Label
var _toast_tween: Tween


func _init() -> void:
	panel_size = Vector2(1300, 840)
	kicker_text = "GALLERY"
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

	_count = UI.label("", UI.display_font(), 30, UI.GOLD, false)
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
	UI.set_font(_count, UI.figures_font(2), 30)
	_count.text = "%d / %d" % [_unlocked.size(), COLS * ROWS]
	UI.set_font(_toast, UI.body_font(), 26 if UI.code() != "en" else 29)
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
	# shadow + inner wall
	b.draw_rect(Rect2(r.position + Vector2(0, 8), r.size), Color(0, 0, 0, 0.25 + 0.15 * hv))
	var inner := r.grow(-10)
	var cols := PackedColorArray([Color(0.13, 0.08, 0.2), Color(0.13, 0.08, 0.2), Color(0.05, 0.03, 0.1), Color(0.05, 0.03, 0.1)])
	b.draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]), cols)
	if b.has_meta(&"thumb"):
		b.draw_texture_rect(b.get_meta(&"thumb"), inner, false)
	# ornate frame: thick gilt border + inner bead line
	b.draw_rect(r, Color(UI.GOLD, 0.55 + 0.4 * hv), false, 3.0)
	b.draw_rect(r.grow(-6), Color(UI.GOLD, 0.3 + 0.3 * hv), false, 1.0)
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		UI.diamond(b, c, 6.0 + 2.0 * hv, Color(UI.GOLD.lerp(UI.GOLD_BRIGHT, hv), 1.0))
	if b.has_meta(&"thumb"):
		return
	# keyhole (rattles when tried)
	var c0 := inner.get_center() + Vector2(0, -6)
	b.draw_set_transform(c0, rattle * 0.25, Vector2.ONE)
	var key_col := Color(UI.GOLD, 0.35 + 0.45 * hv)
	b.draw_circle(Vector2(0, -8), 13.0, key_col)
	b.draw_colored_polygon(PackedVector2Array([Vector2(-6, -2), Vector2(6, -2), Vector2(10, 26), Vector2(-10, 26)]), key_col)
	b.draw_circle(Vector2(0, -8), 5.0, Color(0.05, 0.03, 0.1, 0.9))
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	b.draw_arc(c0 + Vector2(0, 4), 34.0, 0, TAU, 40, Color(UI.GOLD, 0.15 + 0.2 * hv), 1.0, true)
	# suit pip in the corner + plate number
	_pip(b, inner.position + Vector2(18, 18), 7.0, SUITS[i % 4], Color(UI.GOLD, 0.5 + 0.3 * hv))
	var f := UI.figures_font(1)
	var label := "No. %02d" % (i + 1)
	var fs := 18
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	b.draw_string(f, Vector2(inner.end.x - w - 12, inner.end.y - 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UI.GOLD, 0.55 + 0.3 * hv))
	var q := tr("ui/menu/gal_unknown")
	var bf := UI.body_font()
	b.draw_string(bf, Vector2(inner.position.x + 12, inner.end.y - 10), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UI.MUTED, 0.7))


func _pip(ci: CanvasItem, c: Vector2, s: float, suit: String, col: Color) -> void:
	match suit:
		"diamond":
			UI.diamond(ci, c, s, col)
		"heart":
			ci.draw_circle(c + Vector2(-s * 0.45, -s * 0.25), s * 0.5, col)
			ci.draw_circle(c + Vector2(s * 0.45, -s * 0.25), s * 0.5, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.93, -s * 0.05), c + Vector2(s * 0.93, -s * 0.05), c + Vector2(0, s * 0.95)]), col)
		"spade":
			ci.draw_circle(c + Vector2(-s * 0.45, s * 0.2), s * 0.5, col)
			ci.draw_circle(c + Vector2(s * 0.45, s * 0.2), s * 0.5, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.93, s * 0.1), c + Vector2(s * 0.93, s * 0.1), c + Vector2(0, -s * 0.95)]), col)
		_:
			ci.draw_circle(c + Vector2(0, -s * 0.42), s * 0.42, col)
			ci.draw_circle(c + Vector2(-s * 0.45, s * 0.12), s * 0.42, col)
			ci.draw_circle(c + Vector2(s * 0.45, s * 0.12), s * 0.42, col)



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
