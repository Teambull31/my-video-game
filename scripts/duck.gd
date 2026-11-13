class_name Duck
extends Node2D
## Canard : nage lentement sur l'eau, s'envole quand le joueur approche, puis revient se poser.

enum State { SWIM, FLY, AWAY }

@export var swim_speed: float = 22.0
@export var fly_speed: float = 240.0
@export var flee_radius: float = 230.0
## Vitesse à laquelle le canard en vol s'élève à l'écran (px/s).
@export var climb_speed: float = 150.0
## Durée du vol avant de disparaître, dont le fondu final.
@export var fly_time: float = 2.2
@export var fade_time: float = 0.6
## Absence avant de revenir se poser (min, max, en s).
@export var away_time: Vector2 = Vector2(6.0, 12.0)
## Durée d'une nage, puis d'une pause (min, max, en s).
@export var swim_time: Vector2 = Vector2(1.5, 4.0)
@export var rest_time: Vector2 = Vector2(1.0, 3.0)
@export var flaps_per_second: float = 5.0

## Posés par Main à l'apparition.
var player: Node2D
## Prend une case de grille et dit si le canard peut y nager.
var can_swim: Callable

var state: State = State.SWIM
var _home: Vector2
var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 0.0
var _timer: float = 0.0
var _clock: float = 0.0

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	_home = position


func _physics_process(delta: float) -> void:
	_clock += delta
	_timer -= delta
	match state:
		State.SWIM:
			var away := global_position - player.global_position if player != null else Vector2.INF
			if away.length() < flee_radius:
				state = State.FLY
				_direction = away.normalized()
				_timer = fly_time
			else:
				_swim(delta)
		State.FLY:
			position += _direction * fly_speed * delta
			_sprite.position.y -= climb_speed * delta
			_sprite.frame = 1 + int(_clock * flaps_per_second * 2.0) % 2
			_sprite.modulate.a = clampf(_timer / fade_time, 0.0, 1.0)
			if _timer <= 0.0:
				state = State.AWAY
				visible = false
				_timer = randf_range(away_time.x, away_time.y)
		State.AWAY:
			# Ne revient que si le joueur s'est éloigné de sa mare.
			if _timer <= 0.0 and (player == null or _home.distance_to(player.position) > flee_radius):
				state = State.SWIM
				position = _home
				_sprite.position.y = 0.0
				_sprite.modulate.a = 1.0
				_sprite.frame = 0
				_speed = 0.0
				visible = true
	_sprite.flip_h = _direction.x < 0.0


func _swim(delta: float) -> void:
	if _timer <= 0.0:
		var resting := _speed == 0.0
		_speed = swim_speed if resting else 0.0
		_direction = Vector2.from_angle(randf() * TAU)
		var span := swim_time if resting else rest_time
		_timer = randf_range(span.x, span.y)
	if _speed > 0.0:
		var next := position + _direction * _speed * delta
		if can_swim.is_valid() and not can_swim.call(Vector2i(Iso.world_to_grid(next).floor())):
			# Rive ou pont : fait demi-tour.
			_direction = -_direction
		else:
			position = next
