extends Node
## Overlay menu router. Every full-screen menu (settings, save/load ledger,
## backlog, gallery) is opened through here so they stack on one CanvasLayer,
## pause Dialogic while open, and close on Esc / right-click in one place.
##
## Menu scene contract (root node = full-rect Control):
##   signal close_requested            # emit to ask the router to close you
##   func open_menu(args: Dictionary)  # optional, called after add_child
##   func close_menu() -> void         # optional, may be a coroutine (await-ed)
##                                     # for an exit animation before free
##
## Usage: Menus.open(&"load"), Menus.open(&"save"), Menus.open(&"settings"),
##        Menus.open(&"backlog"), Menus.open(&"gallery"), Menus.close_top()

signal menu_opened(id: StringName)
signal menu_closed(id: StringName)

const LAYER := 80

## id -> [scene path, default args]
const MENUS := {
	&"settings": ["res://scenes/ui/menus/front_desk.tscn", {}],
	&"save": ["res://scenes/ui/menus/ledger.tscn", {"mode": "save"}],
	&"load": ["res://scenes/ui/menus/ledger.tscn", {"mode": "load"}],
	&"backlog": ["res://scenes/ui/menus/cleaning_log.tscn", {}],
	&"gallery": ["res://scenes/ui/menus/gallery.tscn", {}],
	&"keepsakes": ["res://scenes/ui/menus/keepsakes.tscn", {}],
	&"journal": ["res://scenes/ui/menus/journal_view.tscn", {}],
}

var _layer: CanvasLayer
var _stack: Array[Dictionary] = []   # [{id, node}]
var _closing := false
var _paused_dialogic := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	_layer.name = "MenuLayer"
	add_child(_layer)


func is_open(id: StringName = &"") -> bool:
	if id == &"":
		return not _stack.is_empty()
	return _stack.any(func(e): return e.id == id)


func top_id() -> StringName:
	return _stack.back().id if not _stack.is_empty() else &""


func open(id: StringName, args: Dictionary = {}) -> Control:
	if not MENUS.has(id):
		push_warning("Menus: unknown menu %s" % id)
		return null
	var path: String = MENUS[id][0]
	if not ResourceLoader.exists(path):
		push_warning("Menus: %s is not built yet (%s)" % [id, path])
		return null
	var node := (load(path) as PackedScene).instantiate() as Control
	var merged: Dictionary = MENUS[id][1].duplicate()
	merged.merge(args, true)
	_layer.add_child(node)
	if node.has_signal(&"close_requested"):
		node.connect(&"close_requested", close.bind(node))
	_stack.append({"id": id, "node": node})
	_update_pause()
	if node.has_method(&"open_menu"):
		node.call(&"open_menu", merged)
	Sound.ui("select")
	menu_opened.emit(id)
	return node


func close_top() -> void:
	if not _stack.is_empty():
		close(_stack.back().node)


func close(node: Control) -> void:
	var idx := _stack.find_custom(func(e): return e.node == node)
	if idx < 0 or _closing:
		return
	_closing = true
	Sound.ui("cancel")
	var id: StringName = _stack[idx].id
	if node.has_method(&"close_menu"):
		await node.call(&"close_menu")
	_stack.remove_at(idx)
	node.queue_free()
	_closing = false
	_update_pause()
	menu_closed.emit(id)


func close_all() -> void:
	while not _stack.is_empty():
		await close(_stack.back().node)


func _update_pause() -> void:
	var want := not _stack.is_empty()
	if want == _paused_dialogic:
		return
	_paused_dialogic = want
	if Dialogic.current_timeline != null or not want:
		Dialogic.paused = want


func _unhandled_input(event: InputEvent) -> void:
	if _stack.is_empty():
		# Wheel-up during play opens the backlog ("청소 일지").
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP \
				and Dialogic.current_timeline != null:
			get_viewport().set_input_as_handled()
			open(&"backlog")
		return
	var back := event.is_action_pressed(&"ui_cancel")
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		back = true
	if back:
		get_viewport().set_input_as_handled()
		close_top()
