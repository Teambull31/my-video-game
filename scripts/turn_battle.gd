class_name TurnBattle
extends Node
## Combat au tour par tour sur la grille du monde. Le reste du jeu est en pause.

signal state_changed(text: String)
signal finished
signal retreated
## Conseil au joueur ; les {actions} sont remplacées par leur touche.
signal hint(text: String)
## Un ennemi hors de portée de corps à corps a été cliqué.
signal target_clicked(target: Fighter)
signal roots_burst(center: Vector2i)
signal unit_moved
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
var round_number := 0
var current: Fighter
var _retreat := false
var _victories := 0
var _captures := 0
var _xp := 0
var _loot: Dictionary[StringName, int] = {}
## Fonction appelée pour capturer une créature ; renvoie vrai si elle est capturée.
var capture_handler: Callable

var _units: Array[Fighter] = []
var _cells: Dictionary[Fighter, Vector2i] = {}
## Chaque sylvestre vise le sol. La marque ne suit ni le lanceur ni sa cible.
var _roots: Dictionary[Fighter, Vector2i] = {}
var _moves_left: int = 0
var _actions_left: int = 0
var _player_turn: bool = false
var _player_defeated: bool = false
var _busy: bool = false


func _ready() -> void:
	player.health.died.connect(func() -> void: _player_defeated = true)
	player.defeated.connect(func(target: Fighter) -> void:
		if active:
			_xp += target.xp_reward)
	world.loot_granted.connect(func(items: Dictionary[StringName, int]) -> void:
		if active:
			for id: StringName in items:
				_loot[id] = _loot.get(id, 0) + items[id])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in") or event.is_action_pressed(&"zoom_out"):
		var zoom := player.camera.zoom.x + (0.05 if event.is_action_pressed(&"zoom_in") else -0.05)
		player.camera.zoom = Vector2.ONE * clampf(zoom, 0.3, 0.8)
		return
	if not _player_turn or _busy:
		return
	if event.is_action_pressed(&"harvest_click"):
		_click(world.event_position(event))
	elif event.is_action_pressed(&"attack"):
		_attack()
	elif event.is_action_pressed(&"capture"):
		_capture()
	elif event.is_action_pressed(&"retreat"):
		retreat()
	elif event.is_action_pressed(&"end_turn"):
		_end_turn()
	else:
		for action: StringName in MOVE_ACTIONS:
			if event.is_action_pressed(action):
				_move_player(MOVE_ACTIONS[action])
				return


func start() -> void:
	if active:
		return
	active = true
	player.stop_walking()
	world.cursor.hide()
	world.hud.close_windows()
	round_number = 0
	_retreat = false
	_victories = 0
	_captures = 0
	_xp = 0
	_loot.clear()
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
		unit.in_battle = true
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
	unit.in_battle = true
	unit.sprite.play("idle_%d" % unit.sector)


func is_cell_taken(cell: Vector2i) -> bool:
	return _cells.values().has(cell)


func _run() -> void:
	var index := 0
	while not _over():
		var unit := _units[index % _units.size()]
		_moves_left = move_points
		_actions_left = action_points
		current = unit
		if unit == player:
			round_number += 1
			_player_turn = true
			_report()
			await _turn_ended
			_player_turn = false
		else:
			state_changed.emit(unit.unit_name)
			await _ai_turn(unit)
		# Les vaincus sortent de la liste : on repart de la place actuelle de l'unité.
		index = _units.find(unit) + 1
	for unit: Fighter in _units:
		unit.in_battle = false
		if unit.health.died.is_connected(_remove.bind(unit)):
			unit.health.died.disconnect(_remove.bind(unit))
	current = null
	_roots.clear()
	_cells.clear()
	_units.clear()
	active = false
	get_tree().paused = false
	state_changed.emit("")
	finished.emit()
	if _retreat:
		retreated.emit()
		world.hud.show_toast("Repli   •   Éloigne-toi des ennemis")
	elif _player_defeated:
		world.hud.show_toast("Défaite   •   Retour au refuge")
	elif _victories + _captures > 0:
		var turns := "1 tour" if round_number == 1 else "%d tours" % round_number
		var result := "Victoire   •   %s   •   +%d XP" % [turns, _xp]
		if _captures > 0:
			result += "   •   1 esprit" if _captures == 1 else "   •   %d esprits" % _captures
		if not _loot.is_empty():
			result += "   •   " + world.hud.format_items(_loot)
		world.hud.show_toast(result)


