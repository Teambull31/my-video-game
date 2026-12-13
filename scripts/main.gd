class_name World
extends Node2D
## Monde : grille isométrique, récolte et construction.

signal enemy_clicked(enemy: Fighter)
## Un lit devient le point de retour du joueur.
signal home_set(spot: Vector2)
signal loot_granted(items: Dictionary[StringName, int])
signal resource_harvested
signal building_built(building: Building)
signal materials_delivered(amount: int)
signal tool_upgraded(level: int)
signal materials_crafted(amount: int)
signal creature_captured

## Les nœuds de ce groupe sont sauvegardés par leur nom, via save_data et load_data.
const PERSIST_GROUP := &"persist"

@export var grid_size: Vector2i = Vector2i(30, 30)
@export var initial_resources: int = 80
@export var max_resources: int = 120
## Dégagement du joueur, en cases : rien n'apparaît sur une case qui le chevauche.
@export var player_clearance: float = 0.25
## Rayon (pixels) autour du buste d'un ennemi où un clic le vise.
@export var click_enemy_radius: float = 110.0
## Portée de la récolte au clic, en cases.
@export var click_reach: float = 2.5
@export var xp_per_harvest: int = 2
@export var xp_per_upgrade: int = 5
## Nourriture mangée seule quand les PV passent sous la moitié.
@export var food_id: StringName = &"maïs"
@export var food_heal: int = 5
@export var resource_scenes: Array[PackedScene] = []
## Ressource favorisée sur l'herbe et sur la terre.
@export var grass_resource_scene: PackedScene
@export var dirt_resource_scene: PackedScene
## Part des ressources qui suivent leur terrain ; le reste est tiré au hasard.
@export var zone_bias: float = 0.8
## Obstacle invisible posé sur chaque case d'eau.
@export var water_scene: PackedScene
@export_group("Forêt de l'est")
## Arbres de la forêt (zone : Ground.forest_from_x), et ressource rare qui n'y pousse que là.
@export var forest_tree_scene: PackedScene
@export var forest_rare_scene: PackedScene
@export_range(0.0, 1.0) var forest_rare_chance: float = 0.12
## Nombre de ressources tenues en forêt, en plus de max_resources.
@export var forest_max: int = 70
## Champignons lumineux posés au sol de la forêt (décor, brillent la nuit).
@export var glow_mushroom_scene: PackedScene
@export var glow_mushroom_count: int = 14
@export var rabbit_scene: PackedScene
@export var rabbit_count: int = 6
@export var duck_scene: PackedScene
@export var duck_count: int = 5
@export_group("")
@export_group("Village")
## Faux : ni marchand, ni maisons, ni villageois (tests).
@export var build_village: bool = true
## Étal du marchand, posé au lancement près du départ.
@export var merchant_scene: PackedScene
@export var merchant_cell: Vector2i = Vector2i(18, 13)
@export var house_scene: PackedScene
@export var house_cells: Array[Vector2i] = [Vector2i(19, 13), Vector2i(17, 11)]
## Décor du village (lanternes, feu de camp, puits) : case -> scène.
@export var village_decor: Dictionary[Vector2i, PackedScene] = {}
## Un villageois par maison, posé sur la case devant sa porte.
@export var villager_scene: PackedScene
## Distance (pixels) sous laquelle E parle à un villageois.
@export var talk_distance: float = 220.0
@export var quests: Quests
@export_group("")
@export var buildable_scenes: Array[PackedScene] = []
@export var player: Player
@export var inventory: Inventory
@export var hud: Hud
@export var ground: Ground
@export var cursor: Node2D
@export var respawn_timer: Timer
@export var autosave_timer: Timer

var _destination: Node2D
var _occupied: Dictionary[Vector2i, Node2D] = {}
var _resource_count: int = 0
var _forest_count: int = 0
## Cases des champignons lumineux : aucun arbre n'y pousse.
var _glow_cells: Dictionary[Vector2i, bool] = {}
var _build_index: int = 0
## Deux grilles de chemins : les alliés passent les portes, les ennemis non.
var _ally_paths := AStarGrid2D.new()
var _enemy_paths := AStarGrid2D.new()


