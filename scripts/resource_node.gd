class_name ResourceNode
extends StaticBody2D
## Ressource récoltable : donne ses matériaux après plusieurs coups.

signal depleted

const GROUP := &"harvestable"

@export var resource_id: StringName = &"bois"
@export var hits_required: int = 3
@export var yield_amount: int = 2

var _hits: int = 0


func _ready() -> void:
	add_to_group(GROUP)


## Renvoie la quantité récoltée : le rendement au coup final, 0 sinon.
func hit(power: int = 1) -> int:
	# Plusieurs récolteurs peuvent frapper dans la même frame : un seul butin.
	if _hits >= hits_required:
		return 0
	_hits += power
	modulate = Color.WHITE.darkened(minf(0.5 * _hits / hits_required, 0.5))
	if _hits >= hits_required:
		depleted.emit()
		queue_free()
		return yield_amount
	return 0
