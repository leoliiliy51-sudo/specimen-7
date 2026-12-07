extends Control
## Save confirmation overlay on the terminal: a teal bracketed box that flashes
## in over the still ("● SAVED / 기록됨" + file id), then settles.
## (Kept the old stamp API: `text`, `subtext`, `font`, `small_font`, `slam(at)`.)

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const TEAL := Color(0.33, 0.92, 0.74)
const BOX := Vector2(230, 96)

var text := "SAVED"
var subtext := ""
var font: Font
var small_font: Font
var _flash := 0.0:
	set(v): _flash = v; queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = BOX + Vector2(40, 40)
	pivot_offset = size * 0.5


func slam(at: Vector2) -> void:
	position = at - size * 0.5
	scale = Vector2(1.0, 0.05)
	modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.08)
	t.tween_property(self, "_flash", 0.0, 0.5).from(1.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var r := Rect2((size - BOX) * 0.5, BOX)
	draw_rect(r, Color(0.02, 0.06, 0.06, 0.86))
	draw_rect(r, Color(TEAL, 0.25 * _flash))
	draw_rect(r, Color(TEAL, 0.9), false, 1.5)
	UI.corner_brackets(self, r.grow(6.0), 16.0, TEAL, 2.0)
	var mono := UI.mono_font()
	draw_circle(r.position + Vector2(20, 28), 5.0, TEAL)
	draw_string(mono, r.position + Vector2(32, 34), "SAVED", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TEAL)
	if subtext != "":
		var w := mono.get_string_size(subtext, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(mono, Vector2(r.end.x - 14 - w, r.position.y + 33), subtext, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(TEAL, 0.7))
	draw_line(r.position + Vector2(14, 46), Vector2(r.end.x - 14, r.position.y + 46), Color(TEAL, 0.4), 1.0)
	if font:
		var fs := 30
		while fs > 16 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > BOX.x - 30:
			fs -= 2
		var w2 := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(r.get_center().x - w2 * 0.5, r.end.y - 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.91, 0.97, 0.98))
