class_name Hud
extends CanvasLayer
## Interface : état du joueur, barre de construction, succès, messages.

signal build_selected(index: int)
signal place_requested
signal interact_requested
## Un objet du sac a été cliqué.
signal item_clicked(id: StringName)
## Un emplacement d'équipement occupé a été cliqué.
signal equipment_clicked(slot: StringName)
## Une classe a été choisie dans les options.
signal class_selected(id: StringName)
## Un bouton de la boutique : vendre (selling vrai) ou acheter une unité.
signal trade_requested(merchant: Merchant, id: StringName, selling: bool)

@export var health_bar: ProgressBar
@export var health_label: Label
@export var xp_bar: ProgressBar
@export var progress_label: Label
@export var shelter_label: Label
@export var combat_label: Label
@export var objective_label: Label
@export var quest_label: Label
@export var restoration_label: Label
@export var clock_label: Label
@export var tool_label: Label
@export var inventory_label: Label
@export var build_bar: GridContainer
@export var help_panel: Control
@export var toast_label: Label
@export var achievements_panel: Control
@export var achievements_label: Label
@export var inventory_panel: Control
@export var inventory_grid: GridContainer
@export var item_slot_scene: PackedScene
@export var equipment_row: HBoxContainer
@export var equipment_title: Label
## Nombre de cases du sac affichées.
@export var inventory_slots: int = 20
@export var keys_panel: Control
@export var keys_label: Label
@export var options_panel: Control
@export var keys_toggle: CheckButton
@export var class_choice: OptionButton
@export var class_label: Label
@export var volume_slider: HSlider
@export var music_slider: HSlider
@export var fullscreen_toggle: CheckButton
@export var shop_panel: Control
@export var shop_rows: VBoxContainer
## Aide des touches selon la situation ; les {actions} sont remplacées par leur touche.
@export var key_hints: Dictionary[StringName, String] = {
	&"explore": "Touches   •   Clic pour marcher ou récolter    ·    {build} Construire    ·    Molette Zoom    ·    {achievements} Succès",
	&"combat": "COMBAT   •   Clic sur une créature pour l’affronter    ·    {combat_mode} pour changer de mode",
	&"turn": "COMBAT AU TOUR PAR TOUR    ·    Clic pour bouger ou attaquer    ·    {attack} Frapper    ·    Clic droit Annuler",
}
@export var combat_hint_color: Color = Color(1.0, 0.6, 0.5)
## Noms français des touches que le moteur nomme en anglais.
@export var key_names: Dictionary[String, String] = {"Space": "Espace", "Enter": "Entrée", "Escape": "Échap"}
@export var toast_duration: float = 4.0
@export var selected_color: Color = Color(1.0, 0.85, 0.3)
@export var unaffordable_color: Color = Color("ebbda5")
## Partie du sprite de bâtiment montrée en vignette dans la barre de construction.
@export var thumbnail_region: Rect2 = Rect2(0.0, 194.0, 256.0, 274.0)

