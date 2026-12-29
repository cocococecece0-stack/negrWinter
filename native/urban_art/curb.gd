extends RefCounted
const ROOT = "res://assets/urban_art/"
const Plan = preload("res://native/horizon/parcel.gd")

static func load_stock(kit) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/urban_art/furniture.gdshader")
	mat.set_shader_parameter("colour",load(ROOT+"diff.jpg"))
	mat.set_shader_parameter("relief",load(ROOT+"nor_gl.jpg"))
	mat.set_shader_parameter("surface_map",load(ROOT+"arm.jpg"))
	for profile in ["pc" if kit.pc else "mobile","mobile_far"]:
		var root: Node = load(ROOT+profile+".glb").instantiate()
		for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			if kit.library=="morozov" and String(item.name).begins_with("StreetCafe"): continue
			kit.meshes[String(item.name)] = item.mesh
		root.free()
	return mat

static func at(p: Vector3, yaw: float, scale := 1.) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),p)

# Face 3 owns the service drive. Reserve the opposite half of its
# return for planting and seating even after the corner turns through PI.
static func garden_side(lot: Plan.Lot) -> float:
	if lot.turn%2==0:
		return -signf(lot.bearing.z.z)*(1. if lot.seed%2 else -1.)
	return -signf(lot.base.z)

static func winter(kit, body: Node3D):
	var key := Vector2i(roundi(body.position.x*.01),roundi(body.position.z*.01))
	if key in [Vector2i.ZERO,Vector2i(0,1)]: return
	for lot: Plan.Lot in body.get_meta("parcels"):
		if not lot.built(): continue
		var sx := signf(lot.base.x)
		var sz := signf(lot.base.z)
		# Outer corner of the court. No storm drain on the cleared runway.
		if lot.frontage%2==0:
			kit.place(body,"StreetGully",at(Vector3(sx*6.77,-.098,sz*33.78),PI*.5),28.)
		if lot.district in [2,3,6,7]:
			if lot.frontage==1:
				kit.place(body,"StreetHydrant",at(Vector3(sx*13.51,-.091,sz*35.2),sx*1.2),47.)
			continue
		# Outside the largest 24 m return and its 1.6 m service stair.
		var seat := Vector3(sx*44.1,-.091,lot.base.z+garden_side(lot)*5.32)
		if lot.frontage!=1:
			kit.place(body,"StreetBench",at(seat,sx*PI*.5,1.09),57.)
		if lot.frontage==2:
			kit.place(body,"StreetBed",at(seat+Vector3.BACK*garden_side(lot)*1.41,sx*PI*.5),43.)

static func avenue(kit, body: Node3D, zone: int):
	if body.has_meta("street_terrace") or not body.has_meta("parcels"): return
	body.set_meta("street_terrace",true)
	for lot: Plan.Lot in body.get_meta("parcels"):
		if lot.entrance or not lot.built(): continue
		var sx := signf(lot.base.x)
		var sz := signf(lot.base.z)
		var hand := 0. if sz<0. else PI
		var p := Vector3(sx*43.71,-.091,sz*11.84)
		match (lot.frontage+zone)%4:
			0:
				kit.place(body,"StreetBench",at(p,hand),53.)
				kit.place(body,"StreetBed",at(p+Vector3.RIGHT*sx*1.47,hand),37.)
			1:
				if zone in [1,2]:
					kit.place(body,"StreetCafe",at(p,hand+.29*sx),45.)
					kit.place(body,"StreetCafe",at(p+Vector3.RIGHT*2.84*sx,hand-.41*sz),45.)
				else:
					kit.place(body,"StreetHydrant",at(Vector3(sx*32.,-.091,sz*8.46),hand),39.)
			2:
				kit.place(body,"StreetGully",at(Vector3(sx*24.,-.097,sz*6.58),hand),28.)
			3:
				if zone==2:
					for j in 3:
						kit.place(body,"StreetBed",at(p+Vector3.RIGHT*sx*1.15*j,hand),41.)

static func canal(kit, body: Node3D):
	var region := preload("res://native/urban_art/bund.gd").zone(roundi(body.position.z*.01))
	for lot: Plan.Lot in body.get_meta("parcels"):
		if lot.entrance: continue
		var sx := signf(lot.base.x)
		var sz := signf(lot.base.z)
		var yaw := -sx*PI*.5
		# Clear of the 1.3 m service spine, both platforms and canal rail.
		var end := Vector3(sx*42.43,-.09,lot.base.z-5.12*sz)
		if region==2:
			kit.place(body,"StreetGully",at(end,yaw),28.)
			if lot.frontage==0:
				kit.place(body,"StreetHydrant",at(end+Vector3.BACK*2.32*sz,yaw),42.)
		elif region==1:
			kit.place(body,"StreetBench",at(end,yaw),54.)
			for side in [-1.,1.]:
				kit.place(body,"StreetBed",at(end+Vector3.BACK*1.47*side,yaw),44.)
		elif lot.frontage%2==0:
			kit.place(body,"StreetCafe",at(end,yaw+.24*sz),46.)
		else:
			kit.place(body,"StreetBench",at(end,yaw),52.)
