class_name Merchant
extends StaticBody2D
## Marchand : achète les matériaux du joueur et lui vend de l'équipement, en pièces.

const COIN := &"pièce"

## Prix payé au joueur pour une unité de chaque matériau.
@export var buys: Dictionary[StringName, int] = {&"bois": 1, &"pierre": 1, &"planche": 3, &"brique": 3, &"maïs": 2, &"cristal": 12}
## Prix demandé au joueur pour chaque objet vendu.
@export var sells: Dictionary[StringName, int] = {&"épée": 25, &"plastron": 25, &"amulette": 30}


## Le joueur vend une unité. Faux s'il n'en a pas ou si le marchand n'en veut pas.
func sell_to(inventory: Inventory, id: StringName) -> bool:
	if not buys.has(id) or not inventory.spend({id: 1}):
		return false
	inventory.add(COIN, buys[id])
	return true


## Le joueur achète un objet. Faux s'il manque de pièces ou si l'objet n'est pas en vente.
func buy_from(inventory: Inventory, id: StringName) -> bool:
	if not sells.has(id) or not inventory.spend({COIN: sells[id]}):
		return false
	inventory.add(id, 1)
	return true