func _over() -> bool:
	return _retreat or _player_defeated or not _units.any(
		func(unit: Fighter) -> bool: return unit.team == Fighter.Team.ENEMY)


func _remove(unit: Fighter) -> void:
	if unit.team == Fighter.Team.ENEMY:
		if unit is AiFighter and unit.no_loot:
			_captures += 1
		else:
			_victories += 1
	_units.erase(unit)
	_cells.erase(unit)
	_roots.erase(unit)


func _report() -> void:
	state_changed.emit("Tour par tour, à toi : %d PM, %d PA. {attack} : attaquer (%d PA)   {end_turn} : fin du tour"
		% [_moves_left, _actions_left, attack_cost])


func retreat() -> void:
	if not can_act(0):
		return
	if _adjacent_hostile(player) != null:
		hint.emit("Éloigne-toi du corps à corps pour fuir")
		return
	_retreat = true
	_end_turn()


func _end_turn() -> void:
	if can_act(0):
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


func cell_of(fighter: Fighter) -> Vector2i:
	return _cells[fighter]


## Résolution immédiate de la case. Le mouvement visuel n'utilise aucun PM.
func relocate_player(cell: Vector2i, leap: bool) -> void:
	if cell == player_cell():
		return
	var delta := player.position - Iso.cell_center(cell)
	player.face(Iso.sector(-delta * Vector2(1.0, 2.0)))
	_cells[player] = cell
	player.position = Iso.cell_center(cell)
	var tween := player.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(func(t: float) -> void:
		player.sprite.position = delta * (1.0 - t)
		if leap:
			player.sprite.position.y -= 4.0 * t * (1.0 - t) * 114.0
	, 0.0, 1.0, 0.28 if leap else 0.16)


func units() -> Array[Fighter]:
	return _units


func remaining() -> Vector2i:
	return Vector2i(_actions_left, _moves_left)


func unit_at(cell: Vector2i) -> Fighter:
	return _cells.find_key(cell)


## Parcours entre les centres des cases. On peut frôler un angle, mais pas
## tirer en diagonale entre deux obstacles qui se touchent.
func has_sight(origin: Vector2i, goal: Vector2i) -> bool:
	var distance := (goal - origin).abs()
	var step := (goal - origin).sign()
	var cell := origin
	while cell != goal:
		var done := (cell - origin).abs()
		var x := (2 * done.x + 1) * distance.y
		var y := (2 * done.y + 1) * distance.x
		if x == y and _opaque(cell + Vector2i(step.x, 0)) and _opaque(cell + Vector2i(0, step.y)):
			return false
		if x <= y:
			cell.x += step.x
		if x >= y:
			cell.y += step.y
		if cell != goal and _opaque(cell):
			return false
	return true


func _opaque(cell: Vector2i) -> bool:
	return is_cell_taken(cell) or (not world.is_walkable(cell) and not world._is_open_water(cell))


## Le centre du losange reste cliquable, même derrière une autre créature.
func pointed_cell(point: Vector2) -> Vector2i:
	var cell := Vector2i(Iso.world_to_grid(point).floor())
	if is_cell_taken(cell) or Iso.cell_center(cell).distance_to(point) < 24.0:
		return cell
	var best := 58.0
	for unit: Fighter in _units:
		var distance := point.distance_to(unit.position + Vector2.UP * 78.0)
		if distance < best:
			best = distance
			cell = _cells[unit]
	return cell


func path_to(cell: Vector2i, parents: Dictionary[Vector2i, Vector2i]) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if parents.has(cell):
		while cell != _cells[player]:
			path.push_front(cell)
			cell = parents[cell]
	return path


