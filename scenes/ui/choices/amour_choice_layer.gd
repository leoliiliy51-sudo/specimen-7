@tool
extends DialogicLayoutLayer
## Choices as a column of entries on the observation terminal.
##
## Motion:
## - question: the scene dims and the camera eases into a slight close-up on
##   the characters; entries slide in from the left one after another
## - hover/focus: the entry slides out a little, a ▶ cursor appears and a scan sweeps across
## - choose: the chosen entry flashes LOGGED and slides off as the camera eases back

const ChoiceCard := preload("res://scenes/ui/choices/amour_choice_button.gd")
const MAX_CHOICES := 8
## Vertical centre of the tag column (clear of the textbox at the bottom).
const COLUMN_Y := 420.0
const GAP := 18.0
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
	_dim.color = Color(0.0, 0.012, 0.018, 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
	_root.add_to_group(&"journal_host")

	for i in MAX_CHOICES:
		var card: Button = ChoiceCard.new()
		card.name = "Card%d" % i
		card.index = i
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
		card.apply_fonts(locale.body_font, 32 if not (locale.code in ["en", "pt"]) else 36, locale.mono_font if locale.get("mono_font") else locale.display_font)


func _visible_cards() -> Array:
	return _cards.filter(func(c: Button) -> bool: return c.visible)


func _on_question_shown(_info: Dictionary) -> void:
	var shown := _visible_cards()
	var n := shown.size()
	if n == 0:
		return
	# Stack the tags around the real screen centre (the stage widens on wide
	# monitors: stretch aspect "expand").
	var view_w := _root.size.x if _root.size.x > 0.0 else 1920.0
	var center_x := view_w / 2.0 + 40.0
	var journal := get_node_or_null(^"/root/Journal")
	var writing: bool = journal != null and journal.active
	if writing:   # the journal page sits on the left: keep the entries to its right
		center_x = 870.0 + (view_w - 870.0) / 2.0
	# fit the column between the top HUD and the dialogue box (about 90..790 px)
	# notes can differ in height (a long entry grows its note): stack them by their own heights
	var heights: Array[float] = []
	var total := 0.0
	for c in shown:
		heights.append(c.size.y)
		total += c.size.y
	var card_scale := minf(1.0 if n <= 3 else 0.92, (700.0 - GAP * (n - 1)) / total)
	if writing:
		card_scale = minf(card_scale, (view_w - 870.0 - 70.0) / shown[0].size.x)
	var y := COLUMN_Y - (total * card_scale + GAP * (n - 1)) / 2.0
	for i in n:
		var card: Button = shown[i]
		card.base_scale = card_scale
		card.scale = Vector2.ONE * card_scale
		card.base_position = Vector2(center_x - card.size.x * card_scale / 2.0, y)
		y += heights[i] * card_scale + GAP
		card.base_rotation = deg_to_rad([-1.4, 1.0, -0.6, 1.3, -1.1, 0.7][i % 6])
		card.intro_lock = true
		card.hover = 0.0
		card.position = card.base_position + Vector2(-260, 0)
		card.rotation = 0.0
		card.modulate.a = 0.0
	if _intro_tween:
		_intro_tween.kill()
	_intro_tween = create_tween().set_parallel(true)
	_intro_tween.tween_property(_dim, "color:a", 0.5, 0.4)
	for i in n:
		var card: Button = shown[i]
		var delay := 0.07 * i
		_intro_tween.tween_property(card, "position", card.base_position, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_delay(delay)
		_intro_tween.tween_property(card, "rotation", card.base_rotation, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_delay(delay)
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
		fx.flash(Color(0.75, 0.95, 1.0), 0.14, 0.25)


func _spawn_ghost(card: Button) -> void:
	var ghost := CardGhost.new()
	ghost.index = card.index
	ghost.code_font = card._code_font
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
	ghost.position.x += 22.0
	t.tween_property(ghost, "position:x", ghost.position.x + 160.0, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN).set_delay(0.3)
	t.tween_property(ghost, "modulate:a", 0.0, 0.4).set_delay(0.45)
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


## The chosen entry: marked LOGGED, held for a beat, then slid away after Dialogic hides the buttons.
class CardGhost extends Control:
	var index := 0
	var text := ""
	var font: Font
	var code_font: Font
	var font_size := 30

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		ChoiceCard.draw_tag(self, Rect2(Vector2.ZERO, size), index, 1.0, false, code_font, true)
		if font:
			var w := size.x - 180
			var lines := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, font_size)
			var y := (size.y - lines.y) / 2.0 + font.get_ascent(font_size) + 2.0
			draw_multiline_string(font, Vector2(120, y + 7), text, HORIZONTAL_ALIGNMENT_LEFT, w, font_size, -1, ChoiceCard.INK)
