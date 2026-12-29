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

	func play(stream: AudioStreamWAV) -> void:
		for player in players:
			if player.stream == stream and player.playing:
				player.play()
				return
		var voice := players[next]
		next = (next + 1) % players.size()
		voice.stream = stream
		voice.play()


var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _players: Array[AudioStreamPlayer] = []
var _shots := Voices.new()
var _warnings := Voices.new()
var _effects := Voices.new()
var _music := AudioStreamPlayer.new()


func _ready() -> void:
	for file in ResourceLoader.list_directory("res://audio"):
		if file.ends_with(".wav"):
			_streams[StringName(file.get_basename())] = load("res://audio/" + file)
	_create_voices(_shots, 3)
	_create_voices(_warnings, 4)
	_create_voices(_effects, 5)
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
		_shots.play(_streams[id])
	elif id in WARNINGS:
		_warnings.play(_streams[id])
	else:
		_effects.play(_streams[id])


## Rules events drive sound; the view never triggers audio on its own.
func play_events(events: Array[Dictionary]) -> void:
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
				play(&"hit")
			&"enemy_destroyed":
				play(&"rock_break" if event.kind == &"asteroid" else &"break")
			&"turret_charge":
				play(&"warn_heavy" if event.variant == &"siege_tower" else &"warn_low")
			&"turret_fired":
				play(&"heavy_fire" if event.variant == &"siege_tower" else &"fan_fire")
			&"sentry_flash":
				play(&"warn")
			&"stripe_warning":
				if bool(event.get("harmful", true)):
					play(&"warn_low")
			&"cell_collected":
				play(&"cell")
			&"hull_hit":
				play(&"hull")
			&"clamp_broken":
				play(&"clamp_break")
			&"drive_open":
				play(&"drive_open")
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
			&"hopper_flash":
				play(&"warn")
			&"transmitter_charge":
				play(&"warn_low")
			&"sweep_started":
				play(&"sweep")
			&"chute_lit":
				play(&"chute")
			&"hopper_jammed":
				play(&"jam")
			&"arm_broken", &"transmitter_broken":
				play(&"clamp_break")
			&"choir_blink":
				play(&"blink_two" if event.count == 2 else &"blink_one")
			&"ring_released":
				play(&"ring")
			&"choir_open":
				play(&"drive_open")
			&"lost":
				play(&"loss")
			_:
				pass


func stop_all() -> void:
	stop_music()
	for player in _players:
		player.stop()


func _exit_tree() -> void:
	stop_all()
	for player in _players:
		player.stream = null
	_streams.clear()
