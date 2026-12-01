extends Node

const SAMPLES := {
	"build": preload("res://assets/audio/place.ogg"),
	"bank": preload("res://assets/audio/coin.ogg")
}
const PITCH_HZ := {"gather": 390, "strike": 230, "ember": 95, "death": 145}
var players: Dictionary[String, AudioStreamPlayer] = {}

func play_cue(kind: String) -> void:
	if not players.has(kind):
		var stream: AudioStream = SAMPLES.get(kind)
		if stream == null:
			if not PITCH_HZ.has(kind):
				return
			stream = make_tone(PITCH_HZ[kind])
		var voice := AudioStreamPlayer.new()
		voice.stream = stream
		voice.volume_db = -14
		voice.max_polyphony = 3
		add_child(voice)
		players[kind] = voice
	players[kind].play()

func make_tone(pitch: float) -> AudioStreamWAV:
	var samples := PackedByteArray()
	var count := 4500
	samples.resize(count * 2)
	for i in range(count):
		var t := i / 22050.0
		var envelope := pow(1 - float(i) / count, 2) * minf(1, float(i) / 90)
		var wave := sin(TAU * pitch * t * (1.0 - t * 1.45)) * 0.68 + sin(TAU * pitch * t * 2.42) * 0.26
		samples.encode_s16(i * 2, int(wave * 9200 * envelope))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = samples
	return stream