func _click(world_position: Vector2) -> void:
	var cell := pointed_cell(world_position)
	var unit := unit_at(cell)
	if unit != null and unit.team != player.team:
		if _distance(player, unit) == 1:
			_attack(unit)
		else:
			target_clicked.emit(unit)
		return
	var path := path_to(cell, reachable())
	if path.is_empty():
		hint.emit("Choisis une case bleue ou un adversaire")
		return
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
	var tactic := (unit as AiFighter).tactic if unit is AiFighter else AiFighter.Tactic.MELEE
	if tactic == AiFighter.Tactic.ROOTS:
		if _roots.has(unit):
			_burst(unit)
			await get_tree().create_timer(step_duration * 3.0).timeout
			return
		_moves_left = 2
	elif tactic == AiFighter.Tactic.SKIRMISH:
		_moves_left = 4
	while not _over():
		var target := _nearest_hostile(unit)
		if tactic == AiFighter.Tactic.ROOTS and _distance(unit, target) <= 4:
			_roots[unit] = _cells[target]
			unit.sector = Iso.sector((target.position - unit.position) * Vector2(1.0, 2.0))
			unit.sprite.play("pickup_%d" % unit.sector)
			state_changed.emit("Racines")
			await get_tree().create_timer(step_duration * 2.0).timeout
			return
		elif _distance(unit, target) == 1:
			if _actions_left < attack_cost:
				return
			_actions_left -= attack_cost
			unit.strike(target)
			await get_tree().create_timer(step_duration * 2.0).timeout
			if tactic == AiFighter.Tactic.SKIRMISH:
				await _withdraw(unit)
				return
		else:
			if _moves_left <= 0:
				return
			var cell := _step_toward(unit, _cells[target])
			if cell == _cells[unit]:
				return
			_moves_left -= 1
			await _step(unit, cell)


func root_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for center: Vector2i in _roots.values():
		for offset: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var cell := center + offset
			if world.is_in_grid(cell) and not cells.has(cell):
				cells.append(cell)
	return cells


func danger_at(cell: Vector2i) -> int:
	var damage := 0
	for caster: Fighter in _roots:
		if _manhattan(_roots[caster], cell) <= 1:
			damage += caster.attack_damage * 2
	return damage


func _burst(caster: Fighter) -> void:
	var center := _roots[caster]
	_roots.erase(caster)
	roots_burst.emit(center)
	# Une cible vaincue est immédiatement retirée de la liste des combattants.
	for target: Fighter in _units.duplicate():
		if target.team != caster.team and _manhattan(_cells[target], center) <= 1:
			caster.strike(target, caster.attack_damage * 2)
			if _player_defeated:
				break
	state_changed.emit("Racines")


## Le rôdeur utilise au plus deux des PM restants pour s'écarter de tous ses adversaires.
func _withdraw(unit: Fighter) -> void:
	for i: int in mini(_moves_left, 2):
		if _over():
			return
		var destination := _cells[unit]
		var best := _distance(unit, _nearest_hostile(unit))
		for step: Vector2i in ORTHOGONAL:
			var cell := _cells[unit] + step
			if not _can_enter(unit, cell):
				continue
			var distance := 999
			for other: Fighter in _units:
				if other.team != unit.team:
					distance = mini(distance, _manhattan(cell, _cells[other]))
			if distance > best:
				best = distance
				destination = cell
		if destination == _cells[unit]:
			return
		_moves_left -= 1
		await _step(unit, destination)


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
	unit_moved.emit()


func _can_enter(unit: Fighter, cell: Vector2i) -> bool:
	if not _is_free(cell):
		return false
	var building := world.building_at(cell)
	return unit.team == Fighter.Team.PLAYER or building == null or building.open_to_all


## Recherche orthogonale qui tient compte des combattants et contourne les murs.
func _step_toward(unit: Fighter, goal: Vector2i) -> Vector2i:
	var origin := _cells[unit]
	var queue: Array[Vector2i] = [origin]
	var first: Dictionary[Vector2i, Vector2i] = {origin: origin}
	var i := 0
	while i < queue.size():
		var here := queue[i]
		i += 1
		for direction: Vector2i in ORTHOGONAL:
			var cell := here + direction
			if cell == goal:
				return first[here]
			if first.has(cell) or not _can_enter(unit, cell):
				continue
			first[cell] = cell if here == origin else first[here]
			queue.append(cell)
	return origin


## La case centrale de l'explosion ne repousse pas. Les obstacles arrêtent le recul.
func push_from(unit: Fighter, center: Vector2i) -> void:
	if not _cells.has(unit):
		return
	var direction := _cells[unit] - center
	var destination := _cells[unit] + direction
	if absi(direction.x) + absi(direction.y) != 1 or not _can_enter(unit, destination):
		return
	_cells[unit] = destination
	unit.position = Iso.cell_center(destination)
	unit.sprite.position = -Iso.grid_to_world(direction)
	create_tween().tween_property(unit.sprite, "position", Vector2.ZERO, step_duration).set_trans(Tween.TRANS_QUAD)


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
