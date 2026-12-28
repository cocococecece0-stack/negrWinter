extends RefCounted
## One unit grid in the existing 100 × 0.1 × 20 m water batch. Preserve
## its transform, visibility, shadow flags, material and streaming lifetime.
const HALF_EXTENT := Vector2(50., 10.)
const NEAR_METRES := 44.
const FAR_METRES := 50.
var near_mesh: PlaneMesh
var far_mesh: PlaneMesh
var strips: Array[MultiMeshInstance3D] = []
var previous := Vector2i(-999, -999)
var water: ShaderMaterial

func _init(material: ShaderMaterial, spacing: float):
	water = material
	near_mesh = _grid(roundi(100. / spacing), roundi(20. / spacing))
	far_mesh = _grid(10, 2)

static func _grid(columns: int, rows: int) -> PlaneMesh:
	var grid := PlaneMesh.new()
	grid.size = Vector2.ONE
	grid.center_offset = Vector3.UP * .5
	grid.subdivide_width = columns - 1
	grid.subdivide_depth = rows - 1
	return grid

func _collect(city):
	strips.clear()
	previous = city.center
	if absi(previous.y) > 2:
		return
	for x in range(previous.x - 2, previous.x + 3):
		var tile = city.tiles.get(Vector2i(x, 0))
		if not tile:
			continue
		for child in tile.get_children():
			if child is MultiMeshInstance3D and child.material_override == water:
				child.extra_cull_margin = .06
				strips.append(child)
				break

func update(city, eye: Vector3):
	if previous != city.center:
		_collect(city)
	for strip in strips:
		var delta := eye - strip.global_position
		var edge := (Vector2(delta.x, delta.z).abs() - HALF_EXTENT).max(Vector2.ZERO)
		var mesh := strip.multimesh.mesh
		# Displacement is already zero beyond 42 m. At a shared edge both
		# cells either share the same samples or meet on a flat waterline.
		var limit := FAR_METRES if mesh == near_mesh else NEAR_METRES
		var next := near_mesh if edge.length_squared() < limit * limit else far_mesh
		if next != mesh:
			strip.multimesh.mesh = next
