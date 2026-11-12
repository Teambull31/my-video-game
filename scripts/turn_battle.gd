class_name TurnBattle
extends Node
## Combat au tour par tour sur la grille du monde. Le reste du jeu est en pause.

signal state_changed(text: String)
signal finished
## Conseil au joueur ; les {actions} sont remplacées par leur touche.
signal hint(text: String)
## Un ennemi hors de portée de corps à corps a été cliqué.
signal target_clicked(target: Fighter)
signal _turn_ended

const ORTHOGONAL: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
## Les quatre touches de direction suivent les axes de la grille.
const MOVE_ACTIONS: Dictionary[StringName, Vector2i] = {
	&"move_up": Vector2i(0, -1), &"move_right": Vector2i(1, 0),
	&"move_down": Vector2i(0, 1), &"move_left": Vector2i(-1, 0),
}

@export var world: World
@export var player: Player
@export var move_points: int = 3
@export var action_points: int = 6
@export var attack_cost: int = 3
@export var step_duration: float = 0.15
## Les combattants à moins de ce nombre de cases du joueur participent.
@export var radius: float = 6.0

var active: bool = false
## Fonction appelée pour capturer une créature ; renvoie vrai si elle est capturée.
var capture_handler: Callable

var _units: Array[Fighter] = []
var _cells: Dictionary[Fighter, Vector2i] = {}
var _moves_left: int = 0
var _actions_left: int = 0
var _player_turn: bool = false
var _player_defeated: bool = false
var _busy: bool = false


func _ready() -> void:
	player.health.died.connect(func() -> void: _player_defeated = true)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_turn or _busy:
		return
	if event.is_action_pressed(&"harvest_click"):
		_click(world.get_global_mouse_position())
	elif event.is_action_pressed(&"attack"):
		_attack()
	elif event.is_action_pressed(&"capture"):
		_capture()
	elif event.is_action_pressed(&"end_turn"):
		_end_turn()
	else:
		for action: StringName in MOVE_ACTIONS:
			if event.is_action_pressed(action):
				_move_player(MOVE_ACTIONS[action])
				return


func start() -> void:
	active = true
	_player_defeated = false
	get_tree().paused = true
	_units = [player]
	_cells.clear()
	var center := Iso.world_to_grid(player.position)
	for fighter: Fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		var offset := Iso.world_to_grid(fighter.position) - center
		if fighter != player and fighter.health.hp > 0 and maxf(absf(offset.x), absf(offset.y)) <= radius:
			_units.append(fighter)
			fighter.health.died.connect(_remove.bind(fighter), CONNECT_ONE_SHOT)
	for unit: Fighter in _units:
		_cells[unit] = _free_cell_near(Vector2i(Iso.world_to_grid(unit.position).floor()))
		unit.position = Iso.cell_center(_cells[unit])
		# Les animations continuent pendant la pause.
		unit.sprite.process_mode = Node.PROCESS_MODE_ALWAYS
		unit.sprite.play("idle_%d" % unit.sector)
	_run()


## Vrai si le joueur peut agir maintenant pour ce coût en PA.
func can_act(cost: int) -> bool:
	return _player_turn and not _busy and _actions_left >= cost


## Retire des PA au joueur après une action extérieure (sort).
func spend(cost: int) -> void:
	_actions_left -= cost
	_after_player_action()


## Fait entrer un combattant dans le combat en cours.
func add_unit(unit: Fighter) -> void:
	_units.append(unit)
	unit.health.died.connect(_remove.bind(unit), CONNECT_ONE_SHOT)
	_cells[unit] = _free_cell_near(Vector2i(Iso.world_to_grid(unit.position).floor()))
	unit.position = Iso.cell_center(_cells[unit])
	unit.sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	unit.sprite.play("idle_%d" % unit.sector)


func is_cell_taken(cell: Vector2i) -> bool:
	return _cells.values().has(cell)


func _run() -> void:
	var index := 0
	while not _over():
		var unit := _units[index % _units.size()]
		_moves_left = move_points
		_actions_left = action_points
		if unit == player:
			_player_turn = true
			_report()
			await _turn_ended
			_player_turn = false
		else:
			state_changed.emit("Tour par tour : tour %s" % ("d'un allié" if unit.team == Fighter.Team.PLAYER else "de l'adversaire"))
			await _ai_turn(unit)
		# Les vaincus sortent de la liste : on repart de la place actuelle de l'unité.
		index = _units.find(unit) + 1
	for unit: Fighter in _units:
		unit.sprite.process_mode = Node.PROCESS_MODE_INHERIT
	active = false
	get_tree().paused = false
	state_changed.emit("")
	finished.emit()


func _over() -> bool:
	return _player_defeated or not _units.any(
		func(unit: Fighter) -> bool: return unit.team == Fighter.Team.ENEMY)


func _remove(unit: Fighter) -> void:
	_units.erase(unit)
	_cells.erase(unit)


func _report() -> void:
	state_changed.emit("Tour par tour, à toi : %d PM, %d PA. {attack} : attaquer (%d PA)   {end_turn} : fin du tour"
		% [_moves_left, _actions_left, attack_cost])


func _end_turn() -> void:
	_turn_ended.emit()


func _move_player(direction: Vector2i) -> void:
	var cell := _cells[player] + direction
	if _moves_left <= 0 or not _is_free(cell):
		return
	_moves_left -= 1
	await _step(player, cell)
	_after_player_action()


