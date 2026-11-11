class_name Hud
extends CanvasLayer

@export var inventory_label: Label
@export var build_label: Label


func show_inventory(items: Dictionary[StringName, int]) -> void:
	inventory_label.text = "Inventaire : " + _format(items)


func show_build(display_name: String, cost: Dictionary[StringName, int]) -> void:
	build_label.text = "Construction : %s (%s)" % [display_name, _format(cost)]


func _format(items: Dictionary[StringName, int]) -> String:
	var parts: PackedStringArray = []
	for id: StringName in items:
		parts.append("%d %s" % [items[id], id])
	return "vide" if parts.is_empty() else ", ".join(parts)