func _ready() -> void:
	ground.grid_size = grid_size
	for paths: AStarGrid2D in [_ally_paths, _enemy_paths]:
		paths.region = Rect2i(Vector2i.ZERO, grid_size)
		# Pas de diagonale qui coupe le coin d'un obstacle.
		paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		paths.update()
	for x in grid_size.x:
		for y in grid_size.y:
			if ground.terrain_at(Vector2i(x, y)) == Ground.Terrain.WATER:
				_place(water_scene.instantiate(), Vector2i(x, y))
	if build_village:
		_build_village()
	inventory.changed.connect(hud.show_inventory)
	hud.trade_requested.connect(_trade)
	hud.build_selected.connect(func(index: int) -> void:
		_build_index = index
		_show_build())
	hud.place_requested.connect(_build)
	hud.interact_requested.connect(_interact)
	respawn_timer.timeout.connect(_spawn_resource)
	autosave_timer.timeout.connect(save_state)
	_load_state()
	player.health.changed.connect(hud.show_health)
	player.health.changed.connect(_eat_if_hurt)
	hud.show_health(player.health.hp, player.health.max_hp)
	player.progression.changed.connect(hud.show_progress)
	hud.show_progress(player.progression.level, player.progression.xp, player.progression.xp_needed())
	var entries: Array[Dictionary] = []
	for scene: PackedScene in buildable_scenes:
		var preview := scene.instantiate() as Building
		var sprite := preview.get_node_or_null(^"Sprite") as Sprite2D
		entries.append({"name": preview.display_name, "cost": preview.cost, "icon": sprite.texture if sprite != null else null})
		preview.free()
	hud.set_buildables(entries)
	hud.show_inventory(inventory.items)
	_show_build()
	hud.show_tool(player.harvest_power, "E sur un atelier pour améliorer")
	for i in initial_resources:
		_spawn_resource()
	_spawn_glow_mushrooms()
	_spawn_rabbits()
	_spawn_ducks()
	# Tirages en trop : une partie tombe sur des cases prises.
	for i in forest_max * 3:
		_spawn_forest()


func _process(_delta: float) -> void:
	cursor.position = Iso.cell_center(player.target_cell())
	cursor.visible = hud.build_bar.get_parent().visible
	hud.show_region(ground.is_forest(Vector2i(Iso.world_to_grid(player.position).floor())))


func describe_target(target: Node2D) -> void:
	var tip := ""
	if target is ResourceNode:
		var resource := target as ResourceNode
		tip = "Récolter  •  %s   %d/%d" % [resource.resource_id, resource._hits, resource.hits_required]
	elif target is Merchant:
		tip = "Ouvrir la boutique"
	elif target is Villager:
		tip = "Parler à la villageoise"
	elif target is Fighter:
		tip = "%s  •  %d PV  •  Clic pour engager" % [target.unit_name, target.health.hp]
		if target is AiFighter and $Combat.turn_based:
			tip += "  •  " + target.tactic_summary()
	elif target is Building:
		tip = "Utiliser  •  " + (target as Building).display_name
	hud.show_context(tip)


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_destination):
		if not player.is_walking() or Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") != Vector2.ZERO:
			_destination = null
		elif _in_reach(_destination):
			_use(_destination)
		elif _destination is Villager:
			player.walk_to(_destination.position)
	# Garde le joueur sur la carte.
	var margin := Vector2(player_clearance, player_clearance)
	var grid_position := Iso.world_to_grid(player.position)
	player.position = Iso.grid_to_world(grid_position.clamp(margin, Vector2(grid_size) - margin))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		_interact()
	elif event.is_action_pressed(&"harvest_click"):
		_click(event_position(event))
	elif event.is_action_pressed(&"demolish"):
		_demolish()
	elif event.is_action_pressed(&"build"):
		_build()
	elif event.is_action_pressed(&"build_next"):
		hud.show_builds(true)
		_build_index = (_build_index + 1) % buildable_scenes.size()
		_show_build()
	elif event.is_action_pressed(&"reset_save"):
		SaveGame.erase()
		get_tree().reload_current_scene()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_state()


