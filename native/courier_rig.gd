extends Skeleton3D
## Hand-profiled flight suit. Cloth crosses moving joints instead of exposing
## gaps between rigid ellipsoids. The accessories follow the same pose nodes.
const SIDES := 24
var sources: Array[Node3D] = []
var mesh_node := MeshInstance3D.new()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var uvs := PackedVector2Array()
var pigment := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()


func _bind(node: Node3D, label: String, parent_bone: int) -> int:
	var b := get_bone_count()
	add_bone(label)
	if parent_bone >= 0:
		set_bone_parent(b, parent_bone)
	set_bone_rest(b, node.transform)
	sources.append(node)
	return b


# Each station gives height, left/right width, front/back depth, and spine
# offset. Cos/sin sections share normals at their UV seam. Positive bend
# weights span several rings around the elbow / knee rather than a hinge.
func _surface(origin: Vector3, rings: Array, first: int, second: int,
		blends: PackedFloat32Array, dye: Color, shoulder_slope: float = 0.0) -> void:
	var start := vertices.size()
	for j in rings.size():
		var section: Vector4 = rings[j]
		var before: Vector4 = rings[maxi(j - 1, 0)]
		var after: Vector4 = rings[mini(j + 1, rings.size() - 1)]
		var weight := blends[j]
		for i in SIDES + 1:
			var u := float(i) / SIDES
			var a := TAU * u
			var c := cos(a)
			var s := sin(a)
			# Softer planar front and flanks, with a subtle forward bias.
			var px := signf(c) * pow(absf(c), 0.88)
			var pz := signf(s) * pow(absf(s), 0.95)
			var shoulder := shoulder_slope * maxf(section.x - 0.34, 0.0)
			var center := Vector3(0.0, section.x, section.w)
			var v := origin + center + Vector3(px * section.y, -shoulder * absf(c), pz * section.z)
			vertices.append(v)
			var tangent := Vector3(-s * section.y, 0.0, c * section.z)
			var longitudinal := Vector3(px * (after.y - before.y), after.x - before.x,
				after.w - before.w + pz * (after.z - before.z))
			var normal := tangent.cross(longitudinal).normalized()
			if normal.dot(Vector3(c, 0, s)) < 0.0:
				normal = -normal
			normals.append(normal)
			uvs.append(Vector2(u * 1.8, (rings[0].x - section.x) * 4.2))
			var panel := smoothstep(0.76, 0.93, absf(c))
			pigment.append(Color(dye.r * (1.0 - panel * .15), dye.g * (1.0 - panel * .10), dye.b, 0.04))
			bones.append_array(PackedInt32Array([first, second, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0 - weight, weight, 0.0, 0.0]))
			if i > 0 and j > 0:
				var k := start + j * (SIDES + 1) + i
				var p := k - SIDES - 1
				indices.append_array(PackedInt32Array([p - 1, p, k, p - 1, k, k - 1]))


func build(hero, material: Material) -> void:
	name = "SuitSkeleton"
	var hip := _bind(hero.hips, "Pelvis", -1)
	var chest := _bind(hero.chest, "Spine", hip)
	var h: Vector3 = hero.hips.position
	_surface(h, [
		Vector4(.572, .086, .090, .004), Vector4(.54, .113, .103, .005),
		Vector4(.504, .168, .118, .004), Vector4(.466, .240, .136, .003),
		Vector4(.405, .255, .159, -.003), Vector4(.330, .235, .165, -.011),
		Vector4(.252, .201, .147, -.007), Vector4(.166, .169, .122, 0),
		Vector4(.098, .174, .123, .002), Vector4(.038, .191, .140, .006),
		Vector4(-.027, .207, .152, .008), Vector4(-.082, .184, .132, .004),
		Vector4(-.131, .101, .084, -.005)],
		hip, chest, PackedFloat32Array([1,1,1,1,1,1,.97,.81,.54,.21,.04,0,0]), Color(.15,.218,.286), .19)
	for i in 2:
		var side := "L" if i == 0 else "R"
		var leg: Node3D = hero.legs[i][0]
		var shin: Node3D = hero.legs[i][1]
		var thigh_bone := _bind(leg, "Thigh" + side, hip)
		var shin_bone := _bind(shin, "Shin" + side, thigh_bone)
		_surface(h + leg.position, [
			Vector4(.021,.105,.126,.008),Vector4(-.049,.113,.132,.009),
			Vector4(-.124,.115,.130,-.003),Vector4(-.225,.101,.119,-.010),
			Vector4(-.314,.085,.093,-.012),Vector4(-.361,.078,.081,-.019),
			Vector4(-.399,.078,.080,-.025),Vector4(-.427,.078,.080,-.022),
			Vector4(-.461,.073,.082,-.017),Vector4(-.519,.079,.094,.000),
			Vector4(-.609,.076,.088,.005),Vector4(-.702,.057,.063,.004),
			Vector4(-.797,.049,.056,.001)],
			thigh_bone, shin_bone, PackedFloat32Array([0,0,0,0,.04,.15,.38,.58,.82,.96,1,1,1]), Color(.12,.176,.238))
		var arm: Node3D = hero.arms[i][0]
		var forearm: Node3D = hero.arms[i][1]
		var upper_bone := _bind(arm, "UpperArm" + side, chest)
		var fore_bone := _bind(forearm, "Forearm" + side, upper_bone)
		_surface(h + hero.chest.position + arm.position, [
			Vector4(.042,.061,.075,.001),Vector4(.004,.087,.094,.002),
			Vector4(-.065,.09,.097,.003),Vector4(-.144,.084,.089,-.002),
			Vector4(-.207,.065,.071,-.005),Vector4(-.259,.055,.060,.005),
			Vector4(-.290,.056,.063,.016),Vector4(-.318,.058,.066,.014),
			Vector4(-.378,.067,.072,.005),Vector4(-.435,.061,.073,-.001),
			Vector4(-.526,.043,.050,-.003)],
			upper_bone, fore_bone, PackedFloat32Array([0,0,0,0,.025,.22,.52,.78,.99,1,1]), Color(.149,.207,.263))
	reset_bone_poses()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = pigment
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var surf := SurfaceTool.new()
	surf.create_from_arrays(arrays, Mesh.PRIMITIVE_TRIANGLES)
	surf.generate_tangents()
	var result := surf.commit()
	mesh_node.name = "SeamedSuit"
	mesh_node.mesh = result
	mesh_node.material_override = material
	mesh_node.skin = create_skin_from_rest_transforms()
	add_child(mesh_node)
	mesh_node.skeleton = ^".."
	mesh_node.custom_aabb = AABB(Vector3(-1.2,-0.5,-1.1), Vector3(2.4,2.8,2.2))
	# The committed ArrayMesh owns the uploaded data.
	vertices.clear()
	normals.clear()
	uvs.clear()
	pigment.clear()
	bones.clear()
	weights.clear()
	indices.clear()


func sync_pose() -> void:
	for b in sources.size():
		var joint := sources[b]
		set_bone_pose_position(b, joint.position)
		set_bone_pose_rotation(b, joint.quaternion)
