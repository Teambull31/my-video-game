extends Node2D
## Bordures fixes, dessinées une fois au-dessus du sol animé.
@export var ground: Ground
@export var fringe_size := 21.0
const EDGES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const CORNERS := [Vector2(0, -64), Vector2(128, 0), Vector2(0, 64), Vector2(-128, 0)]


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ground.terrain_seed
	for x: int in ground.grid_size.x:
		for y: int in ground.grid_size.y:
			var cell := Vector2i(x, y)
			var water := ground.terrain_at(cell) == Ground.Terrain.WATER
			if not water and not _grass(cell):
				continue
			var center := Iso.cell_center(cell)
			for i: int in 4:
				var neighbor: Vector2i = cell + EDGES[i]
				if not Rect2i(Vector2i.ZERO, ground.grid_size).has_point(neighbor):
					continue
				var next_water := ground.terrain_at(neighbor) == Ground.Terrain.WATER
				if next_water or (not water and _grass(neighbor)):
					continue
				var start: Vector2 = center + CORNERS[i]
				var end: Vector2 = center + CORNERS[(i + 1) % 4]
				var normal := (start.lerp(end, 0.5) - center) / 64.0
				if water:
					_ripples(start, end, normal, rng)
				else:
					_grass_edge(start, end, normal, cell, rng)


func _grass(cell: Vector2i) -> bool:
	return ground.terrain_at(cell) == Ground.Terrain.GRASS and not ground.is_shore(cell)


func _grass_edge(start: Vector2, end: Vector2, normal: Vector2, cell: Vector2i, rng: RandomNumberGenerator) -> void:
	var tint := ground.forest_tint if ground.is_forest(cell) else Color.WHITE
	var border := PackedVector2Array([start, end])
	for i: int in range(10, 0, -1):
		var spot := start.lerp(end, i / 11.0) + normal * rng.randf_range(3.0, fringe_size)
		border.append(spot)
	var shadow := Transform2D(0.0, normal * 4.0)
	draw_colored_polygon(shadow * border, Color("594b296e"))
	draw_colored_polygon(border, Color("84ce43d0") * tint)
	for i: int in 7:
		var spot := start.lerp(end, rng.randf_range(0.04, 0.96)) + normal * rng.randf_range(-6.0, 10.0)
		var green := Color("78bf38").lerp(Color("c3eb57"), rng.randf()) * tint
		draw_colored_polygon([spot + Vector2(-8, -8), spot + Vector2(-1, -3), spot + Vector2(0, -15), spot + Vector2(3, -5), spot + Vector2(10, -9), spot + Vector2(3, 2), spot + Vector2(-3, 2)], green)


func _ripples(start: Vector2, end: Vector2, normal: Vector2, rng: RandomNumberGenerator) -> void:
	var shore := PackedVector2Array([start])
	for i: int in range(1, 9):
		shore.append(start.lerp(end, i / 9.0) - normal * rng.randf_range(1.0, 12.0))
	shore.append(end)
	draw_polyline(shore, Color("75e3d4a0"), 13.0, true)
	draw_polyline(shore, Color("f5ffdea0"), 4.0, true)
