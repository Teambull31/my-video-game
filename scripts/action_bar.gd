class_name ActionBar
extends PanelContainer
## Les commandes de combat restent utilisables quand le monde est en pause.
signal spell_requested(index: int)
signal command(action: StringName)

const ICONS := preload("res://assets/illustrations/sorts.png")
const COLORS := [Color("245c80"), Color("316842"), Color("654385"), Color("984727"), Palette.JADE]

var _row := HBoxContainer.new()
var _explore := HBoxContainer.new()
var _turn := HBoxContainer.new()
var _tools := HBoxContainer.new()
var _finish: Button
var _pa := Label.new()
var _pm := Label.new()
var _slots: Array[Button] = []
var _costs: Array[Label] = []
var _counts: Array[Label] = []
var _capture: Button
var _retreat: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_top = -12
	offset_bottom = -12
	var panel := Palette.box(Palette.INK, Color("c19352"), 18)
	panel.set_content_margin_all(9)
	add_theme_stylebox_override(&"panel", panel)
	add_child(_row)
	_row.add_theme_constant_override(&"separation", 9)
	_row.add_child(_explore)
	for item: String in ["bois", "pierre", "piece"]:
		var icon := TextureRect.new()
		icon.texture = load("res://assets/generated/icons/%s.png" % item)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.x = 29
		_explore.add_child(icon)
		var count := Label.new()
		count.add_theme_color_override(&"font_color", Palette.IVORY)
		count.custom_minimum_size.x = 25
		_explore.add_child(count)
		_counts.append(count)
	_row.add_child(_turn)
	_badge(_pa, Color("267bab"))
	_badge(_pm, Color("40834b"))
	for index: int in COLORS.size():
		_add_spell(index)
	_slots.back().hide()
	_row.add_child(_tools)
	_action(_tools, "Action", &"interact")
	_action(_tools, "Bâtir", &"build_next")
	_action(_tools, "Sac", &"inventory")
	_action(_tools, "Carte", &"travel_map")
	_action(_tools, "Aide", &"help")
	_action(_tools, "Options", &"options")
	_capture = _action(_turn, "Capture", &"capture")
	_capture.tooltip_text = "Capture une créature voisine affaiblie pour 3 PA et 3 pierres."
	_retreat = _action(_turn, "Fuir", &"retreat")
	_retreat.tooltip_text = "Quitte le combat si aucun ennemi n’est au contact."
	_finish = _action(_row, "Fin du tour", &"end_turn")
	Palette.button(_finish, true)
	_finish.custom_minimum_size.x = 120
	_finish.hide()
	_turn.hide()


func _action(parent: HBoxContainer, title: String, action: StringName) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = title + "\n" + (get_parent() as Hud).keys("{%s}" % action)
	button.custom_minimum_size = Vector2(70, 52)
	button.add_theme_font_size_override(&"font_size", 13)
	Palette.button(button)
	button.pressed.connect(func() -> void: command.emit(action))
	parent.add_child(button)
	return button


func _badge(label: Label, color: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(57, 57)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_stylebox_override(&"normal", Palette.box(color, color.lightened(0.35), 30))
	label.add_theme_font_size_override(&"font_size", 16)
	_turn.add_child(label)


func _add_spell(index: int) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(68, 64)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if index != Spells.Kind.SPECIAL:
		var icon := AtlasTexture.new()
		icon.atlas = ICONS
		icon.region = Rect2(index * 128, 0, 128, 128)
		button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fill: Color = COLORS[index]
	button.add_theme_stylebox_override(&"normal", Palette.box(fill, fill.lightened(0.35)))
	button.add_theme_stylebox_override(&"hover", Palette.box(fill.lightened(0.2), Palette.GOLD))
	button.add_theme_stylebox_override(&"pressed", Palette.box(fill, Palette.GOLD, 10, 4))
	button.add_theme_stylebox_override(&"disabled", Palette.box(Palette.INK, Palette.JADE))
	button.toggle_mode = true
	button.pressed.connect(spell_requested.emit.bind(index))
	_row.add_child(button)
	_slots.append(button)
	var key := _caption(button)
	key.position = Vector2(4, 0)
	key.text = (get_parent() as Hud).keys("{spell_%d}" % (index + 1))
	var cost := _caption(button)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cost.position = Vector2(0, 42)
	_costs.append(cost)


func set_class(id: StringName) -> void:
	var button := _slots[Spells.Kind.SPECIAL]
	button.icon = HeroClass.portrait(id)
	var fill: Color = HeroClass.CLASSES[id]["color"]
	button.add_theme_stylebox_override(&"normal", Palette.box(fill.darkened(0.32), Palette.GOLD))
	button.add_theme_stylebox_override(&"hover", Palette.box(fill, Palette.IVORY))
	button.add_theme_stylebox_override(&"pressed", Palette.box(fill, Palette.GOLD, 10, 4))


func _caption(parent: Button) -> Label:
	var label := Label.new()
	label.size = Vector2(63, 20)
	label.add_theme_color_override(&"font_outline_color", Color("111d21"))
	label.add_theme_constant_override(&"outline_size", 6)
	label.add_theme_font_size_override(&"font_size", 14)
	parent.add_child(label)
	return label


func update_spell(index: int, selected: bool, enabled: bool, cost: String, detail: String) -> void:
	var slot := _slots[index]
	slot.set_pressed_no_signal(selected)
	slot.disabled = not enabled
	slot.tooltip_text = detail
	_costs[index].text = cost


func show_items(items: Dictionary[StringName, int]) -> void:
	for i: int in _counts.size():
		_counts[i].text = str(items.get([&"bois", &"pierre", Merchant.COIN][i], 0))


func show_turn(battle: TurnBattle) -> void:
	_slots[Spells.Kind.SPECIAL].visible = battle.active
	_turn.visible = battle.active
	_finish.visible = battle.active
	_explore.visible = not battle.active
	_tools.visible = not battle.active
	if battle.active:
		_finish.disabled = not battle.can_act(0)
		_pa.text = "%d PA" % battle.remaining().x if battle.current == battle.player else "– PA"
		_pm.text = "%d PM" % battle.remaining().y if battle.current == battle.player else "– PM"
		_retreat.disabled = not battle.can_act(0)
		_capture.disabled = not battle.can_act(battle.attack_cost)
	set_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
