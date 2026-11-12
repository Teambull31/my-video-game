class_name Carrier
extends Summon
## Invocation transporteuse : vide les coffres et rapporte leur contenu à
## l'autel le plus proche, qui le verse dans le sac.


func _process(delta: float) -> void:
	if _carried_count > 0:
		_deliver_to_altar(delta)
		return
	var chest := _fullest_chest()
	if chest == null:
		sprite.play("idle_%d" % _sector)
		return
	if not _reach(chest.global_position, delta):
		return
	sprite.play("pickup_%d" % _sector)
	var taken := chest.take(carry_capacity)
	for id: StringName in taken:
		_carried[id] = _carried.get(id, 0) + taken[id]
		_carried_count += taken[id]


func _deliver_to_altar(delta: float) -> void:
	var altar: Node2D = null
	var best := INF
	for node: Node2D in get_tree().get_nodes_in_group(Building.STORAGE_GROUP):
		var distance := global_position.distance_squared_to(node.global_position)
		if not node is Chest and distance < best:
			best = distance
			altar = node
	if altar == null or not _reach(altar.global_position, delta):
		return
	for id: StringName in _carried:
		delivered.emit(id, _carried[id])
	progression.add_xp(_carried_count)
	_carried.clear()
	_carried_count = 0


## Coffre non vide le plus proche.
func _fullest_chest() -> Chest:
	var nearest: Chest = null
	var best := INF
	for node: Node in get_tree().get_nodes_in_group(Building.STORAGE_GROUP):
		var chest := node as Chest
		if chest != null and not chest.contents.is_empty():
			var distance := global_position.distance_squared_to(chest.global_position)
			if distance < best:
				best = distance
				nearest = chest
	return nearest
