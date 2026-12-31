extends RefCounted
const Fixture=preload("res://native/interior_world/fixture.gd")
const K=preload("kit.gd")
# Position of each first 3 m section, course count, local yaw and drops.
# Keep the lowered sections on the original crossings and forecourts.
const RUNS={
	"north":[[-7.07,20.,9,0.,[1,4,5,6]],[7.07,27.,6,PI,[1,2,5]]],
	"mill":[[2008.,66.,7,PI,[1,3]],[2008.,132.,6,PI,[2,4]]],
	"cafe":[[8354.,8.37,13,PI*.5,[1,5,6,11]]],
	"pier":[[6957.51,315.,11,PI,[1,2,6,9]]]
}
const BENCHES={"morozov/workshop":0,"morozov/shop":0,"aurelia/1":1,"xinhai/1":2,"xinhai/tea":2,"noctis/0":3}
const LID=Vector3(-1.21,-.083,40.57)
const NEW_LID=Vector3(5.64,-.102,40.57)

static func course(k:K,id:String):
	for r in RUNS[id]:
		var base:=K.pose(Vector3(r[0],-.09,r[1]),r[3])
		for j in r[2]:
			var here:=base.translated_local(Vector3(0,0,3.*j))
			k.put("Drop" if j in r[4] else "Curb",here,76.,21.)
			if (j+2)%4==0: k.put("Thaw",here.translated_local(Vector3(.544,0,.84)),22.,17.)

static func fit(interior):
	if not interior or not interior.active: return
	var desk=interior.active
	if not desk is Fixture or desk.counter: return
	if interior.active.has_node("Ledger"): return
	var k:=K.new()
	k.configure("Ledger",desk.area,["contact","supply"] if BENCHES.has(interior.zone) else ["supply"])
	interior.active.add_child(k)
	# The back of Fixture's existing 1.96 x .80 x .85 m bench. Keep
	# the full positive Z stroke of the sliding drawer and exhibit.
	if BENCHES.has(interior.zone): k.put("Heater",K.pose(Vector3(0,0,.082)),18.,8.)
	# The rear strip is behind the held item stroke, clear of the task lamp.
	var service:bool=interior.zone in ["morozov/workshop","xinhai/0","xinhai/3","aurelia/3"]
	k.put("Pail" if service else "Clay",K.pose(Vector3(.117,.852,-.232),-.32),14.,6.)
	k.flush()

static func lid(city) -> bool:
	var tile:Node=city.tiles.get(Vector2i.ZERO)
	if not tile: return false
	var n:=tile.get_node_or_null("PedestrianCrossing") as MeshInstance3D
	if not n: return false
	if n.has_meta(&"v4_lid"): return true
	# The exact v3 kit ends with 32 side faces plus eight radial ribs.
	# Validate every vertex before mutating a private copy. Keep native LOD
	# indices, normals, UVs, paint, bounds and traffic collision intact.
	if not n.mesh is ArrayMesh or n.mesh.get_surface_count()!=1: return false
	var a:=n.mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	if pts.size()<320: return false
	var subset:=pts.slice(pts.size()-320)
	for i in subset.size():
		var delta:=subset[i]-LID
		if delta.length()>.478 or absf(delta.y)>.05: return false
		subset[i]=NEW_LID+Vector3(delta.x,delta.y*.59,delta.z)
	var copy:ArrayMesh=n.mesh.duplicate()
	copy.surface_update_vertex_region(0,(pts.size()-320)*12,subset.to_byte_array())
	n.mesh=copy
	n.set_meta(&"v4_lid",NEW_LID)
	return true
