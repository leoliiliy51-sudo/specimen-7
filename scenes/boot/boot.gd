extends Node
## Entry scene. Picks the language, then shows the title screen — or, for
## tests and previews, jumps straight into a timeline.
##
## Command-line options (after `--`):
##   --locale=ko|en|ja|zh|pt   force a language (not saved)
##   --timeline=NAME     start a timeline directly, skipping the title (default: day1)
##   --label=NAME        start at a label inside the timeline (skips the title)
##   --autoplay          auto-advance text and pick the first choice (CI smoke test)
##   --choice=N          with --autoplay, pick choice N (0-based) instead
##   --demo              like --autoplay but at human reading pace (preview videos)
##   --menu=title|settings|gallery   open the title (and that menu) for previews
##
## Locale priority: --locale > saved Settings locale > OS language.

const SUPPORTED_LOCALES := ["ko", "en", "ja", "zh", "pt"]
const DEFAULT_TIMELINE := "day1"
const TITLE_SCENE := "res://scenes/title/title_screen.tscn"

var _autoplay := false
var _demo := false
var _choice_index := 0


func _ready() -> void:
	_register_dialogic_resources()
	var args := _parse_args()
	_set_locale(args.get("locale", ""))
	_demo = args.has("demo")
	_autoplay = args.has("autoplay") or _demo
	_choice_index = int(args.get("choice", 0))
	# tests only: --route=N (1 rabbit, 2 jester, 3 phantom, 4 owner) picks the night-3 key
	if args.has("route"):
		Dialogic.VAR.set_variable("debug_route", int(args.get("route", 0)))
	# tests only: --ending=N (1 TRUE, 2 NORMAL, 3 MERRY BAD, 4 BAD) jumps straight to that night-7 ending
	if args.has("ending"):
		Dialogic.VAR.set_variable("debug_ending", int(args.get("ending", 0)))

	if _autoplay:
		add_child(load("res://scenes/tests/font_guard.gd").new())
		Dialogic.Inputs.auto_advance.enabled_forced = true
		if _demo:
			Dialogic.Inputs.auto_advance.fixed_delay = 1.1
			Dialogic.Inputs.auto_advance.per_character_delay = 0.035
			Dialogic.Inputs.auto_advance.per_word_delay = 0.0
		else:
			Dialogic.Inputs.auto_advance.fixed_delay = 0.05
			Dialogic.Inputs.auto_advance.per_character_delay = 0.0
			Dialogic.Inputs.auto_advance.per_word_delay = 0.0
			Dialogic.Settings.set(&"text_speed", 0.0)
			# CI: shorten fades/transitions too (events honour auto-skip's time budget)
			_fast_skip()
		Dialogic.Choices.question_shown.connect(_on_question_shown)
		Dialogic.timeline_ended.connect(_on_timeline_ended)
		Dialogic.Text.text_started.connect(_log_text)
	else:
		# the story (or a bad end, or "to be continued") is over: back to the title
		Dialogic.timeline_ended.connect(_return_to_title)

	var direct := args.has("timeline") or args.has("label") or _autoplay
	if direct and not args.has("menu"):
		Dialogic.start(String(args.get("timeline", DEFAULT_TIMELINE)), String(args.get("label", "")))
		return
	_show_title(String(args.get("menu", "title")))


func _show_title(menu: String) -> void:
	var title: Node = (load(TITLE_SCENE) as PackedScene).instantiate()
	add_child(title)
	if menu in ["settings", "gallery", "keepsakes", "load", "save", "backlog"]:
		title.call(&"skip_intro")
		await get_tree().process_frame
		await get_tree().process_frame
		Menus.open(StringName(menu))


## Register every character/timeline by file name. Dialogic normally keeps this
## index in project settings, but its editor plugin can wipe it during headless
## imports, so the game rebuilds it from the folders at startup.
func _register_dialogic_resources() -> void:
	for pair in [["dch", "res://dialogic/characters"], ["dtl", "res://dialogic/timelines"]]:
		var found := {}
		for file in DirAccess.get_files_at(pair[1]):
			var f := file.trim_suffix(".remap")
			if f.get_extension() == pair[0]:
				found[f.get_basename()] = pair[1].path_join(f)
		DialogicResourceUtil.set_directory(pair[0], found)


func _set_locale(forced: Variant) -> void:
	var locale := String(forced) if forced is String else ""
	if locale.is_empty():
		locale = String(Settings.get_value(&"locale"))
	if locale.is_empty():
		locale = OS.get_locale_language()
	Locale.set_locale(locale)


func _parse_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out


func _on_question_shown(info: Dictionary) -> void:
	# only the cards the player can actually see and press
	var choices: Array = info.get("choices", []).filter(
		func(c: Dictionary) -> bool: return c.get("visible", true) and not c.get("disabled", false))
	var idx := clampi(_choice_index, 0, maxi(choices.size() - 1, 0))
	# choices ignore input for a short moment after appearing
	await get_tree().create_timer(0.6).timeout
	if _demo:
		# glance over every card, then settle on the chosen one
		for i in choices.size():
			Dialogic.Choices.focus_choice(int(choices[i].get("button_index", i + 1)))
			await get_tree().create_timer(0.7).timeout
		if not choices.is_empty():
			Dialogic.Choices.focus_choice(int(choices[idx].get("button_index", idx + 1)))
		await get_tree().create_timer(0.9).timeout
	print("[autoplay] choose #%d of %d" % [idx, choices.size()])
	Dialogic.Choices._on_choice_selected(choices[idx] if not choices.is_empty() else {})
	if _autoplay and not _demo:
		_fast_skip()


## Auto-skip for headless CI runs: events take at most a few frames instead of
## their full fade/wait times. (Not used for --demo, which is meant to be watched.)
func _fast_skip() -> void:
	var skip = Dialogic.Inputs.auto_skip
	skip.disable_on_user_input = false
	skip.disable_on_unread_text = false
	skip.time_per_event = 0.02
	skip.enabled = true


func _log_text(info: Dictionary) -> void:
	var who := ""
	if info.get("character") != null:
		who = info.character.get_display_name_translated() + ": "
	print("[%s] %s%s" % [GameState.clock_text(), who, info.get("text", "")])


func _on_timeline_ended() -> void:
	print("[autoplay] END state=", GameState.snapshot())
	get_tree().quit()


## Fade to black, tidy up the night (wonderland state, clock HUD, music) and
## open a fresh title screen. Timeline jumps (day1 -> day2 ...) don't end the
## timeline, so this only runs when the story really stops.
func _return_to_title() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var t := create_tween()
	t.tween_property(black, "color:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	if has_node(^"/root/Sound"):
		Sound.stop_all(1.4)
	await t.finished
	await get_tree().create_timer(0.6).timeout
	if has_node(^"/root/GameState") and GameState.is_wonderland:
		GameState.leave_wonderland()
	if has_node(^"/root/ScreenFX"):
		ScreenFX.show_hud(false)
	for child in get_children():
		if child is Node and child.scene_file_path == TITLE_SCENE:
			child.queue_free()
	await get_tree().process_frame
	_show_title("title")
	var back := create_tween()
	back.tween_property(black, "color:a", 0.0, 1.0).set_trans(Tween.TRANS_SINE)
	back.tween_callback(layer.queue_free)
