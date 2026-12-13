class_name Items
## Catalogue des objets : nom affiché, description et icône (rendue par tools/render_assets.py).

const DATA: Dictionary[StringName, Dictionary] = {
	&"bois": {"name": "Bois", "description": "Matériau brut. Sert aux murs, à l'atelier, aux coffres. La scierie le change en planches.", "icon": "res://assets/generated/icons/bois.png"},
	&"pierre": {"name": "Pierre", "description": "Matériau brut. Sert aux ateliers et aux autels. Le tailleur la change en briques.", "icon": "res://assets/generated/icons/pierre.png"},
	&"planche": {"name": "Planche", "description": "Bois travaillé par la scierie. Sert aux portes, aux lits, à l'autel du gardien.", "icon": "res://assets/generated/icons/planche.png"},
	&"brique": {"name": "Brique", "description": "Pierre taillée. Sert à l'autel du gardien.", "icon": "res://assets/generated/icons/brique.png"},
	&"maïs": {"name": "Maïs", "description": "Nourriture produite par les champs. Mangé tout seul quand tu es blessé.", "icon": "res://assets/generated/icons/mais.png"},
	&"esprit": {"name": "Esprit", "description": "Créature capturée. Sert à bâtir un autel de l'esprit, qui l'invoque à tes côtés.", "icon": "res://assets/generated/icons/esprit.png"},
	&"cristal": {"name": "Cristal", "plural": "cristaux", "description": "Ressource rare de la forêt de l'est. Le marchand la paie cher ; la taille du cristal en fait des amulettes.", "icon": "res://assets/generated/icons/cristal.png"},
	&"pièce": {"name": "Pièce", "description": "Monnaie. Le marchand en donne contre des matériaux et vend de l'équipement.", "icon": "res://assets/generated/icons/piece.png"},
	&"épée": {"name": "Épée", "description": "Arme. Attaque +3. Clique dessus dans le sac pour l'équiper.", "icon": "res://assets/generated/icons/epee.png", "slot": &"arme", "attack": 3},
	&"plastron": {"name": "Plastron", "description": "Armure. PV max +10. Clique dessus dans le sac pour l'équiper.", "icon": "res://assets/generated/icons/plastron.png", "slot": &"armure", "hp": 10},
	&"amulette": {"name": "Amulette", "description": "Bijou. Attaque +1, PV max +5. Clique dessus dans le sac pour l'équiper.", "icon": "res://assets/generated/icons/amulette.png", "slot": &"bijou", "attack": 1, "hp": 5},
	&"amulette_cristal": {"name": "Amulette de cristal", "plural": "amulettes de cristal", "description": "Bijou taillé dans deux cristaux. Attaque +2, PV max +12. Clique dessus dans le sac pour l'équiper.", "icon": "res://assets/generated/icons/amulette_cristal.png", "slot": &"bijou", "attack": 2, "hp": 12},
}


## Fiche d'un objet ; un objet inconnu garde son identifiant comme nom.
static func get_item(id: StringName) -> Dictionary:
	return DATA.get(id, {"name": String(id).capitalize(), "description": "", "icon": ""})
