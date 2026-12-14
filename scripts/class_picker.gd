class_name ClassPicker
extends HBoxContainer
## Les portraits sont découpés dans les mêmes feuilles que les héros jouables.

signal item_selected(index: int)

var selected := 0
var _cards: Array[Button] = []
var _portraits: Array[TextureRect] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", 13)
	for id: StringName in HeroClass.CLASSES:
		_add_card(id)
	select(0)


func _add_card(id: StringName) -> void:
	var index := _cards.size()
	var data := HeroClass.CLASSES[id]
	var tint: Color = data["color"]
	var card := Button.new()
	card.custom_minimum_size = Vector2(192, 242)
	card.toggle_mode = true
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	card.add_theme_stylebox_override(&"normal", Palette.box(tint.darkened(0.65), tint.darkened(0.25), 16))
	card.add_theme_stylebox_override(&"hover", Palette.box(tint.darkened(0.5), Palette.IVORY, 16))
	card.add_theme_stylebox_override(&"pressed", Palette.box(tint.darkened(0.32), Palette.GOLD, 16, 3))
	card.add_theme_stylebox_override(&"hover_pressed", card.get_theme_stylebox(&"pressed"))
	card.add_theme_stylebox_override(&"focus", Palette.box(Color.TRANSPARENT, Palette.IVORY, 16, 2))
	add_child(card)
	_cards.append(card)
	card.draw.connect(func() -> void:
		card.draw_circle(Vector2(96, 95), 72, Color(tint.lightened(0.35), 0.21), true, -1, true)
		card.draw_circle(Vector2(96, 95), 72, Color(tint.lightened(0.45), 0.44), false, 1.5, true)
		card.draw_set_transform(Vector2(96, 161), 0, Vector2(1, 0.19))
		card.draw_circle(Vector2.ZERO, 51, Color("0815158f"), true, -1, true)
		card.draw_set_transform(Vector2.ZERO))
	var portrait := TextureRect.new()
	portrait.texture = HeroClass.portrait(id, true)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.position = Vector2(10, 4)
	portrait.size = Vector2(172, 172)
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(portrait)
	_portraits.append(portrait)
	_caption(card, data["name"], 171, 21, Palette.IVORY)
	_caption(card, data["role"], 204, 14, tint.lightened(0.62))
	card.pressed.connect(select.bind(index))
	card.focus_entered.connect(select.bind(index))


func _caption(card: Button, title: String, top: int, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.position = Vector2(0, top)
	label.size.x = card.custom_minimum_size.x
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = title
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	card.add_child(label)


func select(index: int) -> void:
	selected = index
	if is_visible_in_tree() and not _cards[index].has_focus():
		_cards[index].grab_focus()
		return
	for i: int in _cards.size():
		_cards[i].set_pressed_no_signal(i == index)
		var portrait := _portraits[i]
		var region := (portrait.texture as AtlasTexture).region
		region.position.x = 576.0 if i == index else 0.0
		(portrait.texture as AtlasTexture).region = region
	item_selected.emit(index)


func focus_selection() -> void:
	_cards[selected].grab_focus()