## Cases que le joueur peut atteindre ce tour, chacune avec la case d'où l'on vient.
func reachable() -> Dictionary[Vector2i, Vector2i]:
	var origin := _cells[player]
	var parents: Dictionary[Vector2i, Vector2i] = {}
	var frontier: Array[Vector2i] = [origin]
	for depth: int in _moves_left:
		var next_frontier: Array[Vector2i] = []
		for cell: Vector2i in frontier:
			for direction: Vector2i in ORTHOGONAL:
				var neighbor := cell + direction
				if neighbor != origin and not parents.has(neighbor) and _is_free(neighbor):
					parents[neighbor] = cell
					next_frontier.append(neighbor)
		frontier = next_frontier
	return parents


func player_cell() -> Vector2i:
	return _cells[player]


## Clic : ennemi voisin = frapper, ennemi lointain = sort, case atteignable = s'y rendre.
func _click(world_position: Vector2) -> void:
	for unit: Fighter in _units:
		# Le buste est à mi-hauteur du sprite, au-dessus des pieds.
		if unit.team != player.team and world_position.distance_to(unit.position + Vector2(0.0, -90.0)) <= 110.0:
			if _distance(player, unit) == 1:
				_attack(unit)
			else:
				target_clicked.emit(unit)
			return
	var cell := Vector2i(Iso.world_to_grid(world_position).floor())
	var parents := reachable()
	if not parents.has(cell):
		hint.emit("Case trop loin : tu ne peux aller que sur les cases bleues")
		return
	var path: Array[Vector2i] = []
	while cell != _cells[player]:
		path.push_front(cell)
		cell = parents[cell]
	for step: Vector2i in path:
		_moves_left -= 1
		await _step(player, step)
	_after_player_action()


func _attack(target: Fighter = null) -> void:
	if target == null:
		target = _adjacent_hostile(player)
	if target == null:
		hint.emit("Ennemi trop loin : avance avec {move_up}{move_left}{move_down}{move_right}, ou finis le tour avec {end_turn}")
		return
	if _actions_left < attack_cost:
		hint.emit("Plus assez de PA : finis le tour avec {end_turn}")
		return
	_actions_left -= attack_cost
	player.strike(target)
	_after_player_action()


func _capture() -> void:
	if _actions_left < attack_cost:
		hint.emit("Plus assez de PA : finis le tour avec {end_turn}")
	elif capture_handler.call(_adjacent_hostile(player)):
		_actions_left -= attack_cost
		_after_player_action()


func _after_player_action() -> void:
	_report()
	if _over() or (_moves_left <= 0 and _actions_left < attack_cost):
		_end_turn()


func _ai_turn(unit: Fighter) -> void:
	while not _over():
		var target := _nearest_hostile(unit)
		if _distance(unit, target) == 1:
			if _actions_left < attack_cost:
				return
			_actions_left -= attack_cost
			unit.strike(target)
			await get_tree().create_timer(step_duration * 2.0).timeout
		else:
			var cell := _step_toward(unit, _cells[target])
			if _moves_left <= 0 or cell == _cells[unit]:
				return
			_moves_left -= 1
			await _step(unit, cell)


func _step(unit: Fighter, cell: Vector2i) -> void:
	_busy = true
	var destination := Iso.cell_center(cell)
	unit.sector = Iso.sector((destination - unit.position) * Vector2(1.0, 2.0))
	if unit == player:
		player.face(unit.sector)
	unit.sprite.play("run_%d" % unit.sector)
	_cells[unit] = cell
	var tween := create_tween()
	tween.tween_property(unit, "position", destination, step_duration)
	await tween.finished
	unit.sprite.play("idle_%d" % unit.sector)
	_busy = false


## Prochaine case vers la cible : celle du plus court chemin si elle est libre et
## voisine par un côté, sinon la case voisine libre qui rapproche le plus.
func _step_toward(unit: Fighter, goal: Vector2i) -> Vector2i:
	var best := _cells[unit]
	var next := world.next_cell(best, goal, unit.team == Fighter.Team.PLAYER)
	if _manhattan(next, best) == 1 and _is_free(next):
		return next
	for direction: Vector2i in ORTHOGONAL:
		var cell := _cells[unit] + direction
		if _is_free(cell) and _manhattan(cell, goal) < _manhattan(best, goal):
			best = cell
	return best


func _nearest_hostile(unit: Fighter) -> Fighter:
	var nearest: Fighter = null
	for other: Fighter in _units:
		if other.team != unit.team and (nearest == null or _distance(unit, other) < _distance(unit, nearest)):
			nearest = other
	return nearest


func _adjacent_hostile(unit: Fighter) -> Fighter:
	var target := _nearest_hostile(unit)
	return target if target != null and _distance(unit, target) == 1 else null


func _distance(a: Fighter, b: Fighter) -> int:
	return _manhattan(_cells[a], _cells[b])


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _is_free(cell: Vector2i) -> bool:
	return world.is_walkable(cell) and not _cells.values().has(cell)


## Première case libre en s'éloignant de la case demandée.
func _free_cell_near(cell: Vector2i) -> Vector2i:
	for reach: int in 6:
		for x: int in range(-reach, reach + 1):
			for y: int in range(-reach, reach + 1):
				if _is_free(cell + Vector2i(x, y)):
					return cell + Vector2i(x, y)
	return cell
