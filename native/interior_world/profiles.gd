extends RefCounted
## Each active address leases one fitted opaque surface. Retain the v1 variant
## for seating, exhibits and interactions, even when the trade changes.
const ROOMS := [
	["Study","Scullery","Bakehouse","Repair"],
	["Vault","Roastery","Orangery","Salon"],
	["Foundry","Porcelain","Meridian","Cordage"],
	["Wick","Escapement","Folio"],
]
const TENANTS := [
	["Vault","Salon","Vault","Roastery"],
	["Roastery","Salon","Roastery","Vault"],
	["Orangery","Roastery","Orangery","Salon"],
	["Salon","Vault","Salon","Orangery"],
]
const LEFT := ["Study","Bakehouse","Vault","Orangery","Porcelain","Cordage","TeaCourt"]
const ROOT := "res://assets/world_quality/"

static func choose(data: Dictionary) -> String:
	if data.key=="xinhai/tea": return "TeaCourt"
	if data.has("district"):
		return TENANTS[data.district][posmod((data.key+"/tenant").hash(),4)]
	return ROOMS[data.city][data.variant]

static func geometry(profile: String, distant: bool) -> Mesh:
	var file := ROOT+profile+("Far" if distant else "")+".glb"
	var model: Node = load(file).instantiate()
	var part: MeshInstance3D = model if model is MeshInstance3D else model.find_children("*","MeshInstance3D",true,false)[0]
	var result := part.mesh
	model.free()
	return result

static func sideboard(housing: StaticBody3D, profile: String):
	var wing := CollisionShape3D.new()
	wing.name = "Sideboard"
	var box := BoxShape3D.new()
	var height := 1.46 if profile in ["Salon","Meridian"] else 1.95
	box.size = Vector3(.966,height,.60)
	wing.shape = box
	wing.position = Vector3(-1.5 if profile in LEFT else 1.5,height*.5,0.)
	housing.add_child(wing)
