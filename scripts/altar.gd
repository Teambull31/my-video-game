class_name Altar
extends Building
## Autel d'invocation : fait apparaître une invocation, la fait revenir si elle
## est vaincue, la retire à la démolition.

signal delivered(resource_id: StringName, amount: int)

@export var summon_scene: PackedScene
@export var respawn_delay: float = 10.0

var summon: Node2D

## Niveau de l'invocation, gardé quand elle est vaincue ou sauvegardée.
var _progress: Dictionary = {}


func _ready() -> void:
	super()
	_spawn_summon()


func _exit_tree() -> void:
	if is_instance_valid(summon):
		summon.queue_free()


func _spawn_summon() -> void:
	summon = summon_scene.instantiate() as Node2D
	summon.position = position
	_summon_progression().load_data(_progress)
	if summon is Summon:
		(summon as Summon).delivered.connect(delivered.emit)
	elif summon is AiFighter:
		(summon as AiFighter).home = position
	summon.tree_exited.connect(_on_summon_gone)
	# Frère de l'autel, pas enfant : il est trié en profondeur avec le reste du monde.
	get_parent().add_child.call_deferred(summon)


func save_data() -> Dictionary:
	return _summon_progression().save_data() if is_instance_valid(summon) else _progress


func load_data(data: Dictionary) -> void:
	_progress = data
	if is_instance_valid(summon):
		_summon_progression().load_data(data)


func _summon_progression() -> Progression:
	return summon.get(&"progression") as Progression


func _on_summon_gone() -> void:
	_progress = _summon_progression().save_data()
	if is_inside_tree() and not is_queued_for_deletion():
		get_tree().create_timer(respawn_delay).timeout.connect(_spawn_summon)
