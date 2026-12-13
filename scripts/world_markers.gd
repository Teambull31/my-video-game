extends Node2D
## Les repères ne capturent pas la souris et s'effacent pendant les combats.
@export var world: World
@export var battle: TurnBattle

var _clock := 0.0
var _target: Node2D
var _spot := Vector2.INF


func _ready() -> void:
	material = Palette.unshaded()
	battle.state_changed.connect(func(_text: String) -> void: visible = not battle.active)


func _process(delta: float) -> void:
	_clock += delta
	_target = null
	_spot = Vector2.INF
	if get_viewport().gui_get_hovered_control() == null:
		var point := get_global_mouse_position()
		_target = world.interactable_at(point)
		var cell := Vector2i(Iso.world_to_grid(point).floor())
		if _target != null:
			_spot = _target.global_position
		elif world.is_walkable(cell):
			_spot = Iso.cell_center(cell)
	world.describe_target(_target)
	queue_redraw()


func _draw() -> void:
	var bob := Vector2.UP * (4.0 * sin(_clock * 2.5))
	for cell: Vector2i in world.player.route:
		var point := Iso.cell_center(cell)
		draw_circle(point, 12, Palette.INK)
		draw_circle(point, 8, Palette.GOLD)
	var merchant := world.merchant_cell
	if world.build_village and world._occupied.get(merchant) is Merchant:
		_badge(Iso.cell_center(merchant) + Vector2.UP * 246.0 + bob, "¤", Color("ffcb52"))
	for npc: Node2D in get_tree().get_nodes_in_group(&"villagers"):
		var point := npc.global_position + Vector2.UP * 182.0 + bob
		_badge(point, "?" if world.quests.active else "!", Color("90f5c5") if world.quests.active else Color("ffdf68"))
	if _spot.is_finite():
		var color := Color("fffad8ab")
		if is_instance_valid(_target):
			color = Color("ff7962") if _target is Fighter else Palette.GOLD
		var diamond := PackedVector2Array([Vector2(-112, 0), Vector2(0, -56), Vector2(112, 0), Vector2(0, 56)])
		for i: int in 4:
			var corner := diamond[i]
			var a := corner.lerp(diamond[posmod(i - 1, 4)], 0.3)
			var b := corner.lerp(diamond[(i + 1) % 4], 0.3)
			draw_polyline([_spot + a, _spot + corner, _spot + b], color, 5.0, true)


func _badge(at: Vector2, symbol: String, color: Color) -> void:
	draw_colored_polygon([at + Vector2(-14, 14), at + Vector2(14, 14), at + Vector2(0, 36)], Palette.INK)
	draw_circle(at, 26, Palette.INK, true, -1.0, true)
	draw_circle(at, 21, color, true, -1.0, true)
	draw_string(ThemeDB.fallback_font, at + Vector2(-24, 13), symbol, HORIZONTAL_ALIGNMENT_CENTER, 48, 37, Palette.INK)
