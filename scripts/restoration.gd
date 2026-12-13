class_name Restoration
extends Node
## Jauge de restauration du monde, nourrie par la base : production,
## livraisons, constructions, captures. Chaque palier ravive les couleurs du
## sol et fait repousser plus de ressources.

signal tier_changed(tier: int)

## Points par unité de chaque compteur des succès.
@export var weights: Dictionary[StringName, int] = {&"crafted": 2, &"deliveries": 1, &"builds": 3, &"captures": 10}
## Points requis pour chaque palier, après le palier 0.
@export var thresholds: Array[int] = [40, 150, 400, 1000]
@export var tier_names: Array[String] = ["Désolé", "Renaissant", "Verdoyant", "Florissant", "Luxuriant"]
## Teinte du sol au palier 0 ; elle tend vers le blanc (couleurs pleines) au dernier.
@export var barren_tint: Color = Color(0.88, 0.92, 0.86)
@export var resources_per_tier: int = 15
@export var achievements: Achievements
@export var world: World
@export var ground: CanvasItem
@export var hud: Hud

var tier: int = -1

var _base_max_resources: int


func _ready() -> void:
	_base_max_resources = world.max_resources
	achievements.changed.connect(update)
	update()


func points() -> int:
	var total := 0
	for stat: StringName in weights:
		total += achievements.stats.get(stat, 0) * weights[stat]
	return total


func update() -> void:
	var score := points()
	var reached := 0
	while reached < thresholds.size() and score >= thresholds[reached]:
		reached += 1
	if reached != tier:
		if tier >= 0 and reached > tier:
			hud.show_toast("Le monde renaît : %s !" % tier_names[reached])
		tier = reached
		ground.modulate = barren_tint.lerp(Color.WHITE, float(tier) / thresholds.size())
		world.max_resources = _base_max_resources + resources_per_tier * tier
		tier_changed.emit(tier)
	var goal := "max" if tier == thresholds.size() else str(thresholds[tier])
	hud.show_restoration("Monde : %s (%d / %s)" % [tier_names[tier], score, goal])
