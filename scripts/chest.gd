class_name Chest
extends Building
## Coffre : garde ce que les invocations y livrent ; E dessus vide tout dans le sac.

## Émis quand une invocation dépose des matériaux (compté comme livraison).
signal stored(amount: int)

var contents: Dictionary[StringName, int] = {}


func store(id: StringName, amount: int) -> void:
	contents[id] = contents.get(id, 0) + amount
	stored.emit(amount)


## Retire jusqu'à max_amount objets et les renvoie (pour une transporteuse).
func take(max_amount: int) -> Dictionary[StringName, int]:
	var taken: Dictionary[StringName, int] = {}
	for id: StringName in contents.keys():
		var amount := mini(contents[id], max_amount)
		if amount <= 0:
			break
		taken[id] = amount
		max_amount -= amount
		contents[id] -= amount
		if contents[id] == 0:
			contents.erase(id)
	return taken


## Vide le coffre dans l'inventaire. Renvoie le nombre d'objets pris.
func take_all(inventory: Inventory) -> int:
	var total := 0
	for id: StringName in contents:
		inventory.add(id, contents[id])
		total += contents[id]
	contents.clear()
	return total


func save_data() -> Dictionary:
	return {"contents": contents}


func load_data(data: Dictionary) -> void:
	var saved: Variant = data.get("contents")
	if saved is Dictionary:
		for id: Variant in saved:
			if saved[id] is float and saved[id] > 0 and Items.DATA.has(StringName(str(id))):
				contents[StringName(str(id))] = int(saved[id])
