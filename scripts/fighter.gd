class_name Fighter
extends CharacterBody2D
## Base commune des combattants : joueur, ennemis, invocations gardiennes.

## Émis quand ce combattant porte le coup fatal.
signal defeated(target: Fighter)

enum Team { PLAYER, ENEMY }

const GROUP := &"fighters"

@export var team: Team = Team.PLAYER
@export var attack_damage: int = 4
@export var attack_range: float = 150.0
@export var attack_cooldown: float = 0.6
@export var health: Health
## XP donnée à celui qui porte le coup fatal.
@export var xp_reward: int = 0
## Facultatif : sans progression, les statistiques restent fixes.
@export var progression: Progression
@export var damage_per_level: int = 1
@export var hp_per_level: int = 5
@export var sprite: AnimatedSprite2D

var sector: int = 2

var _ready_at_msec: int = 0
var _base_damage: int
var _base_hp: int
var _bonus_damage: int = 0
var _bonus_hp: int = 0


func _ready() -> void:
	add_to_group(GROUP)
	_base_damage = attack_damage
	_base_hp = health.max_hp
	if progression != null:
		progression.changed.connect(_apply_level)
		_apply_level(progression.level, 0, 0)


## Bonus d'équipement ajoutés aux statistiques du niveau.
func set_bonus(damage: int, hp: int) -> void:
	_bonus_damage = damage
	_bonus_hp = hp
	_apply_level(progression.level if progression != null else 1, 0, 0)


func _apply_level(level: int, _xp: int, _xp_needed: int) -> void:
	attack_damage = _base_damage + damage_per_level * (level - 1) + _bonus_damage
	var gained := _base_hp + hp_per_level * (level - 1) + _bonus_hp - health.max_hp
	health.max_hp += gained
	# Un bonus retiré baisse le maximum sans jamais achever le combattant.
	if gained < 0:
		health.hp = clampi(health.hp, mini(health.hp, 1), health.max_hp)
	health.heal(maxi(gained, 0))


func can_strike() -> bool:
	return Time.get_ticks_msec() >= _ready_at_msec


## Frappe la cible ; damage négatif = dégâts d'attaque habituels.
func strike(target: Fighter, damage: int = -1) -> void:
	if damage < 0:
		damage = attack_damage
	_ready_at_msec = Time.get_ticks_msec() + int(attack_cooldown * 1000.0)
	sector = Iso.sector((target.position - position) * Vector2(1.0, 2.0))
	# Le pack n'a pas d'animation d'attaque : le geste de ramassage en tient lieu.
	sprite.play("pickup_%d" % sector)
	var fatal := target.health.hp - damage <= 0
	target.health.damage(damage)
	if fatal:
		defeated.emit(target)
		if progression != null:
			progression.add_xp(target.xp_reward)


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
