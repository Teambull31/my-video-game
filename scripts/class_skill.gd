class_name ClassSkill
extends RefCounted
## Le cinquième sort n'existe qu'en combat tactique. La prévisualisation et
## la résolution utilisent les mêmes cibles, y compris le rebond de l'arc.

const GUARDIAN := preload("res://scenes/guardian.tscn")
const DELAY := 2

var class_id: StringName = &"aventurier"
var battle: TurnBattle
var _ready_round := 0
var _guardian: AiFighter

var data: Dictionary:
	get:
		return HeroClass.CLASSES[class_id]


func reset() -> void:
	_ready_round = 0
	if is_instance_valid(_guardian):
		_guardian.remove_from_group(Fighter.GROUP)
		_guardian.queue_free()
	_guardian = null


func lock_label() -> String:
	if is_instance_valid(_guardian) and _guardian.health.hp > 0:
		return "Actif"
	var wait := _ready_round - battle.round_number
	return "%d t" % wait if wait > 0 else ""


func available() -> bool:
	return battle.active and battle.can_act(data["cost"]) and lock_label().is_empty()


func description() -> String:
	return "%s   •   %d PA   •   Portée %d\n%s\nRelance tous les deux tours." % [
		data["skill"], data["cost"], data["range"], data["effect"]]


func candidates() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not available():
		return result
	var radius: int = data["range"]
	for x: int in range(-radius, radius + 1):
		for y: int in range(-radius, radius + 1):
			var cell := battle.player_cell() + Vector2i(x, y)
			if _valid(cell):
				result.append(cell)
	return result


func _valid(cell: Vector2i) -> bool:
	var start := battle.player_cell()
	var delta := cell - start
	if not battle.world.is_in_grid(cell) or delta == Vector2i.ZERO or absi(delta.x) + absi(delta.y) > data["range"]:
		return false
	if class_id == &"aventurier" or class_id == &"dompteur":
		return battle.world.is_walkable(cell) and not battle.is_cell_taken(cell)
	var target := battle.unit_at(cell)
	if target == null or target.team == battle.player.team:
		return false
	if class_id == &"mage":
		return battle.has_sight(start, cell)
	if delta.x != 0 and delta.y != 0:
		return false
	var step := delta.sign()
	var next := start + step
	while next != cell:
		if not battle.world.is_walkable(next) or battle.is_cell_taken(next):
			return false
		next += step
	return true


func _bounce(cell: Vector2i) -> Fighter:
	var best := 4
	var target: Fighter
	for other: Fighter in battle.units():
		if other.team == battle.player.team:
			continue
		var point := battle.cell_of(other)
		var distance := absi(cell.x - point.x) + absi(cell.y - point.y)
		if distance > 0 and distance < best and battle.has_sight(cell, point):
			target = other
			best = distance
	return target


func preview(cell: Vector2i) -> Array[Vector2i]:
	var points: Array[Vector2i] = [battle.player_cell(), cell]
	if class_id == &"mage":
		var second := _bounce(cell)
		if second != null:
			points.append(battle.cell_of(second))
	elif class_id == &"guerrier":
		var approach := cell - (cell - points[0]).sign()
		if approach != points[0]:
			points.insert(1, approach)
	return points


## Même ordre et mêmes arrondis pour le survol et l'exécution du sort.
func hits(points: Array[Vector2i], bolt_power: int) -> Dictionary[Fighter, int]:
	var result: Dictionary[Fighter, int] = {}
	if class_id == &"guerrier":
		result[battle.unit_at(points.back())] = battle.player.attack_damage + 3
	elif class_id == &"mage":
		result[battle.unit_at(points[1])] = bolt_power
		if points.size() == 3:
			result[battle.unit_at(points[2])] = ceili(bolt_power * 0.5)
	return result


func tip(cell: Vector2i, bolt_power: int) -> String:
	var info: String = data["skill"]
	if not _valid(cell):
		match class_id:
			&"guerrier":
				return info + "   •   Vise un ennemi en ligne droite, sans obstacle"
			&"mage":
				return info + "   •   Vise un ennemi en ligne de vue"
		return info + "   •   Choisis une case libre en surbrillance"
	var landing := cell
	var damage := hits(preview(cell), bolt_power).values()
	match class_id:
		&"guerrier":
			info += "   •   −%d PV" % damage[0]
			landing -= (cell - battle.player_cell()).sign()
		&"mage":
			info += "   •   −%d PV" % damage[0]
			if damage.size() > 1:
				info += "   •   Rebond −%d PV" % damage[1]
			return info
		&"dompteur":
			info += "   •   Golem de 25 PV"
		&"aventurier":
			info += "   •   Aucun PM dépensé"
	if battle.danger_at(landing) > 0:
		info += "   •   Racines −%d PV" % battle.danger_at(landing)
	return info


func cast(cell: Vector2i, bolt_power: int) -> bool:
	if not available() or not _valid(cell):
		return false
	var points := preview(cell)
	var player := battle.player
	var damage := hits(points, bolt_power)
	var color: Color = data["color"]
	SkillTrail.play(battle.world, points, color.lightened(0.35), class_id)
	match class_id:
		&"aventurier":
			battle.relocate_player(cell, true)
			player.play_action()
		&"guerrier":
			battle.relocate_player(cell - (cell - battle.player_cell()).sign(), false)
		&"dompteur":
			_guardian = GUARDIAN.instantiate() as AiFighter
			_guardian.position = Iso.cell_center(cell)
			battle.world.add_child(_guardian)
			battle.add_unit(_guardian)
			player.play_action()
	for foe: Fighter in damage:
		player.strike(foe, damage[foe])
	_ready_round = battle.round_number + DELAY
	battle.world.hud.show_toast(data["skill"])
	battle.spend(data["cost"])
	return true
