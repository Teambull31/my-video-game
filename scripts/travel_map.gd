class_name TravelMap
extends Control
## Carte en pause. Les positions et les obstacles viennent du monde courant.

const FRAME := Vector2(1020, 526)
const CENTER := Vector2(390, 258)
const GOLD := Palette.GOLD
const RED := Color("fb7751")
const BLUE := Color("8debff")
const NONE := Vector2i(-1, -1)

var world: World
var _panel := Panel.new()
var _land := Control.new()
var _list := VBoxContainer.new()
var _caption := Label.new()
var _close := Button.new()
var _scale := 0.1
var _hover := NONE
var _path: Array[Vector2i] = []
var _pins: Dictionary[Vector2i, String] = {}
var _spots: Dictionary[String, Vector2i] = {}
var _lengths: Dictionary[String, int] = {}


func _ready() -> void:
	hide()
	name = "Carte"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_panel.size = FRAME
	_panel.add_theme_stylebox_override(&"panel", Palette.box(Palette.INK, GOLD, 22, 3))
	_panel.add_child(_land)
	_land.size = Vector2(770, FRAME.y)
	_land.draw.connect(_draw_land)
	_land.gui_input.connect(_point)
	_land.mouse_exited.connect(func() -> void: _preview(NONE))
	_panel.add_child(_list)
	_list.position = Vector2(777, 88)
	_list.custom_minimum_size.x = 216
	_list.add_theme_constant_override(&"separation", 9)
	_panel.add_child(_caption)
	_caption.position = Vector2(15, 467)
	_caption.size = Vector2(745, 36)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override(&"font_color", Palette.IVORY)
	_caption.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_child(_close)
	_close.position = Vector2(777, 456)
	_close.size = Vector2(216, 43)
	_close.text = "Fermer    •    Échap"
	Palette.button(_close)
	_close.pressed.connect(close)
	resized.connect(_layout)


func _layout() -> void:
	var ratio := minf(1, minf(size.x / FRAME.x, size.y / FRAME.y))
	_panel.scale = Vector2.ONE * ratio
	_panel.position = (size - FRAME * ratio) * 0.5


func open() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	_scale = 720.0 / ((world.grid_size.x + world.grid_size.y) * Iso.HALF_TILE.x)
	_layout()
	_find_spots()
	_preview(NONE)
	show()


func close() -> void:
	if visible:
		hide()
		get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"options") or event.is_action_pressed(&"travel_map") or event.is_action_pressed(&"cancel_target"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("06151cbb"))


func _find_spots() -> void:
	_spots.clear()
	_pins.clear()
	_lengths.clear()
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if world._occupied.get(world.merchant_cell) is Merchant:
		_remember("Marchand", world.merchant_cell)
		_add_spot("Marchand", world.merchant_cell, _icon(world.merchant_cell))
	for cell: Vector2i in world._occupied:
		var obj := world._occupied[cell]
		if obj is ResourceNode and obj.resource_id == &"cristal":
			_remember("Cristal", cell)
	if _spots.has("Cristal"):
		_add_spot("Cristal", _spots["Cristal"], _icon(_spots["Cristal"]))
	var portraits: Dictionary[String, Texture2D] = {}
	for foe: Fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		if foe.team == Fighter.Team.ENEMY and foe.health.hp > 0:
			_remember(foe.unit_name, Vector2i(Iso.world_to_grid(foe.position).floor()))
			portraits[foe.unit_name] = foe.sprite.sprite_frames.get_frame_texture(&"idle_2", 0)
	for title: String in portraits:
		_add_spot(title, _spots[title], portraits[title])


func _remember(title: String, cell: Vector2i) -> void:
	_pins[cell] = title
	var steps := _route_for(cell).size()
	if steps > 0 and (not _lengths.has(title) or steps < _lengths[title]):
		_lengths[title] = steps
		_spots[title] = cell
	elif not _spots.has(title):
		_spots[title] = cell


func _route_for(cell: Vector2i) -> Array[Vector2i]:
	if world.is_walkable(cell):
		return world.route_to(cell)
	var route: Array[Vector2i] = []
	if _pins.has(cell):
		# Marchand et gisements occupent une case. Rejoindre une case voisine.
		for offset: Vector2i in Iso.GRID_DIRS:
			if not world.is_walkable(cell + offset):
				continue
			var candidate := world.route_to(cell + offset)
			if not candidate.is_empty() and (route.is_empty() or candidate.size() < route.size()):
				route = candidate
	return route


func _icon(cell: Vector2i) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = world._occupied[cell].get_node("Sprite").texture
	texture.region = Rect2(0, 198, 256, 256)
	return texture


func _add_spot(title: String, cell: Vector2i, icon: Texture2D) -> void:
	var button := Button.new()
	_list.add_child(button)
	button.text = title
	Palette.button(button)
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override(&"icon_max_width", 48)
	button.custom_minimum_size.y = 56
	button.disabled = not _lengths.has(title)
	button.mouse_entered.connect(_preview.bind(cell))
	button.mouse_exited.connect(func() -> void: _preview(NONE))
	button.pressed.connect(_travel.bind(cell))


func _on_map(cell: Vector2i) -> Vector2:
	return CENTER + (Iso.cell_center(cell) - Iso.grid_to_world(Vector2(world.grid_size) * 0.5)) * _scale


