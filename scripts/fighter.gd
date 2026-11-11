class_name Fighter
extends CharacterBody2D
## Base commune des combattants : joueur, ennemis, invocations gardiennes.

enum Team { PLAYER, ENEMY }

const GROUP := &"fighters"

@export var team: Team = Team.PLAYER
@export var attack_damage: int = 4
@export var attack_range: float = 150.0
@export var attack_cooldown: float = 0.6
@export var health: Health
@export var sprite: AnimatedSprite2D

var sector: int = 2

var _ready_at_msec: int = 0


func _ready() -> void:
	add_to_group(GROUP)


func can_strike() -> bool:
	return Time.get_ticks_msec() >= _ready_at_msec


func strike(target: Fighter) -> void:
	_ready_at_msec = Time.get_ticks_msec() + int(attack_cooldown * 1000.0)
	sector = Iso.sector((target.position - position) * Vector2(1.0, 2.0))
	# Le pack n'a pas d'animation d'attaque : le geste de ramassage en tient lieu.
	sprite.play("pickup_%d" % sector)
	target.health.damage(attack_damage)


## Combattant adverse vivant le plus proche, ou null au-delà de max_distance.
func nearest_hostile(max_distance: float) -> Fighter:
	var nearest: Fighter = null
	var best := max_distance
	for other: Fighter in get_tree().get_nodes_in_group(GROUP):
		var distance := position.distance_to(other.position)
		if other.team != team and other.health.hp > 0 and distance <= best:
			best = distance
			nearest = other
	return nearest
