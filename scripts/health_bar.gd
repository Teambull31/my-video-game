extends Node2D
## Barre de vie au-dessus d'une entité. Cachée tant que les PV sont au maximum.

@export var health: Health
@export var size: Vector2 = Vector2(90.0, 12.0)
@export var fill_color: Color = Color(0.3, 0.85, 0.3)


func _ready() -> void:
	health.changed.connect(func(_hp: int, _max_hp: int) -> void: queue_redraw())


func _draw() -> void:
	if health.hp >= health.max_hp:
		return
	var origin := -size / 2.0
	draw_rect(Rect2(origin, size), Color(0.0, 0.0, 0.0, 0.7))
	draw_rect(Rect2(origin, Vector2(size.x * health.hp / health.max_hp, size.y)), fill_color)
