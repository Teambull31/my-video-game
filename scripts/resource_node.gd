class_name ResourceNode
extends StaticBody2D
## Ressource récoltable : donne ses matériaux après plusieurs coups.

signal depleted

const GROUP := &"harvestable"

@export var resource_id: StringName = &"bois"
@export var hits_required: int = 3
@export var yield_amount: int = 2
## Couleur des éclats projetés à chaque coup.
@export var chip_color: Color = Color(0.4, 0.6, 0.2)
@export var chip_count: int = 10
## Bruitage de chaque coup (voir Sfx).
@export var hit_sound: StringName = &"chop"

var _hits: int = 0


func _ready() -> void:
	add_to_group(GROUP)


## Renvoie la quantité récoltée : le rendement au coup final, 0 sinon.
func hit(power: int = 1) -> int:
	# Plusieurs récolteurs peuvent frapper dans la même frame : un seul butin.
	if _hits >= hits_required:
		return 0
	_hits += power
	_burst()
	Sfx.play(hit_sound)
	modulate = Color.WHITE.darkened(minf(0.5 * _hits / hits_required, 0.5))
	if _hits >= hits_required:
		depleted.emit()
		queue_free()
		return yield_amount
	return 0


## Éclats projetés depuis le milieu de la ressource. Ajoutés au parent pour
## survivre à la ressource épuisée, puis libérés une fois retombés.
func _burst() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var chips := CPUParticles2D.new()
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.amount = chip_count
	chips.lifetime = 0.6
	chips.position = position + Vector2(0.0, -60.0)
	chips.direction = Vector2.UP
	chips.spread = 70.0
	chips.initial_velocity_min = 180.0
	chips.initial_velocity_max = 320.0
	chips.gravity = Vector2(0.0, 900.0)
	chips.scale_amount_min = 5.0
	chips.scale_amount_max = 9.0
	chips.color = chip_color
	chips.z_index = 5
	chips.finished.connect(chips.queue_free)
	parent.add_child(chips)
	chips.emitting = true
