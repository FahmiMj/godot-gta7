extends AudioStreamPlayer
## Looping dungeon bed: a low, cold drone under the whole run.

const AMBIENCE: AudioStream = preload("res://assets/audio/dungeon_ambience.wav")


func _ready() -> void:
	stream = _looped(AMBIENCE)
	volume_db = -13.0
	play()


func _looped(stream_in: AudioStream) -> AudioStream:
	var wav := stream_in.duplicate() as AudioStreamWAV
	if wav == null:
		return stream_in
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav
