class_name Summon
extends Node2D
## Invocation récolteuse : va à la ressource la plus proche et la frappe seule.

@export var speed: float = 180.0
@export var hit_interval: float = 1.2
@export var work_range: float = 110.0
@export var sprite: AnimatedSprite2D

var _target: ResourceNode
var _cooldown: float = 0.0
var _sector: int = 2


func _process(delta: float) -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		_target = _nearest_resource()
		if _target == null:
			sprite.play("idle_%d" % _sector)
			return
	var to_target := _target.global_position - global_position
	if to_target.length() > work_range:
		# shortcut: ligne droite à travers les obstacles, à remplacer par du pathfinding.
		global_position += to_target.normalized() * speed * delta
		_sector = Iso.sector(to_target * Vector2(1.0, 2.0))
		sprite.play("run_%d" % _sector)
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = hit_interval
		sprite.play("pickup_%d" % _sector)
		_target.hit()


func _nearest_resource() -> ResourceNode:
	var nearest: ResourceNode = null
	var best := INF
	for node: ResourceNode in get_tree().get_nodes_in_group(ResourceNode.GROUP):
		var distance := global_position.distance_squared_to(node.global_position)
		if distance < best and not node.is_queued_for_deletion():
			best = distance
			nearest = node
	return nearest
