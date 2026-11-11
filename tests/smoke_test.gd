extends SceneTree
## Test de la boucle : construire, démolir, récolter.
## godot --headless --path . --script res://tests/smoke_test.gd

var _failed: bool = false


func _initialize() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.initial_resources = 0
	root.add_child(main)
	await process_frame
	var inv: Inventory = main.inventory
	var cell: Vector2i = main._target_cell()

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

	print("ÉCHEC" if _failed else "OK")
	quit(1 if _failed else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failed = true
		printerr("ÉCHEC : ", label)
