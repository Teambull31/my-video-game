extends SceneTree
## Contrôles de classe, déplacement, rebond, temps de relance et fin d'invocation.

const START := Vector2i(15, 15)
const SPECIAL := Spells.Kind.SPECIAL

var world: World
var battle: TurnBattle
var magic: Spells
var job: HeroClass
var combat: Combat
var failed := false


func _initialize() -> void:
	create_timer(18.0).timeout.connect(func() -> void:
		printerr("ÉCHEC du test des classes, délai dépassé")
		quit(1))
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr("ÉCHEC ", message)


func _finish() -> void:
	for unit: Fighter in battle.units().duplicate():
		if unit.team == Fighter.Team.ENEMY:
			unit.health.damage(999)
	battle._end_turn()
	await create_timer(0.65).timeout
	_check(not paused and not battle.active, "fin du combat")
	_check(not world.hud.deck._slots[SPECIAL].visible, "cinquième sort masqué en exploration")
	world.player.position = Iso.cell_center(START)
	world.player.camera.reset_smoothing()


func _next_turn() -> void:
	battle._end_turn()
	while battle.active and not battle.can_act(0):
		await process_frame


func _run() -> void:
	SaveGame.path = "user://test_classes.json"
	Settings.path = "user://test_classes.cfg"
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
	magic = world.get_node("Spells")
	job = world.get_node("HeroClass")
	var hero := world.player
	hero.camera.reset_smoothing()
	await process_frame
	for id: StringName in HeroClass.CLASSES:
		job.choose(id)
		var sheet: Texture2D = HeroClass.CLASSES[id]["sheet"]
		_check(hero.sprite.sprite_frames.get_frame_texture(&"idle_2", 0).atlas == sheet, "apparence en jeu")
		_check(world.hud.get_node("Status/Profile/Portrait").texture.atlas == sheet, "portrait")
		_check(world.hud.deck._slots[SPECIAL].icon.atlas == sheet, "icône de classe")
		_check(not magic.cast(SPECIAL, null, START + Vector2i.RIGHT), "sort réservé au mode tactique")
	_check(world.hud.keys("{spell_1}{spell_2}{spell_3}{spell_4}{spell_5}") == "12345", "numéros des sorts")

	job.choose(&"aventurier")
	world._place(world.dirt_resource_scene.instantiate(), START + Vector2i.LEFT)
	var leap := START + Vector2i.LEFT * 3
	var first := combat._spawn_at(START + Vector2i.DOWN * 3)
	battle.start()
	await process_frame
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_5
		key.pressed = down
		root.push_input(key, true)
		await process_frame
	_check(magic.selected == SPECIAL and magic.overlay.attack_cells.has(leap), "raccourci 5 et bond derrière un rocher")
	_check(not magic.aim(START + Vector2i.LEFT) and not magic.aim(START + Vector2i.DOWN * 3), "refus des cases occupées")
	_check(battle.remaining() == Vector2i(6, 3) and magic.aim(leap), "aucun PA perdu à la visée")
	_check(battle.player_cell() == leap and battle.remaining() == Vector2i(3, 3), "bond sans PM")
	_check(not magic.cast(SPECIAL, null, START), "un seul bond")
	job.choose(&"mage")
	_check(job.current == &"aventurier", "classe verrouillée pendant le combat")
	await _next_turn()
	_check(not magic.special.available(), "un tour complet de relance")
	await _next_turn()
	_check(magic.special.available(), "retour du sort au troisième tour")
	await _finish()

	job.choose(&"guerrier")
	var near := START + Vector2i.RIGHT * 3
	var behind := START + Vector2i.LEFT * 2
	first = combat._spawn_at(near)
	combat._spawn_at(behind)
	var diagonal := START + Vector2i.ONE
	combat._spawn_at(diagonal)
	battle.start()
	magic.select(SPECIAL)
	_check(not magic.aim(behind) and not magic.aim(diagonal), "la percée ne traverse pas les obstacles et suit un axe")
	_check(magic.aim(near) and first.health.hp == 5, "frappe solaire")
	_check(battle.player_cell() == near - Vector2i.RIGHT and battle.remaining() == Vector2i(3, 3), "arrivée au contact")
	await _finish()

	job.choose(&"mage")
	first = combat._spawn_at(near)
	var other := combat._spawn_at(near + Vector2i.DOWN * 2)
	var far := combat._spawn_at(START + Vector2i.UP * 3)
	battle.start()
	_check(magic.special.preview(near) == [START, near, near + Vector2i.DOWN * 2], "prévision du rebond")
	magic.select(SPECIAL)
	magic._preview(near)
	_check(first.expected_damage == 9 and other.expected_damage == 5 and far.expected_damage == 0, "aperçu des deux pertes de PV")
	magic.select(-1)
	_check(first.expected_damage == 0 and other.expected_damage == 0, "annulation sans laisser de prévision")
	_check(magic.cast(SPECIAL, null, near), "arc stellaire")
	_check(first.health.hp == 6 and other.health.hp == 10 and far.health.hp == 15, "le rebond touche seulement la seconde cible prévue")
	await _finish()

	job.choose(&"dompteur")
	first = combat._spawn_at(near)
	battle.start()
	await process_frame
	var button := world.hud.deck._slots[SPECIAL]
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = button.get_global_rect().get_center()
		click.pressed = down
		root.push_input(click, true)
		await process_frame
	var guard_cell := near - Vector2i.RIGHT
	_check(magic.selected == SPECIAL and magic.aim(guard_cell), "invocation depuis la barre")
	var guardian := battle.unit_at(guard_cell)
	_check(guardian != null and guardian.health.hp == 25 and battle.remaining() == Vector2i(2, 3), "golem allié")
	await _next_turn()
	_check(first.health.hp < first.health.max_hp, "le golem agit dans le tour")
	await _next_turn()
	_check(not magic.special.available(), "pas de second golem tant que le premier est actif")
	await _finish()
	_check(not is_instance_valid(guardian), "départ du golem après le combat")
	world.free()
	Sfx._release()
	await create_timer(0.3).timeout
	print("ÉCHEC" if failed else "OK classes")
	quit(1 if failed else 0)
