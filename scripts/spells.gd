class_name Spells
extends Node
## Sorts du joueur. En temps réel chaque sort a un temps de recharge ; au tour
## par tour il coûte des PA. Les portées sont en cases.

signal cast_done(index: int)

enum Kind { BOLT, HEAL, SUMMON }

const ACTIONS: Array[StringName] = [&"spell_1", &"spell_2", &"spell_3"]

@export var world: World
@export var player: Player
@export var hud: Hud
@export var turn_battle: TurnBattle
@export var overlay: RangeOverlay
## Chaque sort : name, kind, power, range (cases), cooldown (s), cost (PA).
@export var spells: Array[Dictionary] = [
	{"name": "Éclair", "kind": Kind.BOLT, "power": 6, "range": 4, "cooldown": 2.0, "cost": 3},
	{"name": "Soin", "kind": Kind.HEAL, "power": 8, "range": 0, "cooldown": 6.0, "cost": 3},
	{"name": "Renfort", "kind": Kind.SUMMON, "power": 0, "range": 0, "cooldown": 30.0, "cost": 4},
]
## Dégâts ou soins en plus par niveau du joueur.
@export var power_per_level: int = 1
## Réglés par la classe du joueur.
var power_bonus: int = 0
var cooldown_factor: float = 1.0
@export var summon_scene: PackedScene
## Durée de vie du renfort, en secondes de jeu.
@export var summon_lifetime: float = 25.0
@export_group("Effets visuels")
## Sprites rendus avec Blender (tools/render_assets.py, fx/*).
@export var bolt_texture: Texture2D = preload("res://assets/generated/fx/bolt.png")
@export var heal_texture: Texture2D = preload("res://assets/generated/fx/heal.png")
@export var summon_texture: Texture2D = preload("res://assets/generated/fx/summon.png")
@export var effect_duration: float = 0.6
@export_group("")

var _ready_at_msec: Array[int] = [0, 0, 0]


func _ready() -> void:
	turn_battle.target_clicked.connect(func(target: Fighter) -> void: cast(0, target))
	turn_battle.state_changed.connect(func(_text: String) -> void: _show_range())


## Pendant le tour du joueur : cases de déplacement et portée du premier sort.
func _show_range() -> void:
	var moves: Array[Vector2i] = []
	var attacks: Array[Vector2i] = []
	if turn_battle.active and turn_battle.can_act(0):
		moves.assign(turn_battle.reachable().keys())
		var reach: int = spells[0]["range"]
		for x: int in range(-reach, reach + 1):
			for y: int in range(-reach, reach + 1):
				var cell := turn_battle.player_cell() + Vector2i(x, y)
				if absi(x) + absi(y) <= reach and world.is_in_grid(cell):
					attacks.append(cell)
	overlay.show_cells(moves, attacks)


func _process(_delta: float) -> void:
	var parts: PackedStringArray = []
	for index: int in spells.size():
		var wait := (_ready_at_msec[index] - Time.get_ticks_msec()) / 1000.0
		var state := "%d PA" % spells[index]["cost"] if turn_battle.active else ("prêt" if wait <= 0.0 else "%d s" % ceili(wait))
		parts.append("{%s} %s (%s)" % [ACTIONS[index], spells[index]["name"], state])
	hud.show_spells(hud.keys("Sorts : " + "   ".join(parts)))


func _unhandled_input(event: InputEvent) -> void:
	for index: int in ACTIONS.size():
		if event.is_action_pressed(ACTIONS[index]):
			cast(index)


## Lance le sort s'il est disponible. Renvoie vrai s'il a eu un effet.
## Sans cible donnée, le sort d'attaque vise l'ennemi le plus proche.
func cast(index: int, target: Fighter = null) -> bool:
	var spell := spells[index]
	if turn_battle.active:
		if not turn_battle.can_act(spell["cost"]):
			hud.show_toast("%s : ce n'est pas ton tour, ou il te manque des PA" % spell["name"])
			return false
	elif Time.get_ticks_msec() < _ready_at_msec[index]:
		hud.show_toast("%s : pas encore prêt" % spell["name"])
		return false
	var power: int = spell["power"] + power_per_level * (player.progression.level - 1) + power_bonus
	match spell["kind"]:
		Kind.BOLT:
			if target == null:
				target = _nearest_hostile(spell["range"])
			elif _steps_to(target) > spell["range"]:
				target = null
			if target == null:
				hud.show_toast("%s : aucun ennemi à moins de %d cases" % [spell["name"], spell["range"]])
				return false
			_effect(bolt_texture, target.position)
			player.strike(target, power)
		Kind.HEAL:
			if player.health.hp >= player.health.max_hp:
				hud.show_toast("%s : tes PV sont déjà au maximum" % spell["name"])
				return false
			player.health.heal(power)
			_effect(heal_texture, player.position)
		Kind.SUMMON:
			var ally := summon_scene.instantiate() as AiFighter
			ally.position = Iso.cell_center(_free_cell_near_player())
			world.add_child(ally)
			_effect(summon_texture, ally.position)
			# Minuteur de jeu : il s'arrête pendant un combat au tour par tour.
			get_tree().create_timer(summon_lifetime, false).timeout.connect(
				func() -> void:
					if is_instance_valid(ally):
						ally.queue_free())
			if turn_battle.active:
				turn_battle.add_unit(ally)
	if turn_battle.active:
		turn_battle.spend(spell["cost"])
	else:
		_ready_at_msec[index] = Time.get_ticks_msec() + int(spell["cooldown"] * cooldown_factor * 1000.0)
	hud.show_toast(spell["name"] + " !")
	Sfx.play(&"spell")
	cast_done.emit(index)
	return true


func _cell(fighter: Fighter) -> Vector2i:
	return Vector2i(Iso.world_to_grid(fighter.position).floor())


## Distance en pas de grille entre le joueur et un combattant.
func _steps_to(other: Fighter) -> int:
	var offset := (_cell(other) - _cell(player)).abs()
	return offset.x + offset.y


## Ennemi vivant le plus proche, à range cases au plus (distance en pas de grille).
func _nearest_hostile(max_cells: int) -> Fighter:
	var nearest: Fighter = null
	var best := max_cells
	for other: Fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		if other.team != player.team and other.health.hp > 0 and _steps_to(other) <= best:
			best = _steps_to(other)
			nearest = other
	return nearest


func _free_cell_near_player() -> Vector2i:
	var origin := _cell(player)
	for direction: Vector2i in TurnBattle.ORTHOGONAL:
		if world.is_walkable(origin + direction) and not turn_battle.is_cell_taken(origin + direction):
			return origin + direction
	return origin


## Effet de sort au pied de la cible : apparaît en grandissant puis s'efface.
## Mélange additif pour la lueur ; le tween tourne aussi pendant le tour par tour.
func _effect(texture: Texture2D, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = "SpellEffect"
	sprite.texture = texture
	sprite.offset = Vector2(0.0, -181.0)
	sprite.position = at
	sprite.z_index = 10
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = additive
	sprite.scale = Vector2(0.8, 0.8)
	world.add_child(sprite)
	var tween := sprite.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	tween.tween_property(sprite, "scale", Vector2.ONE, effect_duration * 0.3)
	tween.tween_property(sprite, "modulate:a", 0.0, effect_duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(sprite.queue_free)
	return sprite
