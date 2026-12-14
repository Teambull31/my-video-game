class_name MainMenu
extends Control
## Menu principal : continuer la partie sauvegardée, en commencer une nouvelle, quitter.

@export var game_scene: PackedScene
@export var continue_button: Button
@export var new_button: Button
@export var quit_button: Button
@export var slot_choice: OptionButton

## Emplacement choisi (gardé d'une visite du menu à l'autre).
static var slot: int = 0

@onready var creation: VBoxContainer = $Panel/Box/Creation
@onready var classes: ClassPicker = $Panel/Box/Creation/Class


func _ready() -> void:
	Settings.load_file()
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Georgia", "Liberation Serif", "DejaVu Serif"])
	title_font.font_weight = 800
	$Panel/Box/Title.add_theme_font_override(&"font", title_font)
	for button: Button in [slot_choice, continue_button, new_button, quit_button]:
		button.custom_minimum_size.y = 42
		Palette.button(button)
	$Panel/Box/Subtitle.add_theme_constant_override(&"outline_size", 2)
	for index: int in SaveGame.SLOTS:
		slot_choice.add_item(SaveGame.summary(index))
	slot_choice.item_selected.connect(select_slot)
	slot_choice.select(slot)
	select_slot(slot)
	continue_button.pressed.connect(start.bind(false))
	new_button.pressed.connect(_show_creation.bind(true))
	classes.item_selected.connect(_describe)
	Palette.button(creation.get_node("Play"), true)
	Palette.button(creation.get_node("Back"))
	creation.get_node("Back").pressed.connect(_show_creation.bind(false))
	creation.get_node("Play").pressed.connect(start.bind(true))
	quit_button.pressed.connect(get_tree().quit)
	# Focus pour la manette et le clavier.
	(new_button if continue_button.disabled else continue_button).grab_focus()


func _show_creation(shown: bool) -> void:
	for control: Control in [slot_choice, continue_button, new_button, quit_button]:
		control.visible = not shown
	creation.visible = shown
	$Panel/Box/Title.text = "Choisis ta classe" if shown else "Terres d'Esprit"
	$Panel/Box/Subtitle.visible = not shown
	$Background.modulate = Color("707e85") if shown else Color.WHITE
	if shown:
		_describe(classes.selected)
		creation.get_node("Warning").text = "Emplacement %d libre" % (slot + 1) if continue_button.disabled else "Cette partie remplacera la sauvegarde %d." % (slot + 1)
		classes.focus_selection()
	else:
		new_button.grab_focus()
	_layout.call_deferred()


func _layout() -> void:
	if creation.visible:
		$Panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	else:
		$Panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 55)


func _describe(index: int) -> void:
	var data: Dictionary = HeroClass.CLASSES.values()[index]
	creation.get_node("Prompt").text = "%s    •    %d PA    •    %d cases" % [data["skill"], data["cost"], data["range"]]
	creation.get_node("Description").text = data["effect"] + "\n" + data["description"]


func _unhandled_input(event: InputEvent) -> void:
	if creation.visible and event.is_action_pressed(&"ui_cancel"):
		_show_creation(false)


func select_slot(index: int) -> void:
	slot = index
	SaveGame.path = SaveGame.slot_path(index)
	continue_button.disabled = not FileAccess.file_exists(SaveGame.path)
	Palette.button(new_button, continue_button.disabled)
	Palette.button(continue_button, not continue_button.disabled)


## Nouvelle partie : efface la sauvegarde avant de lancer le monde.
func start(new_game: bool) -> void:
	var game := game_scene.instantiate() as World
	if new_game:
		var hero_class := game.get_node("HeroClass") as HeroClass
		hero_class.current = HeroClass.CLASSES.keys()[classes.selected]
	prepare(new_game)
	get_tree().change_scene_to_node(game)


func prepare(new_game: bool) -> void:
	if new_game:
		SaveGame.erase()
