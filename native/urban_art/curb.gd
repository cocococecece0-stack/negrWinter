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
		var seat := Vector3(sx*44.1,-.091,sz*23.68)
		if lot.frontage!=1:
			kit.place(body,"StreetBench",at(seat,sx*PI*.5,1.09),57.)
		if lot.frontage==2:
			kit.place(body,"StreetBed",at(seat+Vector3.BACK*sz*1.41,sx*PI*.5),43.)
