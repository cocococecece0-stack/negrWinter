extends SceneTree
## Actual instantiated triangle inventory, not draw statistics or benchmark.
var counts := {}
var unique := {}
var tier_ids := {}


func _initialize() -> void:
	run.call_deferred()


func tri(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var id := mesh.get_instance_id()
	if not unique.has(id):
		unique[id] = mesh.get_faces().size() / 3
	return int(unique[id])


func row(category: String) -> Dictionary:
	if not counts.has(category):
		counts[category] = {"triangles":0,"instances":0,"visible_tree_triangles":0}
	return counts[category]


func walk(node: Node, category: String) -> void:
	var mesh: Mesh
	var multiplicity := 0
	var range_node: GeometryInstance3D
	if node is MeshInstance3D:
		mesh = node.mesh
		multiplicity = 1
		range_node = node
	elif node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
		multiplicity = node.multimesh.instance_count if node.multimesh.visible_instance_count == -1 else node.multimesh.visible_instance_count
		range_node = node
	if mesh and range_node:
		var bucket := category
		if tier_ids.has(mesh.get_instance_id()):
			bucket = tier_ids[mesh.get_instance_id()]
		var data := row(bucket)
		var triangles := tri(mesh) * multiplicity
		data.triangles += triangles
		data.instances += multiplicity
		if range_node.is_visible_in_tree():
			data.visible_tree_triangles += triangles
			# This is scene-tree visibility only. It is not camera visibility.
	elif node is GPUParticles3D:
		var data := row("particle_capacity")
		for j in node.draw_passes:
			var p_mesh: Mesh = node.get_draw_pass_mesh(j)
			data.triangles += tri(p_mesh)*node.amount
			data.instances += node.amount
	for child in node.get_children():
		walk(child, category)


func run() -> void:
	# Let local Mesh/Node references leave scope before draining the queue.
	var passed := inventory()
	await process_frame
	await process_frame
	await create_timer(.15).timeout
	quit(0 if passed else 1)


func inventory() -> bool:
	var game: Node3D = load("res://native/main.tscn").instantiate()
	# Do not start an asynchronous MP3 voice only to stop it in the same
	# tick. The main scene and every geometry-producing system still run.
	game.args.append("--mesh-inventory")
	root.add_child(game)
	game.ready_to_play = false
	game.music.stop()
	game.music.stream = null
	for key in game.city.woodlands.tree_meshes:
		var mesh: Mesh = game.city.woodlands.tree_meshes[key]
		tier_ids[mesh.get_instance_id()] = "trees_near" if key.ends_with("_near") else "trees_far"
	tier_ids[game.city.woodlands.grass_mesh.get_instance_id()] = "grass"
	walk(game.city,"city_static")
	walk(game.hero,"courier")
	walk(game.car,"coupe")
	walk(game.retreat,"retreat")
	walk(game.whale,"leviathan")
	for child in game.get_children():
		if child not in [game.city,game.hero,game.car,game.retreat,game.whale]:
			walk(child,"other")
	print("MESH_INVENTORY ",JSON.stringify(counts))
	var unique_tris := 0
	for value in unique.values():
		unique_tris += int(value)
	print("UNIQUE_GEOMETRY ",unique.size()," mesh resources including particle draw meshes; ",unique_tris," triangles")
	var total := 0
	for category in counts:
		if category != "particle_capacity":
			total += int(counts[category].triangles)
	print("INSTANCED_TOTAL ",total)
	var floor_triangles := total - int(counts.trees_near.triangles)
	var ceiling_triangles := total - int(counts.trees_far.triangles)
	print("ONE_TREE_TIER_TOTAL ",floor_triangles," .. ",ceiling_triangles)
	print("NOT PER-FRAME: no frustum, occlusion, automatic mesh LOD, shadow pass, GPU or FPS measurement.")
	# A real imported mesh and both alternative tree tiers must be counted.
	var pass_ok: bool = total > 0 and counts.trees_near.instances == counts.trees_far.instances
	game.free()
	return pass_ok
