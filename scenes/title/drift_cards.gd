extends Control
## Playing cards tumbling slowly through the fog in front of the hotel,
## echoing the cards painted into the title art. Each card flips in 3D by
## squashing its width, showing the gilt back when edge-on passes.

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const CARD := Vector2(56, 80)
const SUITS := ["heart", "spade", "diamond", "club"]

var _cards: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 1204
	for i in 7:
		_cards.append(_spawn(true))


func _spawn(initial: bool) -> Dictionary:
	var depth := _rng.randf_range(0.55, 1.25)
	return {
		"pos": Vector2(_rng.randf_range(1000, 1900), _rng.randf_range(-120, 1000) if initial else -120.0),
		"vel": Vector2(_rng.randf_range(-10, 12), _rng.randf_range(26, 48)) * depth,
		"rot": _rng.randf_range(-0.6, 0.6),
		"spin": _rng.randf_range(-0.35, 0.35),
		"flip": _rng.randf_range(0, TAU),
		"flip_speed": _rng.randf_range(0.6, 1.4) * (1 if _rng.randf() > 0.5 else -1),
		"depth": depth,
		"suit": SUITS[_rng.randi() % 4],
		"sway": _rng.randf_range(0, TAU),
	}


func _process(delta: float) -> void:
	for i in _cards.size():
		var c := _cards[i]
		c.sway += delta * 0.7
		c.pos += (c.vel + Vector2(sin(c.sway) * 18.0, 0.0)) * delta
		c.rot += c.spin * delta
		c.flip += c.flip_speed * delta
		if c.pos.y > size.y + 140.0:
			_cards[i] = _spawn(false)
	queue_redraw()


func _draw() -> void:
	# far cards first
	var order := _cards.duplicate()
	order.sort_custom(func(a, b): return a.depth < b.depth)
	for c in order:
		var squash := cos(c.flip)
		var s: float = c.depth
		draw_set_transform(c.pos, c.rot, Vector2(maxf(absf(squash), 0.04) * s, s))
		var r := Rect2(-CARD / 2.0, CARD)
		var alpha := clampf(0.35 + 0.55 * (s - 0.55) / 0.7, 0.3, 0.9)
		if squash > 0.0:
			_face(r, c.suit, alpha)
		else:
			_back(r, alpha)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _face(r: Rect2, suit: String, a: float) -> void:
	draw_rect(r, Color(0.95, 0.92, 0.88, a))
	draw_rect(r.grow(-4), Color(UI.GOLD, 0.6 * a), false, 1.0)
	var red := suit == "heart" or suit == "diamond"
	var col := Color(0.7, 0.12, 0.2, a) if red else Color(0.12, 0.09, 0.18, a)
	_pip(r.get_center(), 13.0, suit, col)
	_pip(r.position + Vector2(10, 12), 4.5, suit, col)
	_pip(r.end - Vector2(10, 12), 4.5, suit, col)


func _back(r: Rect2, a: float) -> void:
	draw_rect(r, Color(0.16, 0.08, 0.24, a))
	draw_rect(r.grow(-4), Color(UI.GOLD, 0.8 * a), false, 1.2)
	UI.diamond(self, r.get_center(), 14.0, Color(UI.GOLD, 0.8 * a), false, 1.2)
	UI.diamond(self, r.get_center(), 5.0, Color(UI.GOLD, 0.9 * a))


func _pip(c: Vector2, s: float, suit: String, col: Color) -> void:
	match suit:
		"diamond":
			UI.diamond(self, c, s, col)
		"heart":
			draw_circle(c + Vector2(-s * 0.45, -s * 0.25), s * 0.5, col)
			draw_circle(c + Vector2(s * 0.45, -s * 0.25), s * 0.5, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.93, -s * 0.05), c + Vector2(s * 0.93, -s * 0.05), c + Vector2(0, s * 0.95)]), col)
		"spade":
			draw_circle(c + Vector2(-s * 0.45, s * 0.2), s * 0.5, col)
			draw_circle(c + Vector2(s * 0.45, s * 0.2), s * 0.5, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.93, s * 0.1), c + Vector2(s * 0.93, s * 0.1), c + Vector2(0, -s * 0.95)]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, s * 0.3), c + Vector2(s * 0.3, s), c + Vector2(-s * 0.3, s)]), col)
		_:
			draw_circle(c + Vector2(0, -s * 0.42), s * 0.42, col)
			draw_circle(c + Vector2(-s * 0.45, s * 0.12), s * 0.42, col)
			draw_circle(c + Vector2(s * 0.45, s * 0.12), s * 0.42, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, s * 0.2), c + Vector2(s * 0.3, s), c + Vector2(-s * 0.3, s)]), col)
