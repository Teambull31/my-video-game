class_name SaveGame
## Lecture et écriture du fichier de sauvegarde (JSON).

static var path: String = "user://save.json"

## Nombre d'emplacements proposés par le menu.
const SLOTS := 3


## Début des noms de fichiers des emplacements (les tests en changent).
static var slot_base: String = "user://save"


## Fichier de l'emplacement (0 = l'ancien fichier unique, gardé pour la compatibilité).
static func slot_path(slot: int) -> String:
	return slot_base + (".json" if slot == 0 else "_%d.json" % (slot + 1))


## Résumé lisible d'un emplacement : niveau, bâtiments, ou « vide ».
static func summary(slot: int) -> String:
	var saved_path := path
	path = slot_path(slot)
	var data := read()
	path = saved_path
	if data.is_empty():
		return "Emplacement %d : vide" % (slot + 1)
	var level: Variant = data.get("progress", {}).get("level") if data.get("progress") is Dictionary else null
	var buildings: Variant = data.get("buildings")
	return "Emplacement %d : niveau %d, %d bâtiment(s)" % [slot + 1, int(level) if level is float else 1, buildings.size() if buildings is Array else 0]


static func write(data: Dictionary) -> void:
	# Écrit à côté puis renomme : une écriture interrompue ne détruit pas la sauvegarde.
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_warning("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(temp_path, path)


## Renvoie un dictionnaire vide s'il n'y a pas de sauvegarde lisible.
static func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func erase() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
