extends Node
## The researcher's private observation journal (autoload: Journal).
##
## At the end of each day the player writes the journal by choosing how to put
## each line. What was written is kept in Dialogic variables (journal.d<day>_<field>
## = the chosen choice id, or "x" for a line left unwritten), so it is saved with
## the game, can be reread from the quick menu, and later days can quote it back.
##
## Timelines:
##   do Journal.open(1)                      the page appears on the left
##   - option text #id:d1p8_c50
##   	do Journal.write("rete", "d1p8_c50")  the chosen line is inked onto the page
##   do Journal.close()

const PAGE := preload("res://scenes/ui/journal/journal_page.gd")
const SKIP := "x"
## day -> fields, in the order they are written on the page
const DAYS := {
	1: ["rete", "kept", "dream", "note"],
	2: ["rete", "kept", "song", "note"],
}

var active := false
var _page: Control


static func var_name(day: int, field: String) -> String:
	return "journal.d%d_%s" % [day, field]


func entries(day: int) -> Dictionary:
	var out := {}
	var d := get_node_or_null(^"/root/Dialogic")
	for f in DAYS.get(day, []):
		var v = d.VAR.get_variable(var_name(day, f)) if d else ""
		out[f] = "" if v == null else str(v)
	return out


## Days with at least one line written (for the viewer).
func written_days() -> Array:
	var out := []
	for day in DAYS:
		for v in entries(day).values():
			if v != "":
				out.append(day)
				break
	return out


func open(day: int) -> void:
	_show(day)
	var fast := _fast()
	if not fast:
		Sound.sfx("page", -4.0)
	_page.modulate.a = 0.0
	_page.position.y += 40.0
	var t := create_tween().set_parallel(true)
	t.tween_property(_page, "modulate:a", 1.0, 0.05 if fast else 0.6)
	t.tween_property(_page, "position:y", _page.position.y - 40.0, 0.05 if fast else 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await t.finished


func write(field: String, id: String) -> void:
	var day := _current_day()
	var dlg := get_node_or_null(^"/root/Dialogic")
	if dlg:
		dlg.VAR.set_variable(var_name(day, field), id)
	if _page == null:   # e.g. a save loaded in the middle of the journal
		_show(day)
	if not _fast():
		Sound.sfx("pen", -6.0, randf_range(0.96, 1.04))
	await _page.ink(field, id, _fast())
	await get_tree().create_timer(0.05 if _fast() else 0.35).timeout


## The day being written: the open page's, else the running timeline's (dayN).
func _current_day() -> int:
	if _page:
		return _page.day
	var d := get_node_or_null(^"/root/Dialogic")
	if d and d.current_timeline:
		var m := RegEx.create_from_string("day(\\d+)").search(d.current_timeline.resource_path)
		if m:
			return int(m.get_string(1))
	return 1


func close() -> void:
	if _page == null:
		active = false
		return
	var p := _page
	_page = null
	var t := create_tween().set_parallel(true)
	t.tween_property(p, "modulate:a", 0.0, 0.05 if _fast() else 0.6)
	await t.finished
	p.queue_free()
	active = false


func _show(day: int) -> void:
	if _page:
		_page.queue_free()
	active = true
	_page = PAGE.new()
	_page.day = day
	_page.entries = entries(day)
	_page.position = Vector2(150, 70)
	var host := get_tree().get_first_node_in_group(&"journal_host")
	if host:
		host.add_child(_page)
		host.move_child(_page, 1)   # above the choice dim, below the choice entries
	else:
		get_tree().root.add_child(_page)


func _ready() -> void:
	var d := get_node_or_null(^"/root/Dialogic")
	if d:
		d.timeline_ended.connect(func() -> void:
			if _page:
				_page.queue_free()
				_page = null
			active = false)


func _fast() -> bool:
	var d := get_node_or_null(^"/root/Dialogic")
	return d != null and (bool(d.Inputs.auto_advance.enabled_forced) or bool(d.Inputs.auto_skip.enabled))
