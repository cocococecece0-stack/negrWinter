extends RefCounted
## The hinged wheels and signal lenses stay independent of the painted body.
## Keep one articulated fastback, use the shared one-pass fleet for other slots.
const Street=preload("res://native/transport/garage/street.gd")
var mobile_profile: bool
var cabin := preload("res://native/living/cabin.gd").build()
var near := ArrayMesh.new()
var distant := ArrayMesh.new()
var wheels := ArrayMesh.new()
var heads := StandardMaterial3D.new()
var stop := StandardMaterial3D.new()
var coat := ShaderMaterial.new()
var shadow := PlaneMesh.new()

func _init(mobile: bool):
	mobile_profile=mobile
	for lens in [heads,stop]:
		lens.emission_enabled = true
		lens.metallic = .51
		lens.roughness = .158
		lens.clearcoat_enabled = true
	heads.emission = Color("ffefd7")
	heads.albedo_color = Color("7995a6")
	stop.emission = Color("fb2816")
	stop.albedo_color = Color("971721")
	coat.shader = preload("res://native/aurelia_art/automotive.gdshader")
	coat.set_shader_parameter("stamp",load("res://assets/aurelia_art/tags.png"))
	coat.set_shader_parameter("deposits",load("res://assets/north/water_spots.jpg"))
	assemble(near,"mobile" if mobile else "pc")
	assemble(distant,"mobile_far")
	var rim: Node = load("res://assets/morozov_winter/wheel.glb").instantiate()
	var source := rim as MeshInstance3D
	if not source: source = rim.find_children("*","MeshInstance3D",true,false)[0]
	var ax := SurfaceTool.new()
	ax.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		var t := Transform3D(Basis(Vector3.UP,PI if side<0. else 0.),Vector3(.83*side,0,0))
		ax.append_from(source.mesh,0,t)
	var rubber := ShaderMaterial.new()
	rubber.shader = preload("res://native/aurelia_art/tyre.gdshader")
	ax.set_material(rubber)
	ax.commit(wheels)
	rim.free()
	shadow.size = Vector2(2.83,5.48)
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://native/aurelia_art/contact.gdshader")
	shadow.material = contact

# Tag the two rods by distance from their centre lines once during assembly.
# UV2.y holds the hinge side. The cowl and window seals share their material.
static func blade_side(p: Vector3) -> float:
	if p.y<1.018 or p.y>1.2 or p.z< -1.08 or p.z>-.87: return 0.
	var side := signf(p.x)
	var joint := Vector3(side*.365,1.13258,-.943)
	for pair in [[joint-Vector3(.284,.036,.047),joint+Vector3(.292,.043,.05)],
			[joint,joint+Vector3(.196,-.094,-.113)]]:
		if p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,pair[0],pair[1]))<.000256:
			return side
	return 0.

func assemble(mesh: ArrayMesh, profile: String):
	var car: Node = load("res://assets/morozov_v3/fastback_"+profile+".glb").instantiate()
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glazing := []
	var lane := 0
	for label in ["Body","Glass","Satin","Plate","Seal"]:
		var piece := car.find_child(label,true,false) as MeshInstance3D
		var data := piece.mesh.surface_get_arrays(0)
		if label=="Glass" and profile!="mobile_far":
			glazing = data
			lane+=1
			continue
		var indices := data[Mesh.ARRAY_INDEX] as PackedInt32Array
		var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for index in indices:
			skin.set_normal(data[Mesh.ARRAY_NORMAL][index])
			skin.set_uv(data[Mesh.ARRAY_TEX_UV][index])
			skin.set_uv2(Vector2(lane,blade_side(positions[index]) if lane==4 else 0.))
			skin.add_vertex(positions[index])
		lane+=1
	if profile=="mobile_far":
		preload("res://native/transport/far_fleet.gd").append(skin,car)
	skin.index()
	skin.set_material(coat)
	skin.commit(mesh)
	if profile=="mobile_far":
		car.free()
		return
	for label in ["Optic","Tail"]:
		var light := car.find_child(label,true,false) as MeshInstance3D
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,light.mesh.surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count()-1,heads if label=="Optic" else stop)
	car.free()

	if not glazing.is_empty():
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(.113,.219,.285,.385)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = .115
		glass.metallic = .29
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,glazing)
		mesh.surface_set_material(3,glass)

func mount(chapter, actor: Node3D, index: int, paint: Color):
	if index!=0:
		var key: String=Street.Exchange[(index/3-1)%Street.Exchange.size()]
		var unit:=Street.new(key,mobile_profile,Color("dea534") if key=="taxi" else paint,4.55)
		chapter.street_fleet[index]=unit
		for close in [true,false]:
			var body:=MeshInstance3D.new()
			actor.add_child(body)
			unit.mount(body,close)
			body.visible=close
			if close: chapter.cars[index]=body
			else: chapter.proxies[index]=body
		_pad(actor)
		return
	var finish := coat.duplicate() as ShaderMaterial
	finish.set_shader_parameter("enamel",paint)
	finish.set_shader_parameter("number",float((index/3)%5))
	chapter.tails[index] = stop.duplicate()
	for model in [near,distant]:
		var skin := MeshInstance3D.new()
		skin.mesh = model
		skin.set_surface_override_material(0,finish)
		if model==near: skin.set_surface_override_material(2,chapter.tails[index])
		actor.add_child(skin)
		if model==near:
			chapter.cars[index] = skin
			preload("res://native/architecture_mesh.gd").place(skin,cabin,"Cabin",18.)
		else:
			chapter.proxies[index] = skin
			skin.visible = false
			skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chapter.axles[index] = []
	for z in preload("res://native/coupe_model.gd").WHEEL_Z:
		var pair := MeshInstance3D.new()
		pair.mesh = wheels
		pair.position = Vector3(0,.442,z)
		pair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(pair)
		chapter.axles[index].append(pair)
	_pad(actor)

func _pad(actor: Node3D):
	var pad := MeshInstance3D.new()
	pad.mesh = shadow
	pad.position.y = .039
	pad.visibility_range_end = 55.
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(pad)
