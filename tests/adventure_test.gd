extends SceneTree
## Parcours entre le menu, le village et la reprise d'un emplacement de test.

var _failed := false


func _initialize() -> void:
	create_timer(20.0).timeout.connect(func() -> void:
		printerr("ÉCHEC : délai dépassé")
		quit(1))
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		printerr("ÉCHEC : ", message)


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _click(control: Control) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = control.get_global_rect().get_center()
		click.pressed = down
		root.push_input(click, true)
		await process_frame


func _run() -> void:
	SaveGame.slot_base = "user://test_adventure"
	Settings.path = "user://test_adventure.cfg"
	var menu := load("res://ui/main_menu.tscn").instantiate() as MainMenu
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.select_slot(1)
	menu.new_button.pressed.emit()
	await process_frame
	await process_frame
	await _click(menu.classes.get_child(2))
	_check(menu.classes.selected == 2 and menu.creation.get_node("Prompt").text.contains("Arc stellaire"), "choix de la carte Mage")
	seed(133)
	menu.creation.get_node("Play").pressed.emit()
	await scene_changed
	var world := current_scene as World
	_check(world.get_node("HeroClass").current == &"mage" and world.get_node("Spells").power_bonus == 3, "menu et classe")
	_check(world.get_node("Combat").turn_based, "mode initial")
	for i: int in 10:
		await physics_frame
	var atlas := world.hud.travel_map
	await _press(KEY_M)
	_check(paused and atlas.visible and atlas._spots.has("Sylvestre") and atlas._spots.has("Marchand"), "carte et destinations")
	for cell: Vector2i in [Vector2i.ZERO, world.merchant_cell, world.grid_size - Vector2i.ONE]:
		_check(atlas._cell(atlas._on_map(cell)) == cell, "coordonnées de la carte")
	await _press(KEY_ESCAPE)
	_check(not paused and not atlas.visible and not world.hud.options_panel.visible, "fermeture de la carte")
	var merchant := world._occupied[world.merchant_cell]
	world._click(merchant.position)
	for i: int in 240:
		await physics_frame
		if world.hud.shop_panel.visible:
			break
	_check(world.hud.shop_panel.visible, "boutique au clic")
	world.hud.show_builds(true)
	await process_frame
	await process_frame
	var slot := world.hud.build_bar.get_child(2) as Control
	await _click(slot)
	_check(world._build_index == 2, "sélection d'un plan au clic")
	world.hud.close_windows()
	world.get_node("Combat").turn_based = false
	world.save_state()
	change_scene_to_file("res://ui/main_menu.tscn")
	await scene_changed
	await process_frame
	(current_scene as MainMenu).continue_button.pressed.emit()
	await scene_changed
	world = current_scene as World
	_check(world.get_node("HeroClass").current == &"mage" and not world.get_node("Combat").turn_based, "sauvegarde de la classe et du mode")
	var combat: Combat = world.get_node("Combat")
	combat.turn_based = true
	atlas = world.hud.travel_map
	await process_frame
	await process_frame
	await _click(world.hud.deck._tools.get_child(3))
	await process_frame
	_check(atlas.visible and paused, "ouverture de la carte à la souris")
	for button: Button in atlas._list.get_children():
		if button.text == "Sylvestre":
			await _click(button)
			break
	_check(not paused and not atlas.visible and not world.player.route.is_empty(), "départ à pied au clic")
	for i: int in 480:
		await physics_frame
		if combat.turn_battle.active or not world.player.is_walking():
			break
	_check(combat.turn_battle.active and world.player.route.is_empty(), "le combat interrompt le trajet")
	if combat.turn_battle.active:
		await _press(KEY_M)
		_check(not atlas.visible and paused, "pas de carte pendant le combat")
		combat.turn_battle.retreat()
	SaveGame.erase()
	unload_current_scene()
	Sfx._release()
	await create_timer(0.25).timeout
	print("ÉCHEC" if _failed else "OK aventure")
	quit(1 if _failed else 0)
