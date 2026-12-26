extends Node
## Placeholder synthesized tones for Encounter events. No audio files and no
## music yet: step 10 replaces these. Sounds never feed back into the rules.

const MIX_RATE := 22050
const VOICES := 12

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.max_polyphony = 1
		add_child(player)
		_players.append(player)
	_build_stream(&"shot1", [[520.0, 0.06, 0.20]])
	_build_stream(&"shot2", [[660.0, 0.06, 0.20], [880.0, 0.04, 0.12]])
	_build_stream(&"shot3", [[820.0, 0.06, 0.20], [1120.0, 0.05, 0.14]])
	_build_stream(&"hit", [[1250.0, 0.035, 0.16]])
	_build_stream(&"break", [[220.0, 0.16, 0.24], [110.0, 0.14, 0.18]])
	_build_stream(&"warn", [[920.0, 0.10, 0.20], [700.0, 0.10, 0.20]])
	_build_stream(&"warn_low", [[360.0, 0.14, 0.24], [300.0, 0.10, 0.18]])
	_build_stream(&"cell", [[660.0, 0.12, 0.20], [990.0, 0.14, 0.20]])
	_build_stream(&"hull", [[150.0, 0.24, 0.28], [95.0, 0.20, 0.22]])
	_build_stream(&"clamp_break", [[170.0, 0.28, 0.28], [85.0, 0.24, 0.24]])
	_build_stream(&"drive_open", [[420.0, 0.18, 0.20], [760.0, 0.16, 0.20]])
	_build_stream(&"clear", [[523.0, 0.16, 0.2], [659.0, 0.16, 0.2], [784.0, 0.18, 0.2], [1047.0, 0.30, 0.22]])
	_build_stream(&"loss", [[320.0, 0.22, 0.22], [180.0, 0.28, 0.22]])
	_build_stream(&"button", [[740.0, 0.045, 0.16]])
	_build_stream(&"shot_twin1", [[460.0, 0.035, 0.13], [580.0, 0.035, 0.12]])
	_build_stream(&"shot_twin2", [[535.0, 0.035, 0.14], [710.0, 0.045, 0.12]])
	_build_stream(&"shot_twin3", [[575.0, 0.04, 0.14], [860.0, 0.05, 0.13]])
	_build_stream(&"shot_side", [[990.0, 0.035, 0.08], [740.0, 0.035, 0.07]])
	_build_stream(&"shot_slug1", [[190.0, 0.09, 0.16], [120.0, 0.07, 0.12]])
	_build_stream(&"shot_slug2", [[200.0, 0.09, 0.16], [130.0, 0.07, 0.12], [260.0, 0.03, 0.08]])
	_build_stream(&"shot_slug3", [[180.0, 0.09, 0.16], [240.0, 0.08, 0.13], [110.0, 0.08, 0.12]])
	_build_stream(&"shot_rapid1", [[880.0, 0.025, 0.10]])
	_build_stream(&"shot_rapid2", [[980.0, 0.025, 0.11], [1180.0, 0.02, 0.07]])
	_build_stream(&"shot_rapid3", [[1060.0, 0.03, 0.12], [1320.0, 0.025, 0.08]])
	_build_stream(&"shot_burst1", _beats(700.0, 0.10))
	_build_stream(&"shot_burst2", _beats(780.0, 0.11))
	_build_stream(&"shot_burst3", _beats(880.0, 0.12))
	_build_stream(&"shot_spread1", [[340.0, 0.03, 0.13], [510.0, 0.03, 0.12], [680.0, 0.04, 0.10]])
	_build_stream(&"shot_spread2", [[380.0, 0.03, 0.14], [570.0, 0.03, 0.12], [760.0, 0.045, 0.11]])
	_build_stream(&"shot_spread3", [[290.0, 0.035, 0.15], [580.0, 0.035, 0.13], [870.0, 0.05, 0.12]])
	_build_stream(&"warn_heavy", [[196.0, 0.25, 0.29], [294.0, 0.33, 0.27]])
	_build_stream(&"fan_fire", [[430.0, 0.05, 0.16], [234.0, 0.07, 0.13]])
	_build_stream(&"heavy_fire", [[174.0, 0.06, 0.28], [92.0, 0.27, 0.26], [61.0, 0.17, 0.14]])
	_build_stream(&"rock_break", [[346.0, 0.03, 0.17], [109.0, 0.05, 0.21], [235.0, 0.04, 0.13], [83.0, 0.12, 0.16]])
	# The belt sounds like cable and steel, the crown like bells.
	_build_stream(&"winch", [[140.0, 0.05, 0.2], [168.0, 0.05, 0.2], [200.0, 0.05, 0.2], [240.0, 0.07, 0.2]])
	_build_stream(&"clank", [[1700.0, 0.012, 0.09], [610.0, 0.02, 0.07]])
	_build_stream(&"steal", [[1180.0, 0.05, 0.16], [880.0, 0.05, 0.16], [590.0, 0.09, 0.16]])
	_build_stream(&"sweep", [[96.0, 0.35, 0.24], [128.0, 0.35, 0.24], [102.0, 0.5, 0.22]])
	_build_stream(&"chute", [[260.0, 0.05, 0.18], [0.0, 0.03, 0.0], [260.0, 0.05, 0.18]])
	_build_stream(&"jam", [[88.0, 0.08, 0.3], [230.0, 0.05, 0.24], [70.0, 0.22, 0.28], [520.0, 0.14, 0.18]])
	_build_stream(&"gate_warn", [[784.0, 0.04, 0.14], [0.0, 0.05, 0.0], [784.0, 0.04, 0.14], [0.0, 0.05, 0.0], [831.0, 0.05, 0.16]])
	_build_stream(&"gate_live", [[116.0, 0.12, 0.22], [174.0, 0.14, 0.18], [116.0, 0.16, 0.14]])
	_build_stream(&"echo", [[920.0, 0.06, 0.16], [920.0, 0.06, 0.10], [700.0, 0.06, 0.14], [700.0, 0.06, 0.08]])
	_build_stream(&"shield", [[1480.0, 0.03, 0.11], [1976.0, 0.05, 0.09]])
	_build_stream(&"link", [[660.0, 0.06, 0.13], [1320.0, 0.09, 0.11]])
	_build_stream(&"blink_one", [[330.0, 0.16, 0.26]])
	_build_stream(&"blink_two", [[660.0, 0.12, 0.22], [0.0, 0.24, 0.0], [880.0, 0.16, 0.22]])
	_build_stream(&"ring", [[494.0, 0.07, 0.18], [370.0, 0.08, 0.18], [247.0, 0.14, 0.18]])
	_build_stream(&"sector_chime", [[392.0, 0.07, 0.12], [587.33, 0.14, 0.14]])


