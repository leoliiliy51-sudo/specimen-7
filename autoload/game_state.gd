extends Node
## Global state for The Specimen's Diary (inherited from the Hotel Amour framework) (autoload: GameState).
##
## GameState is the single source of truth. Every tracked stat is mirrored
## into a Dialogic variable of the same name, so timelines can use either
##     set {reality_anchor} += 1            (Dialogic variable)
##     set {GameState.reality_anchor} += 1  (autoload property)
##     do GameState.advance_time(15)        (call event)
## and both stay in sync.

signal minute_changed(minute: int, delta: int)
signal stat_changed(stat: StringName, value: int, delta: int)
signal affection_changed(character_id: StringName, value: int, delta: int)
## Emitted once when the clock crosses WARNING_MINUTE (05:30).
signal dawn_warning(minutes_left: int)
## Emitted once when the clock reaches DAWN_MINUTE (06:00).
signal dawn_reached
signal wonderland_changed(active: bool)

const DAWN_MINUTE := 360        ## 06:00 — must be back in the lobby
const WARNING_MINUTE := 330     ## 05:30 — the manager starts to worry
const STAT_MIN := 0
const STAT_MAX := 100

const AFFECTION_STATS := {
	&"affection_rete": &"char_rete",
	&"affection_seth": &"char_seth",
}
const TRACKED_STATS: Array[StringName] = [
	&"current_minute",
	&"affection_rete", &"affection_seth",
	&"encroachment", &"reality_anchor",
]

## 0 = 00:00 … 360 = 06:00
var current_minute: int = 0:
	set(value):
		var old := current_minute
		current_minute = clampi(value, 0, DAWN_MINUTE)
		_changed(&"current_minute", old, current_minute)
var affection_rete: int = 0:
	set(value):
		var old := affection_rete
		affection_rete = clampi(value, STAT_MIN, STAT_MAX)
		_changed(&"affection_rete", old, affection_rete)
var affection_seth: int = 0:
	set(value):
		var old := affection_seth
		affection_seth = clampi(value, STAT_MIN, STAT_MAX)
		_changed(&"affection_seth", old, affection_seth)
## Wonderland encroachment / madness. Drives vignette, tick-tock SFX, glitches.
var encroachment: int = 0:
	set(value):
		var old := encroachment
		encroachment = clampi(value, STAT_MIN, STAT_MAX)
		_changed(&"encroachment", old, encroachment)
## Hold on reality: the 06:00 return and the bond with the harpy manager.
var reality_anchor: int = 0:
	set(value):
		var old := reality_anchor
		reality_anchor = clampi(value, STAT_MIN, STAT_MAX)
		_changed(&"reality_anchor", old, reality_anchor)

## True between the midnight bell and the 06:00 bell.
var is_wonderland := false:
	set(value):
		if value == is_wonderland:
			return
		is_wonderland = value
		wonderland_changed.emit(value)

var _warned := false
var _dawned := false
var _mirroring := false


func _ready() -> void:
	var dialogic := get_node_or_null(^"/root/Dialogic")
	if dialogic:
		dialogic.VAR.variable_changed.connect(_on_dialogic_variable_changed)


## New game: every stat back to zero (first night).
func reset_night() -> void:
	_warned = false
	_dawned = false
	is_wonderland = false
	for stat in TRACKED_STATS:
		set(stat, 0)


## Next night shift: the clock starts again at 00:00, bonds and stats carry over.
func start_night() -> void:
	_warned = false
	_dawned = false
	is_wonderland = false
	current_minute = 0


## Midnight bell: the hotel turns into Wonderland (`do GameState.enter_wonderland()`).
func enter_wonderland() -> void:
	is_wonderland = true


## Six o'clock bell: back to reality (`do GameState.leave_wonderland()`).
func leave_wonderland() -> void:
	is_wonderland = false


## Pass time on the night clock (from timelines: `do GameState.advance_time(15)`).
func advance_time(minutes: int) -> void:
	current_minute += minutes


func get_stat(stat: StringName) -> int:
	return int(get(stat))


func minutes_left() -> int:
	return DAWN_MINUTE - current_minute


## "00:00" … "06:00".
func clock_text(minute: int = -1) -> String:
	var m := current_minute if minute < 0 else minute
	return "%02d:%02d" % [m / 60, m % 60]


