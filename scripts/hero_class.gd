class_name HeroClass
extends Node
## Classe du personnage : chacune change les bonus de combat du joueur.

signal changed(id: StringName)

## Les portées sont en cases, les coûts en PA.
const CLASSES: Dictionary[StringName, Dictionary] = {
	&"aventurier": {
		"name": "Aventurier", "role": "Mobilité", "color": Color("918133"),
		"sheet": preload("res://assets/illustrations/aventure.png"),
		"description": "Polyvalent, il peut attaquer puis se mettre à l’abri.",
		"skill": "Bond agile", "cost": 3, "range": 4,
		"effect": "Saute sur une case libre, même derrière un obstacle, sans dépenser de PM.",
	},
	&"guerrier": {
		"name": "Guerrier", "role": "Corps à corps", "color": Color("be5533"),
		"sheet": preload("res://assets/illustrations/guerrier.png"),
		"description": "PV max +15, attaque +2.", "attack": 2, "hp": 15,
		"skill": "Percée solaire", "cost": 3, "range": 4,
		"effect": "Fonce en ligne droite au contact d’un ennemi et frappe avec 3 dégâts de plus.",
	},
	&"mage": {
		"name": "Mage", "role": "Dégâts à distance", "color": Color("8051bd"),
		"sheet": preload("res://assets/illustrations/mage.png"),
		"description": "Sorts plus puissants (+3) et recharge 30 % plus rapide en temps réel.",
		"spell_power": 3, "cooldown_factor": 0.7,
		"skill": "Arc stellaire", "cost": 3, "range": 4,
		"effect": "Lance un éclair qui rebondit sur un second ennemi à 3 cases ou moins.",
	},
	&"dompteur": {
		"name": "Dompteur", "role": "Invocations", "color": Color("208574"),
		"sheet": preload("res://assets/illustrations/dompteur.png"),
		"description": "Capture à 70 % des PV ou moins. Renfort dure deux fois plus longtemps.",
		"capture_threshold": 0.7, "summon_factor": 2.0,
		"skill": "Garde de pierre", "cost": 4, "range": 3,
		"effect": "Invoque un golem allié de 25 PV jusqu’à la fin du combat. Un seul à la fois.",
	},
}

@export var player: Player
@export var spells: Spells
@export var combat: Combat
@export var hud: Hud

## Le choix initial reste modifiable dans les options hors combat.
var current: StringName = &"aventurier"

var _base_threshold: float
var _base_lifetime: float


static func portrait(id: StringName, full_body := false) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = CLASSES[id]["sheet"]
	icon.region = Rect2(0, 0, 192, 192) if full_body else Rect2(30, 8, 132, 132)
	return icon


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	_base_threshold = combat.capture_threshold
	_base_lifetime = spells.summon_lifetime
	hud.class_selected.connect(choose)
	choose(current)


func choose(id: StringName) -> void:
	if not CLASSES.has(id) or combat.turn_battle.active:
		return
	current = id
	var data := CLASSES[id]
	player.unit_name = data["name"]
	if player.sprite.sheet != data["sheet"]:
		player.sprite.use_sheet(data["sheet"])
	spells.special.class_id = id
	player.set_bonus(data.get("attack", 0), data.get("hp", 0), &"class")
	spells.power_bonus = data.get("spell_power", 0)
	spells.cooldown_factor = data.get("cooldown_factor", 1.0)
	spells.summon_lifetime = _base_lifetime * data.get("summon_factor", 1.0)
	combat.capture_threshold = data.get("capture_threshold", _base_threshold)
	hud.show_class(id)
	changed.emit(id)


func save_data() -> Dictionary:
	return {"class": String(current)}


func load_data(data: Dictionary) -> void:
	choose(StringName(str(data.get("class", ""))))