func save_state() -> void:
	var buildings: Array[Dictionary] = []
	for cell: Vector2i in _occupied:
		var building := _occupied[cell] as Building
		if building != null:
			buildings.append({"x": cell.x, "y": cell.y, "scene": building.scene_file_path, "data": building.save_data()})
	var nodes: Dictionary[String, Dictionary] = {}
	for node: Node in get_tree().get_nodes_in_group(PERSIST_GROUP):
		nodes[node.name] = node.call(&"save_data")
	SaveGame.write({
		"nodes": nodes,
		"items": inventory.items,
		"tool": player.harvest_power,
		"progress": player.progression.save_data(),
		"player_x": player.position.x,
		"player_y": player.position.y,
		"buildings": buildings,
	})


## Le fichier est modifiable par le joueur : chaque valeur est vérifiée avant usage.
func _load_state() -> void:
	var data := SaveGame.read()
	if data.is_empty():
		return
	var items: Variant = data.get("items")
	if items is Dictionary:
		for id: Variant in items:
			if items[id] is float and items[id] > 0:
				inventory.items[StringName(str(id))] = int(items[id])
	if data.get("tool") is float:
		player.harvest_power = clampi(int(data["tool"]), 1, 99)
	if data.get("progress") is Dictionary:
		player.progression.load_data(data["progress"])
	if data.get("player_x") is float and data.get("player_y") is float:
		player.position = Vector2(data["player_x"], data["player_y"])
	if data.get("tool") is float:
		tool_upgraded.emit(player.harvest_power)
	var nodes: Variant = data.get("nodes")
	for node: Node in get_tree().get_nodes_in_group(PERSIST_GROUP):
		if nodes is Dictionary and nodes.get(node.name) is Dictionary:
			node.call(&"load_data", nodes[node.name])
	var buildings: Variant = data.get("buildings")
	if buildings is Array:
		for entry: Variant in buildings:
			_load_building(entry)


func _load_building(entry: Variant) -> void:
	if not (entry is Dictionary and entry.get("x") is float and entry.get("y") is float):
		return
	var cell := Vector2i(int(entry["x"]), int(entry["y"]))
	if not is_in_grid(cell) or (_occupied.has(cell) and not _is_open_water(cell)):
		return
	for scene: PackedScene in buildable_scenes:
		if scene.resource_path == entry.get("scene"):
			var building := scene.instantiate() as Building
			if building.on_water != _is_open_water(cell):
				building.free()
				return
			_add_building(building, cell)
			if entry.get("data") is Dictionary:
				building.load_data(entry["data"])
			return


func _interact() -> void:
	if hud.shop_panel.visible:
		hud.close_windows()
		return
	var cell := player.target_cell()
	var target: Node2D = _occupied.get(cell)
	if target == null:
		target = _villager_near()
	if target != null:
		_use(target)


func _use(target: Node2D) -> void:
	_destination = null
	player.stop_walking()
	if target.position != player.position:
		player.face(Iso.sector((target.position - player.position) * Vector2(1.0, 2.0)))
	if target is ResourceNode:
		_harvest(target as ResourceNode)
	elif target is Chest:
		var taken := (target as Chest).take_all(inventory)
		hud.show_toast("Coffre : %d objet(s) pris." % taken if taken > 0 else "Coffre vide.")
	elif target is Merchant:
		hud.toggle_shop(target as Merchant)
	elif target is Workbench:
		player.play_action()
		_upgrade_tool(target as Workbench)
	elif target is Building and (target as Building).is_bed:
		home_set.emit(target.position)
	elif target is Villager:
		quests.talk()


