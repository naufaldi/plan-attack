extends Node
## Audio follows Encounter events. Only the two score streams loop.

const STAGE := preload("res://audio/stage.ogg")
const BOSS := preload("res://audio/boss.ogg")
const WARNINGS := [&"warn", &"warn_low", &"warn_heavy", &"winch", &"gate_warn",
		&"echo", &"sweep", &"chute", &"blink_one", &"blink_two"]

# Keep each class bounded independently. A volley or pile of hits can never
# evict a charge cue. Repeated identical cues share one voice in each pool.
class Voices:
	var players: Array[AudioStreamPlayer] = []
	var next := 0
	var reserved := 0

	func play(stream: AudioStreamWAV, gain := 0.0, slot := -1) -> void:
		var voice: AudioStreamPlayer
		if slot >= 0:
			voice = players[slot]
		else:
			for player in players:
				if player.stream == stream and player.playing:
					player.play()
					return
			voice = players[next]
			next = (next + 1) % (players.size() - reserved)
		voice.volume_db = gain
		voice.stream = stream
		voice.play()


var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _players: Array[AudioStreamPlayer] = []
var _shots := Voices.new()
var _warnings := Voices.new()
var _effects := Voices.new()
var _hits: Dictionary[Vector3i, bool] = {}
var _music := AudioStreamPlayer.new()


func _ready() -> void:
	for file in ResourceLoader.list_directory("res://audio"):
		if file.ends_with(".wav"):
			_streams[StringName(file.get_basename())] = load("res://audio/" + file)
	_create_voices(_shots, 3)
	_create_voices(_warnings, 4)
	_create_voices(_effects, 5)
	# Protect the tails of break and opening cues from repeated hit sounds.
	_effects.reserved = 2
	_music.bus = &"Music"
	# Keep Vorbis streaming on Web and route all audio through Godot's mixer.
	_music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_music)


func _create_voices(pool: Voices, count: int) -> void:
	for i in count:
		var player := AudioStreamPlayer.new()
		player.bus = &"Effects"
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(player)
		pool.players.append(player)
		_players.append(player)


func start_run() -> void:
	stop_all()
	_music.stream = STAGE
	_music.play()


func stop_music() -> void:
	_music.stop()
	_music.stream = null


func set_paused(paused: bool) -> void:
	_music.stream_paused = paused
	for player in _players:
		player.stream_paused = paused


func play(id: StringName) -> void:
	if not _streams.has(id):
		return
	if id.begins_with("shot"):
		_shots.play(_streams[id], -3.0)
	elif id in WARNINGS:
		_warnings.play(_streams[id])
	elif id == &"clamp_break":
		_effects.play(_streams[id], 0.0, 3)
	elif id == &"drive_open" or id == &"jam":
		_effects.play(_streams[id], 0.0, 4)
	else:
		_effects.play(_streams[id], 4.0 if id == &"hit" else 0.0)


## Rules events drive sound; the view never triggers audio on its own.
func play_events(events: Array[Dictionary]) -> void:
	_hits.clear()
	var paired := false
	var opening := false
	var lock := false
	var broken := false
	for event: Dictionary in events:
		match event.get("type", &""):
			&"clamps_started", &"boss_started":
				if _music.stream == STAGE:
					_music.stream = BOSS
					_music.play()
			&"volley_fired":
				var style: StringName = event.get("style", &"")
				# A side-only event must not sound like the heavy gun reloaded.
				if not event.get("forward", true):
					play(&"shot_side")
				elif style == &"twin":
					play(StringName("shot_twin%d" % int(event.rank)))
				elif style == &"slug":
					play(StringName("shot_slug%d" % int(event.rank)))
				elif style == &"burst":
					# One cue holds all four beats, so it starts with the first round.
					if int(event.get("burst_index", 0)) == 0:
						play(StringName("shot_burst%d" % int(event.rank)))
				elif style == &"spread":
					play(StringName("shot_spread%d" % int(event.rank)))
				elif style == &"rapid":
					play(StringName("shot_rapid%d" % int(event.rank)))
				else:
					play(StringName("shot%d" % int(event.rank)))
			&"sector_entered":
				play(&"sector_chime")
			&"shot_hit":
				var key := Vector3i(event.get("volley", 0), event.get("group", 0), event.get("target_id", 0))
				paired = paired or _hits.has(key)
				_hits[key] = true
			&"enemy_destroyed":
				play(&"rock_break" if event.kind == &"asteroid" else &"break")
			&"turret_charge":
				play(&"warn_heavy" if event.variant == &"siege_tower" else &"warn_low")
			&"turret_fired":
				play(&"heavy_fire" if event.variant == &"siege_tower" else &"fan_fire")
			&"sentry_flash", &"boss_warning", &"hopper_flash":
				if not lock:
					play(&"warn")
					lock = true
			&"stripe_warning":
				if bool(event.get("harmful", true)):
					play(&"warn_low")
			&"cell_collected":
				play(&"cell")
			&"hull_hit":
				play(&"hull")
			&"clamp_broken", &"arm_broken", &"transmitter_broken":
				if not broken:
					play(&"clamp_break")
					broken = true
			&"drive_open", &"choir_open", &"hopper_jammed":
				if not opening:
					play(&"jam" if event.type == &"hopper_jammed" else &"drive_open")
					opening = true
			&"drive_broken", &"boss_broken":
				play(&"clear")
			&"winch_charge", &"winch_pull", &"slab_lowered":
				play(&"winch")
			&"shot_blocked", &"shield_block":
				play(&"shield" if event.type == &"shield_block" else &"clank")
			&"cell_stolen":
				play(&"steal")
			&"warden_linked":
				play(&"link")
			&"gate_warning":
				play(&"gate_warn")
			&"gate_live":
				play(&"gate_live")
			&"echo_flash":
				play(&"echo")
			&"echo_fired", &"hopper_fired", &"transmitter_fired":
				play(&"fan_fire")
			&"transmitter_charge":
				play(&"warn_low")
			&"sweep_started":
				play(&"sweep")
			&"chute_lit":
				play(&"chute")
			&"choir_blink":
				play(&"blink_two" if event.count == 2 else &"blink_one")
			&"ring_released":
				play(&"ring")
			&"lost":
				play(&"loss")
			_:
				pass
	# At most one impact transient per tick, with the same grouping as the art.
	if not _hits.is_empty():
		play(&"hit_pair" if paired else &"hit")


func stop_all() -> void:
	stop_music()
	for player in _players:
		player.stop()


func _exit_tree() -> void:
	stop_all()
	for player in _players:
		player.stream = null
	_streams.clear()
