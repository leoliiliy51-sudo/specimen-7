@tool
extends DialogicLayoutLayer
## Choices as a fanned hand of playing cards.
##
## Motion (reference: the close-up on choice moments):
## - question: the scene dims and the camera eases into a slight close-up on
##   the characters; cards fly up from below one by one and fan out
## - hover/focus: the card lifts, straightens and glows
## - choose: the chosen card bursts forward and dissolves, the camera eases back

const ChoiceCard := preload("res://scenes/ui/choices/amour_choice_button.gd")
const MAX_CHOICES := 4
## Card row centre: low enough that the cards clear the clock HUD and the dawn
## warning in the top-right corner (they end around y = 255) even when a card lifts on hover.
const ROW_Y := 405.0
const ZOOM := 1.07
const ZOOM_PIVOT := Vector2(960, 430)
## Space kept between the outer cards and the screen edges.
const SIDE_MARGIN := 90.0

var _root: Control
var _dim: ColorRect
var _cards: Array = []
var _intro_tween: Tween
var _zoom_tween: Tween


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.01, 0.05, 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)

	for i in MAX_CHOICES:
		var card: Button = ChoiceCard.new()
		card.name = "Card%d" % i
		card.suit = i % 4
		_root.add_child(card)
		_cards.append(card)

	var choices: Node = DialogicUtil.autoload().Choices
	choices.question_shown.connect(_on_question_shown)
	choices.choice_selected.connect(_on_choice_selected)
	var locale := get_node_or_null(^"/root/Locale")
	if locale:
		locale.locale_changed.connect(func(_c: String) -> void: _apply_fonts())
	_apply_fonts()


func _apply_fonts() -> void:
	var locale := get_node_or_null(^"/root/Locale")
	if locale == null:
		return
	for card in _cards:
		card.apply_fonts(locale.body_font, 33 if locale.code != "en" else 38)


func _visible_cards() -> Array:
	return _cards.filter(func(c: Button) -> bool: return c.visible)


