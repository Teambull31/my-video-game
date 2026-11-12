class_name Summon
extends Node2D
## Invocation récolteuse : récolte seule, puis livre son chargement au dépôt
## le plus proche (coffre ou autel).

signal delivered(resource_id: StringName, amount: int)

@export var speed: float = 180.0
@export var hit_interval: float = 1.2
@export var work_range: float = 110.0
## Nombre de matériaux portés avant d'aller livrer.
@export var carry_capacity: int = 4
@export var sprite: AnimatedSprite2D
@export var progression: Progression
## Gain de vitesse (déplacement et récolte) par niveau, en proportion.
@export var speed_per_level: float = 0.12
## Un matériau porté en plus tous les N niveaux.
@export var levels_per_carry: int = 2

var _target: ResourceNode
var _cooldown: float = 0.0
var _sector: int = 2
var _carried: Dictionary[StringName, int] = {}
var _carried_count: int = 0
var _base_speed: float
var _base_interval: float
var _base_capacity: int


func _ready() -> void:
	_base_speed = speed
	_base_interval = hit_interval
	_base_capacity = carry_capacity
	progression.changed.connect(_apply_level)
	_apply_level(progression.level, 0, 0)


func _apply_level(level: int, _xp: int, _xp_needed: int) -> void:
	var factor := 1.0 + speed_per_level * (level - 1)
	speed = _base_speed * factor
	hit_interval = _base_interval / factor
	@warning_ignore("integer_division")
	carry_capacity = _base_capacity + (level - 1) / levels_per_carry


func _process(delta: float) -> void:
	if _carried_count >= carry_capacity:
		_deliver(delta)
		return
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		_target = _nearest(ResourceNode.GROUP) as ResourceNode
	if _target == null:
		# Plus rien à récolter : autant livrer ce qui est déjà porté.
		if _carried_count > 0:
			_deliver(delta)
		else:
			sprite.play("idle_%d" % _sector)
		return
	if not _reach(_target.global_position, delta):
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = hit_interval
		sprite.play("pickup_%d" % _sector)
		var gained := _target.hit()
		if gained > 0:
			_carried[_target.resource_id] = _carried.get(_target.resource_id, 0) + gained
			_carried_count += gained


func _deliver(delta: float) -> void:
	var storage := _nearest(Building.STORAGE_GROUP)
	if storage == null or not _reach(storage.global_position, delta):
		return
	for id: StringName in _carried:
		# Un coffre garde sa part ; un autel la verse dans le sac.
		if storage is Chest:
			(storage as Chest).store(id, _carried[id])
		else:
			delivered.emit(id, _carried[id])
	progression.add_xp(_carried_count)
	_carried.clear()
	_carried_count = 0


## Avance vers le point. Renvoie vrai une fois à portée.
func _reach(point: Vector2, delta: float) -> bool:
	var to_point := point - global_position
	if to_point.length() <= work_range:
		return true
	var world := get_parent() as World
	var waypoint := world.next_waypoint(global_position, point, true) if world != null else point
	var step := waypoint - global_position
	global_position += step.limit_length(speed * delta * (world.speed_at(global_position) if world != null else 1.0))
	_sector = Iso.sector(step * Vector2(1.0, 2.0))
	sprite.play("run_%d" % _sector)
	return false


func _nearest(group: StringName) -> Node2D:
	var nearest: Node2D = null
	var best := INF
	for node: Node2D in get_tree().get_nodes_in_group(group):
		var distance := global_position.distance_squared_to(node.global_position)
		if distance < best and not node.is_queued_for_deletion():
			best = distance
			nearest = node
	return nearest
