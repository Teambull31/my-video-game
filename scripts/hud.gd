class_name Hud
extends CanvasLayer

@export var inventory_label: Label
@export var build_label: Label
@export var tool_label: Label
@export var health_label: Label
@export var combat_label: Label
@export var progress_label: Label
@export var shelter_label: Label
@export var toast_label: Label
@export var achievements_panel: Control
@export var achievements_label: Label
@export var toast_duration: float = 4.0

var _toast_tween: Tween


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"achievements"):
		achievements_panel.visible = not achievements_panel.visible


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
