class_name Summon
extends Node2D
## Invocation récolteuse : va à la ressource la plus proche et la frappe seule.
## Enfant de son autel : démolir l'autel la fait disparaître.

@export var speed: float = 90.0
@export var hit_interval: float = 1.2
@export var work_range: float = 28.0

var _target: ResourceNode
var _cooldown: float = 0.0


func _ready() -> void:
	global_position = (get_parent() as Node2D).global_position


func _process(delta: float) -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		_target = _nearest_resource()
		if _target == null:
			return
	var to_target := _target.global_position - global_position
	if to_target.length() > work_range:
		# shortcut: ligne droite à travers les obstacles, à remplacer par du pathfinding avec le TileMap.
		global_position += to_target.normalized() * speed * delta
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = hit_interval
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