var _toast_tween: Tween
var _costs: Array[Dictionary] = []
var _selected: int = 0
var _plan_hover := -1
var _plan_style := Palette.box(Color("1d3e40"), Color("295755"), 8, 1)
var _plan_hover_style := Palette.box(Color("34595a"), Color("78c4a8"), 8)
var _plan_selected_style := Palette.box(Color("3d4d40"), Palette.GOLD, 8)
var _items: Dictionary[StringName, int] = {}
var _shop: Merchant
@onready var deck := ActionBar.new()
@onready var travel_map := TravelMap.new()
var _level := 1
var _class_name := ""
var _battle := false


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	deck.name = "Actions"
	add_child(deck)
	deck.command.connect(_command)
	travel_map.world = get_parent() as World
	add_child(travel_map)
	$Status/Profile/Box/HealthRow/Value.add_theme_font_size_override(&"font_size", 13)
	$Status/Profile/Box/XpRow/Value.add_theme_font_size_override(&"font_size", 13)
	for path: String in ["HealthRow/Name", "XpRow/Name"]:
		$Status/Profile/Box.get_node(path).add_theme_font_size_override(&"font_size", 12)
	for panel: Control in [inventory_panel, options_panel, help_panel, achievements_panel, shop_panel, $BuildPanel]:
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.visibility_changed.connect(_refresh_panels)
	for slot_name: StringName in Equipment.SLOTS:
		var slot := item_slot_scene.instantiate() as ItemSlot
		slot.clicked.connect(func(_id: StringName) -> void: equipment_clicked.emit(slot_name))
		equipment_row.add_child(slot)
	keys_toggle.toggled.connect(func(_shown: bool) -> void: _refresh_panels())
	Settings.load_file()
	volume_slider.set_value_no_signal(Settings.volume)
	music_slider.set_value_no_signal(Settings.music_volume)
	music_slider.value_changed.connect(func(value: float) -> void:
		Settings.music_volume = value
		Settings.apply()
		Settings.save_file())
	fullscreen_toggle.set_pressed_no_signal(Settings.fullscreen)
	volume_slider.value_changed.connect(func(value: float) -> void:
		Settings.volume = value
		Settings.apply()
		Settings.save_file()
		Sfx.play(&"coin"))
	fullscreen_toggle.toggled.connect(func(on: bool) -> void:
		Settings.fullscreen = on
		Settings.apply()
		Settings.save_file())
	for id: StringName in HeroClass.CLASSES:
		class_choice.add_item(HeroClass.CLASSES[id]["name"])
		class_choice.set_item_metadata(class_choice.item_count - 1, id)
	class_choice.item_selected.connect(func(index: int) -> void: class_selected.emit(class_choice.get_item_metadata(index)))
	show_key_hints(&"explore")


## Remplace chaque {action} du texte par le nom de sa touche sur ce clavier.
func keys(text: String) -> String:
	var names: Dictionary[String, String] = {}
	for action: StringName in InputMap.get_actions():
		for event: InputEvent in InputMap.action_get_events(action):
			var key := event as InputEventKey
			if key != null:
				# Sans écran, pas de disposition de clavier à lire : on garde la touche physique.
				var code := key.physical_keycode
				if code == KEY_NONE:
					code = key.keycode
				# Sur AZERTY la première rangée produit des noms comme « Ampersand ».
				# Les raccourcis physiques de sorts restent sur les touches numérotées.
				elif DisplayServer.get_name() != "headless" and (code < KEY_0 or code > KEY_9):
					code = DisplayServer.keyboard_get_keycode_from_physical(code)
				var label := OS.get_keycode_string(code if code != KEY_NONE else key.physical_keycode)
				names[String(action)] = key_names.get(label, label)
				break
	return text.format(names)


## Aide des touches : &"explore", &"combat" ou &"turn".
func show_key_hints(mode: StringName) -> void:
	keys_label.text = keys(key_hints[mode])
	keys_panel.set_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 98)
	keys_label.modulate = Color.WHITE if mode == &"explore" else combat_hint_color


func save_data() -> Dictionary:
	return {"show_keys": keys_toggle.button_pressed}


func load_data(data: Dictionary) -> void:
	if data.get("show_keys") is bool:
		keys_toggle.button_pressed = data["show_keys"]


func _refresh_panels() -> void:
	$Location.visible = not (_battle or $BuildPanel.visible)
	$Journal.visible = not (_battle or inventory_panel.visible or achievements_panel.visible or $BuildPanel.visible)
	keys_panel.visible = keys_toggle.button_pressed and not (inventory_panel.visible or help_panel.visible or shop_panel.visible or options_panel.visible or $BuildPanel.visible)


func close_windows() -> void:
	travel_map.close()
	for panel: Control in [inventory_panel, options_panel, help_panel, achievements_panel, shop_panel, $BuildPanel]:
		panel.hide()


