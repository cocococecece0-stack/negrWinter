extends RefCounted
## Visual pose adapter, degrees about local +Z for the right side. Mirror left.
const BASE = "res://assets/characters/creatures_v4/"
const STONE=preload("res://assets/pbr_library/catalog.gd")
const GATES=["rime","harbor","canal","noctis"]
const SPREAD={"folded":[-62.,166.],"neutral":[-36.,74.],"open":[8.,-14.]}
const GUARD={"rest":[-19.,-13.],"awake":[36.,42.]}

static func spawn(id: String, tier: String) -> Node3D:
	var unit=load(BASE+tier+"/"+id+".glb").instantiate()
	if tier!="far":
		for part in unit.find_children("*","MeshInstance3D"):
			for slot in part.mesh.get_surface_count():
				var src=part.mesh.surface_get_material(slot)
				if src.resource_name in ["Pier","Gneiss","Frost"]:
					var mat=STONE.finish("ice" if src.resource_name=="Frost" else "marble")
					mat.albedo_color=src.albedo_color.lightened(.14)
					mat.normal_scale=.77
					mat.uv1_world_triplanar=false
					part.set_surface_override_material(slot,mat)
	return unit

static func pose(unit: Node3D, id: String, a: String, b: String, weight: float):
	var flight:=id=="wings"
	var states:=SPREAD if flight else GUARD
	var joints:=["Shoulder","Elbow"] if flight else ["Guard","Wrist"]
	for i in 2:
		var angle:=lerpf(states[a][i],states[b][i],clampf(weight,0.,1.))
		for side in ["L","R"]:
			unit.find_child(joints[i]+side,true,false).rotation.z=deg_to_rad(angle)*(-1 if side=="L" else 1)
	if not flight:
		unit.find_child("Spall",true,false).visible=unit.find_child("GuardR",true,false).rotation.z<.55

static func gate_at(anchor: Transform3D, id: String, tier: String) -> Node3D:
	assert(id in GATES)
	var unit=spawn(id,tier)
	unit.transform=anchor.orthonormalized()
	return unit
