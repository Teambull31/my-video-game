class_name Building
extends StaticBody2D
## Bâtiment posé sur la grille.

## Groupe des bâtiments où les invocations livrent leur chargement.
const STORAGE_GROUP := &"storage"

@export var display_name: String = "Bâtiment"
@export var cost: Dictionary[StringName, int] = {}
## Les invocations peuvent y déposer leur chargement.
@export var is_storage: bool = false


func _ready() -> void:
	if is_storage:
		add_to_group(STORAGE_GROUP)


## État propre au bâtiment à sauvegarder. À surcharger.
func save_data() -> Dictionary:
	return {}


## Restaure l'état renvoyé par save_data. À surcharger.
func load_data(_data: Dictionary) -> void:
	pass
