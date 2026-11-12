class_name Hud
extends CanvasLayer
## Interface : état du joueur, barre de construction, succès, messages.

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
@export var spells_label: Label
@export var tool_label: Label
@export var inventory_label: Label
@export var build_bar: HBoxContainer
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
	&"explore": "Touches\n{move_up}{move_left}{move_down}{move_right} ou clic sur le sol : bouger\n{interact} ou clic : récolter, utiliser\n{build} : construire   {build_next} : bâtiment suivant\n{demolish} : démolir\n{inventory} : sac   {options} : options",
	&"combat": "COMBAT : un ennemi approche\n{attack} ou clic sur l'ennemi : frapper\nIl doit être tout près de toi\n{capture} : capturer un ennemi affaibli (PV à moitié, 3 pierre)\n{move_up}{move_left}{move_down}{move_right} : bouger, reculer pour récupérer\n{spell_1} {spell_2} {spell_3} : sorts (Éclair à distance, Soin, Renfort)\n{combat_mode} : passer au tour par tour\nVaincu, tu reviens à ton lit",
	&"turn": "COMBAT AU TOUR PAR TOUR\n{move_up}{move_left}{move_down}{move_right} ou clic sur une case bleue : avancer (1 PM par case)\n{attack} ou clic : frapper l'ennemi voisin (3 PA)\nClic sur un ennemi dans la zone rouge : Éclair\n{spell_1} {spell_2} {spell_3} : sorts, coût en PA affiché en haut\n{capture} : capturer l'ennemi voisin affaibli (3 PA, 3 pierre)\n{end_turn} : finir le tour\nL'ennemi doit être sur une case à côté,\npas en diagonale",
}
@export var combat_hint_color: Color = Color(1.0, 0.6, 0.5)
## Noms français des touches que le moteur nomme en anglais.
@export var key_names: Dictionary[String, String] = {"Space": "Espace", "Enter": "Entrée", "Escape": "Échap"}
@export var toast_duration: float = 4.0
@export var selected_color: Color = Color(1.0, 0.85, 0.3)
@export var unaffordable_color: Color = Color(1.0, 0.45, 0.4, 0.75)
## Partie du sprite de bâtiment montrée en vignette dans la barre de construction.
@export var thumbnail_region: Rect2 = Rect2(0.0, 190.0, 256.0, 310.0)

var _toast_tween: Tween
var _costs: Array[Dictionary] = []
var _selected: int = 0
var _items: Dictionary[StringName, int] = {}
var _shop: Merchant


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	for slot_name: StringName in Equipment.SLOTS:
		var slot := item_slot_scene.instantiate() as ItemSlot
		slot.clicked.connect(func(_id: StringName) -> void: equipment_clicked.emit(slot_name))
		equipment_row.add_child(slot)
	keys_toggle.toggled.connect(func(shown: bool) -> void: keys_panel.visible = shown)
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
				if DisplayServer.get_name() != "headless":
					code = DisplayServer.keyboard_get_keycode_from_physical(code)
				var label := OS.get_keycode_string(code if code != KEY_NONE else key.physical_keycode)
				names[String(action)] = key_names.get(label, label)
				break
	return text.format(names)


## Aide des touches : &"explore", &"combat" ou &"turn".
func show_key_hints(mode: StringName) -> void:
	keys_label.text = keys(key_hints[mode])
	keys_label.modulate = Color.WHITE if mode == &"explore" else combat_hint_color


func save_data() -> Dictionary:
	return {"show_keys": keys_toggle.button_pressed}


func load_data(data: Dictionary) -> void:
	if data.get("show_keys") is bool:
		keys_toggle.button_pressed = data["show_keys"]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"options") and shop_panel.visible:
		shop_panel.visible = false
	elif event.is_action_pressed(&"options"):
		options_panel.visible = not options_panel.visible
		if options_panel.visible:
			keys_toggle.grab_focus()
		else:
			keys_toggle.release_focus()
	elif event.is_action_pressed(&"achievements"):
		achievements_panel.visible = not achievements_panel.visible
	elif event.is_action_pressed(&"inventory"):
		inventory_panel.visible = not inventory_panel.visible
	elif event.is_action_pressed(&"help"):
		help_panel.visible = not help_panel.visible


func show_achievements(text: String) -> void:
	achievements_label.text = text


## Message temporaire en haut de l'écran.
func show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, toast_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)


func show_inventory(items: Dictionary[StringName, int]) -> void:
	_items = items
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
	shop_panel.visible = not shop_panel.visible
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
		slot.custom_minimum_size = Vector2(80.0, 0.0)
		slot.add_theme_constant_override(&"separation", 0)
		var thumbnail := TextureRect.new()
		thumbnail.name = "Thumbnail"
		thumbnail.custom_minimum_size = Vector2(0.0, 52.0)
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
		label.text = "%s\n%s" % [entry["name"], format_items(cost)]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", 10)
		slot.add_child(label)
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
	progress_label.text = "Nv %d   %d / %d" % [level, xp, xp_needed]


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
	class_choice.select(HeroClass.CLASSES.keys().find(id))
	class_label.text = HeroClass.CLASSES[id]["description"]


func show_spells(text: String) -> void:
	spells_label.text = text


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
		parts.append("%d %s" % [items[id], id])
	return "vide" if parts.is_empty() else ", ".join(parts)


func _refresh_build_bar() -> void:
	for index: int in _costs.size():
		var affordable := true
		for id: StringName in _costs[index]:
			affordable = affordable and _items.get(id, 0) >= _costs[index][id]
		var slot := build_bar.get_child(index) as Control
		slot.modulate = selected_color if index == _selected else (Color.WHITE if affordable else unaffordable_color)
