extends Node
## Procedural audio synthesizer for Beel Fishing (no external audio assets needed).

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _sample_rate: float = 22050.0
var _phase_amb: float = 0.0
var _rng := RandomNumberGenerator.new()

# Active one-shot sound queue
var _voices: Array = []
var _bird_timer: float = 3.5

func _ready() -> void:
	_rng.randomize()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = _sample_rate
	stream.buffer_length = 0.25
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.volume_db = -6.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func _process(delta: float) -> void:
	if _playback == null:
		return
	_bird_timer -= delta
	if _bird_timer <= 0.0:
		_bird_timer = _rng.randf_range(4.0, 9.5)
		_spawn_bird_chirp()

	var frames: int = _playback.get_frames_available()
	for i in range(frames):
		_phase_amb += 1.0 / _sample_rate
		# Gentle sunlit Beel water lapping ambience (soft filtered noise)
		var lap: float = 0.5 + 0.5 * sin(_phase_amb * 1.45)
		var amb: float = (_rng.randf_range(-1.0, 1.0)) * 0.012 * (0.4 + 0.6 * lap)
		var sample: float = amb

		var idx := _voices.size() - 1
		while idx >= 0:
			var v: Dictionary = _voices[idx]
			v["t"] += 1.0 / _sample_rate
			var t: float = v["t"]
			var dur: float = v["dur"]
			if t >= dur:
				_voices.remove_at(idx)
				idx -= 1
				continue
			var u: float = t / dur
			var env: float = sin(u * PI)
			var kind: String = v["kind"]
			if kind == "paddle":
				sample += _rng.randf_range(-1.0, 1.0) * env * (1.0 - u) * 0.22
			elif kind == "whoosh":
				var freq: float = lerpf(620.0, 190.0, u)
				sample += (sin(TAU * freq * t) * 0.10 + _rng.randf_range(-1.0, 1.0) * 0.20) * env * 0.7
			elif kind == "splash":
				var drop_f: float = lerpf(280.0, 88.0, u)
				sample += (_rng.randf_range(-1.0, 1.0) * pow(1.0 - u, 1.5) * 0.38 + sin(TAU * drop_f * t) * (1.0 - u) * 0.22)
			elif kind == "chime":
				var cf: float = v["freq"]
				sample += (sin(TAU * cf * t) + 0.35 * sin(TAU * cf * 2.0 * t)) * pow(1.0 - u, 1.8) * 0.18
			elif kind == "bird":
				var bf: float = lerpf(v["f0"], v["f1"], u)
				sample += sin(TAU * bf * t) * sin(u * PI) * 0.045
			idx -= 1

		sample = clampf(sample, -0.9, 0.9)
		_playback.push_frame(Vector2(sample, sample))

func play_paddle() -> void:
	_voices.append({"kind": "paddle", "t": 0.0, "dur": 0.36})

func play_throw(perfect: bool = false) -> void:
	_voices.append({"kind": "whoosh", "t": 0.0, "dur": 0.28})
	if perfect:
		_voices.append({"kind": "chime", "t": 0.0, "dur": 0.32, "freq": 660.0})

func play_splash(big: bool = false) -> void:
	_voices.append({"kind": "splash", "t": 0.0, "dur": 0.52 if big else 0.35})

func play_catch(big: bool = false) -> void:
	var notes := [523.25, 659.25, 783.99, 1046.5] if big else [523.25, 659.25, 783.99]
	for i in range(notes.size()):
		_voices.append({"kind": "chime", "t": -float(i) * 0.06, "dur": 0.45, "freq": notes[i]})

func play_switch() -> void:
	_voices.append({"kind": "chime", "t": 0.0, "dur": 0.14, "freq": 440.0})

func _spawn_bird_chirp() -> void:
	var base := _rng.randf_range(2100.0, 2900.0)
	_voices.append({"kind": "bird", "t": 0.0, "dur": 0.11, "f0": base, "f1": base * 1.24})
	_voices.append({"kind": "bird", "t": -0.14, "dur": 0.13, "f0": base * 1.15, "f1": base * 0.92})