func _villager_near() -> Villager:
	for child: Node in get_children():
		if child is Villager and (child as Villager).position.distance_to(player.position) <= talk_distance:
			return child
	return null


## Marchand et maisons sur leurs cases si elles sont libres, un villageois par maison.
func _build_village() -> void:
	if _is_free(merchant_cell):
		_place(merchant_scene.instantiate(), merchant_cell)
	for cell: Vector2i in house_cells:
		if not _is_free(cell):
			continue
		_place(house_scene.instantiate(), cell)
		var villager := villager_scene.instantiate() as Node2D
		var porch := cell + Vector2i(-1, 1)
		villager.position = Iso.cell_center(porch if is_walkable(porch) else cell + Vector2i(0, 1))
		add_child(villager)
	for cell: Vector2i in village_decor:
		if _is_free(cell):
			_place(village_decor[cell].instantiate(), cell)


## Vente (selling vrai) ou achat d'une unité auprès du marchand ouvert.
func _trade(merchant: Merchant, id: StringName, selling: bool) -> void:
	var done := merchant.sell_to(inventory, id) if selling else merchant.buy_from(inventory, id)
	if done:
		Sfx.play(&"coin")
	else:
		hud.show_toast("Il te manque des pièces." if not selling else "Tu n'en as plus à vendre.")


func _harvest(resource: ResourceNode) -> void:
	player.play_action()
	var gained := resource.hit(player.harvest_power)
	if gained > 0:
		inventory.add(resource.resource_id, gained)
		player.progression.add_xp(xp_per_harvest)
		hud.show_toast("+%d %s    +%d XP" % [gained, resource.resource_id, xp_per_harvest])
		resource_harvested.emit()


func event_position(event: InputEvent) -> Vector2:
	if event is InputEventMouseButton:
		return get_canvas_transform().affine_inverse() * event.position
	return get_global_mouse_position()


## La détection sert à la fois au survol et au clic.
func interactable_at(point: Vector2) -> Node2D:
	var cell := Vector2i(Iso.world_to_grid(point).floor())
	var direct: Node2D = _occupied.get(cell)
	if _occupied.get(merchant_cell) is Merchant and point.distance_to(Iso.cell_center(merchant_cell) + Vector2.UP * 246.0) < 30.0:
		return _occupied[merchant_cell]
	if direct is Merchant and direct.position.distance_to(point) <= 48.0:
		return direct
	var closest: Node2D
	var best := click_enemy_radius
	for fighter: Fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		var distance := point.distance_to(fighter.position + Vector2.UP * 75.0)
		if fighter.team == Fighter.Team.ENEMY and fighter.health.hp > 0 and distance < best:
			best = distance
			closest = fighter
	for npc: Node2D in get_tree().get_nodes_in_group(&"villagers"):
		if point.distance_to(npc.position + Vector2.UP * 182.0) < 30.0:
			return npc
		var distance := point.distance_to(npc.position + Vector2.UP * 70.0)
		if distance < minf(best, 75.0):
			best = distance
			closest = npc
	if closest != null:
		return closest
	for candidate: Vector2i in [cell, cell + Vector2i.ONE, cell + Vector2i.ONE * 2]:
		var node: Node2D = _occupied.get(candidate)
		if node is ResourceNode or node is Merchant or node is Workbench or node is Chest or (node is Building and node.is_bed):
			var sprite := node.get_node_or_null(^"Sprite") as Sprite2D
			if candidate == cell or point.distance_to(node.position + Vector2.UP * 128.0) < 30.0 or (sprite != null and sprite.is_pixel_opaque(sprite.to_local(point))):
				return node
	return null


func _in_reach(target: Node2D) -> bool:
	if target is ResourceNode:
		return Iso.world_to_grid(target.position - player.position).length() <= click_reach
	return player.position.distance_to(target.position) <= talk_distance