func show_builds(shown: bool) -> void:
	close_windows()
	$BuildPanel.visible = shown


func _command(action: StringName) -> void:
	if _battle:
		return
	match action:
		&"interact":
			if $BuildPanel.visible:
				place_requested.emit()
			else:
				interact_requested.emit()
		&"build_next":
			show_builds(not $BuildPanel.visible)
		&"travel_map":
			close_windows()
			travel_map.open()
		&"inventory", &"help", &"options", &"achievements":
			var panels := {&"inventory": inventory_panel, &"help": help_panel,
				&"options": options_panel, &"achievements": achievements_panel}
			var panel: Control = panels[action]
			var opening := not panel.visible
			close_windows()
			panel.visible = opening
			if options_panel.visible:
				keys_toggle.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"options") and (inventory_panel.visible or achievements_panel.visible or help_panel.visible or shop_panel.visible or $BuildPanel.visible):
		close_windows()
		return
	for action: StringName in [&"inventory", &"help", &"options", &"achievements", &"travel_map"]:
		if event.is_action_pressed(action):
			_command(action)
			return


func show_region(forest: bool) -> void:
	$Location/Row/Region.text = "Forêt de l’Est" if forest else "Pré des Veilleurs"


func show_context(text: String) -> void:
	var bottom := 136
	if not _battle and $BuildPanel.visible:
		text = "Choisis un plan   •   Espace ou Action pour le poser devant toi   •   X pour démolir"
		bottom = 138
	if $Context.text == text:
		return
	$Context.text = text
	$Context.set_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, bottom)


func show_turn(battle: TurnBattle) -> void:
	_battle = battle.active
	$Location.visible = not _battle
	$Timeline.process_mode = Node.PROCESS_MODE_ALWAYS
	$Journal.visible = not _battle
	$Timeline.visible = _battle
	$Warning.visible = _battle and not battle.root_cells().is_empty()
	if $Warning.visible:
		var damage := battle.danger_at(battle.player_cell())
		if damage > 0:
			$Warning/Advice.text = "RACINES    •    −%d PV\nQuitte les cases orange avant le tour du sylvestre." % damage
		else:
			$Warning/Advice.text = "RACINES    •    À l’abri\nReste hors des cases orange jusqu’au tour du sylvestre."
		$Warning/Advice.modulate = Color("ffc479") if damage > 0 else Color("94eaca")
	deck.show_turn(battle)
	for child: Node in $Timeline.get_children():
		$Timeline.remove_child(child)
		child.queue_free()
	show_context("")
	if not _battle:
		return
	var turn := Label.new()
	turn.text = " Tour %d   •   %s " % [battle.round_number, "À toi" if battle.current == battle.player else battle.current.unit_name]
	turn.add_theme_stylebox_override(&"normal", Palette.box(Palette.INK, Palette.GOLD))
	turn.add_theme_color_override(&"font_color", Palette.GOLD)
	$Timeline.add_child(turn)
	for unit: Fighter in battle.units():
		var card := PanelContainer.new()
		var tint := Color("913f37") if unit.team == Fighter.Team.ENEMY else Color("246663")
		card.add_theme_stylebox_override(&"panel", Palette.box(tint, Palette.GOLD if unit == battle.current else Palette.INK))
		var portrait := TextureRect.new()
		portrait.texture = unit.sprite.sprite_frames.get_frame_texture(&"idle_2", 0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size = Vector2(45, 45)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(portrait)
		card.tooltip_text = "%s    •    %d / %d PV" % [unit.unit_name, unit.health.hp, unit.health.max_hp]
		if unit is AiFighter:
			card.tooltip_text += "\n" + unit.tactic_summary()
		$Timeline.add_child(card)
	$Timeline.set_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)


func show_achievements(text: String) -> void:
	achievements_label.text = text


## Message temporaire en haut de l'écran.
func show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, toast_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)


