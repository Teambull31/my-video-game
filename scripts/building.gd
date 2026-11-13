class_name Building
extends StaticBody2D
## Bâtiment posé sur la grille.

## Groupe des bâtiments où les invocations livrent leur chargement.
const STORAGE_GROUP := &"storage"

@export var display_name: String = "Bâtiment"
@export var cost: Dictionary[StringName, int] = {}
## Les invocations peuvent y déposer leur chargement.
@export var is_storage: bool = false
## Mur ou porte : ferme une pièce.
@export var is_room_boundary: bool = false
## Laisse passer le joueur et ses alliés (porte).
@export var walkable: bool = false
## Laisse aussi passer les ennemis (chemin).
@export var open_to_all: bool = false
## Multiplie la vitesse de marche du joueur et des invocations sur cette case.
@export var speed_bonus: float = 1.0
## Confort apporté à la pièce qui le contient.
@export var comfort: int = 0
## Point de retour du joueur quand il est vaincu.
@export var is_bed: bool = false
## Se pose sur une case d'eau à la place de l'eau (pont), jamais sur la terre.
@export var on_water: bool = false


func _ready() -> void:
	if is_storage:
		add_to_group(STORAGE_GROUP)


## État propre au bâtiment à sauvegarder. À surcharger.
func save_data() -> Dictionary:
	return {}


## Restaure l'état renvoyé par save_data. À surcharger.
func load_data(_data: Dictionary) -> void:
	pass
