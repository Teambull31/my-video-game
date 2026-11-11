class_name Processor
extends Building
## Bâtiment de production : transforme seul des matériaux à intervalle régulier.
## Sans entrée, il produit à partir de rien (champ).

## Demande un cycle au monde, qui détient l'inventaire.
signal cycle_ready(processor: Processor)

@export var inputs: Dictionary[StringName, int] = {}
@export var outputs: Dictionary[StringName, int] = {}
@export var interval: float = 3.0
@export var sprite: Node2D

var _elapsed: float = 0.0


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= interval:
		_elapsed -= interval
		cycle_ready.emit(self)


## Petit sursaut visuel quand un cycle aboutit.
func pulse() -> void:
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(1.08, 1.08), 0.1)
	tween.tween_property(sprite, "scale", Vector2.ONE, 0.15)
