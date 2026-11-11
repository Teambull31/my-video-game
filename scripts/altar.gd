class_name Altar
extends Building
## Autel d'invocation : fait apparaître une invocation, la retire à la démolition.

@export var summon_scene: PackedScene

var summon: Node2D


func _ready() -> void:
	summon = summon_scene.instantiate() as Node2D
	summon.position = position
	# Frère de l'autel, pas enfant : il est trié en profondeur avec le reste du monde.
	get_parent().add_child.call_deferred(summon)


func _exit_tree() -> void:
	if is_instance_valid(summon):
		summon.queue_free()
