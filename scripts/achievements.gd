class_name Achievements
extends Node
## Succès : compteurs de jeu comparés à des objectifs. Un succès est acquis dès
## que son compteur atteint l'objectif, il n'y a donc rien d'autre à mémoriser.

signal unlocked(title: String)
signal changed

const LIST: Array[Dictionary] = [
	{"title": "Première récolte", "stat": &"harvests", "goal": 1},
	{"title": "Récolteur acharné", "stat": &"harvests", "goal": 50},
	{"title": "Bâtisseur", "stat": &"builds", "goal": 10},
	{"title": "Architecte", "stat": &"builds", "goal": 50},
	{"title": "Invocateur", "stat": &"summons", "goal": 1},
	{"title": "Chaîne logistique", "stat": &"deliveries", "goal": 50},
	{"title": "Industriel", "stat": &"crafted", "goal": 30},
	{"title": "Premier combat gagné", "stat": &"kills", "goal": 1},
	{"title": "Chasseur", "stat": &"kills", "goal": 20},
	{"title": "Dompteur", "stat": &"captures", "goal": 1},
	{"title": "Ménagerie", "stat": &"captures", "goal": 10},
	{"title": "Outil parfait", "stat": &"tool", "goal": 4},
	{"title": "Chez soi", "stat": &"comfort", "goal": 5},
	{"title": "Aventurier", "stat": &"level", "goal": 5},
	{"title": "Niveau maximum", "stat": &"level", "goal": 20},
]

@export var world: World
@export var player: Player
@export var shelter: Shelter
@export var hud: Hud

var stats: Dictionary[StringName, int] = {}


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	world.resource_harvested.connect(add.bind(&"harvests", 1))
	world.building_built.connect(_on_built)
	world.materials_delivered.connect(func(amount: int) -> void: add(&"deliveries", amount))
	world.materials_crafted.connect(func(amount: int) -> void: add(&"crafted", amount))
	world.creature_captured.connect(add.bind(&"captures", 1))
	world.tool_upgraded.connect(func(level: int) -> void: raise(&"tool", level))
	shelter.comfort_changed.connect(func(comfort: int) -> void: raise(&"comfort", comfort))
	player.defeated.connect(func(_target: Fighter) -> void: add(&"kills", 1))
	player.progression.changed.connect(func(level: int, _xp: int, _needed: int) -> void: raise(&"level", level))
	unlocked.connect(hud.show_toast)
	_refresh()


func add(stat: StringName, amount: int) -> void:
	raise(stat, stats.get(stat, 0) + amount)


## Monte le compteur à la valeur donnée s'il est plus bas.
func raise(stat: StringName, value: int) -> void:
	var before: int = stats.get(stat, 0)
	if value <= before:
		return
	stats[stat] = value
	for achievement: Dictionary in LIST:
		if achievement["stat"] == stat and before < achievement["goal"] and value >= achievement["goal"]:
			unlocked.emit("Succès : %s" % achievement["title"])
	_refresh()


func save_data() -> Dictionary:
	return {"stats": stats}


func load_data(data: Dictionary) -> void:
	var saved: Variant = data.get("stats")
	if saved is Dictionary:
		for stat: Variant in saved:
			if saved[stat] is float:
				stats[StringName(str(stat))] = maxi(int(saved[stat]), stats.get(StringName(str(stat)), 0))
	_refresh()


func _on_built(building: Building) -> void:
	add(&"builds", 1)
	if building is Altar:
		add(&"summons", 1)
	if building.cost.has(&"esprit"):
		add(&"spirit_altars", 1)


func _refresh() -> void:
	var lines: PackedStringArray = ["Succès"]
	for achievement: Dictionary in LIST:
		var value: int = mini(stats.get(achievement["stat"], 0), achievement["goal"])
		lines.append("%s %s (%d / %d)" % ["[x]" if value >= achievement["goal"] else "[  ]", achievement["title"], value, achievement["goal"]])
	hud.show_achievements("\n".join(lines))
	changed.emit()
