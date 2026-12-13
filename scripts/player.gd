class_name Player
extends Fighter

## La touche d'attaque a été pressée sans adversaire à portée.
signal attack_missed

@export var speed: float = 440.0
## Portée en cases. Doit dépasser 1 + le dégagement du joueur (main.gd) :
## la case visée ne chevauche alors jamais le joueur.
@export var reach: float = 1.3
## Niveau de l'outil : nombre de coups portés par frappe.
@export var harvest_power: int = 1
## Distance (pixels) sous laquelle la destination cliquée est atteinte.
@export var arrive_distance: float = 12.0
@export var camera: Camera2D
## Amplitude (pixels) et durée de la secousse quand le joueur est blessé.
@export var shake_strength: float = 14.0
@export var shake_time: float = 0.25

var facing: Vector2i = Iso.GRID_DIRS[2]

var _acting: bool = false
var _walk_target: Vector2
var _walking: bool = false
var route: Array[Vector2i] = []


func _ready() -> void:
	super()
	health.damaged.connect(func(_amount: int) -> void: shake())
	sprite.animation_finished.connect(func() -> void: _acting = false)



## Secoue la caméra en quatre à-coups décroissants.
func shake() -> void:
	if camera == null:
		return
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for step: int in 4:
		var push := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_strength * (1.0 - step / 4.0)
		tween.tween_property(camera, "offset", push, shake_time / 5.0)
	tween.tween_property(camera, "offset", Vector2.ZERO, shake_time / 5.0)


func _physics_process(_delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if input != Vector2.ZERO:
		stop_walking()
	elif _walking:
		input = _walk_input()
	var moving := input != Vector2.ZERO
	if moving:
		face(Iso.sector(input))
		_acting = false
	# Vitesse verticale divisée par deux : les diagonales suivent les arêtes des cases.
	var world := get_parent() as World
	velocity = input * Vector2(1.0, 0.5) * speed * (world.speed_at(position) if world != null else 1.0)
	move_and_slide()
	# Bloqué contre un obstacle : on abandonne la destination.
	if _walking and get_real_velocity().length() < speed * 0.05:
		stop_walking()
	if not _acting:
		sprite.play("%s_%d" % ["run" if moving else "idle", sector])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"attack") and can_strike():
		var target := nearest_hostile(attack_range)
		if target != null:
			strike(target)
		else:
			attack_missed.emit()


## Frappe l'adversaire s'il est à portée, sinon marche vers lui (clic).
func attack(target: Fighter) -> void:
	if position.distance_to(target.position) > attack_range:
		walk_to(target.position)
	elif can_strike():
		stop_walking()
		strike(target)


## Marche vers le point en contournant les obstacles (clic).
func walk_to(point: Vector2) -> void:
	route.clear()
	_walk_target = point
	_walking = true


## Le trajet de la carte passe par le centre des cases pour négocier les angles.
func follow_path(path: Array[Vector2i]) -> void:
	stop_walking()
	if path.size() < 2:
		return
	route = path.duplicate()
	_walk_target = Iso.cell_center(route.back())
	_walking = true


func stop_walking() -> void:
	_walking = false
	route.clear()


func is_walking() -> bool:
	return _walking


## Direction à suivre vers la destination, au même format que les touches.
func _walk_input() -> Vector2:
	var world := get_parent() as World
	if not route.is_empty():
		if position.distance_to(Iso.cell_center(route.front())) <= arrive_distance:
			route.pop_front()
		if route.is_empty() or not world.is_walkable(route.front()):
			stop_walking()
			return Vector2.ZERO
		return ((Iso.cell_center(route.front()) - position) * Vector2(1.0, 2.0)).normalized()
	var waypoint := world.next_waypoint(position, _walk_target, true) if world != null else _walk_target
	var blocked := world != null and waypoint == _walk_target and not world.is_walkable(Vector2i(Iso.world_to_grid(_walk_target).floor()))
	# Le chemin partiel s'arrête dès l'entrée dans la dernière case. Rejoindre
	# son centre permet de se mettre à portée même en arrivant par une arête.
	if blocked:
		waypoint = Iso.cell_center(Vector2i(Iso.world_to_grid(position).floor()))
	if position.distance_to(waypoint if blocked else _walk_target) <= arrive_distance:
		_walking = false
		return Vector2.ZERO
	return ((waypoint - position) * Vector2(1.0, 2.0)).normalized()


func face(new_sector: int) -> void:
	sector = new_sector
	facing = Iso.GRID_DIRS[sector]


func strike(target: Fighter, damage: int = -1) -> void:
	super(target, damage)
	face(sector)
	_acting = true


func play_action() -> void:
	_acting = true
	sprite.play("pickup_%d" % sector)


func target_cell() -> Vector2i:
	return Vector2i((Iso.world_to_grid(position) + Vector2(facing) * reach).floor())
