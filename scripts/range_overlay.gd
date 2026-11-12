class_name RangeOverlay
extends Node2D
## Surbrillance des cases pendant un combat au tour par tour : déplacement
## possible et portée du sort à distance.

@export var move_color: Color = Color(0.3, 0.6, 1.0, 0.35)
@export var attack_color: Color = Color(1.0, 0.3, 0.25, 0.22)

var move_cells: Array[Vector2i] = []
var attack_cells: Array[Vector2i] = []


func show_cells(moves: Array[Vector2i], attacks: Array[Vector2i]) -> void:
	move_cells = moves
	attack_cells = attacks
	queue_redraw()


func _draw() -> void:
	for cell: Vector2i in attack_cells:
		_draw_cell(cell, attack_color)
	for cell: Vector2i in move_cells:
		_draw_cell(cell, move_color)


func _draw_cell(cell: Vector2i, color: Color) -> void:
	var center := Iso.cell_center(cell)
	# Losange un peu plus petit que la case : on voit le quadrillage.
	var half := Iso.HALF_TILE * 0.92
	draw_colored_polygon([center + Vector2(-half.x, 0), center + Vector2(0, -half.y), center + Vector2(half.x, 0), center + Vector2(0, half.y)], color)
