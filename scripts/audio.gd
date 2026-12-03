extends Node
## Original synthesized soundtrack and effects; no downloads or external audio files.

const RATE := 22050
const BANK := {
	"coin": preload("res://assets/baked/coin.wav"),
	"jump": preload("res://assets/baked/jump.wav"),
	"slide": preload("res://assets/baked/slide.wav"),
	"move": preload("res://assets/baked/move.wav"),
	"hit": preload("res://assets/baked/hit.wav"),
	"power": preload("res://assets/baked/power.wav"),
	"click": preload("res://assets/baked/click.wav"),
	"count": preload("res://assets/baked/count.wav"),
}
const MUSIC = preload("res://assets/baked/music.wav")
var bake_mode := false
var muted := false
var music_enabled := true
var effects_enabled := true
var effects: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var voice_index := 0

func _ready() -> void:
	for i in 8:
		var v := AudioStreamPlayer.new()
		add_child(v)
		v.volume_db = -13
		voices.append(v)
	if bake_mode:
		for key in BANK:
			var parameters: Array = {"coin": [0.14, 990, 1485, 0.18], "jump": [0.20, 290, 640, 0.18], "slide": [0.23, 380, 90, 0.12], "move": [0.06, 180, 330, 0.08], "hit": [0.45, 130, 28, 0.48], "power": [0.50, 440, 1320, 0.22], "click": [0.08, 620, 820, 0.12], "count": [0.11, 500, 500, 0.15]}[key]
			effects[key] = _tone(parameters[0], parameters[1], parameters[2], parameters[3])
	else:
		effects = BANK.duplicate()
	music = AudioStreamPlayer.new()
	add_child(music)
	music.volume_db = -19
	music.stream = _music_loop() if bake_mode else MUSIC
	music.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music.stream.loop_begin = 0
	music.stream.loop_end = music.stream.data.size() / 2
	music.play()

func _tone(duration: float, start: float, end: float, gain: float) -> AudioStreamWAV:
	var count := int(duration * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += lerpf(start, end, t) * TAU / RATE
		var sample := (sin(phase) + sin(phase * 2.0) * 0.15) * pow(1.0 - t, 2) * minf(1, t * 40) * gain
		bytes.encode_s16(i * 2, int(clampf(sample, -1, 1) * 32767))
	return _wav(bytes)

func _wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav

func _music_loop() -> AudioStreamWAV:
	var beat := 60.0 / 112.0
	var duration := beat * 16.0
	var frames := int(duration * RATE)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var notes := [329.63, 392.0, 493.88, 587.33, 293.66, 369.99, 440.0, 587.33,
		261.63, 329.63, 392.0, 493.88, 293.66, 369.99, 440.0, 554.37]
	var bass := [82.41, 73.42, 65.41, 73.42]
	for i in frames:
		var time := float(i) / RATE
		var tick := int(time / beat)
		var pulse := fmod(time, beat)
		var sub := fmod(time, beat / 2.0)
		var n: float = notes[int(time / (beat / 2)) % notes.size()]
		var pluck := (sin(TAU * n * sub) + 0.23 * sin(TAU * n * 2 * sub)) * exp(-sub * 13) * minf(sub * 220, 1) * 0.19
		var root: float = bass[int(tick / 4) % 4]
		var low := sin(TAU * root * time) * 0.13 * minf(pulse * 80, 1) * exp(-pulse * 3)
		var kick := sin(TAU * (48 * pulse + 2.4 * (1 - exp(-pulse * 45)))) * exp(-pulse * 22) * 0.23
		var hat := sin(time * 37211) * sin(time * 25317) * exp(-sub * 100) * 0.045
		var pad := sin(TAU * root * 4 * time) * 0.025 + sin(TAU * root * 6 * time) * 0.015
		var fade := minf(1, time * 15) * minf(1, (duration - time) * 15)
		bytes.encode_s16(i * 2, int(clampf((pluck + low + kick + hat + pad) * fade, -1, 1) * 32767))
	var wav := _wav(bytes)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames
	return wav

func play(effect: String) -> void:
	if muted or not effects_enabled or not effects.has(effect):
		return
	var v := voices[voice_index % voices.size()]
	voice_index += 1
	v.stream = effects[effect]
	v.pitch_scale = randf_range(0.97, 1.04) if effect == "coin" else 1.0
	v.play()

func apply() -> void:
	if music:
		music.volume_db = -80 if muted or not music_enabled else -19
	for v in voices:
		v.volume_db = -80 if muted or not effects_enabled else -13

func shutdown() -> void:
	if music:
		music.stop()
		music.stream = null
	for voice in voices:
		voice.stop()
		voice.stream = null
	effects.clear()

func _exit_tree() -> void:
	shutdown()