func _click(world_position: Vector2) -> void:
	_destination = null
	var target := interactable_at(world_position)
	if target is Fighter:
		enemy_clicked.emit(target)
	elif target != null:
		if _in_reach(target):
			_use(target)
		else:
			_destination = target
			player.walk_to(target.position)
	elif is_in_grid(Vector2i(Iso.world_to_grid(world_position).floor())):
		player.walk_to(world_position)


func _upgrade_tool(workbench: Workbench) -> void:
	if player.harvest_power >= workbench.max_tool_level:
		hud.show_tool(player.harvest_power, "niveau maximum")
		return
	var cost := workbench.upgrade_cost(player.harvest_power)
	if inventory.spend(cost):
		player.harvest_power += 1
		player.progression.add_xp(xp_per_upgrade)
		tool_upgraded.emit(player.harvest_power)
		hud.show_tool(player.harvest_power, "amélioré")
	else:
		hud.show_tool(player.harvest_power, "il faut %s" % hud.format_items(cost))


func _demolish() -> void:
	var cell := player.target_cell()
	var building := _occupied.get(cell) as Building
	if building == null:
		return
	player.play_action()
	# Démolir rembourse le coût complet, et rend le contenu d'un coffre.
	if building is Chest:
		(building as Chest).take_all(inventory)
	for id: StringName in building.cost:
		inventory.add(id, building.cost[id])
	_vacate(cell)
	building.queue_free()
	if building is Fence:
		_link_fences(cell)
	if building.on_water:
		_place(water_scene.instantiate(), cell)


func _build() -> void:
	var cell := player.target_cell()
	var building := buildable_scenes[_build_index].instantiate() as Building
	if not (_is_open_water(cell) if building.on_water else _is_free(cell)):
		hud.show_toast("Choisis une case d’eau libre" if building.on_water else "Case occupée")
		building.free()
		return
	if not inventory.spend(building.cost):
		hud.show_toast("Matériaux requis  •  " + hud.format_items(building.cost))
		building.free()
		return
	if building is AxisBuilding:
		# Pont : en travers du courant.
		(building as AxisBuilding).set_along_y(_water_on_axis(cell) > _water_on_axis(cell, Vector2i(0, 1)))
	_add_building(building, cell)
	Sfx.play(&"build")
	building_built.emit(building)


func _eat_if_hurt(hp: int, max_hp: int) -> void:
	if hp > 0 and hp * 2 < max_hp and inventory.spend({food_id: 1} as Dictionary[StringName, int]):
		player.health.heal(food_heal)


func _run_processor(processor: Processor) -> void:
	if not inventory.spend(processor.inputs):
		return
	for id: StringName in processor.outputs:
		inventory.add(id, processor.outputs[id])
		materials_crafted.emit(processor.outputs[id])
	processor.pulse()


func _add_building(building: Building, cell: Vector2i) -> void:
	if building.on_water and _is_open_water(cell):
		_occupied[cell].queue_free()
	if building is Processor:
		(building as Processor).cycle_ready.connect(_run_processor)
	if building is Chest:
		(building as Chest).stored.connect(materials_delivered.emit)
	if building is Altar:
		(building as Altar).delivered.connect(inventory.add)
		(building as Altar).delivered.connect(func(_id: StringName, amount: int) -> void: materials_delivered.emit(amount))
	_place(building, cell)
	if building is Fence:
		_link_fences(cell)
	if building.is_bed:
		home_set.emit(building.position)


func _spawn_resource() -> void:
	_spawn_forest()
	if _resource_count >= max_resources:
		return
	var cell := Vector2i(randi_range(0, grid_size.x - 1), randi_range(0, grid_size.y - 1))
	if not _is_free(cell) or ground.is_forest(cell):
		return
	var favored := dirt_resource_scene if ground.terrain_at(cell) == Ground.Terrain.DIRT else grass_resource_scene
	var scene: PackedScene = favored if randf() < zone_bias else resource_scenes.pick_random()
	var node := scene.instantiate() as ResourceNode
	node.depleted.connect(_on_depleted.bind(cell))
	_place(node, cell)
	_resource_count += 1


