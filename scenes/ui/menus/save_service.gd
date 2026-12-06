class_name SaveService
extends RefCounted
## Save/load helpers for the "숙박부" (guest register) on top of Dialogic.Save.
##
## Slots: "slot_01".."slot_24" (manual), "auto", "quick".
## Each slot folder holds Dialogic's state.txt, a thumbnail.png and an
## info.txt with:
##   version, time (unix), clock ("03:15"), minute, state (GameState.snapshot()),
##   timeline (name), tr_key / speaker_id / text (the line on screen),
##   locale (language at save time)
## The excerpt is stored as ids so a slot reads correctly in any language.
##
## Typical use:
##   SaveService.capture_thumbnail()      # before a menu covers the screen
##   SaveService.save_slot("slot_03")
##   await SaveService.load_slot(SaveService.latest_slot())   # "이어하기"

const SLOT_COUNT := 24
const AUTO := "auto"
const QUICK := "quick"
const INFO_VERSION := 1
const THUMB_SIZE := Vector2i(480, 270)
const FADE_LAYER := 95


static func slot_name(index: int) -> String:
	return "slot_%02d" % (index + 1)


static func all_slots() -> Array[String]:
	var out: Array[String] = [AUTO, QUICK]
	for i in SLOT_COUNT:
		out.append(slot_name(i))
	return out


## True while a timeline is running (there is something to save).
static func can_save() -> bool:
	var d := _dialogic()
	return d != null and d.current_timeline != null


static func has_slot(slot: String) -> bool:
	var d := _dialogic()
	return d != null and d.Save.has_slot(slot) and not get_info(slot).is_empty()


static func has_any_save() -> bool:
	return latest_slot() != ""


## The most recently written slot (by save time), or "" if none.
static func latest_slot() -> String:
	var best := ""
	var best_time := -1
	for slot in all_slots():
		var info := get_info(slot)
		if info.is_empty():
			continue
		var t := int(info.get("time", 0))
		if t > best_time:
			best_time = t
			best = slot
	return best


static func get_info(slot: String) -> Dictionary:
	var d := _dialogic()
	if d == null or not d.Save.has_slot(slot):
		return {}
	var info: Variant = d.Save.get_slot_info(slot)
	return info if info is Dictionary else {}


static func get_thumbnail(slot: String) -> Texture2D:
	var d := _dialogic()
	if d == null or not d.Save.has_slot(slot):
		return null
	return d.Save.get_slot_thumbnail(slot)


## Grab the last rendered frame (the game, before a menu covers it) as a
## thumbnail. Call it right before/while opening a menu; pass the image to
## save_slot(). Returns null when there is no picture (headless runs).
static func capture_thumbnail() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var img := _tree().root.get_texture().get_image()
	if img == null or img.is_empty():
		return null
	img.resize(THUMB_SIZE.x, THUMB_SIZE.y, Image.INTERPOLATE_LANCZOS)
	return img


## Write the running game to `slot`. `thumb` = an image from
## capture_thumbnail(); without it the current frame is used.
static func save_slot(slot: String, thumb: Image = null) -> Error:
	var d := _dialogic()
	if d == null or not can_save():
		return ERR_UNAVAILABLE
	d.Save.latest_thumbnail = thumb.duplicate() if thumb else capture_thumbnail()
	# Dialogic ThumbnailMode: 0 = NONE, 2 = STORE_ONLY
	var mode := 2 if d.Save.latest_thumbnail else 0
	var err: Error = d.Save.save(slot, false, mode, _build_info())
	d.Save.latest_thumbnail = null
	if err == OK:
		_log_book().game_saved.emit(slot)
	return err


## Timelines can't call static functions, so a timeline autosave point is
## `do LogBook.autosave()`, which forwards here.
static func autosave() -> Error:
	return save_slot(AUTO)


static func quicksave() -> Error:
	return save_slot(QUICK)


static func delete_slot(slot: String) -> Error:
	var d := _dialogic()
	if d == null or not d.Save.has_slot(slot):
		return OK
	return d.Save.delete_slot(slot)


## Load a slot and bring GameState, HUD and post-FX in line with it.
## Coroutine: `await SaveService.load_slot(slot)`. With `fade`, the screen goes
## black for the switch so the old scene never pops; `from_black` starts that
## veil already opaque (the caller faded out itself).
static func load_slot(slot: String, fade := true, from_black := false) -> Error:
	var tree := Engine.get_main_loop() as SceneTree
	var cp: Node = tree.root.get_node_or_null(^"/root/ContentPack") if tree else null
	if cp:
		await cp.wait_ready()
	var d := _dialogic()
	if d == null or not has_slot(slot):
		return ERR_FILE_NOT_FOUND
	var info := get_info(slot)
	var veil: ColorRect = null
	if fade:
		veil = _veil()
		if from_black:
			veil.color.a = 1.0
		else:
			await _tween_alpha(veil, 1.0, 0.28)
	if d.paused:
		d.paused = false
	var err: Error = d.Save.load(slot)
	if err != OK:
		if veil:
			veil.get_parent().queue_free()
		return err
	_restore_game_state(info.get("state", {}))
	# Dialogic rebuilds the layout and restarts the timeline over a frame or two.
	await _tree().process_frame
	await _tree().process_frame
	_log_book().game_loaded.emit(slot)
	if veil:
		await _tween_alpha(veil, 0.0, 0.7)
		veil.get_parent().queue_free()
	return OK


## Localised one-line excerpt for a slot: {speaker, text, color}.
static func excerpt(info: Dictionary) -> Dictionary:
	var lb := _log_book()
	var e := {
		"event_type": "Text",
		"text": str(info.get("text", "")),
		"tr_key": str(info.get("tr_key", "")),
		"speaker_id": str(info.get("speaker_id", "")),
		"locale": str(info.get("locale", "")),
	}
	return {"speaker": lb.speaker_name(e), "text": lb.entry_text(e), "color": lb.speaker_color(e)}


static func _build_info() -> Dictionary:
	var d := _dialogic()
	var gs := _game_state()
	var info := {
		"version": INFO_VERSION,
		"time": int(Time.get_unix_time_from_system()),
		"clock": gs.clock_text(),
		"minute": gs.current_minute,
		"state": gs.snapshot(),
		"timeline": d.current_timeline.resource_path.get_file().get_basename() if d.current_timeline else "",
		"locale": TranslationServer.get_locale().substr(0, 2),
	}
	info.merge(_log_book().current_line(), true)
	return info


static func _restore_game_state(snap: Dictionary) -> void:
	var gs := _game_state()
	# Hide the HUD while numbers jump, so no "+N min" floaters fire on load.
	gs.is_wonderland = false
	gs.sync_from_dialogic()
	for stat in GameState.TRACKED_STATS:
		if snap.has(stat) and gs.get_stat(stat) != int(snap[stat]):
			gs.set(stat, int(snap[stat]))
	gs.is_wonderland = bool(snap.get("is_wonderland", false))


static func _veil() -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = FADE_LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.color = Color(0.02, 0.015, 0.04, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	_tree().root.add_child(layer)
	return rect


static func _tween_alpha(node: CanvasItem, to: float, duration: float) -> void:
	var t := node.create_tween()
	t.tween_property(node, "color:a", to, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _dialogic() -> Node:
	return _tree().root.get_node_or_null(^"Dialogic")


static func _game_state() -> Node:
	return GameState


static func _log_book() -> Node:
	return LogBook