func _on_question_shown(_info: Dictionary) -> void:
	var shown := _visible_cards()
	var n := shown.size()
	if n == 0:
		return
	# Lay the fan out around the real screen centre (the stage widens on wide
	# monitors: stretch aspect "expand"), and keep every card on screen.
	var view_w := _root.size.x if _root.size.x > 0.0 else 1920.0
	var center_x := view_w / 2.0
	var card_scale := 1.0 if n <= 3 else 0.9
	var card_w: float = shown[0].size.x * card_scale
	var spacing := 580.0 if n <= 3 else 470.0
	if n > 1:
		spacing = minf(spacing, (minf(view_w, 2200.0) - 2.0 * SIDE_MARGIN - card_w) / float(n - 1))
	# A text-message reply: stack the cards beside the phone instead of across it.
	var phone := PhoneOverlay.active_rect
	var beside := phone.has_area()
	var col_x := 0.0
	var col_top := 0.0
	var col_step := 0.0
	if beside:
		card_scale = 0.78
		var cw: float = shown[0].size.x * card_scale
		var ch: float = shown[0].size.y * card_scale
		col_step = ch + 20.0
		var right_room := view_w - phone.end.x
		var left_room := phone.position.x
		col_x = phone.end.x + 48.0 + cw / 2.0 if right_room >= left_room else phone.position.x - 48.0 - cw / 2.0
		col_top = phone.get_center().y - (col_step * n - 20.0) / 2.0 + ch / 2.0
	for i in n:
		var card: Button = shown[i]
		var k := i - (n - 1) / 2.0
		card.base_scale = card_scale
		card.scale = Vector2.ONE * card_scale
		if beside:
			card.base_position = Vector2(col_x, col_top + i * col_step) - card.size / 2.0
			card.base_rotation = deg_to_rad(k * 1.2)
		else:
			card.base_position = Vector2(center_x + k * spacing, ROW_Y + abs(k) * 16.0) - card.size / 2.0
			card.base_rotation = deg_to_rad(k * 3.2)
		card.intro_lock = true
		card.hover = 0.0
		card.position = card.base_position + Vector2(0, 420)
		card.rotation = card.base_rotation * 3.0
		card.modulate.a = 0.0
	if _intro_tween:
		_intro_tween.kill()
	_intro_tween = create_tween().set_parallel(true)
	_intro_tween.tween_property(_dim, "color:a", 0.42, 0.4)
	for i in n:
		var card: Button = shown[i]
		var delay := 0.08 * i
		_intro_tween.tween_property(card, "position", card.base_position, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		_intro_tween.tween_property(card, "rotation", card.base_rotation, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		_intro_tween.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(delay)
	_intro_tween.chain().tween_callback(func() -> void:
		for c in shown:
			c.intro_lock = false
			c._apply_hover())
	_zoom_scene(true)


func _on_choice_selected(info: Dictionary) -> void:
	Sound.ui("select", -3.0)
	var shown := _visible_cards()
	var idx := int(info.get("button_index", 1)) - 1
	if idx >= 0 and idx < shown.size():
		_spawn_ghost(shown[idx])
	var t := create_tween()
	t.tween_property(_dim, "color:a", 0.0, 0.45)
	_zoom_scene(false)
	var fx := get_node_or_null(^"/root/ScreenFX")
	if fx:
		fx.flash(Color(1.0, 0.9, 0.7), 0.25, 0.35)


func _spawn_ghost(card: Button) -> void:
	var ghost := CardGhost.new()
	ghost.suit = card.suit
	ghost.text = card.text_node.text
	ghost.font = card.text_node.get_theme_font(&"font")
	ghost.font_size = card.text_node.get_theme_font_size(&"font_size")
	ghost.size = card.size
	ghost.pivot_offset = card.size / 2.0
	ghost.position = card.position
	ghost.rotation = card.rotation
	ghost.scale = card.scale
	_root.add_child(ghost)
	var t := create_tween().set_parallel(true)
	t.tween_property(ghost, "scale", Vector2.ONE * 1.28, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(ghost, "position:y", ghost.position.y - 60, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(ghost, "rotation", 0.0, 0.4)
	t.tween_property(ghost, "modulate:a", 0.0, 0.5).set_delay(0.12)
	t.chain().tween_callback(ghost.queue_free)


## Ease the characters and background into (or out of) a slight close-up.
func _zoom_scene(zoom_in: bool) -> void:
	var targets: Array[Control] = []
	var parent := get_parent()
	if parent == null:
		return
	for child in parent.get_children():
		if child == self or not child is Control:
			continue
		var n := String(child.name).to_lower()
		if n.contains("portrait") or n.contains("background"):
			targets.append(child)
	if _zoom_tween:
		_zoom_tween.kill()
	_zoom_tween = create_tween().set_parallel(true)
	for c in targets:
		# zoom toward the middle of the (possibly widened) stage
		c.pivot_offset = Vector2(c.size.x / 2.0 if c.size.x > 0.0 else ZOOM_PIVOT.x, ZOOM_PIVOT.y)
		var to := Vector2.ONE * (ZOOM if zoom_in else 1.0)
		_zoom_tween.tween_property(c, "scale", to, 0.9 if zoom_in else 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The chosen card, flying forward after Dialogic hides the real buttons.
class CardGhost extends Control:
	var suit := 0
	var text := ""
	var font: Font
	var font_size := 30

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		ChoiceCard.draw_card(self, Rect2(Vector2.ZERO, size), suit, 1.0)
		if font:
			var w := size.x - 96
			var lines := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, w, font_size)
			var y := (size.y - lines.y) / 2.0 + font.get_ascent(font_size)
			draw_multiline_string(font, Vector2(48, y), text, HORIZONTAL_ALIGNMENT_CENTER, w, font_size, -1, Color(0.96, 0.93, 0.88))
