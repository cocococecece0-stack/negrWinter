extends RefCounted
## Original port grid and colliders. Only the cargo visuals are retired.
const COLOR := ["23617a","9e4b33","68794c","a66030","457574","813d33"]

static func footprint() -> Dictionary:
	var records := {}
	for s in [-1,1]:
		for j in 4:
			var x: int = s*29+j*4-6
			records[Vector3i(x*1000,1450,-29000)] = Vector3i(3000,3000,12000)
	return records

static func add_boxes(group, tile: Vector3, records: Dictionary):
	var index := posmod(roundi(tile.x*.01)*7+roundi(tile.z*.01)*3,COLOR.size())
	for entry: Vector3i in records:
		var p := tile+Vector3(entry)*.001-Vector3.UP*1.5
		group.poses.append(Transform3D(Basis.IDENTITY,p))
		group.colours.append(Color(COLOR[index]).srgb_to_linear())
		index = (index+1)%COLOR.size()
