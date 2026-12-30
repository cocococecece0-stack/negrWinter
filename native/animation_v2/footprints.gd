extends RefCounted
## Read visual-only banks and kerbs once. Never add or move a world collider.
const CELL:=2.
var buckets:={}
var trees:=[]
var source:Node3D
var origin:=Transform3D.IDENTITY

func bind(street:Node3D):
	if not street: return
	source=street
	origin=street.global_transform
	for pose in street.fir_plots: trees.append(origin*pose.origin)
	for label in ["CurbSnow","CurbIce","Kerbstones"]:
		var batch:MultiMeshInstance3D=street.get_node_or_null(label)
		if not batch: continue
		var mm:=batch.multimesh
		var mesh:=mm.mesh.generate_triangle_mesh()
		# The dummy renderer has no instance-buffer readback. Run the same deterministic layout methods.
		var poses:Array=street.call({"CurbSnow":"_snow_drifts","CurbIce":"_icy_edges","Kerbstones":"_curbs"}[label])
		if poses.size()!=mm.instance_count: continue
		var bounds:=mm.mesh.get_aabb()
		for i in mm.instance_count:
			var t:Transform3D=batch.global_transform*poses[i]
			var box:=t*bounds
			var data:=[mesh,t,t.affine_inverse(),t.basis.inverse().transposed(),box,label]
			for x in range(floori(box.position.x/CELL),1+floori(box.end.x/CELL)):
				for z in range(floori(box.position.z/CELL),1+floori(box.end.z/CELL)):
					var cell:=Vector2i(x,z)
					if not buckets.has(cell): buckets[cell]=[]
					buckets[cell].append(data)

func available() -> bool:
	return is_instance_valid(source) and source.is_visible_in_tree() and source.global_transform==origin

func raise_contact(hit:Dictionary,at:Vector3):
	if not available(): return
	var cell:=Vector2i(floori(at.x/CELL),floori(at.z/CELL))
	if not buckets.has(cell): return
	for data in buckets[cell]:
		var box:AABB=data[4]
		if box.end.y<=hit.position.y or box.position.y>at.y+.45: continue
		if at.x<box.position.x or at.x>box.end.x or at.z<box.position.z or at.z>box.end.z: continue
		var top:Vector3=Vector3(at.x,box.end.y+.03,at.z)
		var bottom:=Vector3(at.x,hit.position.y,at.z)
		var sample:Dictionary=data[0].intersect_segment(data[2]*top,data[2]*bottom)
		if sample.is_empty(): continue
		var point:Vector3=data[1]*sample.position
		var up:Vector3=(data[3]*sample.normal).normalized()
		if absf(up.y)<.59 or point.y<hit.position.y: continue
		hit.position=point
		hit.normal=up*signf(up.y)
		hit.surface=&"snow" if data[5]=="CurbSnow" else &"ice" if data[5]=="CurbIce" else &"stone"
		hit.visual=data[5]
