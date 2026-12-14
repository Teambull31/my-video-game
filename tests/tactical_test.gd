extends SceneTree
## godot --headless --path . --script res://tests/tactical_test.gd

var failed := false
var world: World


func _initialize() -> void:
	create_timer(20.0).timeout.connect(func() -> void:
		printerr("ÉCHEC : délai dépassé")
		quit(1))
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr("ÉCHEC : ", message)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.position = at
		click.pressed = down
		root.push_input(click, true)
		await process_frame


func _screen(cell: Vector2i) -> Vector2:
	return world.get_canvas_transform() * Iso.cell_center(cell)


func _run() -> void:
	SaveGame.path = "user://test_tactical.json"
	Settings.path = "user://test_tactical.cfg"
	world = load("res://scenes/main.tscn").instantiate()
	world.build_village = false
	world.initial_resources = 0
	world.get_node("Ground").forest_from_x = -1
	world.get_node("Ground").water_level = -2.0
	root.add_child(world)
	world.autosave_timer.stop()
	world.respawn_timer.stop()
	var combat: Combat = world.get_node("Combat")
	var battle := combat.turn_battle
	var magic: Spells = world.get_node("Spells")
	var hero := world.player
	var origin := Vector2i(15, 15)
	var deck := world.hud.deck
	battle.step_duration = 0.01
	hero.camera.reset_smoothing()
	for i: int in 5:
		await process_frame
	_check(combat.turn_based, "nouvelles parties en mode tactique")
	_check(root.get_visible_rect().encloses(deck.get_rect()) and deck.position.y > 450, "barre au bas de l'écran")
	var obstacle := Vector2i(14, 14)
	world._place(world.dirt_resource_scene.instantiate(), obstacle)
	var a := origin + Vector2i(2, 0)
	var b := a + Vector2i.RIGHT
	var c := a + Vector2i.UP
	var first := combat._spawn_at(a)
	var second := combat._spawn_at(b)
	var third := combat._spawn_at(c)
	world._place(world.grass_resource_scene.instantiate(), c + Vector2i.UP)
	battle.start()
	await process_frame
	var parents := battle.reachable()
	_check(battle.has_sight(origin, a) and not battle.has_sight(origin, b), "un combattant intercepte la ligne de vue")
	_check(not battle.has_sight(origin, Vector2i(13, 13)) and not battle.has_sight(Vector2i(13, 13), origin), "un obstacle bloque le tir dans les deux sens")
	magic.select(Spells.Kind.BOLT)
	_check(not magic.overlay.attack_cells.has(b) and not magic.aim(b) and not magic.cast(Spells.Kind.BOLT, second), "cible masquée écartée pour Éclair")
	_check(battle.remaining().x == 6 and second.health.hp == second.health.max_hp, "tir impossible sans dépense de PA")
	magic.select(-1)
	var path := battle.path_to(origin + Vector2i(1, -2), parents)
	_check(not parents.has(obstacle) and path.size() == 3 and not path.has(obstacle), "prévisualisation des PM sans traverser les obstacles")
	_check(battle.pointed_cell(first.position - Vector2(0, 128)) == a - Vector2i.ONE, "une case derrière un ennemi reste cliquable")
	var fire := deck._slots[Spells.Kind.BLAST]
	await _click(fire.get_global_rect().get_center())
	_check(magic.selected == Spells.Kind.BLAST and magic.overlay.move_cells.is_empty() and magic.overlay.attack_cells.has(b), "Brasier passe par-dessus une cible")
	magic._preview(a)
	_check(first.expected_damage == 4 and second.expected_damage == 4 and third.expected_damage == 4, "aperçu des dégâts en croix")
	await _click(_screen(origin + Vector2i(0, 3)))
	_check(battle.remaining() == Vector2i(6, 3) and battle.player_cell() == origin, "une zone vide ne dépense rien")
	await _click(_screen(a), MOUSE_BUTTON_RIGHT)
	_check(magic.selected == -1 and not magic.overlay.move_cells.is_empty(), "annuler restaure les cases de déplacement")
	await _click(fire.get_global_rect().get_center())
	await _click(_screen(a))
	_check(first.health.hp == 11 and second.health.hp == 11 and third.health.hp == 11, "dégâts sur les trois cibles")
	_check(battle.unit_at(a) == first and battle.unit_at(b + Vector2i.RIGHT) == second and battle.unit_at(c) == third, "recul bloqué par le décor, centre immobile")
	_check(battle.remaining() == Vector2i(3, 3) and magic.selected == -1, "coût et sortie de visée")
	await _click(deck._finish.get_global_rect().get_center())
	while not battle.can_act(0):
		await process_frame
	_check(battle.round_number == 2 and battle.remaining() == Vector2i(6, 3), "le bouton de fin de tour rend la main")
	var spawn := battle.reachable().keys()[0] as Vector2i
	magic.select(Spells.Kind.SUMMON)
	_check(not magic.aim(origin) and magic.aim(spawn) and battle.unit_at(spawn).team == Fighter.Team.PLAYER, "placement du renfort")
	_check(not magic.cast(Spells.Kind.BLAST), "PA insuffisants")
	for enemy: Fighter in [first, second, third]:
		enemy.health.damage(999)
	battle._end_turn()
	await process_frame
	_check(not paused and not hero.in_battle and not battle.is_cell_taken(spawn), "retour libre au monde")
	_check(world.hud.toast_label.text.contains("Victoire"), "bilan du combat")
	var final_enemy := combat._spawn_at(origin + Vector2i.RIGHT)
	battle.start()
	final_enemy.health.damage(10)
	_check(magic.cast(Spells.Kind.BOLT, final_enemy) and not battle.active, "nouveau combat avec le même renfort")
	_check(world.hud.toast_label.text.contains("+6 XP"), "XP réelle dans le bilan")
	var pursuer := combat._spawn_at(origin + Vector2i.LEFT)
	battle.start()
	battle.retreat()
	_check(battle.active, "pas de fuite au contact")
	await battle._move_player(Vector2i.DOWN if battle.reachable().has(origin + Vector2i.DOWN) else Vector2i.UP)
	battle.retreat()
	await physics_frame
	_check(not battle.active and not paused and pursuer.health.hp == pursuer.health.max_hp, "repli sans victoire ni réengagement immédiat")
	world.free()
	Sfx._release()
	await create_timer(0.25).timeout
	print("ÉCHEC" if failed else "OK tactique")
	quit(1 if failed else 0)
