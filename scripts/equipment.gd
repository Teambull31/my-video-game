class_name Equipment
extends Node
## Équipement du joueur : un objet par emplacement, bonus d'attaque et de PV.

signal changed(equipped: Dictionary[StringName, StringName])

const SLOTS: Array[StringName] = [&"arme", &"armure", &"bijou"]

@export var inventory: Inventory
@export var player: Player
@export var hud: Hud

## Emplacement -> objet équipé.
var equipped: Dictionary[StringName, StringName] = {}


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	hud.item_clicked.connect(equip)
	hud.equipment_clicked.connect(unequip)
	_apply()


## Équipe un objet du sac ; l'ancien objet de l'emplacement y retourne.
func equip(id: StringName) -> bool:
	var item := Items.get_item(id)
	if not item.has("slot") or not inventory.spend({id: 1} as Dictionary[StringName, int]):
		return false
	var slot: StringName = item["slot"]
	if equipped.has(slot):
		inventory.add(equipped[slot], 1)
	equipped[slot] = id
	_apply()
	return true


func unequip(slot: StringName) -> void:
	if equipped.has(slot):
		inventory.add(equipped[slot], 1)
		equipped.erase(slot)
		_apply()


func save_data() -> Dictionary:
	return {"equipped": equipped}


func load_data(data: Dictionary) -> void:
	var saved: Variant = data.get("equipped")
	if saved is Dictionary:
		equipped.clear()
		for slot: Variant in saved:
			var id := StringName(str(saved[slot]))
			if Items.DATA.has(id) and Items.DATA[id].get("slot") == StringName(str(slot)):
				equipped[StringName(str(slot))] = id
	_apply()


func _apply() -> void:
	var attack := 0
	var hp := 0
	for slot: StringName in equipped:
		var item := Items.get_item(equipped[slot])
		attack += item.get("attack", 0)
		hp += item.get("hp", 0)
	player.set_bonus(attack, hp)
	hud.show_equipment(equipped, player.attack_damage)
	changed.emit(equipped)
