class_name Combat
extends Node
## Rencontres : apparition des ennemis, choix du mode de combat et retour du
## joueur à la maison.

@export var world: World
@export var player: Player
@export var enemy_scene: PackedScene
## Rôdeur épineux : plus vif et plus fragile, il ne sort que la nuit.
@export var night_enemy_scene: PackedScene
## Part des apparitions nocturnes qui sont des rôdeurs.
@export_range(0.0, 1.0) var night_enemy_chance: float = 0.6
## Facultatif : sans cycle jour/nuit, jamais de rôdeur.
## Ennemi qui apparaît sur les bords de la forêt de l'est (Ground.forest_from_x).
@export var forest_enemy_scene: PackedScene
@export var day_night: DayNight
@export var max_enemies: int = 5
## Aucun ennemi n'apparaît plus près du joueur que cette distance.
@export var safe_distance: float = 1200.0
@export var spawn_timer: Timer
@export var turn_battle: TurnBattle
@export var hud: Hud
## En mode tour par tour, un ennemi plus proche que cette distance lance le combat.
@export var engage_distance: float = 500.0
## Un ennemi plus proche que cette distance fait passer l'aide en mode combat.
@export var alert_distance: float = 900.0
## Une créature se capture quand ses PV sont à cette part de son maximum, ou moins.
@export var capture_threshold: float = 0.5
@export var capture_cost: Dictionary[StringName, int] = {&"pierre": 3}
## Objet reçu pour chaque créature capturée.
@export var captured_item: StringName = &"esprit"
## Butin des ennemis apparus : objet -> chance de 0 à 1.
@export var enemy_loot: Dictionary[StringName, float] = {
	&"pierre": 0.6, &"maïs": 0.4, &"épée": 0.12, &"plastron": 0.12, &"amulette": 0.08,
}

@export var turn_based: bool = true
## Les créatures du pré restent à distance tant qu'on ne les approche pas.
@export var meadow_cells: Array[Vector2i] = [Vector2i(12, 18), Vector2i(11, 18)]
@export var meadow_aggro: float = 420.0
## Délai avant une nouvelle rencontre automatique après la fuite ou la défaite.
@export var disengage_time := 4.0

## Point de retour quand le joueur est vaincu.
var home: Vector2

var _threatened: bool = false
var _grace := 0.0


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	home = player.position
	world.enemy_clicked.connect(_engage)
	if world.build_village:
		world.ready.connect(_populate_meadow)
	spawn_timer.timeout.connect(spawn_enemy)
	world.home_set.connect(func(spot: Vector2) -> void: home = spot)
	player.health.died.connect(_on_player_died)
	turn_battle.state_changed.connect(_show_state)
	turn_battle.retreated.connect(func() -> void: _grace = disengage_time)
	turn_battle.capture_handler = try_capture
	turn_battle.hint.connect(func(text: String) -> void: hud.show_toast(hud.keys(text)))
	player.attack_missed.connect(func() -> void: hud.show_toast("Aucun ennemi à portée : approche-toi jusqu'à le toucher"))
	_show_state("")


func _populate_meadow() -> void:
	var used: Array[Vector2i] = []
	for anchor: Vector2i in meadow_cells:
		if used.size() >= max_enemies:
			return
		for direction: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
			var cell := anchor + direction
			if used.has(cell) or not world.is_walkable(cell) or Iso.cell_center(cell).distance_to(player.position) <= engage_distance:
				continue
			var enemy := _spawn_at(cell)
			enemy.aggro_range = meadow_aggro
			used.append(cell)
			break
	# Une rencontre accessible à pied depuis le village, à la lisière de la forêt.
	var edge := world.ground.forest_from_x
	if edge < 0 or edge >= world.grid_size.x or forest_enemy_scene == null or used.size() >= max_enemies:
		return
	for x: int in range(mini(edge + 2, world.grid_size.x - 1), edge - 1, -1):
		for y: int in world.grid_size.y:
			var offset := ceili(y / 2.0) * (1 if y % 2 else -1)
			var cell := Vector2i(x, floori(world.grid_size.y / 2.0) + offset)
			if not world.is_walkable(cell) or used.has(cell) or Iso.cell_center(cell).distance_to(player.position) <= engage_distance:
				continue
			if not world.route_to(cell).is_empty():
				_spawn_at(cell, forest_enemy_scene).aggro_range = meadow_aggro
				return


func _engage(enemy: Fighter) -> void:
	if not turn_based:
		player.attack(enemy)
		return
	var delta := Iso.world_to_grid(enemy.position - player.position).abs()
	if maxf(delta.x, delta.y) <= turn_battle.radius:
		turn_battle.start()
	else:
		player.walk_to(enemy.position)


