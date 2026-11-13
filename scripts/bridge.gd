class_name Bridge
extends Building
## Pont : son tablier enjambe l'eau selon l'axe x ou y de la grille.

## Sprite du pont tourné d'un quart de tour (tablier selon l'axe y).
@export var texture_along_y: Texture2D

var along_y: bool = false


## Oriente le tablier : vers la terre ferme, perpendiculaire au courant.
func set_along_y(value: bool) -> void:
	along_y = value
	if along_y:
		($Sprite as Sprite2D).texture = texture_along_y


func save_data() -> Dictionary:
	return {"along_y": along_y}


func load_data(data: Dictionary) -> void:
	set_along_y(data.get("along_y") == true)
