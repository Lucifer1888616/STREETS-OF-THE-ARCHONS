extends Node
## All sound is synthesised at runtime: no audio files, nothing to license.

const RATE := 22050

var station := -1         # -1 = off
var radio_on := false
var _player: AudioStreamPlayer
var _cache := {}
var _sfx := {}
var _voices: Array[AudioStreamPlayer] = []
var _thread: Thread

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -8.0
	add_child(_player)
	for i in 8:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_sfx["punch"] = _noise_burst(rng, 0.09, 0.5, 0.25)
	_sfx["shot"] = _noise_burst(rng, 0.18, 0.8, 0.9)
	_sfx["horn"] = _tone([392.0], 0.35)
	_sfx["skid"] = _noise_burst(rng, 0.25, 0.25, 0.9)
	_sfx["crash"] = _noise_burst(rng, 0.4, 0.7, 0.5)
	_sfx["boom"] = _noise_burst(rng, 1.0, 0.9, 0.12)
	_sfx["pickup"] = _tone([660.0, 990.0], 0.09)
	_sfx["pass"] = _tone([523.0, 659.0, 784.0, 1046.0], 0.14)
	_sfx["fail"] = _tone([330.0, 247.0, 196.0], 0.2)
	_sfx["chime"] = _tone([432.0, 648.0, 864.0], 0.5)

func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

func _noise_burst(rng: RandomNumberGenerator, dur: float, vol: float, bright: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(dur * RATE))
	var last := 0.0
	for i in s.size():
		last = lerpf(last, rng.randf_range(-1, 1), bright)
		s[i] = last * vol * pow(1.0 - float(i) / s.size(), 2.0)
	return _wav(s, false)

func _tone(freqs: Array, note: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var n := int(note * RATE)
	s.resize(n * freqs.size())
	for k in freqs.size():
		for i in n:
			var t := float(i) / RATE
			s[k * n + i] = sin(TAU * freqs[k] * t) * 0.3 * (1.0 - float(i) / n)
	return _wav(s, false)

func sfx(name: String, db := 0.0) -> void:
	if not _sfx.has(name):
		return
	for v in _voices:
		if not v.playing:
			v.stream = _sfx[name]
			v.volume_db = db
			v.play()
			return

func _hz(semi: int) -> float:
	return 110.0 * pow(2.0, semi / 12.0)

## Procedural loop for one station. style keys: bpm, root, scale, drums, lead, bass, pad.
func compose(spec: Dictionary) -> AudioStreamWAV:
	var bpm: float = spec.bpm
	var beat := 60.0 / bpm
	var bars := 4
	var total := int(beat * 4 * bars * RATE)
	var s := PackedFloat32Array()
	s.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spec.name)
	var scale: Array = spec.scale
	var root: int = int(spec.root)
	var step := beat / 4.0
	var nsteps := 16 * bars
	var lead_wave: String = spec.lead
	var drums: String = spec.drums
	for st in nsteps:
		var at := int(st * step * RATE)
		var in_bar := st % 16
		var chord: int = int(scale[[0, 3, 4, 2][st / 16] % scale.size()])
		if drums != "none":
			var kick := in_bar in [0, 7, 10] if drums == "boombap" else in_bar % 4 == 0
			if drums == "swing":
				kick = in_bar in [0, 10]
			if kick:
				_add_kick(s, at)
			if in_bar in [4, 12]:
				_add_noise(s, at, 0.14, 0.28, rng)
			if in_bar % 2 == 0 or (drums == "industrial" and rng.randf() < 0.6):
				_add_noise(s, at + (int(step * RATE * 0.3) if drums == "swing" and in_bar % 4 == 2 else 0), 0.03, 0.12, rng)
		if in_bar in [0, 3, 8, 11] and spec.bass:
			_add_note(s, at, step * 2.5, _hz(root + chord - 12), 0.22, "square")
		if in_bar == 0 and spec.pad:
			for iv in [0, 2, 4]:
				var idx: int = (scale.find(chord) + iv) % scale.size()
				_add_note(s, at, beat * 4.0, _hz(root + int(scale[idx]) + 12), 0.05, "sine")
		if st % 2 == 0 and rng.randf() < float(spec.density):
			var note: int = root + int(scale[rng.randi() % scale.size()]) + 24
			_add_note(s, at, step * rng.randi_range(1, 4), _hz(note), 0.09, lead_wave)
	return _wav(s, true)

func _add_kick(s: PackedFloat32Array, at: int) -> void:
	var n := int(0.16 * RATE)
	var ph := 0.0
	for i in mini(n, s.size() - at):
		ph += TAU * lerpf(130.0, 40.0, float(i) / n) / RATE
		s[at + i] += sin(ph) * 0.55 * (1.0 - float(i) / n)

func _add_noise(s: PackedFloat32Array, at: int, dur: float, vol: float, rng: RandomNumberGenerator) -> void:
	var n := int(dur * RATE)
	for i in mini(n, s.size() - at):
		s[at + i] += rng.randf_range(-1, 1) * vol * (1.0 - float(i) / n)

func _add_note(s: PackedFloat32Array, at: int, dur: float, f: float, vol: float, wave: String) -> void:
	var n := int(dur * RATE)
	for i in mini(n, s.size() - at):
		var t := float(i) / RATE
		var v := 0.0
		match wave:
			"square": v = 0.6 if fmod(t * f, 1.0) < 0.5 else -0.6
			"saw": v = fmod(t * f, 1.0) * 1.4 - 0.7
			"theremin": v = sin(TAU * f * t + sin(TAU * 6.0 * t) * 2.5)
			_: v = sin(TAU * f * t)
		var env := minf(1.0, minf(i / 200.0, (n - i) / 600.0))
		s[at + i] += v * vol * env

func set_station(i: int) -> void:
	station = i
	if i < 0 or i >= Game.radio.size():
		station = -1
		_player.stop()
		return
	if Game.radio[i].get("talk", false):
		_player.stop()
		return
	if _cache.has(i):
		_player.stream = _cache[i]
		if radio_on:
			_player.play()
	elif _thread == null:
		_player.stop()
		_thread = Thread.new()
		_thread.start(_compose_thread.bind(i))

func _compose_thread(i: int) -> void:
	var w := compose(Game.radio[i])
	_composed.call_deferred(i, w)

func _composed(i: int, w: AudioStreamWAV) -> void:
	_thread.wait_to_finish()
	_thread = null
	_cache[i] = w
	if station >= 0 and radio_on:
		set_station(station)

func next_station() -> void:
	set_station(station + 1 if station + 1 < Game.radio.size() else -1)

func set_radio_on(on: bool) -> void:
	radio_on = on
	if on:
		set_station(station)
	else:
		_player.stop()

func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
