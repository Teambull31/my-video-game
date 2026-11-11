class_name ItemSlot
extends PanelContainer
## Case d'inventaire : icône, quantité, et fiche de l'objet au survol.

@export var icon: ColorRect
@export var count_label: Label
@export var name_label: Label

var item_id: StringName


## Affiche l'objet, ou vide la case si la quantité est nulle.
func show_item(id: StringName, count: int) -> void:
	item_id = id if count > 0 else &""
	var item := Items.get_item(id)
	icon.visible = count > 0
	icon.color = item["color"]
	count_label.text = str(count) if count > 0 else ""
	name_label.text = item["name"] if count > 0 else ""
	tooltip_text = "%s\n%s" % [item["name"], item["description"]] if count > 0 else ""
