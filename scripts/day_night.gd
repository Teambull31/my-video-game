class_name DayNight
extends CanvasModulate
## Cycle jour/nuit : teinte du monde selon l'heure, lumières allumées la nuit.

## Lumières (PointLight2D) allumées de nuit seulement.
const NIGHT_LIGHTS := &"night_lights"
## Vie de jour (papillons) : visible le jour seulement.
const DAY_LIFE := &"day_life"

## Durée d'une journée complète, en secondes.
@export var day_length: float = 360.0
## Teinte du monde de minuit (0) à minuit (1).
@export var tint: Gradient
## La nuit va de night_start à night_end (fractions du jour).
@export var night_start: float = 0.8
@export var night_end: float = 0.22
@export var hud: Hud

## Heure, en fraction du jour (0 = minuit, 0,5 = midi).
var time: float = 0.38
var day: int = 1


func _ready() -> void:
	add_to_group(World.PERSIST_GROUP)
	_refresh()


func _process(delta: float) -> void:
	advance(delta / day_length)


func advance(fraction: float) -> void:
	time += fraction
	while time >= 1.0:
		time -= 1.0
		day += 1
	_refresh()


func is_night() -> bool:
	return time >= night_start or time < night_end


func _refresh() -> void:
	color = tint.sample(time)
	for light: Node in get_tree().get_nodes_in_group(NIGHT_LIGHTS):
		(light as CanvasItem).visible = is_night()
	for life: Node in get_tree().get_nodes_in_group(DAY_LIFE):
		(life as CanvasItem).visible = not is_night()
	hud.show_clock("Jour %d, %02d h%s" % [day, int(time * 24.0), "  (nuit)" if is_night() else ""])


func save_data() -> Dictionary:
	return {"time": time, "day": day}


func load_data(data: Dictionary) -> void:
	if data.get("time") is float:
		time = clampf(data["time"], 0.0, 0.999)
	if data.get("day") is float:
		day = maxi(int(data["day"]), 1)
	_refresh()
