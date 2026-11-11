extends Node2D
## Monde du prototype : grille, récolte et construction.

@export var cell_size: int = 32
@export var initial_resources: int = 30
@export var max_resources: int = 45
## Rayon du joueur : rien n'apparaît sur une case qui le chevauche.
@export var player_clearance: float = 12.0
@export var resource_scenes: Array[PackedScene] = []
@export var buildable_scenes: Array[PackedScene] = []
@export var player: Player
@export var inventory: Inventory
@export var hud: Hud
@export var cursor: Node2D
@export var respawn_timer: Timer

var _occupied: Dictionary[Vector2i, Node2D] = {}
var _resource_count: int = 0
var _build_index: int = 0
var _grid_size: Vector2i


func _ready() -> void:
	_grid_size = Vector2i((get_viewport_rect().size / cell_size).floor())
	inventory.changed.connect(hud.show_inventory)
	respawn_timer.timeout.connect(_spawn_resource)
	hud.show_inventory(inventory.items)
	_show_build()
	for i in initial_resources:
		_spawn_resource()


func _process(_delta: float) -> void:
	cursor.position = _cell_center(_target_cell())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		_interact()
	elif event.is_action_pressed(&"build"):
		_build()
	elif event.is_action_pressed(&"build_next"):
		_build_index = (_build_index + 1) % buildable_scenes.size()
		_show_build()


func _interact() -> void:
	var cell := _target_cell()
	var target: Node2D = _occupied.get(cell)
	if target is ResourceNode:
		(target as ResourceNode).hit()
	elif target is Building:
		# Démolir rembourse le coût complet.
		var cost := (target as Building).cost
		for id: StringName in cost:
			inventory.add(id, cost[id])
		_occupied.erase(cell)
		target.queue_free()


func _build() -> void:
	var cell := _target_cell()
	if not _is_free(cell):
		return
	var building := buildable_scenes[_build_index].instantiate() as Building
	if not inventory.spend(building.cost):
		building.free()
		return
	_place(building, cell)


func _spawn_resource() -> void:
	if _resource_count >= max_resources:
		return
	var cell := Vector2i(randi_range(0, _grid_size.x - 1), randi_range(0, _grid_size.y - 1))
	if not _is_free(cell):
		return
	var node := resource_scenes.pick_random().instantiate() as ResourceNode
	node.harvested.connect(_on_harvested.bind(cell))
	_place(node, cell)
	_resource_count += 1


func _on_harvested(resource_id: StringName, amount: int, cell: Vector2i) -> void:
	inventory.add(resource_id, amount)
	_occupied.erase(cell)
	_resource_count -= 1


func _show_build() -> void:
	var preview := buildable_scenes[_build_index].instantiate() as Building
	hud.show_build(preview.display_name, preview.cost)
	preview.free()


func _place(node: Node2D, cell: Vector2i) -> void:
	node.position = _cell_center(cell)
	add_child(node)
	_occupied[cell] = node


func _is_free(cell: Vector2i) -> bool:
	var rect := Rect2(Vector2(cell * cell_size), Vector2(cell_size, cell_size))
	return Rect2i(Vector2i.ZERO, _grid_size).has_point(cell) \
		and not _occupied.has(cell) \
		and not rect.grow(player_clearance).has_point(player.position)


func _target_cell() -> Vector2i:
	return Vector2i((player.target_point() / cell_size).floor())


func _cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size
