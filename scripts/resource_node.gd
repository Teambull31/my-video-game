class_name ResourceNode
extends StaticBody2D
## Ressource récoltable : donne ses matériaux après plusieurs coups.

signal harvested(resource_id: StringName, amount: int)

@export var resource_id: StringName = &"bois"
@export var hits_required: int = 3
@export var yield_amount: int = 2

var _hits: int = 0


func hit() -> void:
	_hits += 1
	modulate = Color.WHITE.darkened(0.5 * _hits / hits_required)
	if _hits >= hits_required:
		harvested.emit(resource_id, yield_amount)
		queue_free()
