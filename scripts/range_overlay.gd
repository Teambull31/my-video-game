class_name RangeOverlay
extends Node2D
## Le déplacement, la visée et le clic partagent les mêmes cases.
@export var move_color := Color("218debab")
@export var attack_color := Color("ec664f9e")

var battle: TurnBattle
var move_cells: Array[Vector2i] = []
var attack_cells: Array[Vector2i] = []
var _path: Array[Vector2i] = []
var _skill_path: Array[Vector2i] = []
var _hover := Spells.NONE
var _selected := -1
var _faded: Dictionary[Node2D, Color] = {}


func _ready() -> void:
	material = Palette.unshaded()


func burst(center: Vector2i) -> void:
	var cells: Array[Vector2i] = [center]
	for delta: Vector2i in TurnBattle.ORTHOGONAL:
		if battle.world.is_in_grid(center + delta):
			cells.append(center + delta)
	var effect := Node2D.new()
	effect.z_index = 6
	effect.material = material
	add_child(effect)
	var tween := effect.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	effect.draw.connect(func() -> void:
		var phase := clampf(tween.get_total_elapsed_time() / 0.45, 0, 1)
		var height := sin(phase * PI) * 114.0
		for cell: Vector2i in cells:
			var point := Iso.cell_center(cell)
			for side: int in [-1, 1]:
				var foot := point + Vector2(62 * side, 12)
				var tip := foot + Vector2(-height * 0.27 * side, -height)
				var bend := foot + Vector2(height * 0.15 * side, -height * 0.6)
				effect.draw_polyline([foot, bend, tip], Color("7a3928"), 15, true)
				effect.draw_polyline([foot, bend, tip], Color("ffc44c"), 6, true)
	)
	tween.tween_method(func(_t: float) -> void: effect.queue_redraw(), 0.0, 1.0, 0.45)
	tween.tween_callback(effect.queue_free)


func show_cells(moves: Array[Vector2i], attacks: Array[Vector2i], selected := -1) -> void:
	move_cells = moves
	attack_cells = attacks
	_selected = selected
	_clear_view()
	preview(Spells.NONE, [])


## Dégager les cases sans changer les collisions ni la teinte des murs après combat.
func _clear_view() -> void:
	for object: Node2D in _faded:
		if is_instance_valid(object):
			object.modulate = _faded[object]
	_faded.clear()
	if not battle.active:
		return
	for node: Node in battle.world.get_children():
		if node is Villager or node is Summon or node is Rabbit or node is Duck:
			_faded[node as Node2D] = node.modulate
			node.modulate.a = 0.0
	for cell: Vector2i in battle.world._occupied:
		var object := battle.world._occupied[cell]
		if battle.world.is_walkable(cell) or not object.has_node(^"Sprite"):
			continue
		for unit: Fighter in battle.units():
			var delta := object.position - unit.position
			if (absf(delta.x) < 160 and delta.y > 0 and delta.y <= 256) or delta.length() < 235:
				_faded[object] = object.modulate
				object.modulate.a *= 0.24
				break


func preview(cell: Vector2i, path: Array[Vector2i], skill_path: Array[Vector2i] = []) -> void:
	_hover = cell
	_path = path
	_skill_path = skill_path
	queue_redraw()


func _draw() -> void:
	if battle == null or not battle.active:
		return
	var origin := battle.player_cell()
	for x: int in range(-6, 7):
		for y: int in range(-6, 7):
			var cell := origin + Vector2i(x, y)
			if absi(x) + absi(y) <= 7 and battle.world.is_walkable(cell):
				_draw_cell(cell, Color("152f3850"), Color("fff3bf63"))
	for cell: Vector2i in attack_cells:
		if _selected >= 0:
			var color := Color("9661dd91") if _selected == Spells.Kind.SUMMON else attack_color
			if _selected == Spells.Kind.SPECIAL:
				color = Color("eeb338af")
			_draw_cell(cell, color, Color("ffe6bfad"))
	for cell: Vector2i in move_cells:
		_draw_cell(cell, move_color, Color("93e8ff"))
	for cell: Vector2i in battle.root_cells():
		_draw_cell(cell, Color("ed5e0bd5"), Color("ffcd41"))
		draw_string_outline(ThemeDB.fallback_font, Iso.cell_center(cell) + Vector2(-24, 15), "!", HORIZONTAL_ALIGNMENT_CENTER, 48, 48, 8, Color("853611"))
		draw_string(ThemeDB.fallback_font, Iso.cell_center(cell) + Vector2(-24, 15), "!", HORIZONTAL_ALIGNMENT_CENTER, 48, 48, Palette.IVORY)
	for unit: Fighter in battle.units():
		var cell := Vector2i(Iso.world_to_grid(unit.position).floor())
		var enemy := unit.team == Fighter.Team.ENEMY
		var fill := Color("ee423e") if enemy else Color("42cd86")
		_draw_cell(cell, Color(fill, 0.8), Palette.GOLD if unit == battle.current else fill.lightened(0.35))
		if enemy and attack_cells.has(cell):
			_ring(cell, fill.lightened(0.5))
		elif not enemy and battle.danger_at(cell) > 0:
			_ring(cell, Color("ff9c24"))
	for cell: Vector2i in _path:
		if battle.danger_at(cell) > 0:
			_draw_cell(cell, Color.TRANSPARENT, Color.WHITE)
			continue
		_draw_cell(cell, Color("38e8cbb1"), Color("aeffdc"))
		draw_circle(Iso.cell_center(cell), 10, Color.WHITE)
	for i: int in range(1, _skill_path.size()):
		var a := Iso.cell_center(_skill_path[i - 1])
		var b := Iso.cell_center(_skill_path[i])
		draw_line(a, b, Palette.INK, 10.0, true)
		draw_dashed_line(a, b, Palette.GOLD, 6, 16, true, true)
		_ring(_skill_path[i], Palette.GOLD)
	if battle.world.is_in_grid(_hover):
		if _selected == Spells.Kind.BLAST and attack_cells.has(_hover):
			for step: Vector2i in TurnBattle.ORTHOGONAL:
				if battle.world.is_in_grid(_hover + step):
					_draw_cell(_hover + step, Color("ff8020d0"), Palette.GOLD)
		_draw_cell(_hover, Color("fff2b45a"), Color.WHITE)


func _ring(cell: Vector2i, color: Color) -> void:
	draw_set_transform(Iso.cell_center(cell), 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 84.0, 0.0, TAU, 48, color, 8.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_cell(cell: Vector2i, color: Color, rim: Color) -> void:
	var center := Iso.cell_center(cell)
	var half := Iso.HALF_TILE * 0.96
	var diamond := PackedVector2Array([center + Vector2(-half.x, 0), center + Vector2(0, -half.y), center + Vector2(half.x, 0), center + Vector2(0, half.y)])
	draw_colored_polygon(diamond, color)
	diamond.append(diamond[0])
	draw_polyline(diamond, rim, 3.0, true)
