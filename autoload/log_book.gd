extends Node
## Backlog recorder + save/load events (autoload: LogBook).
##
## Dialogic's simple history already records every shown line and choice and is
## saved/loaded with the Dialogic state. LogBook switches it on and tags every
## new entry with ids (translation id, speaker id, locale, choice suit) so the
## "청소 일지" backlog can show lines in the *current* language even after the
## player changes it mid-night.

## Emitted after SaveService finished loading a slot (title screens free
## themselves on this).
signal game_loaded(slot: String)
## Emitted after SaveService wrote a slot.
signal game_saved(slot: String)

## Dialogic text effects that never belong in a backlog line.
const EFFECT_TAGS := "pause|speed|lspeed|signal|mood|portrait|n\\+?|aa|ns|sound|voice|ap|remove_last|wait|portrait_change"

var _effect_regex := RegEx.create_from_string("\\[(?:%s)(?:[= ][^\\]]*)?\\]" % EFFECT_TAGS)
var _split_regex := RegEx.create_from_string("\\[n\\+?\\]")
var _hangul_pair := RegEx.create_from_string("([\\x{AC00}-\\x{D7A3}])(?=[\\x{AC00}-\\x{D7A3}])")


func _ready() -> void:
	var d := _dialogic()
	if d == null:
		return
	d.History.simple_history_enabled = true
	d.History.simple_history_changed.connect(_tag_last_entry)


## History entries worth showing: text and choices, oldest first.
func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := _dialogic()
	if d == null:
		return out
	for e: Dictionary in d.History.get_simple_history():
		var kind := str(e.get("event_type", ""))
		if kind == "Text" or kind == "Choice":
			out.append(e)
	return out


## Speaker display name of an entry in the current language ("" = narration).
func speaker_name(e: Dictionary) -> String:
	var id := str(e.get("speaker_id", ""))
	if id != "":
		var ch := _character(id)
		if ch:
			return ch.get_display_name_translated()
	return str(e.get("character", ""))


## Speaker colour from the .dch (white for narration).
func speaker_color(e: Dictionary) -> Color:
	var c: Variant = e.get("character_color", null)
	if c is Color:
		return c
	var id := str(e.get("speaker_id", ""))
	if id != "":
		var ch := _character(id)
		if ch:
			return ch.color
	return Color.WHITE


## Line text in the current language, without Dialogic effect tags.
func entry_text(e: Dictionary) -> String:
	var text := str(e.get("text", ""))
	var locale := TranslationServer.get_locale().substr(0, 2)
	var key := str(e.get("tr_key", ""))
	if key != "" and str(e.get("locale", "")) != locale:
		var translated := tr(key)
		if translated != key and translated != "":
			if str(e.get("event_type", "")) == "Text":
				var sections := _sections(translated)
				var idx := clampi(int(e.get("section", 0)), 0, sections.size() - 1)
				translated = sections[idx]
			var d := _dialogic()
			if d:
				translated = d.VAR.parse_variables(Pronouns.parse(translated))
			text = translated
	return clean(text)


## Split a line at Dialogic's [n] / [n+] wait-for-input markers.
func _sections(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var start := 0
	for m in _split_regex.search_all(text):
		out.append(text.substr(start, m.get_start() - start))
		start = m.get_end()
	out.append(text.substr(start))
	return out


## Strip Dialogic effect tags (keeps BBCode such as [i] or [color]).
func clean(text: String) -> String:
	return _effect_regex.sub(text, "", true).strip_edges()


## Translation id + speaker of the line on screen right now (for save slots).
func current_line() -> Dictionary:
	var d := _dialogic()
	if d == null or d.current_timeline == null:
		return {}
	var idx: int = d.current_event_idx
	var events: Array = d.current_timeline_events
	# The current event may be a choice or call right after a line: walk back.
	for i in range(mini(idx, events.size() - 1), -1, -1):
		var ev = events[i]
		if ev is DialogicTextEvent and not ev.text.is_empty():
			var info := {"tr_key": "", "speaker_id": "", "text": clean(d.VAR.parse_variables(Pronouns.parse(ev.get_property_translated("text"))))}
			if not ev._translation_id.is_empty():
				info.tr_key = ev.get_property_translation_key("text")
			if ev.character:
				info.speaker_id = ev.character.get_identifier()
			return info
	return {}


## Autosave point for timelines: `do LogBook.autosave()`.
func autosave() -> void:
	SaveService.autosave()


## Korean keep-all wrapping for BBCode text: joins neighbouring Hangul
## syllables with U+2060 so lines only break at spaces (tags untouched).
func keep_hangul_words(text: String) -> String:
	if Locale.code != "ko":
		return text
	return _hangul_pair.sub(text, "$1\u2060", true)


func _tag_last_entry() -> void:
	var d := _dialogic()
	var history: Array = d.History.simple_history_content
	if history.is_empty():
		return
	var e: Dictionary = history.back()
	if e.has("locale"):
		return
	e["locale"] = TranslationServer.get_locale().substr(0, 2)
	var events: Array = d.current_timeline_events
	match str(e.get("event_type", "")):
		"Text":
			var idx: int = d.current_event_idx
			if idx >= 0 and idx < events.size() and events[idx] is DialogicTextEvent:
				var ev: DialogicTextEvent = events[idx]
				if not ev._translation_id.is_empty():
					e["tr_key"] = ev.get_property_translation_key("text")
				if ev.character:
					e["speaker_id"] = ev.character.get_identifier()
				e["section"] = maxi(d.Text.text_sub_index, 0)
		"Choice":
			# Find which of the offered choices was taken -> card suit + id.
			# Cards are dealt only for visible choices, suit = position % 4.
			var all: Array = e.get("all_choices", [])
			var shown := 0
			for c: Dictionary in all:
				if not c.get("visible", true):
					continue
				if d.VAR.parse_variables(Pronouns.parse(str(c.get("text", "")))) == str(e.get("text", "")):
					e["suit"] = shown % 4
					var ev_idx := int(c.get("event_index", -1))
					if ev_idx >= 0 and ev_idx < events.size():
						var cev = events[ev_idx]
						if cev is DialogicChoiceEvent and not cev._translation_id.is_empty():
							e["tr_key"] = cev.get_property_translation_key("text")
					break
				shown += 1


func _character(id: String) -> DialogicCharacter:
	var path := DialogicResourceUtil.get_resource_from_identifier(id, "dch")
	return path as DialogicCharacter


func _dialogic() -> Node:
	return get_node_or_null(^"/root/Dialogic")
