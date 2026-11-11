class_name Workbench
extends Building
## Atelier : améliore l'outil du joueur contre des matériaux.

## Coût du passage au niveau 2. Chaque niveau suivant coûte ce montant × le niveau actuel.
@export var upgrade_base_cost: Dictionary[StringName, int] = {&"bois": 4, &"pierre": 2}
@export var max_tool_level: int = 4


func upgrade_cost(tool_level: int) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for id: StringName in upgrade_base_cost:
		result[id] = upgrade_base_cost[id] * tool_level
	return result
