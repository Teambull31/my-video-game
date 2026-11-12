class_name Settings
## Réglages communs à toutes les parties (fichier à part des sauvegardes).

static var path: String = "user://settings.cfg"
## Volume des bruitages, de 0 à 1.
static var volume: float = 0.7
static var fullscreen: bool = false
## Volume de la musique, de 0 à 1.
static var music_volume: float = 0.5


static func load_file() -> void:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		var saved_volume: Variant = config.get_value("audio", "volume", volume)
		if saved_volume is float:
			volume = clampf(saved_volume, 0.0, 1.0)
		var saved_music: Variant = config.get_value("audio", "music", music_volume)
		if saved_music is float:
			music_volume = clampf(saved_music, 0.0, 1.0)
		var saved_fullscreen: Variant = config.get_value("video", "fullscreen", fullscreen)
		if saved_fullscreen is bool:
			fullscreen = saved_fullscreen
	apply()


static func save_file() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "volume", volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("video", "fullscreen", fullscreen)
	config.save(path)


static func apply() -> void:
	# Volume nul = silence ; sinon échelle logarithmique de l'oreille.
	Sfx.volume_db = -80.0 if volume <= 0.0 else linear_to_db(volume)
	for music: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(Music.GROUP):
		(music as Music).apply_volume()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
