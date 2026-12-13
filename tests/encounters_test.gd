extends SceneTree
## Scénarios du bestiaire avec une grille libre et des positions reproductibles.

var failed := false
var world: World
var battle: TurnBattle
var combat: Combat


func _initialize() -> void:
	create_timer(15.0).timeout.connect(func() -> void:
		printerr("ÉCHEC du bestiaire, délai dépassé")
		quit(1))
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr("ÉCHEC ", message)


func _next_round() -> void:
	battle._end_turn()
	while battle.active and not battle.can_act(0):
		await process_frame


func _run() -> void:
	SaveGame.path = "user://test_encounters.json"
	Settings.path = "user://test_encounters.cfg"
	world = load("res://scenes/main.tscn").instantiate()
	world.build_village = false
	world.initial_resources = 0
	world.get_node("Ground").forest_from_x = -1
	world.get_node("Ground").water_level = -2.0
	root.add_child(world)
	world.autosave_timer.stop()
	world.respawn_timer.stop()
	combat = world.get_node("Combat")
	combat.spawn_timer.stop()
	battle = combat.turn_battle
	battle.step_duration = 0.02
	var hero := world.player
	var start := Vector2i(15, 15)
	var tree := combat._spawn_at(start + Vector2i(3, 0), combat.forest_enemy_scene)
	var hp := hero.health.hp
	battle.start()
	await _next_round()
	_check(battle.root_cells().size() == 5 and battle.danger_at(start) == 10, "cinq cases annoncées")
	_check(world.hud.get_node("Warning").visible and hero.health.hp == hp, "un tour complet pour esquiver")
	await battle._move_player(Vector2i.DOWN)
	_check(battle.danger_at(battle.player_cell()) == 10, "une case ne suffit pas")
	await battle._move_player(Vector2i.DOWN)
	_check(battle.danger_at(battle.player_cell()) == 0, "la marque reste au sol")
	await _next_round()
	_check(hero.health.hp == hp and battle.root_cells().is_empty(), "esquive des racines")
	await _next_round()
	_check(battle.danger_at(battle.player_cell()) == 10, "nouvelle marque après approche")
	await _next_round()
	_check(hero.health.hp == hp - 10 and tree.health.hp == tree.health.max_hp, "dégâts différés")
	await _next_round()
	battle.retreat()
	_check(not paused and battle.root_cells().is_empty() and not world.hud.get_node("Warning").visible, "fin des marques à la fuite")
	battle.start()
	await _next_round()
	_check(hero.health.hp == hp - 10 and not battle.root_cells().is_empty(), "aucune détonation au réengagement")
	tree.health.damage(999)
	_check(battle.root_cells().is_empty(), "vaincre le lanceur annule les racines")
	battle._end_turn()
	await process_frame

	start = Vector2i(Iso.world_to_grid(hero.position).floor())
	var prowler := combat._spawn_at(start + Vector2i(2, 0), combat.night_enemy_scene)
	hp = hero.health.hp
	battle.start()
	await _next_round()
	_check(hero.health.hp == hp - prowler.attack_damage and battle._distance(hero, prowler) == 3, "une frappe puis repli de deux cases")
	prowler.health.damage(999)
	battle._end_turn()
	await process_frame
	# Un cristal proche, mais entouré de rochers, ne doit pas masquer un autre gisement.
	var sealed := start + Vector2i.RIGHT * 3
	var available := start + Vector2i.LEFT * 6
	world._place(world.forest_rare_scene.instantiate(), sealed)
	for direction: Vector2i in Iso.GRID_DIRS:
		world._place(world.dirt_resource_scene.instantiate(), sealed + direction)
	world._place(world.forest_rare_scene.instantiate(), available)
	var atlas := world.hud.travel_map
	atlas.open()
	_check(atlas._spots.get("Cristal") == available and atlas._route_for(sealed).is_empty(), "raccourci vers le gisement accessible")
	atlas._travel(sealed)
	_check(paused and atlas.visible and not hero.is_walking(), "une destination bloquée ne lance pas la marche")
	atlas.close()

	# La réapparition sur les bords maintient une place la nuit.
	world.build_village = true
	combat.max_enemies = 3
	seed(125)
	for i: int in 30:
		combat.spawn_enemy()
	_check(combat.enemies().size() == 2, "place réservée")
	combat.day_night.time = 0.9
	for i: int in 30:
		combat.spawn_enemy()
	_check(combat.enemies().size() == 3 and combat.enemies().back().tactic == AiFighter.Tactic.SKIRMISH, "rôdeur au crépuscule")
	world.free()
	Sfx._release()
	await create_timer(0.25).timeout
	print("ÉCHEC" if failed else "OK bestiaire")
	quit(1 if failed else 0)