## Forêt dense : sapins, et parfois un cristal (ressource rare).
func _spawn_forest() -> void:
	if forest_tree_scene == null or ground.forest_from_x < 0 or ground.forest_from_x >= grid_size.x or _forest_count >= forest_max:
		return
	var cell := Vector2i(randi_range(ground.forest_from_x, grid_size.x - 1), randi_range(0, grid_size.y - 1))
	if not _is_free(cell) or _glow_cells.has(cell):
		return
	var scene := forest_rare_scene if randf() < forest_rare_chance else forest_tree_scene
	var node := scene.instantiate() as ResourceNode
	node.depleted.connect(func() -> void:
		_vacate(cell)
		_forest_count -= 1)
	_place(node, cell)
	_forest_count += 1


## Champignons lumineux sur des cases libres de la forêt, toujours les mêmes d'une partie à l'autre.
func _spawn_glow_mushrooms() -> void:
	if glow_mushroom_scene == null or ground.forest_from_x < 0 or ground.forest_from_x >= grid_size.x:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = ground.terrain_seed
	for i in glow_mushroom_count * 4:
		if _glow_cells.size() >= glow_mushroom_count:
			return
		var cell := Vector2i(rng.randi_range(ground.forest_from_x, grid_size.x - 1), rng.randi_range(0, grid_size.y - 1))
		if not _is_free(cell) or _glow_cells.has(cell):
			continue
		var mushrooms := glow_mushroom_scene.instantiate() as Node2D
		mushrooms.position = Iso.cell_center(cell) + Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(-12.0, 12.0))
		add_child(mushrooms)
		_glow_cells[cell] = true


## Lapins sur des cases d'herbe libres, hors de la forêt.
func _spawn_rabbits() -> void:
	if rabbit_scene == null:
		return
	var meadow_end := grid_size.x if ground.forest_from_x < 0 else ground.forest_from_x
	var spawned := 0
	for i in rabbit_count * 6:
		if spawned >= rabbit_count:
			return
		var cell := Vector2i(randi_range(0, meadow_end - 1), randi_range(0, grid_size.y - 1))
		if ground.terrain_at(cell) != Ground.Terrain.GRASS or not _is_free(cell):
			continue
		var rabbit := rabbit_scene.instantiate() as Rabbit
		rabbit.player = player
		rabbit.can_stand = func(c: Vector2i) -> bool: return is_in_grid(c) and not _occupied.has(c)
		rabbit.position = Iso.cell_center(cell)
		add_child(rabbit)
		spawned += 1


## Canards sur des cases d'eau libre tirées au hasard, un par case au plus.
func _spawn_ducks() -> void:
	if duck_scene == null:
		return
	var waters: Array = _occupied.keys().filter(_is_open_water)
	waters.shuffle()
	for cell: Vector2i in waters.slice(0, duck_count):
		var duck := duck_scene.instantiate() as Duck
		duck.player = player
		duck.can_swim = _is_open_water
		duck.position = Iso.cell_center(cell)
		add_child(duck)


func _on_depleted(cell: Vector2i) -> void:
	_vacate(cell)
	_resource_count -= 1


func _show_build() -> void:
	hud.select_build(_build_index)


func _place(node: Node2D, cell: Vector2i) -> void:
	node.position = Iso.cell_center(cell)
	add_child(node)
	_occupied[cell] = node
	_refresh_paths(cell)


func _vacate(cell: Vector2i) -> void:
	_occupied.erase(cell)
	_refresh_paths(cell)


func _refresh_paths(cell: Vector2i) -> void:
	var building := building_at(cell)
	_enemy_paths.set_point_solid(cell, _occupied.has(cell) and not (building != null and building.open_to_all))
	_ally_paths.set_point_solid(cell, _occupied.has(cell) and not (building != null and building.walkable))


