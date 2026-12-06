extends DialogicNode_ChoiceButton
## A choice drawn as a playing card (♥ ♠ ♦ ♣ by position).
## The layer positions the card; the card handles its own hover lift.

enum Suit { HEART, SPADE, DIAMOND, CLUB }

const CARD_SIZE := Vector2(540, 236)
const PAPER := Color(0.05, 0.04, 0.11, 0.94)
const GOLD := Color(0.86, 0.69, 0.38)
const IVORY := Color(0.96, 0.93, 0.88)
const RED := Color(0.78, 0.12, 0.2)

var suit: int = Suit.HEART
var base_position := Vector2.ZERO
## Layout scale set by the choice layer (smaller cards when four are shown).
var base_scale := 1.0
var base_rotation := 0.0
var hover := 0.0:
	set(v):
		hover = v
		_apply_hover()
		queue_redraw()

var _label: Label
var _hover_tween: Tween


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE / 2.0
	for s in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = 48
	_label.offset_right = -48
	_label.offset_top = 30
	_label.offset_bottom = -30
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override(&"font_color", IVORY)
	_label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.6))
	_label.add_theme_constant_override(&"shadow_offset_y", 2)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	text_node = _label


func _ready() -> void:
	super()
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	focus_entered.connect(_set_hover.bind(true))
	focus_exited.connect(_set_hover.bind(false))
	mouse_entered.connect(func() -> void: Sound.ui("hover"))
	focus_entered.connect(func() -> void: Sound.ui("hover"))


func set_choice_text(new_text: String) -> void:
	var locale := get_node_or_null(^"/root/Locale")
	super(locale.keep_words(new_text) if locale else new_text)


func apply_fonts(font: Font, font_size: int) -> void:
	_label.add_theme_font_override(&"font", font)
	_label.add_theme_font_size_override(&"font_size", font_size)


func _set_hover(on: bool) -> void:
	if disabled:
		return
	if _hover_tween:
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "hover", 1.0 if on else 0.0, 0.22 if on else 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## While the layer plays the entrance animation it owns position/rotation.
var intro_lock := false


func _apply_hover() -> void:
	scale = Vector2.ONE * base_scale * (1.0 + 0.05 * hover)
	z_index = 10 if hover > 0.5 else 0
	if intro_lock:
		return
	position = base_position + Vector2(0, -26.0 * hover)
	rotation = lerp(base_rotation, 0.0, hover)


func _draw() -> void:
	draw_card(self, Rect2(Vector2.ZERO, size), suit, hover, disabled)


## Shared card painter (also used by the flying "chosen card" ghost).
static func draw_card(ci: CanvasItem, rect: Rect2, card_suit: int, glow: float, is_disabled := false) -> void:
	var gold := GOLD.lerp(Color(1.0, 0.9, 0.62), glow)
	if glow > 0.01:
		var sb_glow := StyleBoxFlat.new()
		sb_glow.bg_color = Color(0, 0, 0, 0)
		sb_glow.shadow_color = Color(1.0, 0.78, 0.4, 0.35 * glow)
		sb_glow.shadow_size = int(22 * glow)
		sb_glow.set_corner_radius_all(14)
		ci.draw_style_box(sb_glow, rect)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER if not is_disabled else Color(0.06, 0.06, 0.08, 0.8)
	sb.border_color = gold
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	ci.draw_style_box(sb, rect)
	var inner := rect.grow(-9)
	var sb2 := StyleBoxFlat.new()
	sb2.draw_center = false
	sb2.border_color = Color(gold, 0.45)
	sb2.set_border_width_all(1)
	sb2.set_corner_radius_all(9)
	ci.draw_style_box(sb2, inner)
	var suit_col := RED if card_suit in [Suit.HEART, Suit.DIAMOND] else IVORY
	draw_suit(ci, rect.position + Vector2(30, 34), 13.0, card_suit, suit_col)
	draw_suit(ci, rect.end - Vector2(30, 34), 13.0, card_suit, suit_col, PI)
	# faint large watermark suit in the middle
	draw_suit(ci, rect.get_center(), 70.0, card_suit, Color(suit_col, 0.07 + 0.05 * glow))


static func draw_suit(ci: CanvasItem, c: Vector2, r: float, card_suit: int, col: Color, rot := 0.0) -> void:
	var xf := Transform2D(rot, c)
	match card_suit:
		Suit.DIAMOND:
			ci.draw_colored_polygon(_xf(xf, [Vector2(0, -r), Vector2(r * 0.72, 0), Vector2(0, r), Vector2(-r * 0.72, 0)]), col)
		Suit.HEART:
			ci.draw_set_transform_matrix(xf)
			ci.draw_circle(Vector2(-r * 0.45, -r * 0.2), r * 0.52, col)
			ci.draw_circle(Vector2(r * 0.45, -r * 0.2), r * 0.52, col)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.95, 0.0), Vector2(r * 0.95, 0.0), Vector2(0, r * 1.0)]), col)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		Suit.SPADE:
			ci.draw_set_transform_matrix(xf)
			ci.draw_circle(Vector2(-r * 0.45, r * 0.15), r * 0.5, col)
			ci.draw_circle(Vector2(r * 0.45, r * 0.15), r * 0.5, col)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.92, r * 0.05), Vector2(r * 0.92, r * 0.05), Vector2(0, -r * 1.0)]), col)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, r * 0.3), Vector2(r * 0.35, r * 1.0), Vector2(-r * 0.35, r * 1.0)]), col)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		Suit.CLUB:
			ci.draw_set_transform_matrix(xf)
			ci.draw_circle(Vector2(0, -r * 0.42), r * 0.42, col)
			ci.draw_circle(Vector2(-r * 0.45, r * 0.12), r * 0.42, col)
			ci.draw_circle(Vector2(r * 0.45, r * 0.12), r * 0.42, col)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, r * 0.1), Vector2(r * 0.32, r * 1.0), Vector2(-r * 0.32, r * 1.0)]), col)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _xf(xf: Transform2D, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(xf * p)
	return out
