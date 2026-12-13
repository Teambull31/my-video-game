class_name AiFighter
extends Fighter
## Combattant autonome : poursuit et frappe l'adversaire le plus proche.
## Sert aux ennemis et aux invocations gardiennes.

enum Tactic { MELEE, SKIRMISH, ROOTS }

@export var tactic := Tactic.MELEE
@export var speed: float = 200.0
@export var aggro_range: float = 800.0
## Butin lâché quand il est vaincu : objet -> chance de 0 à 1.
@export var loot: Dictionary[StringName, float] = {}

## Point de garde où revenir sans adversaire. Infini = reste sur place.
var home: Vector2 = Vector2.INF
## Vrai quand il quitte le terrain sans être vaincu (capture).
var no_loot: bool = false


func tactic_summary() -> String:
	match tactic:
		Tactic.ROOTS:
			return "Racines en croix  •  %d dégâts au tour suivant" % (attack_damage * 2)
		Tactic.SKIRMISH:
			return "4 PM  •  Frappe à %d puis recule" % attack_damage
	return "Corps à corps  •  %d dégâts par frappe" % attack_damage


func _ready() -> void:
	super()
	health.died.connect(_on_died)


func _on_died() -> void:
	var world := get_parent() as World
	var items: Dictionary[StringName, int] = {}
	for id: StringName in loot:
		if randf() < loot[id]:
			items[id] = 1
	if world != null and not no_loot and not items.is_empty():
		world.grant_loot(items)
	queue_free()


func _physics_process(_delta: float) -> void:
	var goal := Vector2.INF
	var target := nearest_hostile(aggro_range)
	if target != null:
		if position.distance_to(target.position) > attack_range:
			goal = target.position
		elif can_strike():
			strike(target)
	elif home.is_finite() and position.distance_to(home) > attack_range:
		goal = home
	if goal.is_finite():
		var world := get_parent() as World
		if world != null:
			goal = world.next_waypoint(position, goal, team == Team.PLAYER)
		sector = Iso.sector((goal - position) * Vector2(1.0, 2.0))
		sprite.play("run_%d" % sector)
		velocity = position.direction_to(goal) * speed
		move_and_slide()
	elif not (sprite.is_playing() and sprite.animation.begins_with("pickup")):
		sprite.play("idle_%d" % sector)