## Le plan de la vallée et les rencontres utilisent les mêmes obstacles que le joueur.
func route_to(goal: Vector2i) -> Array[Vector2i]:
	var start := Vector2i(Iso.world_to_grid(player.position).floor())
	if not is_in_grid(start) or not is_in_grid(goal):
		return []
	return _ally_paths.get_id_path(start, goal)


func travel_to(route: Array[Vector2i]) -> void:
	_destination = null
	player.follow_path(route)


## Prochaine case du plus court chemin, ou la case de départ s'il n'y en a pas.
## Si l'arrivée est bloquée (ressource, bâtiment), le chemin mène au plus près.
func next_cell(start: Vector2i, goal: Vector2i, through_doors: bool) -> Vector2i:
	var paths := _ally_paths if through_doors else _enemy_paths
	if not is_in_grid(start) or not is_in_grid(goal):
		return start
	var path := paths.get_id_path(start, goal, true)
	return path[1] if path.size() > 1 else start


## Point vers lequel marcher pour rejoindre la cible en contournant les obstacles.
## shortcut: chemin recalculé à chaque appel, à mettre en cache si les unités se comptent par dizaines.
func next_waypoint(from: Vector2, to: Vector2, through_doors: bool) -> Vector2:
	var start := Vector2i(Iso.world_to_grid(from).floor())
	var next := next_cell(start, Vector2i(Iso.world_to_grid(to).floor()), through_doors)
	return to if next == start else Iso.cell_center(next)


## Met le butin d'un ennemi vaincu dans le sac.
func grant_loot(items: Dictionary[StringName, int]) -> void:
	for id: StringName in items:
		inventory.add(id, items[id])
	loot_granted.emit(items)
	hud.show_toast("Butin : " + hud.format_items(items))


## Appelé par le combat quand une créature est capturée.
func report_capture() -> void:
	creature_captured.emit()


## Multiplicateur de vitesse de la case sous ce point (chemin).
func speed_at(world_position: Vector2) -> float:
	var building := building_at(Vector2i(Iso.world_to_grid(world_position).floor()))
	return building.speed_bonus if building != null else 1.0


func is_in_grid(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, grid_size).has_point(cell)


func building_at(cell: Vector2i) -> Building:
	return _occupied.get(cell) as Building


## Case où un combattant peut se tenir : libre, ou occupée par une porte.
func is_walkable(cell: Vector2i) -> bool:
	var building := building_at(cell)
	return is_in_grid(cell) and (not _occupied.has(cell) or (building != null and building.walkable))


## Case d'eau sans pont : un pont peut s'y poser.
func _is_open_water(cell: Vector2i) -> bool:
	return is_in_grid(cell) and _occupied.has(cell) and _occupied[cell].scene_file_path == water_scene.resource_path


## Cases d'eau libre voisines de la case selon un axe (0 à 2) : le pont enjambe l'axe le moins mouillé.
func _water_on_axis(cell: Vector2i, axis: Vector2i = Vector2i(1, 0)) -> int:
	return int(_is_open_water(cell + axis)) + int(_is_open_water(cell - axis))


## Relie la clôture de la case et ses voisines : chacune montre un bras vers chaque clôture voisine.
func _link_fences(cell: Vector2i) -> void:
	for target: Vector2i in [cell] + Fence.ARM_DIRS.map(func(d: Vector2i) -> Vector2i: return cell + d):
		var fence := building_at(target) as Fence
		if fence == null:
			continue
		var neighbours: Array[Vector2i] = []
		for d: Vector2i in Fence.ARM_DIRS:
			if building_at(target + d) is Fence:
				neighbours.append(d)
		fence.link(neighbours)


func _is_free(cell: Vector2i) -> bool:
	var footprint := Rect2(Vector2(cell), Vector2.ONE).grow(player_clearance)
	return is_in_grid(cell) and not _occupied.has(cell) and not footprint.has_point(Iso.world_to_grid(player.position))
