class_name Iso
## Conversions entre la grille logique et le monde isométrique 2:1.

## Demi-taille d'une case à l'écran, imposée par les assets (256 × 128 px).
const HALF_TILE := Vector2(128.0, 64.0)

## Direction de grille pour chaque secteur d'écran : 0 = droite, puis sens horaire.
const GRID_DIRS: Array[Vector2i] = [
	Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1),
	Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1),
]


static func grid_to_world(grid: Vector2) -> Vector2:
	return Vector2(grid.x - grid.y, grid.x + grid.y) * HALF_TILE


static func world_to_grid(world: Vector2) -> Vector2:
	var scaled := world / HALF_TILE
	return Vector2(scaled.x + scaled.y, scaled.y - scaled.x) * 0.5


static func cell_center(cell: Vector2i) -> Vector2:
	return grid_to_world(Vector2(cell) + Vector2(0.5, 0.5))


## Secteur d'écran (0 à 7) d'une direction non nulle.
static func sector(direction: Vector2) -> int:
	return posmod(roundi(direction.angle() / (PI / 4.0)), 8)