func show_inventory(items: Dictionary[StringName, int]) -> void:
	_items = items
	deck.show_items(items)
	inventory_label.text = "Sac : " + format_items(items)
	# shortcut: les objets au-delà de inventory_slots sortes ne sont pas affichés, à paginer si le catalogue dépasse 20.
	while inventory_grid.get_child_count() < inventory_slots:
		var added := item_slot_scene.instantiate() as ItemSlot
		added.clicked.connect(item_clicked.emit)
		inventory_grid.add_child(added)
	var ids := items.keys().filter(func(id: StringName) -> bool: return items[id] > 0)
	for index: int in inventory_slots:
		var slot := inventory_grid.get_child(index) as ItemSlot
		if index < ids.size():
			slot.show_item(ids[index], items[ids[index]])
		else:
			slot.show_item(&"", 0)
	_refresh_build_bar()
	if shop_panel.visible:
		_fill_shop()


## Ouvre la boutique du marchand, ou la ferme si elle est ouverte.
func toggle_shop(merchant: Merchant) -> void:
	_shop = merchant
	var opening := not shop_panel.visible
	close_windows()
	shop_panel.visible = opening
	if shop_panel.visible:
		_fill_shop()


func _fill_shop() -> void:
	# Le bouton cliqué émet encore son signal : le libérer plus tard.
	for row: Node in shop_rows.get_children():
		shop_rows.remove_child(row)
		row.queue_free()
	var coins: int = _items.get(Merchant.COIN, 0)
	_add_shop_label("Tu as %d pièce(s)" % coins)
	_add_shop_label("Vendre (1 unité)")
	for id: StringName in _shop.buys:
		_add_shop_button("%s : +%d  (en sac : %d)" % [Items.get_item(id)["name"], _shop.buys[id], _items.get(id, 0)], id, true, _items.get(id, 0) > 0)
	_add_shop_label("Acheter")
	for id: StringName in _shop.sells:
		_add_shop_button("%s : %d pièces" % [Items.get_item(id)["name"], _shop.sells[id]], id, false, coins >= _shop.sells[id])


func _add_shop_label(text: String) -> void:
	var label := Label.new()
	label.text = text
	shop_rows.add_child(label)


func _add_shop_button(text: String, id: StringName, selling: bool, enabled: bool) -> void:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.icon = load(Items.get_item(id)["icon"])
	button.expand_icon = true
	button.custom_minimum_size = Vector2(0.0, 32.0)
	button.pressed.connect(func() -> void: trade_requested.emit(_shop, id, selling))
	shop_rows.add_child(button)


## Crée une case par bâtiment : vignette, nom, coût.
## Chaque entrée : {"name": String, "cost": Dictionary, "icon": Texture2D ou null}.
func set_buildables(entries: Array[Dictionary]) -> void:
	_costs.clear()
	for entry: Dictionary in entries:
		var cost: Dictionary[StringName, int] = entry["cost"]
		var slot := VBoxContainer.new()
		slot.custom_minimum_size = Vector2(123.0, 0.0)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var index := _costs.size()
		slot.draw.connect(func() -> void:
			var style := _plan_hover_style if _plan_hover == index else _plan_style
			slot.draw_style_box(_plan_selected_style if index == _selected else style, Rect2(Vector2.ZERO, slot.size)))
		slot.mouse_entered.connect(func() -> void:
			_plan_hover = index
			slot.queue_redraw())
		slot.mouse_exited.connect(func() -> void:
			_plan_hover = -1
			slot.queue_redraw())
		slot.gui_input.connect(func(event: InputEvent) -> void:
			if event.is_action_pressed(&"harvest_click"):
				build_selected.emit(index))
		slot.add_theme_constant_override(&"separation", 0)
		var thumbnail := TextureRect.new()
		thumbnail.name = "Thumbnail"
		thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumbnail.custom_minimum_size = Vector2(0.0, 63.0)
		thumbnail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon: Texture2D = entry.get("icon")
		if icon != null:
			# Le sprite fait 256 x 512 ; le bâtiment occupe le bas de l'image.
			var crop := AtlasTexture.new()
			crop.atlas = icon
			crop.region = thumbnail_region
			thumbnail.texture = crop
		slot.add_child(thumbnail)
		var label := Label.new()
		label.name = "Title"
		label.text = entry["name"]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", 12)
		slot.add_child(label)
		var price := Label.new()
		price.name = "Price"
		price.text = format_items(cost)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.add_theme_font_size_override(&"font_size", 11)
		price.custom_minimum_size.y = 23.0
		slot.add_child(price)
		build_bar.add_child(slot)
		_costs.append(cost)
	_refresh_build_bar()


