class_name Palette
## Styles communs au menu et à la barre d'actions.
const INK := Color("102629")
const JADE := Color("285052")
const GOLD := Color("ffcf71")
const IVORY := Color("fff3d4")


static func unshaded() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return material


static func box(fill: Color, rim: Color, radius := 10, thickness := 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(radius)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	style.shadow_color = Color("08121865")
	return style


static func button(control: Button, primary := false) -> void:
	var fill := Color("eca845") if primary else JADE
	var rim := Color("fff1a1") if primary else Color("59817c")
	control.add_theme_stylebox_override(&"normal", box(fill, rim))
	control.add_theme_stylebox_override(&"hover", box(fill.lightened(0.15), GOLD))
	control.add_theme_stylebox_override(&"pressed", box(fill.darkened(0.15), GOLD))
	control.add_theme_stylebox_override(&"disabled", box(INK, Color("324444")))
	var focus := box(Color.TRANSPARENT, IVORY, 10, 2)
	focus.shadow_size = 0
	control.add_theme_stylebox_override(&"focus", focus)
	for state: String in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_color"]:
		control.add_theme_color_override(state, INK if primary else IVORY)
	control.add_theme_color_override(&"font_disabled_color", Color("829694"))
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
