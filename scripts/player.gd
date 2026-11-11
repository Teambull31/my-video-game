class_name Player
extends CharacterBody2D

@export var speed: float = 220.0
## Distance du point visé. Rayon du joueur + une case + marge : la case visée
## ne chevauche donc jamais le joueur.
@export var reach: float = 46.0

var facing: Vector2i = Vector2i.DOWN


func _physics_process(_delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if input != Vector2.ZERO:
		if absf(input.x) > absf(input.y):
			facing = Vector2i(signi(roundi(signf(input.x))), 0)
		else:
			facing = Vector2i(0, signi(roundi(signf(input.y))))
	velocity = input * speed
	move_and_slide()
	# shortcut: le monde tient sur un écran, à remplacer quand la caméra suivra le joueur.
	position = position.clamp(Vector2.ZERO, get_viewport_rect().size)


func target_point() -> Vector2:
	return position + Vector2(facing) * reach
