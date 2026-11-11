class_name Progression
extends Node
## Expérience et niveau d'une entité, jusqu'à un niveau maximum.

signal changed(level: int, xp: int, xp_needed: int)
signal leveled_up(level: int)

@export var max_level: int = 20
## XP pour passer au niveau suivant = xp_base × niveau actuel.
@export var xp_base: int = 10
## Étiquette facultative qui affiche le niveau.
@export var label: Label

var level: int = 1
var xp: int = 0


func _ready() -> void:
	_notify()


func xp_needed() -> int:
	return xp_base * level


func add_xp(amount: int) -> void:
	if level >= max_level:
		return
	xp += amount
	while level < max_level and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		leveled_up.emit(level)
	if level >= max_level:
		xp = 0
	_notify()


func save_data() -> Dictionary:
	return {"level": level, "xp": xp}


func load_data(data: Dictionary) -> void:
	if data.get("level") is float and data.get("xp") is float:
		level = clampi(int(data["level"]), 1, max_level)
		xp = clampi(int(data["xp"]), 0, xp_needed() - 1) if level < max_level else 0
		_notify()


func _notify() -> void:
	if label != null:
		label.text = "Nv %d" % level
	changed.emit(level, xp, xp_needed())
