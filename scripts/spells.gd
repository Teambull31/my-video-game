class_name Spells
extends Node
## Sorts du joueur. En temps réel chaque sort a un temps de recharge ; au tour
## par tour il coûte des PA. Les portées sont en cases.

signal cast_done(index: int)

enum Kind { BOLT, HEAL, SUMMON, BLAST, SPECIAL }

const ACTIONS: Array[StringName] = [&"spell_1", &"spell_2", &"spell_3", &"spell_4", &"spell_5"]

@export var world: World
@export var player: Player
@export var hud: Hud
@export var turn_battle: TurnBattle
@export var overlay: RangeOverlay
## Chaque sort : name, kind, power, range (cases), cooldown (s), cost (PA).
@export var spells: Array[Dictionary] = [
	{"name": "Éclair", "kind": Kind.BOLT, "power": 6, "range": 4, "cooldown": 2.0, "cost": 3},
	{"name": "Soin", "kind": Kind.HEAL, "power": 8, "range": 0, "cooldown": 6.0, "cost": 3},
	{"name": "Renfort", "kind": Kind.SUMMON, "power": 0, "range": 2, "cooldown": 30.0, "cost": 4},
	{"name": "Brasier", "kind": Kind.BLAST, "power": 4, "range": 4, "cooldown": 5.0, "cost": 3},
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

const NONE := Vector2i(-1000, -1000)
var _ready_at_msec: Array[int] = [0, 0, 0, 0]
var selected := -1
var special := ClassSkill.new()
var _parents: Dictionary[Vector2i, Vector2i] = {}
var _hover := NONE


func _ready() -> void:
	special.battle = turn_battle
	turn_battle.finished.connect(special.reset)
	turn_battle.target_clicked.connect(func(target: Fighter) -> void: cast(0, target))
	turn_battle.state_changed.connect(_refresh)
	hud.deck.spell_requested.connect(select)
	hud.deck.command.connect(_command)
	overlay.battle = turn_battle
	turn_battle.roots_burst.connect(overlay.burst)
	turn_battle.unit_moved.connect(overlay.queue_redraw)


func _command(action: StringName) -> void:
	if not turn_battle.can_act(0):
		return
	if action == &"end_turn":
		turn_battle._end_turn()
	elif action == &"retreat":
		turn_battle.retreat()
	elif action == &"capture":
		turn_battle._capture()


func _refresh(_text: String) -> void:
	selected = -1
	_show_range()
	hud.show_turn(turn_battle)
	_update_slots()


func select(index: int) -> void:
	if index == Kind.SPECIAL:
		if not special.available():
			hud.show_toast("Capacité de classe indisponible" if turn_battle.active else "Capacité réservée au combat tactique")
			return
		selected = -1 if selected == index else index
		_show_range()
		return
	if not turn_battle.active or index == Kind.HEAL:
		cast(index)
		return
	if index >= 0 and not turn_battle.can_act(spells[index]["cost"]):
		hud.show_toast("Action indisponible")
		return
	selected = index if index != selected else -1
	_show_range()


func _show_range() -> void:
	_clear_forecast()
	var moves: Array[Vector2i] = []
	var attacks: Array[Vector2i] = []
	_hover = Vector2i(-1, -1)
	_parents.clear()
	if selected == Kind.SPECIAL:
		overlay.show_cells(moves, special.candidates(), selected)
		return
	if turn_battle.can_act(0):
		if selected < 0:
			_parents = turn_battle.reachable()
			moves.assign(_parents.keys())
		var spell := spells[maxi(0, selected)]
		var reach: int = spell["range"] if turn_battle.can_act(spell["cost"]) else 0
		for x: int in range(-reach, reach + 1):
			for y: int in range(-reach, reach + 1):
				var cell := turn_battle.player_cell() + Vector2i(x, y)
				if absi(x) + absi(y) > reach or not world.is_in_grid(cell):
					continue
				if selected == Kind.SUMMON and (not world.is_walkable(cell) or turn_battle.is_cell_taken(cell)):
					continue
				if spell["kind"] == Kind.BOLT and not turn_battle.has_sight(turn_battle.player_cell(), cell):
					continue
				attacks.append(cell)
	overlay.show_cells(moves, attacks, selected)


func _power(index: int) -> int:
	return spells[index]["power"] + power_per_level * (player.progression.level - 1) + power_bonus


func _detail(index: int) -> String:
	var power := _power(index)
	var effects := ["%d dégâts" % power, "+%d PV" % power, "Invoque un allié",
		"%d dégâts en croix" % power + (", repousse les cibles autour du centre" if turn_battle.active else "")]
	if turn_battle.active and index == Kind.BOLT:
		effects[index] += " en ligne de vue"
	var reach: int = spells[index]["range"]
	return "%s   •   %s%s" % [spells[index]["name"], effects[index], "   •   Portée %d" % reach if reach > 0 else ""]


func _process(_delta: float) -> void:
	_update_slots()
	if turn_battle.active:
		_update_hover()


func _update_slots() -> void:
	for i: int in spells.size():
		var wait := ceili((_ready_at_msec[i] - Time.get_ticks_msec()) / 1000.0)
		var enabled := turn_battle.can_act(spells[i]["cost"]) if turn_battle.active else wait <= 0
		var cost := "%d PA" % spells[i]["cost"] if turn_battle.active else ("%d s" % wait if wait > 0 else "")
		hud.deck.update_spell(i, selected == i, enabled, cost, _detail(i))
	if turn_battle.active:
		var label := special.lock_label()
		if label.is_empty():
			label = "%d PA" % special.data["cost"]
		hud.deck.update_spell(Kind.SPECIAL, selected == Kind.SPECIAL, special.available(), label, special.description())


func _clear_forecast() -> void:
	for unit: Fighter in turn_battle.units():
		unit.expected_damage = 0


func _update_hover() -> void:
	var cell := NONE
	if turn_battle.can_act(0) and get_viewport().gui_get_hovered_control() == null:
		cell = turn_battle.pointed_cell(world.get_global_mouse_position())
	if cell == _hover:
		return
	_hover = cell
	_preview(cell)


func _preview(cell: Vector2i) -> void:
	_clear_forecast()
	if selected == Kind.SPECIAL:
		var points: Array[Vector2i] = []
		if overlay.attack_cells.has(cell):
			points = special.preview(cell)
			var damage := special.hits(points, _power(Kind.BOLT))
			for foe: Fighter in damage:
				foe.expected_damage = damage[foe]
		hud.show_context(special.tip(cell, _power(Kind.BOLT)))
		overlay.preview(cell, [], points)
		return
	var path := turn_battle.path_to(cell, _parents)
	var tip := _detail(selected) if selected >= 0 else ""
	var unit := turn_battle.unit_at(cell)
	var direct_shot := selected == Kind.BOLT or (selected < 0 and unit != null and unit.team != player.team)
	if direct_shot and cell != NONE and _blocked(cell):
		tip = "Ligne de vue bloquée   •   Déplace-toi ou utilise Brasier"
	elif cell != NONE and selected >= 0 and not overlay.attack_cells.has(cell):
		tip = "Hors de portée   •   Clic droit pour annuler"
	elif selected == Kind.BLAST and cell != NONE:
		var group := _targets(cell)
		for foe: Fighter in group:
			foe.expected_damage = _power(Kind.BLAST)
		var count := group.size()
		tip += "   •   1 cible" if count == 1 else "   •   %d cibles" % count
	elif unit != null and unit.team == Fighter.Team.ENEMY:
		var melee := _steps_to(unit) == 1 and selected < 0
		var damage := player.attack_damage if melee else _power(0)
		tip = "%s   •   %d / %d PV   •   " % [unit.unit_name, unit.health.hp, unit.health.max_hp]
		if selected == Kind.SUMMON or not overlay.attack_cells.has(cell):
			tip += "Cible indisponible"
		else:
			unit.expected_damage = damage
			tip += "%s   −%d PV" % ["Frappe" if melee else "Éclair", damage]
	elif not path.is_empty():
		tip = "Déplacement   •   %d PM" % path.size()
		if turn_battle.danger_at(cell) > 0:
			tip += "   •   Racines   −%d PV si tu restes ici" % turn_battle.danger_at(cell)
	hud.show_context(tip)
	overlay.preview(cell, path)


func _unhandled_input(event: InputEvent) -> void:
	for index: int in ACTIONS.size():
		if event.is_action_pressed(ACTIONS[index]):
			if index == Kind.SPECIAL:
				select(index)
			elif event is InputEventJoypadMotion or selected == index:
				cast(index)
			else:
				select(index)
			get_viewport().set_input_as_handled()
			return
	if selected < 0:
		return
	if event.is_action_pressed(&"cancel_target") or event.is_action_pressed(&"options"):
		select(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"harvest_click"):
		get_viewport().set_input_as_handled()
		aim(turn_battle.pointed_cell(world.event_position(event)))


func aim(cell: Vector2i) -> bool:
	if selected == Kind.SPECIAL:
		return cast(Kind.SPECIAL, null, cell)
	if selected == Kind.BOLT and _blocked(cell):
		hud.show_toast("Ligne de vue bloquée. Essaie Brasier ou change de case.")
		return false
	if selected < 0 or not overlay.attack_cells.has(cell):
		hud.show_toast("Choisis une case dans la zone du sort")
		return false
	var unit := turn_battle.unit_at(cell)
	if selected == Kind.BOLT and (unit == null or unit.team == player.team):
		hud.show_toast("Vise un ennemi")
		return false
	return cast(selected, unit, cell)


func _blocked(cell: Vector2i) -> bool:
	if not turn_battle.active:
		return false
	var origin := turn_battle.player_cell()
	var offset := (cell - origin).abs()
	return offset.x + offset.y <= int(spells[Kind.BOLT]["range"]) and not turn_battle.has_sight(origin, cell)


func _targets(center: Vector2i) -> Array[Fighter]:
	var targets: Array[Fighter] = []
	for unit: Fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		if unit.team == player.team or unit.health.hp <= 0:
			continue
		if turn_battle.active and not turn_battle.units().has(unit):
			continue
		var delta := (_cell(unit) - center).abs()
		if delta.x + delta.y <= 1:
			targets.append(unit)
	return targets


## Lance le sort s'il est disponible. Renvoie vrai s'il a eu un effet.
## Sans cible donnée, le sort d'attaque vise l'ennemi le plus proche.
func cast(index: int, target: Fighter = null, cell := NONE) -> bool:
	if index == Kind.SPECIAL:
		if not special.cast(cell, _power(Kind.BOLT)):
			if turn_battle.active:
				hud.show_toast(special.tip(cell, _power(Kind.BOLT)) if special.available() else "Capacité de classe indisponible")
			return false
		Sfx.play(&"spell")
		cast_done.emit(index)
		return true
	var spell := spells[index]
	if turn_battle.active:
		if not turn_battle.can_act(spell["cost"]):
			hud.show_toast("%s : ce n'est pas ton tour, ou il te manque des PA" % spell["name"])
			return false
	elif Time.get_ticks_msec() < _ready_at_msec[index]:
		hud.show_toast("%s : pas encore prêt" % spell["name"])
		return false
	var power := _power(index)
	match spell["kind"]:
		Kind.BOLT:
			if target == null:
				target = _nearest_hostile(spell["range"], true)
			elif target.team == player.team or target.health.hp <= 0 or _steps_to(target) > spell["range"] or (turn_battle.active and not turn_battle.units().has(target)):
				target = null
			elif _blocked(_cell(target)):
				hud.show_toast("Ligne de vue bloquée. Essaie Brasier ou change de case.")
				return false
			if target == null:
				hud.show_toast("Aucune cible visible à %d cases ou moins" % spell["range"])
				return false
			_effect(bolt_texture, target.position)
			player.strike(target, power)
		Kind.BLAST:
			if cell == NONE:
				target = _nearest_hostile(spell["range"])
				if target != null:
					cell = _cell(target)
			var delta := (cell - _cell(player)).abs()
			var targets := _targets(cell)
			if delta.x + delta.y > int(spell["range"]) or targets.is_empty():
				hud.show_toast("Aucun ennemi dans la zone")
				return false
			var flame := AtlasTexture.new()
			flame.atlas = ActionBar.ICONS
			flame.region = Rect2(384, 0, 128, 128)
			for foe: Fighter in targets:
				var fx := _effect(flame, foe.position)
				fx.offset.y = -62.0
				player.strike(foe, power)
				if turn_battle.active and foe.health.hp > 0:
					turn_battle.push_from(foe, cell)
		Kind.HEAL:
			if player.health.hp >= player.health.max_hp:
				hud.show_toast("%s : tes PV sont déjà au maximum" % spell["name"])
				return false
			player.health.heal(power)
			_effect(heal_texture, player.position)
		Kind.SUMMON:
			if cell == NONE:
				cell = _free_cell_near_player()
			var delta := (cell - _cell(player)).abs()
			if not world.is_walkable(cell) or turn_battle.is_cell_taken(cell) or delta.x + delta.y > int(spell["range"]):
				hud.show_toast("Il faut une case libre à portée")
				return false
			var ally := summon_scene.instantiate() as AiFighter
			ally.position = Iso.cell_center(cell)
			world.add_child(ally)
			_effect(summon_texture, ally.position)
			# Minuteur de jeu : il s'arrête pendant un combat au tour par tour.
			get_tree().create_timer(summon_lifetime, false).timeout.connect(
				func() -> void:
					if is_instance_valid(ally):
						ally.queue_free())
			if turn_battle.active:
				turn_battle.add_unit(ally)
	hud.show_toast(spell["name"] + " !")
	if turn_battle.active:
		turn_battle.spend(spell["cost"])
	else:
		_ready_at_msec[index] = Time.get_ticks_msec() + int(spell["cooldown"] * cooldown_factor * 1000.0)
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
func _nearest_hostile(max_cells: int, require_sight := false) -> Fighter:
	var nearest: Fighter = null
	var best := max_cells
	for other: Fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		if turn_battle.active and not turn_battle.units().has(other):
			continue
		if other.team != player.team and other.health.hp > 0 and _steps_to(other) <= best:
			if require_sight and _blocked(_cell(other)):
				continue
			best = _steps_to(other)
			nearest = other
	return nearest


func _free_cell_near_player() -> Vector2i:
	var origin := _cell(player)
	for direction: Vector2i in TurnBattle.ORTHOGONAL:
		if world.is_walkable(origin + direction) and not turn_battle.is_cell_taken(origin + direction):
			return origin + direction
	return NONE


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
