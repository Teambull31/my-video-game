class_name Villager
extends Node2D
## Villageois : flâne autour de sa maison, s'arrête un moment, puis repart.

@export var sprite: AnimatedSprite2D
@export var speed: float = 120.0
## Distance de flânerie autour de la maison, en cases.
@export var wander_radius: float = 3.0
@export var pause_min: float = 1.5
@export var pause_max: float = 4.0
## Distance (pixels) sous laquelle le but est atteint.
@export var arrive_distance: float = 8.0

var home: Vector2
var _target: Vector2
var _pause: float = 0.0
var _sector: int = 2


func _ready() -> void:
	home = position
	_target = position


func _process(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		sprite.play("idle_%d" % _sector)
		return
	if position.distance_to(_target) <= arrive_distance:
		_pause = randf_range(pause_min, pause_max)
		_target = pick_target()
		return
	var world := get_parent() as World
	var waypoint := world.next_waypoint(position, _target, false) if world != null else _target
	var step := waypoint - position
	position += step.limit_length(speed * delta)
	_sector = Iso.sector(step * Vector2(1.0, 2.0))
	sprite.play("run_%d" % _sector)


## Case libre au hasard autour de la maison ; reste sur place si elle est bloquée.
func pick_target() -> Vector2:
	var offset := Vector2(randf_range(-wander_radius, wander_radius), randf_range(-wander_radius, wander_radius))
	var cell := Vector2i((Iso.world_to_grid(home) + offset).floor())
	var world := get_parent() as World
	if world != null and not world.is_walkable(cell):
		return position
	return Iso.cell_center(cell)
