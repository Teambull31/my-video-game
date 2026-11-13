class_name Rabbit
extends Node2D
## Lapin sauvage : alterne repos et petits bonds au hasard, détale quand le joueur approche.

@export var hop_speed: float = 60.0
@export var flee_speed: float = 230.0
@export var flee_radius: float = 260.0
## Durée d'une série de bonds, puis d'une pause (min, max, en s).
@export var hop_time: Vector2 = Vector2(0.5, 1.5)
@export var rest_time: Vector2 = Vector2(1.0, 4.0)
## Bonds par seconde (image du saut, puis image assise).
@export var hops_per_second: float = 4.0

## Posés par Main à l'apparition.
var player: Node2D
## Prend une case de grille et dit si le lapin peut y aller.
var can_stand: Callable

var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 0.0
var _timer: float = 0.0
var _clock: float = 0.0

@onready var _sprite: Sprite2D = $Sprite


func _physics_process(delta: float) -> void:
	_clock += delta
	_timer -= delta
	var away := global_position - player.global_position if player != null else Vector2.INF
	if away.length() < flee_radius:
		if _speed != flee_speed:
			_direction = away.normalized()
		_speed = flee_speed
		_timer = 0.5
	elif _timer <= 0.0:
		var resting := _speed == 0.0
		_speed = hop_speed if resting else 0.0
		_direction = Vector2.from_angle(randf() * TAU)
		var span := hop_time if resting else rest_time
		_timer = randf_range(span.x, span.y)
	if _speed > 0.0:
		var next := position + _direction * _speed * delta
		if can_stand.is_valid() and not can_stand.call(Vector2i(Iso.world_to_grid(next).floor())):
			# Obstacle : repart de côté au prochain pas.
			_direction = _direction.rotated(PI / 2.0 * (1.0 if randf() < 0.5 else -1.0))
		else:
			position = next
	_sprite.frame = (int(_clock * hops_per_second * 2.0) % 2) if _speed > 0.0 else 0
	_sprite.flip_h = _direction.x < 0.0
