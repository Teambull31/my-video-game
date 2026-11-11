class_name Shelter
extends Node
## Habitat : une pièce fermée par des murs et des portes abrite le joueur.
## Son confort accélère la régénération des PV.

signal comfort_changed(comfort: int)

@export var world: World
@export var player: Player
@export var hud: Hud
@export var update_timer: Timer
## Au-delà, l'espace est considéré comme ouvert.
@export var max_room_cells: int = 80
## Confort d'une pièce vide.
@export var base_comfort: int = 1
@export var regen_per_comfort: float = 0.5
## Opacité des murs de la pièce où se trouve le joueur.
@export var wall_alpha: float = 0.3

var _outdoor_regen: float
var _faded: Array[Building] = []


func _ready() -> void:
	_outdoor_regen = player.health.regen_per_second
	update_timer.timeout.connect(update)
	update()


func update() -> void:
	var walls: Array[Building] = []
	var comfort := room_comfort(Vector2i(Iso.world_to_grid(player.position).floor()), walls)
	for wall: Building in _faded:
		if is_instance_valid(wall):
			wall.modulate.a = 1.0
	_faded = walls if comfort >= 0 else ([] as Array[Building])
	for wall: Building in _faded:
		wall.modulate.a = wall_alpha
	var bonus := maxf(comfort, 0.0) * regen_per_comfort
	player.health.regen_per_second = _outdoor_regen + bonus
	comfort_changed.emit(comfort)
	hud.show_shelter("Dehors" if comfort < 0 else "Abri : confort %d (+%.1f PV/s)" % [comfort, bonus])


## Confort de la pièce fermée qui contient la case, ou -1 si l'espace est ouvert.
## Remplit `walls` avec les murs et portes rencontrés.
func room_comfort(start: Vector2i, walls: Array[Building] = []) -> int:
	var comfort := base_comfort
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var building := world.building_at(cell)
		if not world.is_in_grid(cell) or seen.size() > max_room_cells:
			return -1
		if building != null and building.is_room_boundary:
			if cell == start:
				return -1
			if not walls.has(building):
				walls.append(building)
			continue
		if building != null:
			comfort += building.comfort
		# Les coins ne ferment pas la pièce mais la cachent autant que les autres murs.
		for diagonal: Vector2i in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var corner := world.building_at(cell + diagonal)
			if corner != null and corner.is_room_boundary and not walls.has(corner):
				walls.append(corner)
		for direction: Vector2i in TurnBattle.ORTHOGONAL:
			if not seen.has(cell + direction):
				seen[cell + direction] = true
				queue.append(cell + direction)
	return comfort
