extends Control
## Large translucent clock face behind the title logo. The hands creep toward
## midnight; `spin_to_midnight()` races them to 12:00 when a new shift starts.

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const NUMERALS := ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]

@export var radius := 250.0
var color := Color(0.86, 0.69, 0.38, 0.22)
## Minutes before midnight shown by the hands (fractional), e.g. 2.0 = 11:58.
var minutes_to_midnight := 180.0:
	set(v):
		minutes_to_midnight = v
		queue_redraw()
var second := 0.0:
	set(v):
		second = v
		queue_redraw()
## Hands fade back once the logo is up so they never fight the title text.
var hand_strength := 1.0:
	set(v):
		hand_strength = v
		queue_redraw()
var reveal := 0.0:
	set(v):
		reveal = v
		queue_redraw()

var _font: Font
var _tick := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UI.display_font()


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick -= 1.0
		var t := create_tween()
		t.tween_property(self, "second", floorf(second) + 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func spin_to_midnight(duration := 1.1) -> Tween:
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "minutes_to_midnight", 0.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "second", ceilf(second / 60.0) * 60.0 + 60.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT)
	return t


func _draw() -> void:
	if reveal <= 0.0:
		return
	var c := size / 2.0
	var a := reveal
	var col := Color(color, color.a * a)
	var faint := Color(color, color.a * 0.45 * a)
	# rings draw on clockwise from 12
	var sweep := TAU * clampf(a * 1.25, 0.0, 1.0)
	draw_arc(c, radius, -PI / 2.0, -PI / 2.0 + sweep, 160, col, 2.0, true)
	draw_arc(c, radius - 14.0, -PI / 2.0, -PI / 2.0 + sweep, 160, faint, 1.0, true)
	draw_arc(c, radius * 0.56, -PI / 2.0, -PI / 2.0 + sweep, 120, faint, 1.0, true)
	for i in 60:
		var ang := -PI / 2.0 + TAU * i / 60.0
		if ang + PI / 2.0 > sweep:
			break
		var d := Vector2(cos(ang), sin(ang))
		var long := i % 5 == 0
		draw_line(c + d * (radius - (22.0 if long else 16.0)), c + d * (radius - 14.0), col if long else faint, 2.0 if long else 1.0, true)
	if _font:
		for i in 12:
			var ang := -PI / 2.0 + TAU * i / 12.0
			var d := Vector2(cos(ang), sin(ang))
			var s: String = NUMERALS[i]
			var fs := 30 if i % 3 == 0 else 22
			var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p := c + d * (radius - 50.0) + Vector2(-w / 2.0, fs * 0.36)
			draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, col.a * (1.3 if i == 0 else 1.0)))
	# hands: 12-hour dial, `minutes_to_midnight` before XII
	var total_min := 720.0 - minutes_to_midnight
	var hour_ang := -PI / 2.0 + TAU * fmod(total_min, 720.0) / 720.0
	var min_ang := -PI / 2.0 + TAU * fmod(total_min, 60.0) / 60.0
	var sec_ang := -PI / 2.0 + TAU * fmod(second, 60.0) / 60.0
	var hand := Color(color.r, color.g, color.b, minf(color.a * 2.4, 0.7) * a * hand_strength)
	_hand(c, hour_ang, radius * 0.5, 6.0, hand)
	_hand(c, min_ang, radius * 0.78, 4.0, hand)
	var sd := Vector2(cos(sec_ang), sin(sec_ang))
	draw_line(c - sd * 30.0, c + sd * radius * 0.86, Color(UI.CRIMSON, 0.55 * a * hand_strength), 1.6, true)
	draw_circle(c, 7.0, hand)
	UI.diamond(self, c, 4.0, Color(UI.MIDNIGHT, a))


func _hand(c: Vector2, ang: float, length: float, w: float, col: Color) -> void:
	var d := Vector2(cos(ang), sin(ang))
	var n := Vector2(-d.y, d.x)
	var tip := c + d * length
	var mid := c + d * length * 0.72
	var pts := PackedVector2Array([c - d * 18.0, mid + n * w, tip, mid - n * w])
	draw_colored_polygon(pts, col)
	UI.diamond(self, mid, w * 0.9, Color(UI.MIDNIGHT, col.a * 0.8))
