class_name Items
## Catalogue des objets : nom affiché, description et couleur de l'icône provisoire.

const DATA: Dictionary[StringName, Dictionary] = {
	&"bois": {"name": "Bois", "description": "Matériau brut. Sert aux murs, à l'atelier, aux coffres. La scierie le change en planches.", "color": Color(0.55, 0.36, 0.18)},
	&"pierre": {"name": "Pierre", "description": "Matériau brut. Sert aux ateliers et aux autels. Le tailleur la change en briques.", "color": Color(0.6, 0.6, 0.62)},
	&"planche": {"name": "Planche", "description": "Bois travaillé par la scierie. Sert aux portes, aux lits, à l'autel du gardien.", "color": Color(0.85, 0.66, 0.38)},
	&"brique": {"name": "Brique", "description": "Pierre taillée. Sert à l'autel du gardien.", "color": Color(0.75, 0.35, 0.25)},
	&"maïs": {"name": "Maïs", "description": "Nourriture produite par les champs. Mangé tout seul quand tu es blessé.", "color": Color(0.95, 0.82, 0.25)},
	&"esprit": {"name": "Esprit", "description": "Créature capturée. Sert à bâtir un autel de l'esprit, qui l'invoque à tes côtés.", "color": Color(0.45, 1.0, 0.5)},
}


## Fiche d'un objet ; un objet inconnu garde son identifiant comme nom.
static func get_item(id: StringName) -> Dictionary:
	return DATA.get(id, {"name": String(id).capitalize(), "description": "", "color": Color.MAGENTA})
