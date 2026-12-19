extends Node
## Music, ambience and sound effects (autoload: Sound).
##
## Files live in res://assets/audio/ as <kind>_<name>.ogg (or .mp3 / .wav):
##   bgm_*  looping music (crossfades)      amb_*  looping ambience under the music
##   sfx_*  one-shot effects                 ui_*   interface clicks
## A missing file is simply silent, so the game runs without the audio pack
## (all audio here may be redistributed; see CREDITS.md).
##
## Timelines:
##   do Sound.bgm("lab")           crossfade to bgm_lab      (do Sound.bgm("") fades out)
##   do Sound.amb("ticking")       ambience layer            (do Sound.amb("") stops it)
##   do Sound.sfx("terminal")      one-shot
## The current bgm/amb are mirrored into Dialogic variables (audio_bgm, audio_amb),
## so saves restore the music. On the Web build, music that streams in the
## content pack starts as soon as the pack is mounted.

const DIR := "res://assets/audio/"
const EXTS := ["ogg", "mp3", "wav"]
const BGM_DB := -6.0
const AMB_DB := -14.0
const SFX_POOL := 8
## Tracks that live in the private audio repo: if a build was made without it,
## play this public track instead of silence.
const FALLBACK := {"flutter": "rete", "room": "lullaby"}

var current_bgm := ""
var current_amb := ""

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_active := 0
var _amb_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _bgm_tween: Tween
var _amb_tween: Tween
var _cache := {}
var _last_ui := ""
var _last_ui_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"BGM"
		p.volume_db = -80.0
		add_child(p)
		_bgm_players.append(p)
	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = &"SFX"
	_amb_player.volume_db = -80.0
	add_child(_amb_player)
	for i in SFX_POOL:
		var s := AudioStreamPlayer.new()
		s.bus = &"SFX"
		add_child(s)
		_sfx_players.append(s)
	var lb := get_node_or_null(^"/root/LogBook")
	if lb and lb.has_signal(&"game_loaded"):
		lb.game_loaded.connect(func(_slot: String) -> void: _restore_from_dialogic())
	var cp := get_node_or_null(^"/root/ContentPack")
	if cp and cp.has_signal(&"ready_changed"):
		cp.ready_changed.connect(func(ok: bool) -> void:
			if ok:
				_retry_missing())
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		gs.dawn_warning.connect(func(_left: int) -> void:
			sfx("heartbeat")
			bgm("dawn_warning", 2.0))


## Crossfade to bgm_<name> ("" fades the music out). Same track: no restart.
func bgm(name: String, fade := 1.2) -> void:
	if name == current_bgm and _bgm_players[_bgm_active].playing:
		return
	current_bgm = name
	_mirror(&"audio_bgm", name)
	var stream: AudioStream = _load("bgm_" + name, true) if name != "" else null
	if stream == null and FALLBACK.has(name):
		stream = _load("bgm_" + FALLBACK[name], true)
	var old := _bgm_players[_bgm_active]
	if _bgm_tween:
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_parallel(true)
	if old.playing:
		_bgm_tween.tween_property(old, "volume_db", -80.0, fade)
		_bgm_tween.chain().tween_callback(old.stop)
	if stream == null:
		if not old.playing:
			_bgm_tween.kill()   # nothing to fade: an empty tween logs an error
		return
	_bgm_active = 1 - _bgm_active
	var p := _bgm_players[_bgm_active]
	p.stream = stream
	p.volume_db = -40.0
	p.play()
	_bgm_tween.tween_property(p, "volume_db", BGM_DB, fade).set_trans(Tween.TRANS_SINE)


## Looping ambience under the music ("" stops it).
## volume_db: how loud the layer settles (default AMB_DB; a music box in the room is louder).
func amb(name: String, fade := 1.5, volume_db := AMB_DB) -> void:
	if name == current_amb and _amb_player.playing:
		return
	current_amb = name
	_mirror(&"audio_amb", name)
	if _amb_tween:
		_amb_tween.kill()
	_amb_tween = create_tween()
	var stream: AudioStream = _load("amb_" + name, true) if name != "" else null
	if stream == null:
		_amb_tween.tween_property(_amb_player, "volume_db", -80.0, fade)
		_amb_tween.tween_callback(_amb_player.stop)
		return
	_amb_player.stream = stream
	_amb_player.volume_db = -40.0
	_amb_player.play()
	_amb_tween.tween_property(_amb_player, "volume_db", volume_db, fade)


## One-shot effect: sfx_<name>.
func sfx(name: String, volume_db := 0.0, pitch := 1.0) -> void:
	_one_shot("sfx_" + name, volume_db, pitch)


## Interface click: ui_<name> (a little quieter, tiny pitch variation).
func ui(name: String, volume_db := -6.0) -> void:
	var now := Time.get_ticks_msec()
	if name == _last_ui and now - _last_ui_ms < 80:
		return
	_last_ui = name
	_last_ui_ms = now
	_one_shot("ui_" + name, volume_db, randf_range(0.97, 1.03))


func stop_all(fade := 0.8) -> void:
	bgm("", fade)
	amb("", fade)


func _one_shot(file: String, volume_db: float, pitch: float) -> void:
	var stream := _load(file, false)
	if stream == null:
		return
	var p := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func _load(file: String, looping: bool) -> AudioStream:
	var key := file + ("#loop" if looping else "")
	if _cache.has(key):
		return _cache[key]
	for ext: String in EXTS:
		var path: String = DIR + file + "." + ext
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if s == null:
				continue
			if looping:
				s = s.duplicate() as AudioStream
				if "loop" in s:
					s.set("loop", true)
				elif s is AudioStreamWAV:
					(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			_cache[key] = s
			return s
	return null   # not cached: it may appear once the content pack is mounted


## The content pack just mounted: start music that was asked for but missing.
func _retry_missing() -> void:
	if current_bgm != "" and not _bgm_players[_bgm_active].playing:
		var b := current_bgm
		current_bgm = "~"
		bgm(b)
	if current_amb != "" and not _amb_player.playing:
		var a := current_amb
		current_amb = "~"
		amb(a)


func _mirror(var_name: StringName, value: String) -> void:
	var d := get_node_or_null(^"/root/Dialogic")
	if d and d.has_subsystem("VAR") and d.VAR.has(String(var_name)):
		if str(d.VAR.get_variable("{" + String(var_name) + "}")) != value:
			d.VAR.set_variable(String(var_name), value)


func _restore_from_dialogic() -> void:
	var d := get_node_or_null(^"/root/Dialogic")
	if d == null or not d.has_subsystem("VAR"):
		return
	var b := str(d.VAR.get_variable("{audio_bgm}")) if d.VAR.has("audio_bgm") else ""
	var a := str(d.VAR.get_variable("{audio_amb}")) if d.VAR.has("audio_amb") else ""
	current_bgm = "~"
	current_amb = "~"
	bgm(b, 0.8)
	amb(a, 0.8)