## Four short pulses, one for each round of a burst, 3 ticks (0.05 s) apart.
func _beats(pitch: float, loudness: float) -> Array:
	var notes := []
	for i in 4:
		notes.append([pitch + 45.0 * i, 0.03, loudness])
		notes.append([0.0, 0.02, 0.0])
	return notes


func _build_stream(id: StringName, notes: Array) -> void:
	var samples := PackedByteArray()
	for note: Array in notes:
		var frequency: float = note[0]
		var duration: float = note[1]
		var amplitude: float = note[2]
		var count: int = int(duration * MIX_RATE)
		for i in count:
			var t: float = float(i) / MIX_RATE
			var fade: float = 1.0 - float(i) / float(count)
			var wave: float = sin(TAU * frequency * t)
			var value: int = int(clampf(wave * amplitude * fade, -1.0, 1.0) * 32767.0)
			samples.append(value & 0xFF)
			samples.append((value >> 8) & 0xFF)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = samples
	_streams[id] = stream


func play(id: StringName) -> void:
	if not _streams.has(id) or _players.is_empty():
		return
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = _streams[id]
	player.play()


## Rules events drive sound; the view never triggers audio on its own.
func play_events(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		match event.get("type", &""):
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


## Pause stops every sound; nothing loops and nothing resumes mid-tone.
func stop_all() -> void:
	for player in _players:
		player.stop()


func _exit_tree() -> void:
	for player in _players:
		player.stop()
		player.stream = null
	_streams.clear()
