class_name Health
extends Node
## Points de vie d'une entité.

signal changed(hp: int, max_hp: int)
## Émis à chaque blessure, avant changed.
signal damaged(amount: int)
signal died

@export var max_hp: int = 20
@export var regen_per_second: float = 0.0

var hp: int

var _regen_buffer: float = 0.0


func _ready() -> void:
	hp = max_hp


func _process(delta: float) -> void:
	if regen_per_second <= 0.0 or hp <= 0 or hp >= max_hp:
		return
	_regen_buffer += regen_per_second * delta
	if _regen_buffer >= 1.0:
		heal(int(_regen_buffer))
		_regen_buffer -= int(_regen_buffer)


func damage(amount: int) -> void:
	if hp <= 0:
		return
	hp = maxi(hp - amount, 0)
	damaged.emit(amount)
	changed.emit(hp, max_hp)
	if hp == 0:
		died.emit()


func heal(amount: int) -> void:
	hp = mini(hp + amount, max_hp)
	changed.emit(hp, max_hp)


func restore() -> void:
	heal(max_hp)
