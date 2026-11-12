class_name Sfx
## Bruitages : Sfx.play(&"hit"). Sons dans assets/sounds/, générés par
## tools/make_sounds.py. Classe statique : pas d'autoload, marche aussi en test.

const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"hit": preload("res://assets/sounds/hit.wav"),
	&"chop": preload("res://assets/sounds/chop.wav"),
	&"stone": preload("res://assets/sounds/stone.wav"),
	&"coin": preload("res://assets/sounds/coin.wav"),
	&"spell": preload("res://assets/sounds/spell.wav"),
	&"build": preload("res://assets/sounds/build.wav"),
	&"hurt": preload("res://assets/sounds/hurt.wav"),
}
## Nombre de sons simultanés.
const VOICES := 6

## Volume des bruitages, en décibels (réglé par les options).
static var volume_db: float = -6.0
## Dernier son demandé (pour les tests).
static var last_played: StringName = &""

static var _players: Array[AudioStreamPlayer] = []
static var _next: int = 0


static func play(sound: StringName) -> void:
	if not SOUNDS.has(sound):
		push_warning("Bruitage inconnu : %s" % sound)
		return
	last_played = sound
	if _players.is_empty() or not is_instance_valid(_players[0]):
		_create_players()
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	# Les lecteurs viennent d'être ajoutés (différé) : le tout premier son peut être sauté.
	if not player.is_inside_tree():
		return
	player.stream = SOUNDS[sound]
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.93, 1.07)
	player.play()


static func _create_players() -> void:
	_players.clear()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.tree_exiting.connect(_release, CONNECT_ONE_SHOT)
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		# Les bruitages continuent pendant la pause du tour par tour.
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child.call_deferred(player)
		_players.append(player)


## Libère les lecteurs à la fermeture, même ceux jamais entrés dans l'arbre.
static func _release() -> void:
	for player: AudioStreamPlayer in _players:
		if is_instance_valid(player):
			player.stop()
			player.free()
	_players.clear()