func _cell(at: Vector2) -> Vector2i:
	var cell := Vector2i((Iso.world_to_grid((at - CENTER) / _scale) + Vector2(world.grid_size) * 0.5).floor())
	return cell if world.is_in_grid(cell) else NONE


func _point(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var cell := _cell(event.position)
		if cell != _hover:
			_preview(cell)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_travel(_cell(event.position))


func _preview(cell: Vector2i) -> void:
	_hover = cell
	_path.clear()
	_land.queue_redraw()
	if cell == NONE:
		_caption.text = "Survole une destination pour voir le trajet. Clique pour partir à pied."
		_land.mouse_default_cursor_shape = CURSOR_ARROW
		return
	_path = _route_for(cell)
	var label := "Forêt de l’Est" if world.ground.is_forest(cell) else "Pré des Veilleurs"
	label = _pins.get(cell, label)
	var cost := "Passage bloqué" if _path.is_empty() else "Tu es sur place"
	if _path.size() > 1:
		cost = "1 pas" if _path.size() == 2 else "%d pas" % (_path.size() - 1)
		cost += "    •    Cliquer pour partir"
	_caption.text = "%s    [%d, %d]    •    %s" % [label, cell.x, cell.y, cost]
	_land.mouse_default_cursor_shape = CURSOR_POINTING_HAND if _path.size() > 1 else CURSOR_ARROW


func _travel(cell: Vector2i) -> void:
	_preview(cell)
	if _path.size() > 1:
		world.travel_to(_path)
		close()


func _draw_land() -> void:
	var font := ThemeDB.fallback_font
	var hero := Vector2i(Iso.world_to_grid(world.player.position).floor())
	_land.draw_string(font, Vector2(30, 47), "Vallée des Veilleurs", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, GOLD)
	_land.draw_string(font, Vector2(30, 74), "Position    [%d, %d]" % [hero.x, hero.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("a3ffbd"))
	var legend := ["Marchand", "Cristal", "Ennemis"]
	for i: int in legend.size():
		var point := Vector2(42, 374 + 25 * i)
		_land.draw_circle(point, 5, [GOLD, BLUE, RED][i], true, -1, true)
		_land.draw_string(font, point + Vector2(14, 5), legend[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.IVORY)
	_land.draw_line(Vector2(760, 27), Vector2(760, 499), Palette.JADE, 2)
	_land.draw_string(font, Vector2(778, 48), "Destinations", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GOLD)
	_land.draw_string(font, Vector2(778, 71), "Trajet le plus court", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.IVORY)
	var half := Iso.HALF_TILE * _scale
	var edge := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector2.ZERO]:
		edge.append(CENTER + Iso.grid_to_world(Vector2(world.grid_size) * (corner - Vector2.ONE * 0.5)) * _scale)
	_land.draw_polyline(edge, Color("795031"), 11, true)
	_land.draw_polyline(edge, GOLD, 6, true)
	for y: int in world.grid_size.y:
		for x: int in world.grid_size.x:
			var cell := Vector2i(x, y)
			var spot := _on_map(cell)
			var color := Color("a6c85e")
			var ground := world.ground
			if ground.terrain_at(cell) == Ground.Terrain.WATER:
				color = Color("3caea7")
			elif ground.is_shore(cell):
				color = Color("e6c782")
			elif ground.is_forest(cell):
				color = Color("559568")
			elif ground.terrain_at(cell) == Ground.Terrain.DIRT:
				color = Color("cda76b")
			var radius := half + Vector2(0.7, 0.4)
			var dx := Vector2(radius.x, 0)
			var dy := Vector2(0, radius.y)
			_land.draw_colored_polygon([spot - dx, spot - dy, spot + dx, spot + dy], color.lightened((hash(cell) % 4) * 0.025))
	for cell: Vector2i in world._occupied:
		var node := world._occupied[cell]
		var sprite := node.get_node_or_null(^"Sprite") as Sprite2D
		if sprite == null or sprite.texture == null:
			continue
		var point := _on_map(cell)
		if node is ResourceNode or node is Building or node is Merchant or world.house_cells.has(cell):
			_land.draw_texture_rect(sprite.texture, Rect2(point - Vector2(11, 37), Vector2(22, 44)), false)
	for cell: Vector2i in _pins:
		var color := RED
		if _pins[cell] == "Cristal":
			color = BLUE
		elif _pins[cell] == "Marchand":
			color = GOLD
		_dot(cell, color, 6.5 if color != BLUE else 4.0)
	for cell: Vector2i in _path:
		_dot(cell, Palette.IVORY, 3.0)
	_dot(hero, Color("a3ffbd"), 8)
	_land.draw_circle(_on_map(hero), 3, Palette.INK, true, -1, true)
	if _hover != NONE:
		_land.draw_circle(_on_map(_hover), 12, Palette.INK, false, 5, true)
		_land.draw_circle(_on_map(_hover), 12, GOLD, false, 3, true)


func _dot(cell: Vector2i, color: Color, radius: float) -> void:
	_land.draw_circle(_on_map(cell), radius + 1.8, Palette.INK, true, -1, true)
	_land.draw_circle(_on_map(cell), radius, color, true, -1, true)
