class_name Fighter
extends CharacterBody2D
## Base commune des combattants : joueur, ennemis, invocations gardiennes.

## Émis quand ce combattant porte le coup fatal.
signal defeated(target: Fighter)

enum Team { PLAYER, ENEMY }

const GROUP := &"fighters"

@export var team: Team = Team.PLAYER
@export var unit_name := "Héros"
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
@export_group("Retours visuels")
@export var hit_flash_color: Color = Color(1.0, 0.35, 0.3)
@export var hit_flash_time: float = 0.15
@export var damage_number_color: Color = Color(1.0, 0.9, 0.4)
@export var damage_number_rise: float = 90.0
@export var damage_number_time: float = 0.8
@export_group("")

var sector: int = 2
var expected_damage := 0:
	set(value):
		if value == expected_damage:
			return
		expected_damage = value
		var bar := get_node_or_null(^"HealthBar") as CanvasItem
		if bar != null:
			bar.queue_redraw()

var in_battle := false:
	set(value):
		in_battle = value
		expected_damage = 0
		z_index = 3 if value else 0
		sprite.material = Palette.unshaded() if value else null
		sprite.process_mode = Node.PROCESS_MODE_ALWAYS if value else Node.PROCESS_MODE_INHERIT
		var level := get_node_or_null(^"LevelLabel") as Label
		if level != null:
			level.visible = not value
		var bar := get_node_or_null(^"HealthBar") as CanvasItem
		if bar != null:
			bar.queue_redraw()

var _ready_at_msec: int = 0
var _base_damage: int
var _base_hp: int
var _bonus_damage: int = 0
var _bonus_hp: int = 0
# Bonus par source (équipement, classe) : [dégâts, PV].
var _bonuses: Dictionary[StringName, Vector2i] = {}


func _ready() -> void:
	add_to_group(GROUP)
	health.damaged.connect(_on_damaged)
	_base_damage = attack_damage
	_base_hp = health.max_hp
	if progression != null:
		progression.changed.connect(_apply_level)
		_apply_level(progression.level, 0, 0)


## Bonus ajoutés aux statistiques du niveau ; chaque source remplace son ancien bonus.
func set_bonus(damage: int, hp: int, source: StringName = &"equipment") -> void:
	_bonuses[source] = Vector2i(damage, hp)
	_bonus_damage = 0
	_bonus_hp = 0
	for bonus: Vector2i in _bonuses.values():
		_bonus_damage += bonus.x
		_bonus_hp += bonus.y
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
	# « pickup » sert de coup : hachette du joueur, bond des créatures.
	sprite.play("pickup_%d" % sector)
	var fatal := target.health.hp - damage <= 0
	target.health.damage(damage)
	if fatal:
		defeated.emit(target)
		if progression != null:
			progression.add_xp(target.xp_reward)


## Chiffre de dégâts qui monte et s'efface, et éclair rouge sur le sprite.
## Les tweens tournent aussi pendant la pause du tour par tour.
func _on_damaged(amount: int) -> void:
	Sfx.play(&"hurt" if self is Player else &"hit")
	sprite.self_modulate = hit_flash_color
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(sprite, "self_modulate", Color.WHITE, hit_flash_time)
	var parent := get_parent()
	if parent == null:
		return
	var label := Label.new()
	label.material = Palette.unshaded()
	label.name = "DamageNumber"
	label.text = str(amount)
	label.add_theme_font_size_override(&"font_size", 40)
	label.add_theme_color_override(&"font_color", damage_number_color)
	label.add_theme_constant_override(&"outline_size", 8)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.position = position + Vector2(-20.0, -230.0)
	label.z_index = 10
	parent.add_child(label)
	# Tween porté par le chiffre : il survit à la mort du combattant.
	var tween := label.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	tween.tween_property(label, "position:y", label.position.y - damage_number_rise, damage_number_time)
	tween.tween_property(label, "modulate:a", 0.0, damage_number_time).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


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
