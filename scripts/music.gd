class_name Music
extends AudioStreamPlayer
## Musique d'ambiance en boucle (assets/sounds/ambient.wav, tools/make_music.py).

const GROUP := &"music"


func _ready() -> void:
	add_to_group(GROUP)
	# Continue pendant la pause du tour par tour.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var looped := stream.duplicate() as AudioStreamWAV
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	# 16 bits mono : 2 octets par échantillon.
	@warning_ignore("integer_division")
	looped.loop_end = looped.data.size() / 2
	stream = looped
	apply_volume()
	play()


func apply_volume() -> void:
	volume_db = -80.0 if Settings.music_volume <= 0.0 else linear_to_db(Settings.music_volume) - 6.0
