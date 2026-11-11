class_name SaveGame
## Lecture et écriture du fichier de sauvegarde (JSON).

static var path: String = "user://save.json"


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
