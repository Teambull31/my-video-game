class_name Fence
extends Building
## Clôture : un piquet central et une demi-lisse vers chaque clôture voisine (droite, angle, T, croix).

## Directions de grille des bras Arm0 à Arm3 (même ordre que tools/render_assets.py fence_arm).
const ARM_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1)]


## Montre les bras vers les voisines ; seule, la clôture reste droite selon x.
func link(neighbours: Array[Vector2i]) -> void:
	for i in ARM_DIRS.size():
		var shown := ARM_DIRS[i] in neighbours or (neighbours.is_empty() and ARM_DIRS[i].y == 0)
		(get_node("Arm%d" % i) as Sprite2D).visible = shown
