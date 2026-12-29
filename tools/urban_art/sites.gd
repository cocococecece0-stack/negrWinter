extends SceneTree
## Replay the actual curb placement for every cell using both imported
## profile bounds. No physics bodies or game save are created.
const Curb = preload("res://native/urban_art/curb.gd")
const Plan = preload("res://native/horizon/parcel.gd")
var boxes := {}
var kit := {}
var roads := 0
var overlaps := 0
var driveways := 0
var counts := [{},{},{}]
var city := 0

func _initialize(): call_deferred("_run")

func _run():
	for file in ["mobile","pc","mobile_far"]:
		var scene: Node = load(Curb.ROOT+file+".glb").instantiate()
		for n: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			var key := String(n.name).trim_suffix("Far")
			var shape: AABB = n.mesh.get_aabb()
			assert(absf(shape.position.y)<.005)
			assert(n.transform.is_equal_approx(Transform3D.IDENTITY))
			kit[key] = shape.merge(kit.get(key,shape))
		scene.free()
	for rect in [Rect2i(-30,-20,81,81),Rect2i(70,-10,21,21),Rect2i(118,-3,5,7)]:
		for x in range(rect.position.x,rect.end.x):
			for z in range(rect.position.y,rect.end.y):
				var k := Vector2i(x,z)
				var body := Node3D.new()
				body.position = Vector3(x*100.,0,z*100.)
				body.set_meta("parcels",Plan.survey(k))
				boxes.clear()
				if city==0: Curb.winter(self,body)
				elif city==1: Curb.avenue(self,body,Plan.zone(k))
				else: Curb.canal(self,body)
				body.free()
		city += 1
	print("SITE_GRID ",counts," structures=",overlaps," road=",roads," garage=",driveways)
	assert(roads==0 and overlaps==0 and driveways==0)
	quit()

func place(body: Node3D, key: String, pose: Transform3D, reach: float):
	var bb: AABB = pose*kit[key]
	assert(reach<=60. and pose.basis.determinant()>0.)
	var p := bb.get_center()
	assert(bb.end.x<50. and bb.position.x> -50. and bb.end.z<50. and bb.position.z> -50.)
	if city<2 and key!="StreetGully" and minf(absf(p.x)-bb.size.x*.5,absf(p.z)-bb.size.z*.5)<7.: roads += 1
	var area := Rect2(bb.position.x,bb.position.z,bb.size.x,bb.size.z)
	for other in boxes.values():
		if area.intersects(other): overlaps += 1
	boxes[p] = area
	for r: Plan.Lot in body.get_meta("parcels"):
		if not r.built(): continue
		var wh := Vector2(r.extent.x,r.extent.z)
		var lot := Rect2(Vector2(r.base.x,r.base.z)-wh*.5,wh)
		if area.intersects(lot.grow(.34)): overlaps += 1
		if city!=0: continue
		var t := Transform3D(Basis.from_scale(r.extent*Vector3(.05,0.,.05)+Vector3.UP)*r.bearing*Basis(Vector3.UP,-PI*.5),r.base)
		var x := 5.18 if r.seed%2 else -5.18
		var strip := t*AABB(Vector3(x-3.64,-.22,10.),Vector3(7.28,1.,7.43))
		if strip.intersects(bb): driveways += 1
	counts[city][key] = 1+counts[city].get(key,0)
