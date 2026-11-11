class_name Inventory
extends Node
## Stock de matériaux, indexé par identifiant de ressource.

signal changed(items: Dictionary[StringName, int])

var items: Dictionary[StringName, int] = {}


func add(id: StringName, amount: int) -> void:
	items[id] = items.get(id, 0) + amount
	changed.emit(items)


## Retire le coût si tout est disponible. Ne retire rien sinon.
func spend(cost: Dictionary[StringName, int]) -> bool:
	for id: StringName in cost:
		if items.get(id, 0) < cost[id]:
			return false
	for id: StringName in cost:
		items[id] -= cost[id]
	changed.emit(items)
	return true
