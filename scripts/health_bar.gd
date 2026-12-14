extends Node2D
## En combat, les PV restent visibles sur les créatures même à pleine vie.

@export var health: Health
@export var size: Vector2 = Vector2(90.0, 12.0)
@export var fill_color: Color = Color(0.3, 0.85, 0.3)


func _ready() -> void:
	z_index = 4
	material = Palette.unshaded()
	health.changed.connect(func(_hp: int, _max_hp: int) -> void: queue_redraw())


func _draw() -> void:
	var fighter := get_parent() as Fighter
	var tactical := fighter != null and fighter.in_battle
	if health.hp >= health.max_hp and not tactical:
		return
	var origin := -size / 2.0
	var color := fill_color
	if fighter != null:
		color = Color("ff6255") if fighter.team == Fighter.Team.ENEMY else Color("4de49b")
	draw_rect(Rect2(origin, size).grow(4), Palette.INK)
	draw_rect(Rect2(origin, Vector2(size.x * health.hp / health.max_hp, size.y)), color)
	if tactical:
		var font := ThemeDB.fallback_font
		var number := str(health.hp)
		var ink := Palette.IVORY
		if fighter.expected_damage > 0:
			var remaining := maxi(0, health.hp - fighter.expected_damage)
			var start := size.x * remaining / health.max_hp
			var loss := size.x * (health.hp - remaining) / health.max_hp
			ink = Palette.GOLD if remaining > 0 else Color("ff9c91")
			draw_rect(Rect2(origin + Vector2(start, 0), Vector2(loss, size.y)), ink)
			number += " → %d" % remaining
		var at := Vector2(-84, -16)
		draw_string_outline(font, at, number, HORIZONTAL_ALIGNMENT_CENTER, 168, 26, 8, Palette.INK)
		draw_string(font, at, number, HORIZONTAL_ALIGNMENT_CENTER, 168, 26, ink)
