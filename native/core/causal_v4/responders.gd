extends RefCounted
## Visual dispatch uses the existing licensed service vehicle. The logical
## order and its age are never stored on a vehicle or tied to visibility.
const K=preload("../../architecture_mesh.gd")
const PAINT={"rescue":"a74730","patrol":"3f5667","repair":"b76a30","medical":"b5b4a9"}
var van:Mesh
var materials:={}
var trolley:Mesh

func create(row:Dictionary,team:String)->MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	mesh.name="Service"
	if row.vehicle and PAINT.has(team):
		if not van:
			var source=load("res://assets/transport/service_mobile.glb").instantiate()
			var shell:=source as MeshInstance3D
			if not shell: shell=source.find_children("*","MeshInstance3D",true,false)[0]
			van=shell.mesh
			source.free()
		mesh.mesh=van
		if not materials.has(team):
			var mat:=ShaderMaterial.new()
			mat.shader=preload("../../transport/service.gdshader")
			mat.set_shader_parameter("panel",preload("res://assets/transport/service.png"))
			mat.set_shader_parameter("grain",preload("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
			mat.set_shader_parameter("orm",preload("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
			mat.set_shader_parameter("paint",Color(PAINT[team]))
			materials[team]=mat
		mesh.material_override=materials[team]
		var contact:=PlaneMesh.new()
		contact.size=Vector2(2.83,5.48)
		var shade:=ShaderMaterial.new()
		shade.shader=preload("../../aurelia_art/contact.gdshader")
		contact.material=shade
		var under:=K.place(mesh,contact,"Contact",32.)
		under.position.y=.033
	else:
		# Handcart of the masons / dockworkers. No modern vehicle in Noctis.
		if not trolley:
			var k:=K.new()
			for x in [-.36,.36]:
				k.box(Vector3(x,.53,0),Vector3(.064,.41,1.2),Color("77563e"),K.ASH)
				k.beam(Vector3(x,.25,.53),Vector3(x,.83,1.32),.055,.05,Color("453829"))
				for z in [-.43,.43]:
					k.pose=Transform3D(Basis(Vector3.BACK,PI/2),Vector3(x,.2,z))
					k.taper(Vector3(0,-.04,0),.08,.19,.19,Color("302d28"),K.METAL)
					k.taper(Vector3(0,-.045,0),.09,.138,.138,Color("795c45"),K.ASH)
					k.pose=Transform3D.IDENTITY
			for i in 5:
				k.box(Vector3(0,.37+i*.098,-.11),Vector3(.62,.09,.9),Color("95856d"),K.ASH)
			trolley=k.bake()
		mesh.mesh=trolley
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
