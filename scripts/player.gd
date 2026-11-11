class_name Player
extends CharacterBody2D

@export var speed: float = 440.0
## Portée en cases. Doit dépasser 1 + le dégagement du joueur (main.gd) :
## la case visée ne chevauche alors jamais le joueur.
@export var reach: float = 1.3
## Niveau de l'outil : nombre de coups portés par frappe.
@export var harvest_power: int = 1
@export var sprite: AnimatedSprite2D

var facing: Vector2i = Iso.GRID_DIRS[2]

var _sector: int = 2
var _acting: bool = false


func _ready() -> void:
	sprite.animation_finished.connect(func() -> void: _acting = false)


func _physics_process(_delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var moving := input != Vector2.ZERO
	if moving:
		_sector = Iso.sector(input)
		facing = Iso.GRID_DIRS[_sector]
		_acting = false
	# Vitesse verticale divisée par deux : les diagonales suivent les arêtes des cases.
	velocity = input * Vector2(1.0, 0.5) * speed
	move_and_slide()
	if not _acting:
		sprite.play("%s_%d" % ["run" if moving else "idle", _sector])


func play_action() -> void:
	_acting = true
	sprite.play("pickup_%d" % _sector)


func target_cell() -> Vector2i:
	return Vector2i((Iso.world_to_grid(position) + Vector2(facing) * reach).floor())
