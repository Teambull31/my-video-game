extends Node2D
## Monde : grille isométrique, récolte et construction.

@export var grid_size: Vector2i = Vector2i(30, 30)
@export var initial_resources: int = 80
@export var max_resources: int = 120
## Dégagement du joueur, en cases : rien n'apparaît sur une case qui le chevauche.
@export var player_clearance: float = 0.25
@export var resource_scenes: Array[PackedScene] = []
@export var buildable_scenes: Array[PackedScene] = []
@export var player: Player
@export var inventory: Inventory
@export var hud: Hud
@export var ground: Ground
@export var cursor: Node2D
@export var respawn_timer: Timer

var _occupied: Dictionary[Vector2i, Node2D] = {}
var _resource_count: int = 0
var _build_index: int = 0


func _ready() -> void:
	ground.grid_size = grid_size
	inventory.changed.connect(hud.show_inventory)
	respawn_timer.timeout.connect(_spawn_resource)
	hud.show_inventory(inventory.items)
	_show_build()
	hud.show_tool(player.harvest_power, "E sur un atelier pour améliorer")
	for i in initial_resources:
		_spawn_resource()


func _process(_delta: float) -> void:
	cursor.position = Iso.cell_center(player.target_cell())


func _physics_process(_delta: float) -> void:
	# Garde le joueur sur la carte.
	var margin := Vector2(player_clearance, player_clearance)
	var grid_position := Iso.world_to_grid(player.position)
	player.position = Iso.grid_to_world(grid_position.clamp(margin, Vector2(grid_size) - margin))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		_interact()
	elif event.is_action_pressed(&"demolish"):
		_demolish()
	elif event.is_action_pressed(&"build"):
		_build()
	elif event.is_action_pressed(&"build_next"):
		_build_index = (_build_index + 1) % buildable_scenes.size()
		_show_build()


func _interact() -> void:
	var cell := player.target_cell()
	var target: Node2D = _occupied.get(cell)
	if target is ResourceNode:
		player.play_action()
		var resource := target as ResourceNode
		var gained := resource.hit(player.harvest_power)
		if gained > 0:
			inventory.add(resource.resource_id, gained)
	elif target is Workbench:
		player.play_action()
		_upgrade_tool(target as Workbench)


func _upgrade_tool(workbench: Workbench) -> void:
	if player.harvest_power >= workbench.max_tool_level:
		hud.show_tool(player.harvest_power, "niveau maximum")
		return
	var cost := workbench.upgrade_cost(player.harvest_power)
	if inventory.spend(cost):
		player.harvest_power += 1
		hud.show_tool(player.harvest_power, "amélioré")
	else:
		hud.show_tool(player.harvest_power, "il faut %s" % hud.format_items(cost))


func _demolish() -> void:
	var cell := player.target_cell()
	var building := _occupied.get(cell) as Building
	if building == null:
		return
	player.play_action()
	# Démolir rembourse le coût complet.
	for id: StringName in building.cost:
		inventory.add(id, building.cost[id])
	_occupied.erase(cell)
	building.queue_free()


func _build() -> void:
	var cell := player.target_cell()
	if not _is_free(cell):
		return
	var building := buildable_scenes[_build_index].instantiate() as Building
	if not inventory.spend(building.cost):
		building.free()
		return
	if building is Altar:
		(building as Altar).delivered.connect(inventory.add)
	_place(building, cell)


func _spawn_resource() -> void:
	if _resource_count >= max_resources:
		return
	var cell := Vector2i(randi_range(0, grid_size.x - 1), randi_range(0, grid_size.y - 1))
	if not _is_free(cell):
		return
	var node := resource_scenes.pick_random().instantiate() as ResourceNode
	node.depleted.connect(_on_depleted.bind(cell))
	_place(node, cell)
	_resource_count += 1


func _on_depleted(cell: Vector2i) -> void:
	_occupied.erase(cell)
	_resource_count -= 1


func _show_build() -> void:
	var preview := buildable_scenes[_build_index].instantiate() as Building
	hud.show_build(preview.display_name, preview.cost)
	preview.free()


func _place(node: Node2D, cell: Vector2i) -> void:
	node.position = Iso.cell_center(cell)
	add_child(node)
	_occupied[cell] = node


func _is_free(cell: Vector2i) -> bool:
	var footprint := Rect2(Vector2(cell), Vector2.ONE).grow(player_clearance)
	return Rect2i(Vector2i.ZERO, grid_size).has_point(cell) \
		and not _occupied.has(cell) \
		and not footprint.has_point(Iso.world_to_grid(player.position))