func _physics_process(delta: float) -> void:
	_grace = maxf(0.0, _grace - delta)
	var threatened := player.nearest_hostile(alert_distance) != null
	if threatened != _threatened:
		_threatened = threatened
		hud.show_key_hints(&"combat" if threatened else &"explore")
		if threatened and not turn_based:
			hud.show_toast(hud.keys("Un ennemi approche ! {attack} ou clic sur lui pour frapper"))
	if turn_based and _grace <= 0.0 and not turn_battle.active and player.nearest_hostile(engage_distance) != null:
		turn_battle.start()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"capture"):
		try_capture(player.nearest_hostile(player.attack_range))
	elif event.is_action_pressed(&"combat_mode"):
		turn_based = not turn_based
		_show_state("")


## Capture la créature si elle est affaiblie et que le joueur peut payer. Renvoie vrai si c'est fait.
func try_capture(target: Fighter) -> bool:
	if target == null:
		hud.show_toast("Aucune créature à portée à capturer")
		return false
	if target.health.hp > target.health.max_hp * capture_threshold:
		hud.show_toast("Trop vigoureuse : frappe-la jusqu'à la moitié de ses PV, puis capture")
		return false
	if not world.inventory.spend(capture_cost):
		hud.show_toast("Il faut %s pour capturer" % hud.format_items(capture_cost))
		return false
	world.inventory.add(captured_item, 1)
	world.report_capture()
	hud.show_toast("Créature capturée ! Pose un autel de l'esprit pour l'invoquer")
	if target is AiFighter:
		(target as AiFighter).no_loot = true
	# Elle quitte le terrain sans compter comme une victoire.
	target.health.damage(target.health.hp)
	return true


func save_data() -> Dictionary:
	return {"turn_based": turn_based}


func load_data(data: Dictionary) -> void:
	turn_based = data.get("turn_based") == true
	_show_state("")


func _show_state(battle_text: String) -> void:
	if battle_text.is_empty():
		battle_text = "%s   ·   {combat_mode}" % ("Tactique" if turn_based else "Temps réel")
		hud.show_key_hints(&"combat" if _threatened else &"explore")
	else:
		hud.show_key_hints(&"turn")
	hud.show_combat(hud.keys(battle_text))


func enemies() -> Array[Node]:
	return get_tree().get_nodes_in_group(Fighter.GROUP).filter(
		func(fighter: Fighter) -> bool: return fighter.team == Fighter.Team.ENEMY)


## Fait apparaître un ennemi sur une case libre du bord de la carte.
func spawn_enemy() -> void:
	var foes := enemies()
	var reserve := world.build_village and night_enemy_scene != null and day_night != null and night_enemy_chance > 0.0 and max_enemies > 1
	if reserve:
		reserve = not foes.any(func(foe: AiFighter) -> bool: return foe.tactic == AiFighter.Tactic.SKIRMISH)
	if foes.size() >= max_enemies or (reserve and not day_night.is_night() and foes.size() >= max_enemies - 1):
		return
	var size := world.grid_size
	var cell := Vector2i(randi_range(0, size.x - 1), randi_range(0, size.y - 1))
	if randi() % 2 == 0:
		cell.x = [0, size.x - 1].pick_random()
	else:
		cell.y = [0, size.y - 1].pick_random()
	var spot := Iso.cell_center(cell)
	if not world.is_walkable(cell) or spot.distance_to(player.position) < safe_distance:
		return
	if reserve and day_night.is_night() and foes.size() == max_enemies - 1:
		if not world.ground.is_forest(cell):
			_spawn_at(cell, night_enemy_scene)
		return
	_spawn_at(cell)


func _spawn_at(cell: Vector2i, scene: PackedScene = null) -> AiFighter:
	if scene == null:
		scene = pick_enemy_scene(cell)
	var enemy := scene.instantiate() as AiFighter
	enemy.position = Iso.cell_center(cell)
	enemy.loot = enemy_loot
	world.add_child(enemy)
	return enemy


## Ennemi selon la case d'apparition et l'heure : sylvestre en forêt, rôdeur la nuit.
func pick_enemy_scene(cell: Vector2i = Vector2i(-1, -1)) -> PackedScene:
	if forest_enemy_scene != null and world.ground.is_forest(cell):
		return forest_enemy_scene
	var night := day_night != null and day_night.is_night()
	return night_enemy_scene if night and night_enemy_scene != null and randf() < night_enemy_chance else enemy_scene


func _on_player_died() -> void:
	if turn_battle.active:
		_grace = disengage_time
	player.stop_walking()
	player.position = home
	player.health.restore()
