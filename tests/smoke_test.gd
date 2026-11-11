extends SceneTree
## Test de la boucle : construire, démolir, récolter, automatiser.
## godot --headless --path . --script res://tests/smoke_test.gd

var _failed: bool = false


func _initialize() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.initial_resources = 0
	root.add_child(main)
	await process_frame
	var inv: Inventory = main.inventory
	var cell: Vector2i = main.player.target_cell()

	main._build()
	_check(main._occupied.is_empty(), "pas de construction sans matériaux")

	inv.add(&"bois", 10)
	main._build()
	_check(main._occupied.has(cell) and inv.items[&"bois"] == 8, "le mur coûte 2 bois")
	main._build()
	_check(inv.items[&"bois"] == 8, "pas de construction sur une case occupée")
	main._interact()
	_check(not main._occupied.has(cell) and inv.items[&"bois"] == 10, "démolir rembourse")

	while main._resource_count == 0:
		main._spawn_resource()
	var node: ResourceNode = main._occupied.values()[0]
	var before: int = inv.items.get(node.resource_id, 0)
	for i in node.hits_required:
		node.hit()
	_check(inv.items[node.resource_id] == before + node.yield_amount, "la récolte donne les matériaux")
	_check(main._occupied.is_empty() and main._resource_count == 0, "la case récoltée est libérée")

	# Automatisation : l'invocation de l'autel récolte seule.
	inv.add(&"bois", 10)
	inv.add(&"pierre", 10)
	main._build_index = 2
	main._build()
	await process_frame
	var summon: Summon = main._occupied[cell].summon
	while main._resource_count == 0:
		main._spawn_resource()
	var total_before: int = inv.items[&"bois"] + inv.items[&"pierre"]
	for i in 2000:
		summon._process(0.1)
	_check(inv.items[&"bois"] + inv.items[&"pierre"] > total_before, "l'invocation récolte seule")
	_check(main._resource_count == 0, "l'invocation libère la case récoltée")

	main._interact()
	await process_frame
	_check(not is_instance_valid(summon), "démolir l'autel retire l'invocation")
	_check(Iso.world_to_grid(Iso.cell_center(Vector2i(3, 7))).is_equal_approx(Vector2(3.5, 7.5)), "conversion grille-monde")

	print("ÉCHEC" if _failed else "OK")
	quit(1 if _failed else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failed = true
		printerr("ÉCHEC : ", label)
