class_name Ground
extends Node2D
## Sol : terrain de chaque case (herbe, terre, eau) tiré d'un bruit, et son dessin.

enum Terrain { GRASS, DIRT, WATER }

@export var grass_textures: Array[Texture2D] = []
@export var dirt_textures: Array[Texture2D] = []
## Sable des rives : cases de terre ferme qui touchent l'eau.
@export var sand_textures: Array[Texture2D] = []
## Images de l'eau animée, jouées en boucle (rendues par tools/render_assets.py, water_*).
@export var water_frames: Array[Texture2D] = []
@export var water_fps: float = 3.0
## Petits décors (sans effet sur le jeu) dessinés sur une partie des cases.
@export var grass_decor: Array[Texture2D] = []
@export var dirt_decor: Array[Texture2D] = []
## Part des cases d'herbe ou de terre qui reçoivent un décor.
@export_range(0.0, 1.0) var decor_chance: float = 0.15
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
@export_group("Forêt de l'est")
## Les cases à partir de cette colonne forment la forêt (sol plus sombre). -1 : pas de forêt.
@export var forest_from_x: int = 23
@export var forest_tint: Color = Color(0.68, 0.8, 0.68)
@export_group("")

var grid_size: Vector2i:
	set(value):
		grid_size = value
		queue_redraw()

var _noise: FastNoiseLite
var water_frame: int = 0


# shortcut: redessine tout le sol à chaque image d'eau (3 fois/s) ; passer l'eau dans
# son propre nœud si le sol grandit ou si le coût se voit.
func _process(_delta: float) -> void:
	var frame := int(Time.get_ticks_msec() / 1000.0 * water_fps) % water_frames.size()
	if frame != water_frame:
		water_frame = frame
		queue_redraw()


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
			var texture := water_frames[water_frame]
			match terrain_at(cell):
				Terrain.GRASS:
					texture = grass_textures[hash(cell) % grass_textures.size()]
				Terrain.DIRT:
					texture = dirt_textures[hash(cell) % dirt_textures.size()]
			if not sand_textures.is_empty() and is_shore(cell):
				texture = sand_textures[hash(cell) % sand_textures.size()]
			draw_texture(texture, Iso.cell_center(cell) - texture_origin, forest_tint if is_forest(cell) else Color.WHITE)
	# Deuxième passe : les décors dépassent un peu de leur case, rien ne doit les couper.
	for y in grid_size.y:
		for x in grid_size.x:
			var decor := decor_at(Vector2i(x, y))
			if decor != null:
				draw_texture(decor, Iso.cell_center(Vector2i(x, y)) - texture_origin, forest_tint if is_forest(Vector2i(x, y)) else Color.WHITE)


## Rive : terre ferme à côté d'une case d'eau (haut, bas, gauche ou droite).
func is_shore(cell: Vector2i) -> bool:
	if terrain_at(cell) == Terrain.WATER:
		return false
	for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if Rect2i(Vector2i.ZERO, grid_size).has_point(cell + step) and terrain_at(cell + step) == Terrain.WATER:
			return true
	return false


## Case de la forêt dense de l'est.
func is_forest(cell: Vector2i) -> bool:
	return forest_from_x >= 0 and cell.x >= forest_from_x


## Décor de la case, ou null. Fixé par la position : il ne change pas d'une partie à l'autre.
func decor_at(cell: Vector2i) -> Texture2D:
	var roll := hash(cell + Vector2i(7919, 104729))
	if float(roll % 1000) / 1000.0 >= decor_chance or is_shore(cell):
		return null
	var choices: Array[Texture2D] = []
	match terrain_at(cell):
		Terrain.GRASS:
			choices = grass_decor
		Terrain.DIRT:
			choices = dirt_decor
	@warning_ignore("integer_division")
	return null if choices.is_empty() else choices[(roll / 1000) % choices.size()]
