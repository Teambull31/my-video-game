class_name Ground
extends Node2D
## Dessine le sol : une tuile par case, variante choisie par la position.

@export var textures: Array[Texture2D] = []
## Pixel de l'image qui correspond au centre de la case.
@export var texture_origin: Vector2 = Vector2(128.0, 437.0)

var grid_size: Vector2i:
	set(value):
		grid_size = value
		queue_redraw()


func _draw() -> void:
	# Ordre ligne par ligne : les tuiles du fond sont recouvertes par celles de devant.
	for y in grid_size.y:
		for x in grid_size.x:
			var cell := Vector2i(x, y)
			var texture := textures[hash(cell) % textures.size()]
			draw_texture(texture, Iso.cell_center(cell) - texture_origin)
