class_name SkillTrail
extends Node2D
## Effets dessinés dans le monde, indépendants du zoom et de la pause.

var _points := PackedVector2Array()
var _tint: Color
var _phase := 0.0
var _class_id: StringName


static func play(world: World, cells: Array[Vector2i], tint: Color, class_id: StringName) -> void:
	var trail := SkillTrail.new()
	trail._class_id = class_id
	trail._tint = tint
	for cell: Vector2i in cells:
		trail._points.append(Iso.cell_center(cell))
	trail.z_index = 9
	trail.material = Palette.unshaded()
	world.add_child(trail)
	var tween := trail.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(trail._advance, 0.0, 1.0, 0.58)
	tween.tween_callback(trail.queue_free)


func _advance(phase: float) -> void:
	_phase = phase
	queue_redraw()


func _draw() -> void:
	var fade := 1.0 - _phase * _phase
	if fade < 0.05:
		return
	for i: int in range(1, _points.size()):
		var end := _points[i]
		var start := _points[i - 1]
		var path := PackedVector2Array()
		for j: int in 17:
			var t := j / 16.0
			var point := start.lerp(end, t) + Vector2.UP * 65
			if _class_id == &"mage" and j > 0 and j < 16:
				point.y += sin(j * 14.6 + floorf(_phase * 10)) * 27.0
			elif _class_id == &"aventurier":
				point.y -= 4.0 * t * (1.0 - t) * 114
			elif _class_id == &"dompteur":
				point.y -= sin(t * PI) * 78
			path.append(point)
		draw_polyline(path, Color(_tint, fade * 0.34), 25, true)
		draw_polyline(path, Color(_tint, fade), 11, true)
		draw_polyline(path, Color(Palette.IVORY, fade), 4, true)
		draw_set_transform(end, 0, Vector2(1, 0.5))
		draw_arc(Vector2.ZERO, 34 + 104 * _phase, 0, TAU, 48, Color(_tint, fade), 9, true)
		draw_set_transform(Vector2.ZERO)
		for ray: int in 12:
			var offset := Vector2.from_angle(ray * TAU / 12 + i) * (38 + _phase * 95)
			var pos := end + offset * Vector2(1, 0.65) + Vector2.UP * (55 + 100 * _phase * (1.0 - _phase))
			var r := 11.0 * fade
			draw_colored_polygon([pos + Vector2.UP * r, pos + Vector2.RIGHT * r * 0.55,
				pos + Vector2.DOWN * r, pos + Vector2.LEFT * r * 0.55], Color(Palette.IVORY, fade))