## The route with the highest affection (ties keep the main lead first).
func leading_route() -> StringName:
	var best: StringName = &"char_rete"
	var best_value := -1
	for stat in AFFECTION_STATS:
		var v := get_stat(stat)
		if v > best_value:
			best_value = v
			best = AFFECTION_STATS[stat]
	return best


func snapshot() -> Dictionary:
	var d := {"is_wonderland": is_wonderland}
	for stat in TRACKED_STATS:
		d[stat] = get_stat(stat)
	return d


## Re-read everything from Dialogic (call after a save game was loaded).
func sync_from_dialogic() -> void:
	var dialogic := get_node_or_null(^"/root/Dialogic")
	if dialogic == null:
		return
	_mirroring = true
	for stat in TRACKED_STATS:
		var v: Variant = dialogic.VAR.get_variable("{%s}" % stat, 0, true)
		if v != null:
			set(stat, int(v))
	_mirroring = false
	_warned = current_minute >= WARNING_MINUTE
	_dawned = current_minute >= DAWN_MINUTE


func _changed(stat: StringName, old: int, value: int) -> void:
	if old == value:
		return
	var delta := value - old
	stat_changed.emit(stat, value, delta)
	if stat == &"current_minute":
		minute_changed.emit(value, delta)
		_check_deadlines(value)
	elif AFFECTION_STATS.has(stat):
		affection_changed.emit(AFFECTION_STATS[stat], value, delta)
	_mirror_to_dialogic(stat, value)


func _check_deadlines(minute: int) -> void:
	if not _warned and minute >= WARNING_MINUTE:
		_warned = true
		# a jump straight to 06:00 (the bell at the end of a night) is not a warning
		if minute < DAWN_MINUTE:
			dawn_warning.emit(DAWN_MINUTE - minute)
	if not _dawned and minute >= DAWN_MINUTE:
		_dawned = true
		dawn_reached.emit()


func _mirror_to_dialogic(stat: StringName, value: int) -> void:
	if _mirroring:
		return
	var dialogic := get_node_or_null(^"/root/Dialogic")
	if dialogic == null or not dialogic.VAR.has(String(stat)):
		return
	_mirroring = true
	dialogic.VAR.set_variable(String(stat), value)
	_mirroring = false


func _on_dialogic_variable_changed(info: Dictionary) -> void:
	if _mirroring:
		return
	var name := StringName(str(info.get("variable", "")))
	if name in TRACKED_STATS:
		_mirroring = true
		set(name, int(info.get("new_value", 0)))
		_mirroring = false


## Gallery: mark an event CG as seen (persists across playthroughs).
const GALLERY_CFG := "user://gallery.cfg"

func unlock_cg(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(GALLERY_CFG)
	var seen := PackedStringArray(cfg.get_value("gallery", "unlocked", PackedStringArray()))
	if id in seen:
		return
	seen.append(id)
	cfg.set_value("gallery", "unlocked", seen)
	cfg.save(GALLERY_CFG)


## Endings seen (persists across playthroughs, like the gallery). Any ending unlocks the owner's hidden key.
func record_ending(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(GALLERY_CFG)
	var seen := PackedStringArray(cfg.get_value("endings", "seen", PackedStringArray()))
	if id in seen:
		return
	seen.append(id)
	cfg.set_value("endings", "seen", seen)
	cfg.save(GALLERY_CFG)


func has_seen_ending() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(GALLERY_CFG) != OK:
		return false
	for id in PackedStringArray(cfg.get_value("endings", "seen", PackedStringArray())):
		if id.begins_with("day7_"):
			return true  # only a finished route (a night-7 ending) unlocks the owner's key
	return false


## Keepsakes (extras menu): small story items, persisted across playthroughs like the gallery.
func unlock_keepsake(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(GALLERY_CFG)
	var have := PackedStringArray(cfg.get_value("keepsakes", "unlocked", PackedStringArray()))
	if id in have:
		return
	have.append(id)
	cfg.set_value("keepsakes", "unlocked", have)
	cfg.save(GALLERY_CFG)


func keepsakes() -> PackedStringArray:
	var cfg := ConfigFile.new()
	if cfg.load(GALLERY_CFG) != OK:
		return PackedStringArray()
	return PackedStringArray(cfg.get_value("keepsakes", "unlocked", PackedStringArray()))


func endings_seen() -> PackedStringArray:
	var cfg := ConfigFile.new()
	if cfg.load(GALLERY_CFG) != OK:
		return PackedStringArray()
	return PackedStringArray(cfg.get_value("endings", "seen", PackedStringArray()))
