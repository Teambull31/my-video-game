class_name Altar
extends Building
## Autel d'invocation : fait apparaître une invocation, la retire à la démolition.

signal delivered(resource_id: StringName, amount: int)

@export var summon_scene: PackedScene

var summon: Summon


func _ready() -> void:
	super()
	summon = summon_scene.instantiate() as Summon
	summon.delivered.connect(delivered.emit)
	summon.position = position
	# Frère de l'autel, pas enfant : il est trié en profondeur avec le reste du monde.
	get_parent().add_child.call_deferred(summon)


func _exit_tree() -> void:
	if is_instance_valid(summon):
		summon.queue_free()
