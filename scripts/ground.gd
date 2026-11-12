class_name Ground
extends Node2D
## Sol : terrain de chaque case (herbe, terre, eau) tiré d'un bruit, et son dessin.

enum Terrain { GRASS, DIRT, WATER }

@export var grass_textures: Array[Texture2D] = []
@export var dirt_textures: Array[Texture2D] = []
@export var water_texture: Texture2D
## Pixel de l'image qui correspond au centre de la case.
@export var texture_origin: Vector2 = Vector2(128.0, 437.0)
@export var terrain_seed: int = 11
@export var noise_frequency: float = 0.11
## Bruit (de -1 à 1) sous lequel la case est de l'eau. -2 : aucune eau.
@export var water_level: float = -0.32
## Bruit au-dessus duquel la case est de la terre.
@export var dirt_level: float = 0.18
## Pas d'eau à moins de ce nombre de cases du centre (départ du joueur).
@export var dry_radius: float = 5.0
## Pas d'eau sur cette largeur de bord (arrivée des ennemis).
@export var dry_border: int = 2

var grid_size: Vector2i:
	set(value):
		grid_size = value
		queue_redraw()

var _noise: FastNoiseLite


func terrain_at(cell: Vector2i) -> Terrain:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = terrain_seed
		_noise.frequency = noise_frequency
	var inner := Rect2i(Vector2i.ZERO, grid_size).grow(-dry_border)
	var dry := not inner.has_point(cell) or (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(Vector2(grid_size) / 2.0) < dry_radius
	if not dry and _noise.get_noise_2d(cell.x, cell.y) < water_level:
		return Terrain.WATER
	# Décalé : les zones de terre ne suivent pas les rives.
	return Terrain.DIRT if _noise.get_noise_2d(cell.x + 500.0, cell.y + 500.0) > dirt_level else Terrain.GRASS


func _draw() -> void:
	# Ordre ligne par ligne : les tuiles du fond sont recouvertes par celles de devant.
	for y in grid_size.y:
		for x in grid_size.x:
			var cell := Vector2i(x, y)
			var texture := water_texture
			match terrain_at(cell):
				Terrain.GRASS:
					texture = grass_textures[hash(cell) % grass_textures.size()]
				Terrain.DIRT:
					texture = dirt_textures[hash(cell) % dirt_textures.size()]
			draw_texture(texture, Iso.cell_center(cell) - texture_origin)
