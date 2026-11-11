class_name Hud
extends CanvasLayer

@export var inventory_label: Label
@export var build_label: Label
@export var tool_label: Label
@export var health_label: Label
@export var combat_label: Label
@export var progress_label: Label
@export var shelter_label: Label


func show_inventory(items: Dictionary[StringName, int]) -> void:
	inventory_label.text = "Inventaire : " + format_items(items)


func show_build(display_name: String, cost: Dictionary[StringName, int]) -> void:
	build_label.text = "Construction : %s (%s)" % [display_name, format_items(cost)]


func show_health(hp: int, max_hp: int) -> void:
	health_label.text = "PV : %d / %d" % [hp, max_hp]


func show_progress(level: int, xp: int, xp_needed: int) -> void:
	progress_label.text = "Niveau %d   XP : %d / %d" % [level, xp, xp_needed]


func show_shelter(text: String) -> void:
	shelter_label.text = text


func show_combat(text: String) -> void:
	combat_label.text = text


func show_tool(level: int, detail: String) -> void:
	tool_label.text = "Outil : niveau %d (%s)" % [level, detail]


func format_items(items: Dictionary[StringName, int]) -> String:
	var parts: PackedStringArray = []
	for id: StringName in items:
		parts.append("%d %s" % [items[id], id])
	return "vide" if parts.is_empty() else ", ".join(parts)
