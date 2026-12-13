extends SceneTree
## Test de la boucle : construire, démolir, récolter, automatiser.
## godot --headless --path . --script res://tests/smoke_test.gd

var _failed: bool = false


func _initialize() -> void:
	# Une erreur de script interrompt ce test sans quitter : ce délai évite le blocage.
	create_timer(60.0).timeout.connect(func() -> void:
		printerr("ÉCHEC : délai dépassé")
		quit(1))
	# Les tests ne touchent jamais les vraies sauvegardes du joueur.
	SaveGame.slot_base = "user://test_save"
	Settings.path = "user://test_settings.cfg"
	SaveGame.path = "user://test_save.json"
	SaveGame.erase()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.build_village = false
	main.get_node("Combat").turn_based = false
	main.initial_resources = 0
	# Forêt testée à part : ses arbres occuperaient les cases des autres tests.
	main.get_node("Ground").forest_from_x = -1
	main.get_node("Ground").water_level = -2.0
	root.add_child(main)
	await process_frame
	var inv: Inventory = main.inventory
	# Le tutoriel est testé à part : ses récompenses fausseraient les comptes d'inventaire.
	var tutorial: Tutorial = main.get_node("Tutorial")
	tutorial.achievements.changed.disconnect(tutorial.queue_update)
	var cell: Vector2i = main.player.target_cell()

	main._build()
	_check(main._occupied.is_empty(), "pas de construction sans matériaux")

	inv.add(&"bois", 10)
	main._build()
	_check(main._occupied.has(cell) and inv.items[&"bois"] == 8, "le mur coûte 2 bois")
	main._build()
	_check(inv.items[&"bois"] == 8, "pas de construction sur une case occupée")
	main._interact()
	_check(main._occupied.has(cell), "E ne démolit pas")
	main._demolish()
	_check(not main._occupied.has(cell) and inv.items[&"bois"] == 10, "démolir rembourse")
	# Pont : seulement sur l'eau, praticable, démoli il rend l'eau.
	main._build_index = 14
	inv.add(&"planche", 6)
	main._build()
	_check(not main._occupied.has(cell) and inv.items[&"planche"] == 6, "pas de pont sur la terre ferme")
	main._place(main.water_scene.instantiate(), cell)
	_check(not main.is_walkable(cell), "l'eau bloque le passage")
	# Courant selon l'axe x de la grille : le pont doit l'enjamber selon y.
	for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
		main._place(main.water_scene.instantiate(), cell + side)
	main._build()
	await process_frame
	var bridge := main.building_at(cell) as AxisBuilding
	_check(bridge.along_y and bridge.get_node("Sprite").texture == bridge.texture_along_y and bridge.save_data() == {"along_y": true}, "le pont se tourne en travers du courant")
	for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
		main._occupied[cell + side].free()
		main._vacate(cell + side)
	_check(main.building_at(cell) != null and main.building_at(cell).on_water and main.is_walkable(cell) and inv.items[&"planche"] == 0 and main.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Water")).is_empty(), "le pont remplace l'eau et se traverse")
	main._demolish()
	await process_frame
	_check(main._is_open_water(cell) and not main.is_walkable(cell) and inv.items[&"planche"] == 6, "démolir le pont rend l'eau")
	main._occupied[cell].free()
	main._vacate(cell)
	inv.spend({&"planche": 6} as Dictionary[StringName, int])
	# Clôture : bloque le passage, et chaque clôture tend un bras vers ses voisines (angle ici).
	main._build_index = 15
	var below := cell + Vector2i(0, 1)
	var right := cell + Vector2i(1, 0)
	_check(main._is_free(below) and main._is_free(right), "cases libres pour les clôtures voisines")
	main._add_building(main.buildable_scenes[15].instantiate(), below)
	var lone := main.building_at(below) as Fence
	_check(lone.get_node("Arm0").visible and lone.get_node("Arm2").visible and not lone.get_node("Arm3").visible, "une clôture seule est droite")
	main._add_building(main.buildable_scenes[15].instantiate(), right)
	inv.add(&"bois", 1)
	main._build()
	var corner := main.building_at(cell) as Fence
	var arms: Array = range(4).map(func(i: int) -> bool: return corner.get_node("Arm%d" % i).visible)
	_check(corner != null and arms == [true, false, false, true] and lone.get_node("Arm1").visible and not lone.get_node("Arm0").visible and not main.is_walkable(cell) and inv.items[&"bois"] == 10, "la clôture bloque et fait l'angle avec ses voisines")
	main._demolish()
	_check(not lone.get_node("Arm1").visible and lone.get_node("Arm0").visible, "démolir une clôture redresse sa voisine")
	for c: Vector2i in [below, right]:
		main.building_at(c).free()
		main._vacate(c)
	inv.spend({&"bois": 1} as Dictionary[StringName, int])
	main._build_index = 0

	# Craft : l'atelier améliore l'outil.
	inv.add(&"pierre", 4)
	main._build_index = 1
	main._build()
	main._interact()
	_check(main.player.harvest_power == 1, "pas d'amélioration sans matériaux")
	inv.add(&"bois", 4)
	inv.add(&"pierre", 2)
	main._interact()
	_check(main.player.harvest_power == 2 and inv.items[&"bois"] == 4 and inv.items[&"pierre"] == 0, "l'atelier améliore l'outil")
	main._demolish()
	var strong: ResourceNode = (load("res://scenes/stone_ruin.tscn") as PackedScene).instantiate()
	main._place(strong, cell)
	main._interact()
	_check(strong._hits == 2, "l'outil amélioré frappe plus fort")
	_check(strong.get_parent().get_child(-1) is CPUParticles2D, "un coup projette des éclats")
	_check(Sfx.last_played == &"stone", "frapper un rocher fait un bruit de pierre")
	main._vacate(cell)
	strong.free()
	inv.items.clear()

	while main._resource_count == 0:
		main._spawn_resource()
	var node: ResourceNode = main._occupied.values()[0]
	var before: int = inv.items.get(node.resource_id, 0)
	main.player.facing = Vector2i.ZERO
	main.player.position = node.position
	main.player.harvest_power = 1
	for i in node.hits_required:
		main._interact()
	main.player.facing = Iso.GRID_DIRS[2]
	main.player.position = Iso.cell_center(cell - Iso.GRID_DIRS[2])
	_check(inv.items[node.resource_id] == before + node.yield_amount, "la récolte donne les matériaux")
	_check(main._occupied.is_empty() and main._resource_count == 0, "la case récoltée est libérée")

	# Automatisation : l'invocation de l'autel récolte seule.
	inv.add(&"bois", 10)
	inv.add(&"pierre", 10)
	main._build_index = 2
	main._build()
	await process_frame
	var summon: Summon = main._occupied[cell].summon
	while main._resource_count == 0:
		main._spawn_resource()
	var total_before: int = inv.items.get(&"bois", 0) + inv.items.get(&"pierre", 0)
	for i in 2000:
		summon._process(0.1)
	_check(inv.items.get(&"bois", 0) + inv.items.get(&"pierre", 0) > total_before, "l'invocation récolte seule")
	_check(main._resource_count == 0, "l'invocation libère la case récoltée")

	# Transport : l'invocation livre au dépôt le plus proche, ici un coffre lointain.
	inv.add(&"bois", 4)
	main._build_index = 3
	main.player.position = Iso.cell_center(Vector2i(2, 2))
	main._build()
	var chest: Node2D = main._occupied[main.player.target_cell()]
	summon.position = chest.position + Vector2(400, 0)
	summon._carried = {&"pierre": 4} as Dictionary[StringName, int]
	summon._carried_count = 4
	var stone_before: int = inv.items.get(&"pierre", 0)
	summon._process(0.1)
	_check(inv.items.get(&"pierre", 0) == stone_before, "pas de livraison à distance")
	for i in 200:
		summon._process(0.1)
	_check(inv.items.get(&"pierre", 0) == stone_before and (chest as Chest).contents.get(&"pierre") == 4, "l'invocation livre dans le coffre, pas dans le sac")
	var chest_save: Dictionary = JSON.parse_string(JSON.stringify((chest as Chest).save_data()))
	main._interact()
	_check(inv.items.get(&"pierre", 0) == stone_before + 4 and (chest as Chest).contents.is_empty(), "E sur le coffre le vide dans le sac")
	var reloaded_chest := Chest.new()
	reloaded_chest.load_data(chest_save)
	reloaded_chest.load_data({"contents": {"dragon": 3.0, "bois": "x"}})
	_check(reloaded_chest.contents.size() == 1 and reloaded_chest.contents.get(&"pierre") == 4, "le contenu du coffre est sauvegardé, les valeurs invalides ignorées")
	reloaded_chest.free()
	# Transporteuse : vide le coffre et rapporte à son autel, qui verse dans le sac.
	(chest as Chest).store(&"bois", 3)
	var carrier_altar: Altar = (load("res://scenes/carrier_altar.tscn") as PackedScene).instantiate()
	main._add_building(carrier_altar, Vector2i(6, 2))
	await process_frame
	var hauler := carrier_altar.summon as Carrier
	var wood_before: int = inv.items.get(&"bois", 0)
	for i in 300:
		hauler._process(0.1)
	_check(hauler != null and (chest as Chest).contents.is_empty() and inv.items.get(&"bois", 0) == wood_before + 3, "la transporteuse vide le coffre dans le sac")
	main._vacate(Vector2i(6, 2))
	carrier_altar.free()
	_check(summon.position.distance_to(chest.position) <= summon.work_range, "elle livre au dépôt le plus proche")
	main.player.position = Iso.cell_center(cell - Iso.GRID_DIRS[2])

	main._demolish()
	await process_frame
	_check(not is_instance_valid(summon), "démolir l'autel retire l'invocation")
	_check(Iso.world_to_grid(Iso.cell_center(Vector2i(3, 7))).is_equal_approx(Vector2(3.5, 7.5)), "conversion grille-monde")

	# Combat en temps réel.
	var combat: Combat = main.get_node("Combat")
	var hero: Player = main.player
	var enemy: AiFighter = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	enemy.position = hero.position + Vector2(600, 0)
	main.add_child(enemy)
	_check(combat.enemies() == [enemy], "l'ennemi est compté")
	var start_x: float = enemy.position.x
	enemy._physics_process(0.1)
	_check(hero.health.hp == hero.health.max_hp, "pas de coup hors de portée")
	enemy.position = hero.position + Vector2(100, 0)
	enemy._physics_process(0.1)
	_check(hero.health.hp == hero.health.max_hp - enemy.attack_damage, "l'ennemi frappe à portée")
	enemy._physics_process(0.1)
	_check(hero.health.hp == hero.health.max_hp - enemy.attack_damage, "le délai entre deux coups est respecté")
	hero.strike(enemy)
	_check(enemy.health.hp == enemy.health.max_hp - hero.attack_damage, "le joueur blesse l'ennemi")
	var number := enemy.get_parent().get_child(-1) as Label
	_check(number != null and number.text == str(hero.attack_damage), "un chiffre de dégâts apparaît")
	_check(enemy.sprite.self_modulate != Color.WHITE, "l'ennemi blessé clignote")
	_check(Sfx.last_played == &"hit", "un coup porté s'entend")
	enemy.health.damage(999)
	await process_frame
	_check(not is_instance_valid(enemy) and combat.enemies().is_empty(), "l'ennemi vaincu disparaît")
	hero.position += Vector2(500, 0)
	hero.health.damage(999)
	_check(hero.position == combat.home and hero.health.hp == hero.health.max_hp, "vaincu, le joueur revient à la maison")
	# Gardien : l'autel du gardien invoque un combattant allié.
	inv.add(&"planche", 6)
	inv.add(&"brique", 6)
	hero.position = Iso.cell_center(Vector2i(20, 20))
	main._build_index = 4
	main._build()
	await process_frame
	var guardian: AiFighter = main._occupied[hero.target_cell()].summon
	enemy = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	enemy.position = guardian.position + Vector2(100, 0)
	main.add_child(enemy)
	hero.position = Iso.cell_center(Vector2i(2, 2))
	guardian._physics_process(0.1)
	_check(enemy.health.hp == enemy.health.max_hp - guardian.attack_damage, "le gardien attaque seul")
	enemy.free()
	hero.position = Iso.cell_center(Vector2i(20, 20))
	main._demolish()
	hero.face(2)
	hero.position = Iso.cell_center(cell - Iso.GRID_DIRS[2])
	inv.items.clear()

	# Combat au tour par tour.
	var battle: TurnBattle = combat.get_node("TurnBattle")
	battle.step_duration = 0.01
	var hero_cell := Vector2i(10, 10)
	hero.position = Iso.cell_center(hero_cell)
	enemy = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	enemy.position = Iso.cell_center(hero_cell + Vector2i(2, 0)) + Vector2(20, 10)
	main.add_child(enemy)
	combat.turn_based = true
	combat._physics_process(0.1)
	_check(battle.active and paused, "un ennemi proche lance le combat au tour par tour")
	_check(enemy.position == Iso.cell_center(hero_cell + Vector2i(2, 0)), "les combattants sont alignés sur la grille")
	battle._attack()
	_check(enemy.health.hp == enemy.health.max_hp, "pas d'attaque sans adversaire adjacent")
	await battle._move_player(Vector2i(1, 0))
	_check(hero.position == Iso.cell_center(hero_cell + Vector2i(1, 0)) and battle._moves_left == battle.move_points - 1, "un pas coûte 1 PM")
	await battle._move_player(Vector2i(1, 0))
	_check(battle._moves_left == battle.move_points - 1, "pas de déplacement sur une case occupée")
	battle._attack()
	battle._attack()
	_check(enemy.health.hp == enemy.health.max_hp - 2 * hero.attack_damage and battle._actions_left == 0, "deux attaques vident les PA")
	battle._attack()
	_check(enemy.health.hp == enemy.health.max_hp - 2 * hero.attack_damage, "pas d'attaque sans PA")
	var hp_before: int = hero.health.hp
	battle._end_turn()
	await create_timer(0.05).timeout
	while battle.active and not battle._player_turn:
		await process_frame
	_check(hero.health.hp == hp_before - 2 * enemy.attack_damage, "l'adversaire joue son tour")
	battle._attack()
	await process_frame
	await process_frame
	_check(not battle.active and not paused and not is_instance_valid(enemy), "le combat finit quand l'adversaire est vaincu")
	combat.turn_based = false
	hero.health.restore()
	hero.face(2)
	hero.position = Iso.cell_center(cell - Iso.GRID_DIRS[2])

	# Progression : XP, niveaux, niveau maximum.
	var progress: Progression = hero.progression
	progress.level = 1
	progress.xp = 0
	progress.add_xp(0)
	var base_damage: int = hero.attack_damage
	var base_hp: int = hero.health.max_hp
	progress.add_xp(progress.xp_base + 3)
	_check(progress.level == 2 and progress.xp == 3, "l'XP fait monter de niveau")
	_check(hero.attack_damage == base_damage + hero.damage_per_level and hero.health.max_hp == base_hp + hero.hp_per_level, "le niveau augmente dégâts et PV")
	progress.add_xp(1000000)
	_check(progress.level == progress.max_level and progress.xp == 0, "le niveau est plafonné")
	progress.level = 4
	progress.xp = 7
	progress.add_xp(0)
	enemy = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	main.add_child(enemy)
	enemy.health.damage(enemy.health.max_hp - 1)
	hero.strike(enemy)
	_check(progress.xp == 7 + enemy.xp_reward, "vaincre un ennemi donne de l'XP")
	await process_frame
	hero.face(2)
	progress.xp = 7
	summon = (load("res://scenes/summon.tscn") as PackedScene).instantiate()
	main.add_child(summon)
	var slow: float = summon.hit_interval
	summon.progression.add_xp(1000)
	_check(summon.progression.level == summon.progression.max_level and summon.hit_interval < slow and summon.carry_capacity > 4, "l'invocation progresse en livrant")
	summon.free()

	# Habitat : pièce fermée, porte, lit, confort.
	var shelter: Shelter = main.get_node("Shelter")
	var scenes: Array[PackedScene] = main.buildable_scenes
	var room := Rect2i(5, 5, 4, 3)
	for x in range(room.position.x, room.end.x):
		for y in range(room.position.y, room.end.y):
			var inside: bool = room.grow(-1).has_point(Vector2i(x, y))
			if not inside:
				main._add_building(scenes[5 if Vector2i(x, y) == Vector2i(5, 6) else 0].instantiate(), Vector2i(x, y))
	_check(shelter.room_comfort(Vector2i(6, 6)) == shelter.base_comfort, "une pièce fermée par murs et porte abrite")
	_check(shelter.room_comfort(Vector2i(5, 6)) == -1 and shelter.room_comfort(Vector2i(12, 12)) == -1, "la porte et l'extérieur n'abritent pas")
	_check(main.is_walkable(Vector2i(5, 6)) and not main.is_walkable(Vector2i(5, 5)), "la porte laisse passer, le mur non")
	main._add_building(scenes[6].instantiate(), Vector2i(7, 6))
	_check(shelter.room_comfort(Vector2i(6, 6)) == shelter.base_comfort + 3, "le lit ajoute du confort")
	_check(combat.home == Iso.cell_center(Vector2i(7, 6)), "le lit devient le point de retour")
	hero.position = Iso.cell_center(Vector2i(6, 6))
	var outdoor_regen: float = hero.health.regen_per_second
	shelter.update()
	_check(hero.health.regen_per_second == outdoor_regen + 4 * shelter.regen_per_comfort, "le confort accélère la régénération")
	var side_wall: Building = main.building_at(Vector2i(8, 6))
	var corner_wall: Building = main.building_at(Vector2i(8, 7))
	_check(is_equal_approx(side_wall.modulate.a, shelter.wall_alpha) and is_equal_approx(corner_wall.modulate.a, shelter.wall_alpha), "les murs de la pièce occupée deviennent transparents")
	main._occupied[Vector2i(6, 5)].free()
	main._vacate(Vector2i(6, 5))
	shelter.update()
	_check(side_wall.modulate.a == 1.0 and corner_wall.modulate.a == 1.0, "les murs redeviennent opaques quand la pièce s'ouvre")
	_check(shelter.room_comfort(Vector2i(6, 6)) == -1, "un mur en moins ouvre la pièce")
	for wall_cell: Vector2i in main._occupied.keys():
		main._occupied[wall_cell].free()
		main._vacate(wall_cell)
	shelter.update()
	hero.face(2)
	hero.position = Iso.cell_center(cell - Iso.GRID_DIRS[2])
	inv.items.clear()

	# Production automatique : scierie, champ, nourriture.
	var sawmill: Processor = scenes[7].instantiate()
	main._add_building(sawmill, Vector2i(3, 3))
	sawmill._process(sawmill.interval)
	_check(inv.items.get(&"planche", 0) == 0, "pas de production sans matériaux")
	inv.add(&"bois", 5)
	sawmill._process(sawmill.interval)
	sawmill._process(sawmill.interval / 2.0)
	_check(inv.items[&"bois"] == 3 and inv.items[&"planche"] == 1, "la scierie transforme le bois en planches")
	var field: Processor = scenes[9].instantiate()
	main._add_building(field, Vector2i(3, 4))
	field._process(field.interval)
	field._process(field.interval)
	_check(inv.items.get(&"maïs", 0) == 2, "le champ produit seul")
	var gemcutter: Processor = scenes[13].instantiate()
	main._add_building(gemcutter, Vector2i(3, 5))
	inv.add(&"cristal", 3)
	gemcutter._process(gemcutter.interval)
	var cut: Dictionary = Items.get_item(&"amulette_cristal")
	_check(inv.items[&"cristal"] == 1 and inv.items[&"amulette_cristal"] == 1 and cut["slot"] == &"bijou" and cut["attack"] > Items.get_item(&"amulette")["attack"] and ResourceLoader.exists(cut["icon"]), "la taille du cristal change deux cristaux en amulette")
	hero.health.damage(hero.health.max_hp / 2 + 1)
	_check(inv.items[&"maïs"] == 1 and hero.health.hp == hero.health.max_hp - hero.health.max_hp / 2 - 1 + main.food_heal, "le joueur blessé mange seul")
	hero.health.restore()
	for crafted_cell: Vector2i in [Vector2i(3, 3), Vector2i(3, 4)]:
		main._occupied[crafted_cell].free()
		main._vacate(crafted_cell)
	inv.items.clear()

	# Récolte au clic.
	var clicked: ResourceNode = (load("res://scenes/stone_ruin.tscn") as PackedScene).instantiate()
	var click_cell := Vector2i(Iso.world_to_grid(hero.position).floor()) + Vector2i(2, 0)
	clicked.depleted.connect(main._on_depleted.bind(click_cell))
	main._place(clicked, click_cell)
	main._resource_count += 1
	hero.harvest_power = 1
	main._click(Iso.cell_center(click_cell))
	_check(clicked._hits == 1, "un clic sur la ressource la récolte")
	main._click(Iso.cell_center(click_cell) - Vector2(0, 128))
	_check(clicked._hits == 2, "un clic sur le haut du sprite compte aussi")
	main._click(Iso.cell_center(click_cell + Vector2i(3, 3)))
	_check(clicked._hits == 2 and hero.is_walking(), "un clic ailleurs ne récolte rien et fait marcher")
	hero.stop_walking()
	hero.position = Iso.cell_center(click_cell + Vector2i(6, 0))
	main._click(Iso.cell_center(click_cell))
	_check(clicked._hits == 2 and hero.is_walking(), "un clic sur une ressource lointaine fait approcher")
	for i in 240:
		await physics_frame
	var walked: Vector2 = Iso.world_to_grid(clicked.position) - Iso.world_to_grid(hero.position)
	_check(not hero.is_walking() and walked.length() <= main.click_reach, "le joueur s'arrête à portée de la ressource cliquée")
	hero.position = Iso.cell_center(click_cell - Vector2i(1, 0))
	for i in clicked.hits_required:
		main._click(Iso.cell_center(click_cell))
	_check(inv.items.get(&"pierre", 0) == clicked.yield_amount and not main._occupied.has(click_cell), "la récolte au clic donne les matériaux")
	hero.progression.xp = 7
	hero.face(2)
	hero.position = Iso.cell_center(cell - Iso.GRID_DIRS[2])
	inv.items.clear()

	# Pathfinding : contourner un mur, passer une porte selon le camp.
	for wall_y: int in [9, 10, 11]:
		main._add_building(scenes[0].instantiate(), Vector2i(10, wall_y))
	var detour: Vector2i = main.next_cell(Vector2i(9, 10), Vector2i(11, 10), true)
	_check(detour != Vector2i(9, 10) and not main._occupied.has(detour), "le chemin contourne le mur")
	_check(main.next_cell(Vector2i(9, 10), Vector2i(10, 10), true) == Vector2i(9, 10), "à côté d'une cible bloquée, on est arrivé")
	_check(main.next_waypoint(Iso.cell_center(Vector2i(9, 10)), Iso.cell_center(Vector2i(11, 10)), true) == Iso.cell_center(detour), "le point de passage suit le chemin")
	main._occupied[Vector2i(10, 10)].free()
	main._vacate(Vector2i(10, 10))
	main._add_building(scenes[5].instantiate(), Vector2i(10, 10))
	_check(main.next_cell(Vector2i(9, 10), Vector2i(11, 10), true) == Vector2i(10, 10), "un allié passe par la porte")
	_check(main.next_cell(Vector2i(9, 10), Vector2i(11, 10), false) != Vector2i(10, 10), "un ennemi évite la porte")
	var walker: Summon = (load("res://scenes/summon.tscn") as PackedScene).instantiate()
	walker.position = Iso.cell_center(Vector2i(9, 9))
	main.add_child(walker)
	var crossed_wall := false
	for i in 400:
		walker._reach(Iso.cell_center(Vector2i(11, 9)), 0.05)
		var at := Vector2i(Iso.world_to_grid(walker.position).floor())
		crossed_wall = crossed_wall or at == Vector2i(10, 9) or at == Vector2i(10, 11)
	_check(not crossed_wall and walker.position.distance_to(Iso.cell_center(Vector2i(11, 9))) <= walker.work_range, "l'invocation contourne le mur pour arriver")
	walker.free()
	for wall_y: int in [9, 10, 11]:
		main._occupied[Vector2i(10, wall_y)].free()
		main._vacate(Vector2i(10, wall_y))

	# Succès.
	var achievements: Achievements = main.get_node("Achievements")
	_check(achievements.stats.get(&"harvests", 0) >= 1 and achievements.stats.get(&"builds", 0) >= 4, "le jeu alimente les compteurs de succès")
	_check(achievements.stats.get(&"kills", 0) >= 2 and achievements.stats.get(&"summons", 0) >= 1 and achievements.stats.get(&"tool", 0) == 2, "combats, invocations et outil sont comptés")
	var toasts: Array[String] = []
	achievements.unlocked.connect(toasts.append)
	achievements.stats[&"harvests"] = 48
	achievements.add(&"harvests", 1)
	_check(toasts.is_empty(), "pas de succès avant l'objectif")
	achievements.add(&"harvests", 5)
	achievements.add(&"harvests", 5)
	_check(toasts == ["Succès : Récolteur acharné"], "un succès se débloque une seule fois")

	# Fenêtre d'inventaire : une case par sorte d'objet, les autres vides.
	var hud: Hud = main.hud
	inv.items.clear()
	inv.add(&"bois", 7)
	inv.add(&"maïs", 2)
	var slots := hud.inventory_grid.get_children()
	_check(slots.size() == hud.inventory_slots and (slots[0] as ItemSlot).item_id == &"bois" and (slots[0] as ItemSlot).count_label.text == "7", "le sac montre les objets dans ses cases")
	_check((slots[1] as ItemSlot).tooltip_text.begins_with("Maïs") and (slots[2] as ItemSlot).item_id == &"", "fiche au survol et cases vides")
	_check((slots[0] as ItemSlot).icon.texture != null and (slots[2] as ItemSlot).icon.visible == false, "la case montre l'icône de l'objet")
	_check(Items.DATA.keys().all(func(id: StringName) -> bool: return load(Items.DATA[id]["icon"]) is Texture2D), "chaque objet a une icône")
	inv.spend({&"bois": 7} as Dictionary[StringName, int])
	_check((slots[0] as ItemSlot).item_id == &"maïs", "un objet épuisé libère sa case")

	# Tutoriel : objectif courant, récompense unique.
	var saved_stats: Dictionary[StringName, int] = achievements.stats.duplicate()
	achievements.stats.clear()
	inv.items.clear()
	tutorial.update()
	_check(tutorial.current_step() == 0 and inv.items.is_empty(), "le tutoriel commence au premier objectif sans récompense")
	achievements.stats[&"harvests"] = 3
	tutorial.update()
	tutorial.update()
	_check(tutorial.current_step() == 1 and inv.items.get(&"bois", 0) == 6, "un objectif atteint récompense une seule fois")
	achievements.stats[&"tool"] = 2
	tutorial.update()
	_check(tutorial.current_step() == 1 and inv.items.get(&"bois", 0) == 6, "un objectif fait en avance attend son tour")
	achievements.stats.merge(saved_stats, true)
	tutorial.update()
	_check(tutorial._rewarded == tutorial.current_step() and tutorial._rewarded >= 4, "les objectifs déjà remplis sont passés d'un coup")
	combat.turn_based = true

	# Sauvegarde : inventaire, outil, position et bâtiments reviennent au chargement.
	inv.items.clear()
	inv.add(&"bois", 30)
	inv.add(&"pierre", 20)
	main._build_index = 2
	main._build()
	main.player.harvest_power = 3
	main._occupied[cell].summon.progression.add_xp(25)
	var saved_position: Vector2 = main.player.position
	main.save_state()
	main.free()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.build_village = false
	main.get_node("Combat").turn_based = false
	main.initial_resources = 0
	# Forêt testée à part : ses arbres occuperaient les cases des autres tests.
	main.get_node("Ground").forest_from_x = -1
	main.get_node("Ground").water_level = -2.0
	root.add_child(main)
	await process_frame
	_check(main._occupied.get(cell) is Altar, "les bâtiments sont rechargés")
	_check(main.inventory.items.get(&"bois") == 22 and main.inventory.items.get(&"pierre") == 14, "l'inventaire est rechargé")
	_check(main.player.progression.level == 4 and main.player.progression.xp == 7, "le niveau du joueur est rechargé")
	_check(main._occupied[cell].summon.progression.level == 2 and main._occupied[cell].summon.progression.xp == 15, "le niveau de l'invocation est rechargé")
	_check(main.get_node("Tutorial")._rewarded == main.get_node("Tutorial").current_step(), "le tutoriel rechargé ne redonne pas de récompense")
	_check(main.get_node("Achievements").stats.get(&"harvests") == 59 and main.get_node("Combat").turn_based, "succès et mode de combat rechargés")
	main.get_node("Combat").turn_based = false
	_check(main.player.harvest_power == 3 and main.player.position.is_equal_approx(saved_position), "outil et position rechargés")
	var corrupt := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	corrupt.store_string('{"items": {"bois": "x"}, "tool": [], "buildings": [3, {"x": 999, "y": 0, "scene": "res://scenes/wall.tscn"}, {"x": 1, "y": 1, "scene": "res://scenes/player.tscn"}]}')
	# Fermer avant la relecture : sinon le jeu lit un fichier encore vide.
	corrupt.close()
	main.free()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.build_village = false
	main.get_node("Combat").turn_based = false
	main.initial_resources = 0
	# Forêt testée à part : ses arbres occuperaient les cases des autres tests.
	main.get_node("Ground").forest_from_x = -1
	main.get_node("Ground").water_level = -2.0
	root.add_child(main)
	await process_frame
	_check(main._occupied.is_empty() and main.inventory.items.is_empty() and main.player.harvest_power == 1, "une sauvegarde corrompue est ignorée")

	# Terrains : eau infranchissable, départ et bords au sec, ressources par zone.
	SaveGame.erase()
	main.free()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.build_village = false
	main.get_node("Combat").turn_based = false
	main.initial_resources = 0
	# Forêt testée à part : ses arbres occuperaient les cases des autres tests.
	main.get_node("Ground").forest_from_x = -1
	main.zone_bias = 1.0
	root.add_child(main)
	await process_frame
	var ground: Ground = main.ground
	var water_cells: Array[Vector2i] = []
	var dirt_cells: Array[Vector2i] = []
	var edge_water := false
	for x in main.grid_size.x:
		for y in main.grid_size.y:
			var terrain := ground.terrain_at(Vector2i(x, y))
			if terrain == Ground.Terrain.WATER:
				water_cells.append(Vector2i(x, y))
				edge_water = edge_water or x == 0 or y == 0 or x == main.grid_size.x - 1 or y == main.grid_size.y - 1
			elif terrain == Ground.Terrain.DIRT:
				dirt_cells.append(Vector2i(x, y))
	_check(water_cells.size() >= 10 and dirt_cells.size() >= 10 and not edge_water, "la carte a de l'eau et de la terre, bords au sec")
	_check(ground.terrain_at(main.grid_size / 2) != Ground.Terrain.WATER, "le départ du joueur est au sec")
	_check(not main.is_walkable(water_cells[0]) and not main._is_free(water_cells[0]) and main._occupied.size() == water_cells.size(), "l'eau bloque la marche et la construction")
	_check(main.next_cell(water_cells[0] + Vector2i(-1, 0), water_cells[0], true) != water_cells[0] or main._occupied.has(water_cells[0] + Vector2i(-1, 0)), "les chemins évitent l'eau")
	for i in 400:
		main._spawn_resource()
	var matching := true
	for spawned: Vector2i in main._occupied:
		var grown := main._occupied[spawned] as ResourceNode
		if grown != null:
			matching = matching and (grown.resource_id == &"pierre") == (ground.terrain_at(spawned) == Ground.Terrain.DIRT)
	_check(main._resource_count > 20 and matching, "la pierre pousse sur la terre, le bois sur l'herbe")
	# La suite a besoin d'un terrain dégagé : les ressources tirées au hasard gêneraient.
	main.respawn_timer.stop()
	for spawned: Vector2i in main._occupied.keys():
		if main._occupied[spawned] is ResourceNode:
			main._occupied[spawned].free()
			main._vacate(spawned)
	main._resource_count = 0

	# Rues : chemin praticable par tous, marche plus rapide.
	var road_cell: Vector2i = main.grid_size / 2 + Vector2i(2, 0)
	var road: Building = main.buildable_scenes[10].instantiate()
	main._add_building(road, road_cell)
	_check(main.is_walkable(road_cell) and not main._is_free(road_cell), "un chemin se traverse mais occupe sa case")
	_check(not main._ally_paths.is_point_solid(road_cell) and not main._enemy_paths.is_point_solid(road_cell), "alliés et ennemis empruntent le chemin")
	_check(main.speed_at(Iso.cell_center(road_cell)) == road.speed_bonus and road.speed_bonus > 1.0 and main.speed_at(Iso.cell_center(road_cell + Vector2i(0, 2))) == 1.0, "le chemin accélère la marche")
	var stroller: Player = main.player
	stroller.position = Iso.cell_center(road_cell)
	Input.action_press(&"move_right")
	await physics_frame
	await physics_frame
	var road_speed: float = stroller.velocity.length()
	stroller.position = Iso.cell_center(road_cell + Vector2i(0, 2))
	await physics_frame
	await physics_frame
	Input.action_release(&"move_right")
	_check(is_equal_approx(road_speed, stroller.velocity.length() * road.speed_bonus), "le joueur va plus vite sur un chemin")
	stroller.position = Iso.cell_center(main.grid_size / 2)
	await physics_frame

	# Combat lisible : aide des touches, clic sur l'ennemi, retours quand l'attaque échoue.
	var screen: Hud = main.hud
	var fighter: Player = main.player
	_check(not screen.keys("{attack} {end_turn} {move_up}").contains("{") and screen.keys_label.text.begins_with("Touches"), "l'aide affiche les touches réelles")
	var foe: AiFighter = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	foe.speed = 0.0
	foe.attack_damage = 0
	foe.position = fighter.position + Vector2(600, 0)
	main.add_child(foe)
	var misses: Array[int] = []
	fighter.attack_missed.connect(func() -> void: misses.append(1))
	for i in 3:
		await physics_frame
	_check(screen.keys_label.text.begins_with("COMBAT"), "l'aide passe en mode combat quand un ennemi approche")
	var attack_event := InputEventAction.new()
	attack_event.action = &"attack"
	attack_event.pressed = true
	fighter._unhandled_input(attack_event)
	_check(misses.size() == 1 and foe.health.hp == foe.health.max_hp, "attaquer hors de portée prévient le joueur")
	main._click(foe.position + Vector2(0, -90))
	_check(fighter.is_walking(), "cliquer un ennemi lointain fait approcher")
	fighter.stop_walking()
	fighter.position = foe.position - Vector2(120, 0)
	main._click(foe.position + Vector2(0, -90))
	_check(foe.health.hp == foe.health.max_hp - fighter.attack_damage, "cliquer un ennemi proche le frappe")

	# Sorts en temps réel : éclair à distance, recharge, soin.
	var magic: Spells = main.get_node("Spells")
	var foe_hp: int = foe.health.hp
	fighter.position = foe.position - Vector2(128, 64) * 3.0
	_check(magic.cast(0) and foe.health.hp == foe_hp - 6, "l'éclair touche à distance")
	var bolt_fx := magic.world.get_node_or_null("SpellEffect") as Sprite2D
	_check(bolt_fx != null and bolt_fx.texture == magic.bolt_texture and bolt_fx.position == foe.position, "l'éclair s'affiche sur la cible")
	_check(not magic.cast(0) and foe.health.hp == foe_hp - 6, "un sort en recharge ne part pas")
	fighter.position = foe.position - Vector2(128, 64) * 8.0
	magic._ready_at_msec[0] = 0
	_check(not magic.cast(0), "l'éclair ne part pas sans ennemi à portée")
	_check(not magic.cast(1), "pas de soin à PV pleins")
	fighter.health.damage(10)
	_check(magic.cast(1) and fighter.health.hp == fighter.health.max_hp - 2, "le soin rend des PV")

	# Capture : créature affaiblie, coût, esprit, autel de l'esprit.
	var combat_node: Combat = main.get_node("Combat")
	var bag: Inventory = main.inventory
	bag.items.clear()
	var prey: AiFighter = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	prey.speed = 0.0
	prey.attack_damage = 0
	prey.position = fighter.position + Vector2(0, 2000)
	main.add_child(prey)
	_check(not combat_node.try_capture(null) and not combat_node.try_capture(prey), "pas de capture sans cible ni sur une créature en pleine forme")
	prey.health.damage(prey.health.max_hp - 5)
	_check(not combat_node.try_capture(prey) and prey.health.hp == 5, "pas de capture sans de quoi payer")
	bag.add(&"pierre", 7)
	var kills_before: int = main.get_node("Achievements").stats.get(&"kills", 0)
	_check(combat_node.try_capture(prey) and bag.items.get(&"esprit", 0) == 1 and bag.items[&"pierre"] == 4, "une créature affaiblie se capture contre 3 pierre et donne un esprit")
	await process_frame
	_check(not is_instance_valid(prey) and main.get_node("Achievements").stats.get(&"captures", 0) == 1 and main.get_node("Achievements").stats.get(&"kills", 0) == kills_before, "la créature capturée quitte le terrain, comptée comme capture et non comme victoire")
	var spirit_cell: Vector2i = main.grid_size / 2 + Vector2i(-2, 0)
	var spirit_altar: Altar = main.buildable_scenes[11].instantiate()
	_check(bag.spend(spirit_altar.cost) and bag.items[&"esprit"] == 0, "l'autel de l'esprit coûte un esprit")
	main._add_building(spirit_altar, spirit_cell)
	main.building_built.emit(spirit_altar)
	await process_frame
	_check(spirit_altar.summon is AiFighter and (spirit_altar.summon as AiFighter).team == Fighter.Team.PLAYER and main.get_node("Achievements").stats.get(&"spirit_altars", 0) == 1, "l'autel de l'esprit invoque la créature dans le camp du joueur")
	spirit_altar.free()
	main._vacate(spirit_cell)
	await process_frame

	# Butin : un ennemi vaincu remplit le sac, une créature capturée non.
	bag.items.clear()
	var looted: AiFighter = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	looted.loot = {&"épée": 1.0, &"maïs": 0.0}
	looted.position = fighter.position + Vector2(0, 2000)
	main.add_child(looted)
	looted.health.damage(999)
	_check(bag.items.get(&"épée", 0) == 1 and not bag.items.has(&"maïs"), "un ennemi vaincu lâche son butin selon les chances")
	var spared: AiFighter = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	spared.loot = {&"épée": 1.0}
	spared.position = fighter.position + Vector2(0, 2000)
	main.add_child(spared)
	spared.health.damage(spared.health.max_hp - 1)
	bag.add(&"pierre", 3)
	_check(combat_node.try_capture(spared) and bag.items[&"épée"] == 1, "une créature capturée ne lâche pas de butin")
	combat_node.max_enemies = 99
	combat_node.safe_distance = 0.0
	var spawned_before: int = combat_node.enemies().size()
	for i in 40:
		combat_node.spawn_enemy()
	var with_loot: Array[Node] = combat_node.enemies().filter(func(spawned: AiFighter) -> bool: return spawned.loot == combat_node.enemy_loot)
	_check(with_loot.size() > 0 and with_loot.size() == combat_node.enemies().size() - spawned_before, "les ennemis apparus portent la table de butin")
	for spawned: AiFighter in with_loot:
		spawned.free()
	await process_frame

	# Équipement : emplacements, bonus, échange, retrait, sauvegarde, clic.
	var gear: Equipment = main.get_node("Equipment")
	var bare_attack: int = fighter.attack_damage
	var bare_hp: int = fighter.health.max_hp
	bag.items.clear()
	bag.add(&"bois", 1)
	bag.add(&"épée", 2)
	bag.add(&"plastron", 1)
	_check(not gear.equip(&"bois") and bag.items[&"bois"] == 1 and not gear.equip(&"amulette"), "seul un équipement possédé s'équipe")
	_check(gear.equip(&"épée") and fighter.attack_damage == bare_attack + 3 and bag.items[&"épée"] == 1, "l'épée augmente l'attaque et quitte le sac")
	_check(gear.equip(&"épée") and bag.items[&"épée"] == 1 and fighter.attack_damage == bare_attack + 3, "rééquiper le même emplacement rend l'ancien objet")
	fighter.health.restore()
	_check(gear.equip(&"plastron") and fighter.health.max_hp == bare_hp + 10 and fighter.health.hp == bare_hp + 10, "le plastron augmente les PV")
	var gear_slots := screen.equipment_row.get_children()
	_check((gear_slots[0] as ItemSlot).item_id == &"épée" and (gear_slots[2] as ItemSlot).item_id == &"" and screen.equipment_title.text.contains(str(bare_attack + 3)), "le sac montre l'équipement porté et l'attaque")
	var gear_save: Dictionary = JSON.parse_string(JSON.stringify(gear.save_data()))
	(gear_slots[1] as ItemSlot).clicked.emit(&"plastron")
	_check(fighter.health.max_hp == bare_hp and fighter.health.hp == bare_hp and bag.items[&"plastron"] == 1, "cliquer un emplacement retire l'objet")
	gear.unequip(&"arme")
	_check(fighter.attack_damage == bare_attack and gear.equipped.is_empty(), "tout retirer rend les statistiques de base")
	gear.load_data(gear_save)
	_check(fighter.attack_damage == bare_attack + 3 and fighter.health.max_hp == bare_hp + 10, "l'équipement sauvegardé est rechargé")
	gear.load_data({"equipped": {"arme": "bois", "tête": "épée"}})
	_check(gear.equipped.is_empty() and fighter.attack_damage == bare_attack, "un équipement sauvegardé invalide est ignoré")
	bag.items.clear()
	bag.add(&"amulette", 1)
	(screen.inventory_grid.get_child(0) as ItemSlot).clicked.emit(&"amulette")
	_check(gear.equipped.get(&"bijou") == &"amulette" and fighter.attack_damage == bare_attack + 1, "cliquer un objet du sac l'équipe")

	# Classes : bonus cumulés à l'équipement, sorts, capture, choix dans les options, sauvegarde.
	var job: HeroClass = main.get_node("HeroClass")
	var arcana: Spells = main.get_node("Spells")
	var tamer: Combat = main.get_node("Combat")
	_check(job.current == &"aventurier" and arcana.power_bonus == 0 and is_equal_approx(tamer.capture_threshold, 0.5), "classe neutre par défaut")
	job.choose(&"guerrier")
	_check(fighter.attack_damage == bare_attack + 1 + 2 and fighter.health.max_hp == bare_hp + 5 + 15, "le guerrier cumule ses bonus à l'équipement")
	screen.class_choice.item_selected.emit(2)
	_check(job.current == &"mage" and fighter.attack_damage == bare_attack + 1 and arcana.power_bonus == 3 and arcana.cooldown_factor < 1.0, "choisir le mage dans les options")
	_check(screen.class_label.text.contains("Sorts"), "les options décrivent la classe")
	job.choose(&"dompteur")
	_check(is_equal_approx(tamer.capture_threshold, 0.7) and arcana.power_bonus == 0 and arcana.summon_lifetime > 25.0, "le dompteur capture plus tôt")
	var job_save: Dictionary = JSON.parse_string(JSON.stringify(job.save_data()))
	job.choose(&"aventurier")
	job.load_data(job_save)
	_check(job.current == &"dompteur", "la classe est sauvegardée")
	job.load_data({"class": "dragon"})
	_check(job.current == &"dompteur", "une classe inconnue est ignorée")
	job.choose(&"aventurier")

	# Marchand : vente, achat, refus, boutique du HUD.
	var trader: Merchant = (load("res://scenes/merchant.tscn") as PackedScene).instantiate()
	bag.items.clear()
	bag.add(&"planche", 2)
	_check(trader.sell_to(bag, &"planche") and bag.items[&"planche"] == 1 and bag.items[Merchant.COIN] == 3, "vendre une planche donne 3 pièces")
	_check(not trader.sell_to(bag, &"esprit") and not trader.buy_from(bag, &"épée") and bag.items[Merchant.COIN] == 3, "pas de vente refusée ni d'achat sans pièces")
	bag.add(Merchant.COIN, 22)
	_check(trader.buy_from(bag, &"épée") and bag.items[&"épée"] == 1 and bag.items[Merchant.COIN] == 0, "acheter une épée coûte 25 pièces")
	screen.toggle_shop(trader)
	var sell_buttons := screen.shop_rows.get_children().filter(func(row: Node) -> bool: return row is Button)
	(sell_buttons[2] as Button).pressed.emit()
	_check(Sfx.last_played == &"coin", "une vente fait tinter les pièces")
	_check(screen.shop_panel.visible and bag.items[&"planche"] == 0 and bag.items[Merchant.COIN] == 3, "le bouton de la boutique vend")
	_check(((screen.shop_rows.get_children().filter(func(row: Node) -> bool: return row is Button))[2] as Button).disabled, "la boutique se met à jour")
	screen.toggle_shop(trader)
	_check(not screen.shop_panel.visible, "la boutique se ferme")
	trader.free()
	# Villageois : flâne sur des cases libres autour de sa maison, change de but à l'arrivée.
	var walker_home := Iso.cell_center(Vector2i(10, 10))
	var stroller_npc: Villager = (load("res://scenes/villager.tscn") as PackedScene).instantiate()
	stroller_npc.position = walker_home
	main.add_child(stroller_npc)
	var npc_ok := true
	for i in 20:
		var spot := stroller_npc.pick_target()
		npc_ok = npc_ok and main.is_walkable(Vector2i(Iso.world_to_grid(spot).floor())) and Iso.world_to_grid(spot).distance_to(Iso.world_to_grid(walker_home)) <= stroller_npc.wander_radius * 1.5 + 1.0
	_check(npc_ok, "le villageois flâne sur des cases libres près de chez lui")
	stroller_npc._target = walker_home + Vector2(200.0, 0.0)
	stroller_npc._process(0.5)
	_check(stroller_npc.position.distance_to(walker_home) > 10.0, "le villageois marche vers son but")
	stroller_npc.free()

	# Quêtes : accepter, livrer, être payé, quête de combat comptée depuis l'acceptation.
	var board: Quests = main.get_node("Quests")
	bag.items.clear()
	board.index = 0
	board.active = false
	board.talk()
	_check(board.active and screen.quest_label.text.contains("0 / 5"), "parler accepte la quête")
	board.talk()
	_check(board.active and bag.items.get(Merchant.COIN, 0) == 0, "pas de paie sans les objets")
	bag.add(&"bois", 7)
	board.talk()
	_check(not board.active and board.index == 1 and bag.items[&"bois"] == 2 and bag.items[Merchant.COIN] == 6, "livrer paie et passe à la quête suivante")
	board.index = 2
	var kills_now: int = main.get_node("Achievements").stats.get(&"kills", 0)
	board.talk()
	main.get_node("Achievements").stats[&"kills"] = kills_now + 1
	board.talk()
	_check(board.active, "une victoire ne suffit pas pour en demander deux")
	main.get_node("Achievements").stats[&"kills"] = kills_now + 2
	board.talk()
	_check(not board.active and bag.items[Merchant.COIN] == 21, "la quête de combat compte les victoires depuis l'acceptation")
	var board_save: Dictionary = JSON.parse_string(JSON.stringify(board.save_data()))
	board.load_data({"index": 99.0, "active": "oui"})
	_check(board.index == Quests.QUESTS.size() - 1, "un index de quête invalide est borné")
	board.load_data(board_save)
	_check(board.index == 3 and not board.active, "les quêtes sont sauvegardées")

	# Restauration : paliers selon la production de la base, sol ravivé, plus de ressources.
	var gauge: Restoration = main.get_node("Restoration")
	var feats: Achievements = main.get_node("Achievements")
	var gauge_stats := feats.stats.duplicate()
	feats.stats.clear()
	gauge.update()
	var barren_max: int = main.max_resources
	_check(gauge.tier == 0 and main.get_node("Ground").modulate.is_equal_approx(gauge.barren_tint) and screen.restoration_label.text.contains("Désolé"), "monde désolé au départ")
	feats.add(&"crafted", 20)
	_check(gauge.tier == 1 and main.max_resources == barren_max + gauge.resources_per_tier and screen.restoration_label.text.contains("Renaissant"), "produire fait renaître le monde")
	feats.add(&"builds", 400)
	_check(gauge.tier == gauge.thresholds.size() and main.get_node("Ground").modulate.is_equal_approx(Color.WHITE), "dernier palier : couleurs pleines")
	feats.stats.assign(gauge_stats)
	gauge.update()
	var village: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_check(village.build_village and village.merchant_scene != null and village.house_scene != null and village.villager_scene != null, "le monde a un village")
	var house: Node2D = village.house_scene.instantiate()
	var smoke := house.get_node("Smoke") as CPUParticles2D
	# Le bas de la fumée doit sortir du haut de la cheminée, dans le sprite de la maison.
	var chimney: Image = (house.get_node("Sprite") as Sprite2D).texture.get_image()
	var top := Vector2i(128, 437) + Vector2i(smoke.position) + Vector2i(0, 6)
	_check(smoke.emitting and smoke.texture != null and chimney.get_pixelv(top).a > 0.5 and chimney.get_pixelv(top - Vector2i(0, 14)).a < 0.5, "la fumée monte de la cheminée")
	house.free()
	var well_ok: bool = village.village_decor.values().any(func(scene: PackedScene) -> bool: return scene.resource_path.ends_with("well.tscn"))
	var well: Node = (load("res://scenes/well.tscn") as PackedScene).instantiate()
	_check(well_ok and well is StaticBody2D and (well.get_node("Sprite") as Sprite2D).texture != null, "le puits trône au cœur du village")
	well.free()
	village.free()
	gear.unequip(&"bijou")
	screen.keys_toggle.button_pressed = false
	_check(not screen.keys_panel.visible and screen.save_data() == {"show_keys": false}, "l'option masque l'aide des touches")
	screen.load_data({"show_keys": true})
	_check(screen.keys_panel.visible, "l'option est rechargée")
	var duel: TurnBattle = main.get_node("Combat/TurnBattle")
	var hints: Array[String] = []
	duel.hint.connect(hints.append)
	fighter.position = foe.position - Vector2(128, 64) * 3.0
	duel.start()
	await process_frame
	_check(screen.keys_label.text.begins_with("COMBAT AU TOUR PAR TOUR"), "l'aide suit le tour par tour")
	duel._attack()
	_check(hints.size() == 1 and hints[0].begins_with("Ennemi trop loin"), "au tour par tour, attaquer de loin explique quoi faire")
	# Portées affichées, déplacement au clic, sort sur l'ennemi cliqué.
	var overlay: RangeOverlay = main.get_node("RangeOverlay")
	var start_cell: Vector2i = duel.player_cell()
	var foe_cell: Vector2i = duel._cells[foe as Fighter]
	_check(overlay.move_cells.size() >= 6 and not overlay.move_cells.has(foe_cell) and overlay.attack_cells.has(foe_cell), "le tour affiche les cases de déplacement et la portée du sort")
	duel._click(Iso.cell_center(start_cell + Vector2i(9, 9)))
	_check(hints.size() == 2 and duel.player_cell() == start_cell, "cliquer une case hors de portée ne déplace pas")
	var step_cell: Vector2i = start_cell + Vector2i(-2, 0)
	if not duel.reachable().has(step_cell):
		step_cell = start_cell + Vector2i(0, 2)
	await duel._click(Iso.cell_center(step_cell))
	_check(duel.player_cell() == step_cell and duel._moves_left == 1, "cliquer une case bleue y mène et coûte les PM du trajet")
	foe.health.restore()
	var hp_before_bolt: int = foe.health.hp
	# Les sorts mesurent la distance sur la position : on éloigne le joueur de 7 cases.
	fighter.position = Iso.cell_center(foe_cell + Vector2i(-7, 0))
	duel._click(foe.position + Vector2(0, -90))
	_check(foe.health.hp == hp_before_bolt, "un ennemi cliqué hors de portée du sort n'est pas touché")
	duel._cells[fighter as Fighter] = start_cell
	fighter.position = Iso.cell_center(start_cell)
	duel._click(foe.position + Vector2(0, -90))
	_check(foe.health.hp == hp_before_bolt - 6 and duel._actions_left == 3, "cliquer un ennemi à portée lui lance l'éclair")
	duel._actions_left = 6
	var allies_before: int = duel._units.size()
	_check(arcana.cast(2) and duel._units.size() == allies_before + 1 and duel._actions_left == 2, "le renfort entre dans le combat et coûte des PA")
	_check(not arcana.cast(0), "au tour par tour, pas de sort sans assez de PA")
	var ally: Fighter = duel._units.back()
	_check(ally.team == Fighter.Team.PLAYER and duel._cells[ally] != duel._cells[fighter as Fighter], "le renfort est un allié sur sa propre case")
	foe.health.damage(999)
	duel._end_turn()
	await process_frame
	await process_frame
	_check(not duel.active and not paused, "le combat se termine quand l'ennemi tombe")
	ally.free()
	SaveGame.erase()
	# Menu principal : « Continuer » seulement avec une sauvegarde, « Nouvelle partie » l'efface.
	SaveGame.write({"items": {}})
	var menu: MainMenu = (load("res://ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	_check(not menu.continue_button.disabled and menu.game_scene != null, "le menu propose de continuer la partie")
	menu.prepare(true)
	_check(not FileAccess.file_exists(SaveGame.path), "nouvelle partie efface la sauvegarde")
	menu.free()
	menu = (load("res://ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	_check(menu.continue_button.disabled, "sans sauvegarde, pas de « Continuer »")
	menu.free()
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://ui/main_menu.tscn", "le jeu s'ouvre sur le menu")
	# Emplacements : chacun son fichier, résumé lisible, choix dans le menu.
	var test_path := SaveGame.path
	SaveGame.path = SaveGame.slot_path(2)
	SaveGame.write({"progress": {"level": 4}, "buildings": [{}, {}]})
	menu = (load("res://ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	_check(menu.slot_choice.item_count == 3 and menu.slot_choice.get_item_text(2).contains("niveau 4, 2 bâtiment"), "le menu résume chaque emplacement")
	menu.slot_choice.item_selected.emit(2)
	_check(SaveGame.path == "user://test_save_3.json" and not menu.continue_button.disabled, "choisir un emplacement change de fichier")
	menu.prepare(true)
	_check(not FileAccess.file_exists("user://test_save_3.json") and SaveGame.slot_path(0) == "user://test_save.json", "nouvelle partie n'efface que cet emplacement")
	menu.free()
	MainMenu.slot = 0
	SaveGame.path = test_path
	# Barre de construction : une vignette par bâtiment, prise de son sprite.
	var thumbs_ok: bool = screen.build_bar.get_child_count() == main.buildable_scenes.size()
	for slot: Node in screen.build_bar.get_children():
		thumbs_ok = thumbs_ok and (slot.get_node("Thumbnail") as TextureRect).texture is AtlasTexture
	_check(thumbs_ok, "chaque bâtiment a sa vignette dans la barre")
	# Forêt de l'est : sapins denses et cristaux, cristaux seulement là.
	var woods: Ground = main.ground
	woods.forest_from_x = 23
	main._spawn_glow_mushrooms()
	for i in main.forest_max * 3:
		main._spawn_forest()
	var forest_nodes: Array[ResourceNode] = []
	var forest_ok := true
	for resource: Node in main.get_children():
		if resource is ResourceNode and resource.scene_file_path in [main.forest_tree_scene.resource_path, main.forest_rare_scene.resource_path]:
			forest_ok = forest_ok and woods.is_forest(Vector2i(Iso.world_to_grid(resource.position).floor()))
			forest_nodes.append(resource)
	_check(forest_ok and forest_nodes.size() >= 30 and main._forest_count == forest_nodes.size() and Items.get_item(&"cristal")["icon"] != "", "forêt dense à l'est, cristaux seulement en forêt")
	var glow_ok: bool = main._glow_cells.size() == main.glow_mushroom_count
	for glow_cell: Vector2i in main._glow_cells:
		glow_ok = glow_ok and woods.is_forest(glow_cell) and not main._occupied.has(glow_cell)
	var glows: Array[Node] = main.get_children().filter(func(n: Node) -> bool: return n.scene_file_path == main.glow_mushroom_scene.resource_path)
	_check(glow_ok and glows.size() == main.glow_mushroom_count and glows[0].get_node("Lit").is_in_group(DayNight.NIGHT_LIGHTS), "champignons lumineux en forêt, sans arbre dessus, allumés la nuit")
	for glow: Node in glows:
		glow.free()
	main._glow_cells.clear()
	forest_nodes[0].depleted.emit()
	_check(main._forest_count == forest_nodes.size() - 1, "un arbre abattu libère sa place en forêt")
	for resource: ResourceNode in forest_nodes:
		main._vacate(Vector2i(Iso.world_to_grid(resource.position).floor()))
		resource.free()
	woods.forest_from_x = -1
	# Lapins : dans les prés à l'ouverture, ils détalent quand le joueur approche.
	var rabbits: Array[Node] = main.get_children().filter(func(n: Node) -> bool: return n is Rabbit)
	var rabbits_ok := not rabbits.is_empty()
	for rabbit: Node in rabbits:
		rabbits_ok = rabbits_ok and woods.terrain_at(Vector2i(Iso.world_to_grid(rabbit.position).floor())) == Ground.Terrain.GRASS
	var bunny := rabbits[0] as Rabbit
	bunny.can_stand = func(_c: Vector2i) -> bool: return true
	bunny.position = main.player.position + Vector2(60.0, 0.0)
	for i in 6:
		bunny._physics_process(0.05)
	_check(rabbits_ok and bunny.position.x > main.player.position.x + 100.0 and not bunny._sprite.flip_h, "les lapins des prés fuient le joueur")
	for rabbit: Node in rabbits:
		rabbit.free()
	# Canards : posés sur l'eau, ils s'envolent à l'approche du joueur puis reviennent.
	var pond: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]
	for pond_cell: Vector2i in pond:
		main._place(main.water_scene.instantiate(), pond_cell)
	for old_duck: Node in main.get_children().filter(func(n: Node) -> bool: return n is Duck):
		old_duck.free()
	main._spawn_ducks()
	var ducks: Array[Node] = main.get_children().filter(func(n: Node) -> bool: return n is Duck)
	var ducks_ok: bool = ducks.size() >= pond.size() and ducks.size() <= main.duck_count
	for duck_node: Node in ducks:
		ducks_ok = ducks_ok and main._is_open_water(Vector2i(Iso.world_to_grid(duck_node.position).floor()))
	var duck := ducks[0] as Duck
	var duck_home := duck.position
	var hero_spot: Vector2 = main.player.position
	main.player.position = duck_home - Vector2(60.0, 0.0)
	for i in 4:
		duck._physics_process(0.05)
	_check(ducks_ok and duck.state == Duck.State.FLY and duck._sprite.frame > 0 and duck._sprite.position.y < 0.0 and duck.position.x > duck_home.x, "les canards nagent sur l'eau et s'envolent devant le joueur")
	for i in 50:
		duck._physics_process(0.05)
	var gone := duck.state == Duck.State.AWAY and not duck.visible
	main.player.position = duck_home - Vector2(60.0, 0.0)
	duck._timer = 0.0
	duck._physics_process(0.05)
	gone = gone and duck.state == Duck.State.AWAY
	main.player.position = duck_home + Vector2(2.0 * duck.flee_radius, 0.0)
	duck._physics_process(0.05)
	_check(gone and duck.state == Duck.State.SWIM and duck.visible and duck.position == duck_home and duck._sprite.frame == 0 and duck._sprite.modulate.a == 1.0, "le canard envolé revient se poser quand le joueur s'éloigne")
	main.player.position = hero_spot
	for duck_node: Node in ducks:
		duck_node.free()
	for pond_cell: Vector2i in pond:
		main._occupied[pond_cell].free()
		main._vacate(pond_cell)
	# Marche fluide : 8 images par pas pour le héros et les villageois.
	var walk_frames: SpriteFrames = load("res://assets/hero_frames.tres")
	var villager_frames: SpriteFrames = load("res://assets/villager_frames.tres")
	_check(walk_frames.get_frame_count(&"run_3") == 8 and villager_frames.get_frame_count(&"run_5") == 8, "marche en 8 images par pas")
	# Décors : environ decor_chance des cases d'herbe ou de terre, jamais sur l'eau, fixes.
	var soil: Ground = main.get_node("Ground")
	var decorated := 0
	var land := 0
	var decor_ok := true
	for x in 30:
		for y in 30:
			var spot := Vector2i(x, y)
			var decor := soil.decor_at(spot)
			if soil.terrain_at(spot) == Ground.Terrain.WATER:
				decor_ok = decor_ok and decor == null
			else:
				land += 1
				decorated += 1 if decor != null else 0
			decor_ok = decor_ok and decor == soil.decor_at(spot)
	_check(decor_ok and decorated > land * 0.07 and decorated < land * 0.25, "décors dispersés sur la terre ferme, toujours les mêmes")
	var shores := 0
	var shore_ok := not soil.sand_textures.is_empty()
	for x in 30:
		for y in 30:
			var spot := Vector2i(x, y)
			if soil.is_shore(spot):
				shores += 1
				shore_ok = shore_ok and soil.terrain_at(spot) != Ground.Terrain.WATER and soil.decor_at(spot) == null
				shore_ok = shore_ok and [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(step: Vector2i) -> bool: return soil.terrain_at(spot + step) == Ground.Terrain.WATER)
	_check(shore_ok and shores > 0, "rives de sable autour de l'eau")
	# Jour et nuit : teinte du monde, lumières de nuit, horloge, jours qui passent, sauvegarde.
	var sky: DayNight = main.get_node("DayNight")
	var lamp: Node2D = (load("res://scenes/house.tscn") as PackedScene).instantiate()
	main.add_child(lamp)
	var fire: Node2D = main.village_decor.values().filter(func(scene: PackedScene) -> bool: return scene.resource_path.ends_with("campfire.tscn"))[0].instantiate()
	main.add_child(fire)
	sky.time = 0.5
	sky.advance(0.0)
	_check(not sky.is_night() and sky.color.is_equal_approx(Color.WHITE) and not lamp.get_node("NightGlow").visible and screen.clock_label.text.contains("12 h"), "midi : pleine lumière, lampes éteintes")
	_check(not fire.get_node("Lit").visible and fire.get_node("Sprite").visible, "le feu de camp est éteint le jour")
	var ambient: Node = main.get_node("Player/Ambient")
	_check(ambient.get_node("Butterflies").visible and not ambient.get_node("Fireflies").visible, "papillons le jour, pas de lucioles")
	var flutter: CPUParticles2D = ambient.get_node("Butterflies")
	var flap := flutter.material as CanvasItemMaterial
	_check(flap != null and flap.particles_animation and flap.particles_anim_h_frames == 2 and flutter.texture.get_width() == 2 * flutter.texture.get_height() and flutter.anim_speed_min > 0.0, "les papillons battent des ailes")
	sky.advance(0.45)
	_check(sky.is_night() and sky.color.v < 0.7 and lamp.get_node("NightGlow").visible, "la nuit assombrit le monde et allume les lampes")
	_check(fire.get_node("Lit").visible and fire.get_node("NightGlow").visible and main.village_decor.size() >= 3, "la nuit, les feux et lanternes du village s'allument")
	_check(ambient.get_node("Fireflies").visible and not ambient.get_node("Butterflies").visible and (ambient.get_node("Fireflies") as CPUParticles2D).texture != null, "lucioles la nuit, papillons couchés")
	sky.advance(0.2)
	_check(sky.day >= 2 and screen.clock_label.text.begins_with("Jour %d" % sky.day), "minuit passé : nouveau jour")
	var sky_save: Dictionary = JSON.parse_string(JSON.stringify(sky.save_data()))
	sky.load_data({"time": 5.0, "day": -3.0})
	_check(sky.time < 1.0 and sky.day == 1, "une heure sauvegardée invalide est bornée")
	var hunt: Combat = main.get_node("Combat")
	sky.time = 0.9
	hunt.night_enemy_chance = 1.0
	_check(hunt.pick_enemy_scene() == hunt.night_enemy_scene, "la nuit, les rôdeurs sortent")
	sky.time = 0.5
	_check(hunt.pick_enemy_scene() == hunt.enemy_scene, "le jour, jamais de rôdeur")
	# Sylvestre : sur les bords de la forêt de l'est seulement, plus robuste et plus lent.
	main.ground.forest_from_x = 23
	var sylvan: AiFighter = hunt.forest_enemy_scene.instantiate()
	var plain_foe: AiFighter = hunt.enemy_scene.instantiate()
	_check(hunt.pick_enemy_scene(Vector2i(29, 4)) == hunt.forest_enemy_scene and hunt.pick_enemy_scene(Vector2i(0, 4)) == hunt.enemy_scene
		and sylvan.health.max_hp > plain_foe.health.max_hp and sylvan.speed < plain_foe.speed, "le sylvestre garde la forêt")
	sylvan.free()
	plain_foe.free()
	main.ground.forest_from_x = -1
	# Ombre douce sous chaque personnage, dessinée avant (donc sous) son sprite.
	var shadows_ok := true
	for character: String in ["player", "enemy", "night_enemy", "forest_enemy", "summon", "guardian", "tamed", "carrier", "villager"]:
		var body: Node = (load("res://scenes/%s.tscn" % character) as PackedScene).instantiate()
		var shade := body.get_node_or_null(^"Shadow") as Sprite2D
		shadows_ok = shadows_ok and shade != null and shade.texture != null and shade.get_index() < body.get_node(^"Sprite").get_index()
		body.free()
	_check(shadows_ok, "chaque personnage a une ombre sous ses pieds")
	# Eau animée : 4 images distinctes jouées en boucle.
	var waves: Array[Texture2D] = main.ground.water_frames
	_check(waves.size() == 4 and waves[0] != waves[1] and main.ground.water_fps > 0.0 and main.ground.water_frame < waves.size(), "l'eau est animée")
	hunt.night_enemy_chance = 0.6
	var prowler: AiFighter = hunt.night_enemy_scene.instantiate()
	var brute: AiFighter = hunt.enemy_scene.instantiate()
	_check(prowler.speed > brute.speed and prowler.team == Fighter.Team.ENEMY, "le rôdeur est un ennemi plus rapide")
	prowler.free()
	brute.free()
	sky.load_data(sky_save)
	sky.time = 0.5
	sky.advance(0.0)
	lamp.free()
	# Options : volume des bruitages et plein écran, gardés dans le fichier de réglages.
	screen.volume_slider.value = 0.0
	_check(Sfx.volume_db <= -79.0, "volume à zéro : silence")
	screen.volume_slider.value = 1.0
	screen.fullscreen_toggle.button_pressed = true
	Settings.volume = 0.3
	Settings.fullscreen = false
	Settings.load_file()
	_check(is_equal_approx(Settings.volume, 1.0) and Settings.fullscreen and is_equal_approx(Sfx.volume_db, 0.0), "les options sont gardées dans le fichier de réglages")
	var tune: Music = main.get_node("Music")
	_check(tune.playing and (tune.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "la musique joue en boucle")
	screen.music_slider.value = 0.0
	_check(tune.volume_db <= -79.0, "musique à zéro : silence")
	screen.music_slider.value = 0.8
	Settings.music_volume = 0.1
	Settings.load_file()
	_check(is_equal_approx(Settings.music_volume, 0.8) and tune.volume_db > -10.0, "le volume de la musique est gardé")
	DirAccess.remove_absolute(Settings.path)
	# Laisse le serveur audio relâcher les sons en cours avant de quitter.
	Sfx._release()
	for tune_node: Node in get_nodes_in_group(Music.GROUP):
		(tune_node as Music).stop()
	await create_timer(0.2).timeout

	print("ÉCHEC" if _failed else "OK")
	quit(1 if _failed else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failed = true
		printerr("ÉCHEC : ", label)
