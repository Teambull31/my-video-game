class_name ItemSlot
extends PanelContainer
## Case d'inventaire : icône, quantité, et fiche de l'objet au survol.

signal clicked(id: StringName)

@export var icon: TextureRect
@export var count_label: Label
@export var name_label: Label

var item_id: StringName


## Affiche l'objet, ou vide la case si la quantité est nulle.
func show_item(id: StringName, count: int) -> void:
	item_id = id if count > 0 else &""
	var item := Items.get_item(id)
	icon.visible = count > 0
	icon.texture = load(item["icon"]) if item["icon"] != "" else null
	count_label.text = str(count) if count > 0 else ""
	name_label.text = item["name"] if count > 0 else ""
	tooltip_text = "%s\n%s" % [item["name"], item["description"]] if count > 0 else ""


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"harvest_click") and item_id != &"":
		clicked.emit(item_id)
