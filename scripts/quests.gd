class_name Quests
extends Node
## Quêtes des villageois : parler à un villageois (E) accepte la quête en
## cours ; lui reparler une fois l'objectif rempli la paie en pièces.

const QUESTS: Array[Dictionary] = [
	{"text": "Apporte-moi 5 bois pour réparer ma clôture.", "deliver": {&"bois": 5}, "coins": 6},
	{"text": "Il me faut 3 planches pour un banc.", "deliver": {&"planche": 3}, "coins": 12},
	{"text": "Des créatures rôdent : vaincs-en 2.", "stat": &"kills", "goal": 2, "coins": 15},
	{"text": "Apporte 4 maïs, ma famille a faim.", "deliver": {&"maïs": 4}, "coins": 12},
	{"text": "Il me faut 4 briques pour ma cheminée.", "deliver": {&"brique": 4}, "coins": 16},
	{"text": "Capture une créature pour la ménagerie du village.", "stat": &"captures", "goal": 1, "coins": 20},
]

@export var inventory: Inventory
@export var achievements: Achievements
@export var hud: Hud

## Quête en cours (les quêtes tournent en boucle).
var index: int = 0
var active: bool = false
## Valeur du compteur au moment d'accepter une quête de combat.
var _stat_start: int = 0


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	achievements.changed.connect(_show)
	_show()


## Le joueur parle à un villageois.
func talk() -> void:
	var quest := QUESTS[index]
	if not active:
		active = true
		_stat_start = achievements.stats.get(quest.get("stat", &""), 0)
		hud.show_toast("Villageois : « %s »" % quest["text"])
	elif _complete(quest):
		if quest.has("deliver"):
			var cost: Dictionary[StringName, int] = {}
			cost.assign(quest["deliver"])
			inventory.spend(cost)
		inventory.add(Merchant.COIN, quest["coins"])
		Sfx.play(&"coin")
		hud.show_toast("Quête réussie : +%d pièces. Merci !" % quest["coins"])
		active = false
		index = (index + 1) % QUESTS.size()
	else:
		hud.show_toast("Villageois : « Alors, ça avance ? »")
	_show()


func _progress(quest: Dictionary) -> String:
	if quest.has("deliver"):
		var id: StringName = quest["deliver"].keys()[0]
		return "%d / %d" % [mini(inventory.items.get(id, 0), quest["deliver"][id]), quest["deliver"][id]]
	return "%d / %d" % [mini(achievements.stats.get(quest["stat"], 0) - _stat_start, quest["goal"]), quest["goal"]]


func _complete(quest: Dictionary) -> bool:
	if quest.has("deliver"):
		for id: StringName in quest["deliver"]:
			if inventory.items.get(id, 0) < quest["deliver"][id]:
				return false
		return true
	return achievements.stats.get(quest["stat"], 0) - _stat_start >= quest["goal"]


func _show() -> void:
	if active:
		hud.show_quest("Quête : %s (%s) — reviens voir un villageois." % [QUESTS[index]["text"], _progress(QUESTS[index])])
	else:
		hud.show_quest("Un villageois a une quête pour toi (E près de lui).")


func save_data() -> Dictionary:
	return {"index": index, "active": active, "start": _stat_start}


func load_data(data: Dictionary) -> void:
	if data.get("index") is float:
		index = clampi(int(data["index"]), 0, QUESTS.size() - 1)
	if data.get("active") is bool:
		active = data["active"]
	if data.get("start") is float:
		_stat_start = int(data["start"])
	_show()
