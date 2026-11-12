class_name Tutorial
extends Node
## Tutoriel : une suite d'objectifs lus sur les compteurs des succès. L'objectif
## affiché est le premier non atteint ; chaque objectif franchi donne une récompense.

signal step_completed(index: int)

const STEPS: Array[Dictionary] = [
	{"text": "Récolte 3 fois du bois ou de la pierre : approche-toi et appuie sur E, ou clique dessus.", "stat": &"harvests", "goal": 3, "reward": {&"bois": 6}},
	{"text": "Construis un mur : Espace pose le bâtiment choisi devant toi, R change de bâtiment.", "stat": &"builds", "goal": 1, "reward": {&"bois": 6, &"pierre": 4}},
	{"text": "Pose un atelier, puis appuie sur E dessus pour améliorer ton outil.", "stat": &"tool", "goal": 2, "reward": {&"bois": 8, &"pierre": 6}},
	{"text": "Pose un autel d'invocation : une créature récoltera à ta place.", "stat": &"summons", "goal": 1, "reward": {&"bois": 4}},
	{"text": "Pose un coffre près des ressources : ton invocation y livre ses récoltes, E dessus pour les prendre.", "stat": &"deliveries", "goal": 4, "reward": {&"bois": 6, &"pierre": 2}},
	{"text": "Pose une scierie : elle change le bois en planches toute seule.", "stat": &"crafted", "goal": 4, "reward": {&"planche": 4}},
	{"text": "Ferme une pièce avec des murs et une porte, puis entre : tu y récupères tes PV plus vite.", "stat": &"comfort", "goal": 1, "reward": {&"planche": 3}},
	{"text": "Des ennemis arrivent du bord de la carte. F pour attaquer, T pour passer au tour par tour.", "stat": &"kills", "goal": 1, "reward": {&"bois": 10, &"pierre": 10}},
	{"text": "Capture une créature : frappe un ennemi jusqu'à la moitié de ses PV, puis {capture} (3 pierre). Tu reçois un esprit.", "stat": &"captures", "goal": 1, "reward": {&"pierre": 8}},
	{"text": "Pose un autel de l'esprit (1 esprit, 4 pierre) : la créature capturée combat pour toi.", "stat": &"spirit_altars", "goal": 1, "reward": {&"planche": 6, &"brique": 6}},
]

@export var achievements: Achievements
@export var inventory: Inventory
@export var hud: Hud
@export var done_text: String = "Tutoriel terminé : le monde est à toi."

## Nombre d'objectifs déjà récompensés.
var _rewarded: int = 0


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	# Différé : au chargement, les succès sont relus avant ou après ce nœud.
	achievements.changed.connect(queue_update)
	queue_update()


func queue_update() -> void:
	update.call_deferred()


## Premier objectif non atteint (STEPS.size() si tout est fait).
func current_step() -> int:
	for index: int in STEPS.size():
		if achievements.stats.get(STEPS[index]["stat"], 0) < STEPS[index]["goal"]:
			return index
	return STEPS.size()


func update() -> void:
	var step := current_step()
	while _rewarded < step:
		var reward: Dictionary = STEPS[_rewarded]["reward"]
		for id: StringName in reward:
			inventory.add(id, reward[id])
		hud.show_toast("Objectif atteint ! Récompense : %s" % ", ".join(reward.keys().map(func(id: StringName) -> String: return "%d %s" % [reward[id], id])))
		step_completed.emit(_rewarded)
		_rewarded += 1
	if step == STEPS.size():
		hud.show_objective(done_text)
	else:
		var goal: int = STEPS[step]["goal"]
		hud.show_objective("Objectif %d/%d : %s (%d / %d)" % [step + 1, STEPS.size(), hud.keys(STEPS[step]["text"]), mini(achievements.stats.get(STEPS[step]["stat"], 0), goal), goal])


func save_data() -> Dictionary:
	return {"rewarded": _rewarded}


func load_data(data: Dictionary) -> void:
	var saved: Variant = data.get("rewarded")
	if saved is float:
		_rewarded = clampi(int(saved), 0, STEPS.size())
