class_name HeroClass
extends Node
## Classe du personnage : chacune change les bonus de combat du joueur.

signal changed(id: StringName)

## Chaque classe : name, description, et ses bonus (absents = aucun effet).
const CLASSES: Dictionary[StringName, Dictionary] = {
	&"aventurier": {"name": "Aventurier", "description": "Sans spécialité."},
	&"guerrier": {"name": "Guerrier", "description": "PV max +15, attaque +2.", "attack": 2, "hp": 15},
	&"mage": {"name": "Mage", "description": "Sorts : puissance +3, recharge 30 % plus rapide.", "spell_power": 3, "cooldown_factor": 0.7},
	&"dompteur": {"name": "Dompteur", "description": "Capture sous 70 % des PV, Renfort dure deux fois plus.", "capture_threshold": 0.7, "summon_factor": 2.0},
}

@export var player: Player
@export var spells: Spells
@export var combat: Combat
@export var hud: Hud

# shortcut: la classe se change à tout moment dans les options ; la figer à la création de partie quand le menu principal (P) existera.
var current: StringName = &"aventurier"

var _base_threshold: float
var _base_lifetime: float


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	_base_threshold = combat.capture_threshold
	_base_lifetime = spells.summon_lifetime
	hud.class_selected.connect(choose)
	choose(current)


func choose(id: StringName) -> void:
	if not CLASSES.has(id):
		return
	current = id
	var data := CLASSES[id]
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
