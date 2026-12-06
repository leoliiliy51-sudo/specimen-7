extends Node
## Presentation helpers for The Specimen's Diary (autoload: Stage).
##
## Timelines call these with `do Stage.…`:
##   do Stage.nvl(true)      full-screen narration page (text piles up from the top-left)
##   do Stage.nvl_page()     turn the page: clear the narration that piled up
##   do Stage.nvl(false)     back to the dialogue box at the bottom
##   do Stage.day_card(1)    "DAY 1" title card with the date (awaited)
##   do Stage.end_card(1)    "DAY 1 — END" card (awaited)

signal nvl_changed(on: bool)
signal nvl_page_turned

var nvl_on := false
var _layer: CanvasLayer


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	var d := get_node_or_null(^"/root/Dialogic")
	if d:
		d.timeline_ended.connect(func() -> void: nvl(false))


func nvl(on := true) -> void:
	if on == nvl_on:
		return
	nvl_on = on
	nvl_changed.emit(on)


func nvl_page() -> void:
	nvl_page_turned.emit()


## Title card for a new day. Waits until it has faded out again.
func day_card(day: int) -> void:
	await _card("DAY %d" % day, tr("ui/day/%d" % day), 2.4)


func end_card(day: int) -> void:
	await _card("DAY %d" % day, tr("ui/day_end"), 2.4)


func _card(big: String, small: String, hold: float) -> void:
	var fast := _fast()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var card := DayCard.new()
	card.big = big
	card.small = small
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(card)
	root.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.05 if fast else 0.7)
	t.tween_property(card, "reveal", 1.0, 0.05 if fast else 1.1).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.05 if fast else hold)
	t.tween_property(root, "modulate:a", 0.0, 0.05 if fast else 0.8)
	await t.finished
	root.queue_free()


func _fast() -> bool:
	var d := get_node_or_null(^"/root/Dialogic")
	return d != null and (bool(d.Inputs.auto_advance.enabled_forced) or bool(d.Inputs.auto_skip.enabled))


## "DAY 1" in large serif type between two ruled lines, a specimen-label
## number tag at the left, the date underneath.
class DayCard extends Control:
	var big := ""
	var small := ""
	var reveal := 0.0:
		set(v):
			reveal = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var loc := get_node_or_null(^"/root/Locale")
		var title_font: Font = loc.display_font if loc and loc.display_font else ThemeDB.fallback_font
		var body_font: Font = loc.body_font if loc and loc.body_font else ThemeDB.fallback_font
		var c := size / 2.0
		var ink := Color(0.93, 0.89, 0.82, reveal)
		var amber := Color(0.84, 0.6, 0.25, reveal)
		var w := 760.0 * reveal
		draw_line(c + Vector2(-w / 2, -96), c + Vector2(w / 2, -96), Color(amber, 0.8 * reveal), 2.0)
		draw_line(c + Vector2(-w / 2, 92), c + Vector2(w / 2, 92), Color(amber, 0.8 * reveal), 2.0)
		var fs := 132
		var tw := title_font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(title_font, c + Vector2(-tw / 2, 40), big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		var sw := body_font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		draw_string(body_font, c + Vector2(-sw / 2, 152), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(ink, 0.8 * reveal))
		# label tag
		var tag := Rect2(c + Vector2(-w / 2 - 70, -118), Vector2(52, 44))
		draw_rect(tag, Color(amber, 0.9 * reveal), false, 2.0)
		draw_string(body_font, tag.position + Vector2(9, 31), "No.7", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, amber)