func select_build(index: int) -> void:
	_selected = index
	_refresh_build_bar()


func show_health(hp: int, max_hp: int) -> void:
	health_bar.max_value = max_hp
	health_bar.value = hp
	health_label.text = "%d / %d" % [hp, max_hp]


func show_progress(level: int, xp: int, xp_needed: int) -> void:
	xp_bar.max_value = xp_needed
	xp_bar.value = xp
	progress_label.text = "%d / %d" % [xp, xp_needed]
	_level = level
	$Status/Profile/Box/Identity.text = "%s    •    Niv. %d" % [_class_name, _level]


func show_shelter(text: String) -> void:
	shelter_label.text = text


func show_combat(text: String) -> void:
	combat_label.text = text


func show_equipment(equipped: Dictionary[StringName, StringName], attack: int) -> void:
	equipment_title.text = "Équipement (attaque %d) : clic pour retirer" % attack
	for index: int in Equipment.SLOTS.size():
		var slot := equipment_row.get_child(index) as ItemSlot
		var id: StringName = equipped.get(Equipment.SLOTS[index], &"")
		slot.show_item(id, 1 if id != &"" else 0)
		if id == &"":
			slot.name_label.text = String(Equipment.SLOTS[index]).capitalize()


func show_class(id: StringName) -> void:
	_class_name = HeroClass.CLASSES[id]["name"]
	$Status/Profile/Portrait.texture = HeroClass.portrait(id)
	deck.set_class(id)
	$Status/Profile/Box/Identity.text = "%s    •    Niv. %d" % [_class_name, _level]
	class_choice.select(HeroClass.CLASSES.keys().find(id))
	class_label.text = "%s\n%s en combat tactique" % [HeroClass.CLASSES[id]["description"], HeroClass.CLASSES[id]["skill"]]


func show_objective(text: String) -> void:
	objective_label.text = text


func show_clock(text: String) -> void:
	clock_label.text = text


func show_restoration(text: String) -> void:
	restoration_label.text = text


func show_quest(text: String) -> void:
	quest_label.text = text


func show_tool(level: int, detail: String) -> void:
	tool_label.text = "Outil : niveau %d (%s)" % [level, detail]


func format_items(items: Dictionary[StringName, int]) -> String:
	var parts: PackedStringArray = []
	for id: StringName in items:
		var item := Items.get_item(id)
		var title := String(item["name"]).to_lower()
		if items[id] > 1 and not title.ends_with("s"):
			title = item.get("plural", title + "s")
		parts.append("%d %s" % [items[id], title])
	return "vide" if parts.is_empty() else ", ".join(parts)


func _refresh_build_bar() -> void:
	for index: int in _costs.size():
		var affordable := true
		for id: StringName in _costs[index]:
			affordable = affordable and _items.get(id, 0) >= _costs[index][id]
		var slot := build_bar.get_child(index) as Control
		slot.get_node("Title").modulate = selected_color if index == _selected else Palette.IVORY
		slot.get_node("Price").modulate = Color("9bf0b3") if affordable else unaffordable_color
		slot.queue_redraw()
