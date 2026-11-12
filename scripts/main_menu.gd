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


func _ready() -> void:
	Settings.load_file()
	for index: int in SaveGame.SLOTS:
		slot_choice.add_item(SaveGame.summary(index))
	slot_choice.item_selected.connect(select_slot)
	slot_choice.select(slot)
	select_slot(slot)
	continue_button.pressed.connect(start.bind(false))
	new_button.pressed.connect(start.bind(true))
	quit_button.pressed.connect(get_tree().quit)
	# Focus pour la manette et le clavier.
	(new_button if continue_button.disabled else continue_button).grab_focus.call_deferred()


func select_slot(index: int) -> void:
	slot = index
	SaveGame.path = SaveGame.slot_path(index)
	continue_button.disabled = not FileAccess.file_exists(SaveGame.path)


## Nouvelle partie : efface la sauvegarde avant de lancer le monde.
func start(new_game: bool) -> void:
	prepare(new_game)
	get_tree().change_scene_to_packed(game_scene)


func prepare(new_game: bool) -> void:
	if new_game:
		SaveGame.erase()
