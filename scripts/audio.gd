extends Node
## Short sound effects only. No background player, loop, or soundtrack.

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
var bake_mode := false
var muted := false
var effects_enabled := true
var effects: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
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


func play(effect: String) -> void:
	if muted or not effects_enabled or not effects.has(effect):
		return
	var v := voices[voice_index % voices.size()]
	voice_index += 1
	v.stream = effects[effect]
	v.pitch_scale = randf_range(0.97, 1.04) if effect == "coin" else 1.0
	v.play()

func apply() -> void:
	for v in voices:
		v.volume_db = -80 if muted or not effects_enabled else -13
		if muted or not effects_enabled: v.stop()

func shutdown() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null
	effects.clear()

func _exit_tree() -> void:
	shutdown()
