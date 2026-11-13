class_name AxisBuilding
extends Building
## Bâtiment orienté selon l'axe x ou y de la grille (pont, clôture).

## Sprite tourné d'un quart de tour (selon l'axe y).
@export var texture_along_y: Texture2D

var along_y: bool = false


## Choisit l'axe ; Main le décide à la construction, la sauvegarde le garde.
func set_along_y(value: bool) -> void:
	along_y = value
	if along_y:
		($Sprite as Sprite2D).texture = texture_along_y


func save_data() -> Dictionary:
	return {"along_y": along_y}


func load_data(data: Dictionary) -> void:
	set_along_y(data.get("along_y") == true)
