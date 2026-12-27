extends Node3D
## Stream with the parent 100 m tile. Only the street-facing side is replaced.
const Kit = preload("res://native/architecture_mesh.gd")
const Maps = preload("res://native/morozov_surface_detail.gd")
var wall := ShaderMaterial.new()

static func side(body: Node3D, p: Vector3) -> int:
	if body.position == Vector3.ZERO and p.x == -35. and p.z == 35.: return 0
	return -1

func _weather(mode: int):
	wall.set_shader_parameter("night",1. if mode==1 else 0.)

func _bind(key: String, stem: String):
	wall.set_shader_parameter(key,Maps.vram_plate("res://assets/"+stem+"_diff_1k.jpg"))
	wall.set_shader_parameter(key+"_n",Maps.vram_plate("res://assets/"+stem+"_nor_gl_1k.jpg",true))
	var folder := "north/" if key=="slab" else "architecture/"
	var suffix := "_arm.jpg" if key=="slab" else "_arm_1k.jpg"
	wall.set_shader_parameter(key+"_arm" if key!="render_map" else "render_arm",Maps.vram_plate("res://assets/"+folder+stem+suffix))

func build(body: Node3D, p: Vector3, size: Vector3, mobile: bool):
	name = "Severny14"
	body.add_child(self)
	position = Vector3(p.x+size.x*.5,-.09,p.z)
	rotation.y = PI*.5
	wall.shader = preload("res://native/north/elevation.gdshader")
	_bind("slab","concrete_tile_facade")
	_bind("metal","blue_metal_plate")
	_bind("render_map","grey_plaster")
	var weather = body.get_parent().scene.get_node("Weather")
	weather.weather_changed.connect(_weather)
	_weather(weather.mode)
	for profile in ["mobile" if mobile else "pc","mobile_far"]:
		var model: Node3D = load("res://assets/north/%s.glb"%profile).instantiate()
		var part: MeshInstance3D = model.find_child("Panel",true,false)
		var far: bool = profile=="mobile_far"
		var node := Kit.place(self,part.mesh,"SkinFar" if far else "Skin",108. if far else 37.)
		model.free()
		node.visibility_range_begin = 37. if far else 0.
		node.visibility_range_end_margin = 0.
		node.material_override = wall
		if not far and not mobile: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var sign := Kit.new()
	sign.box(Vector3(-1.57,2.03,.35),Vector3(.49,.38,.068),Color("223953"),Kit.PAINT)
	sign.lettering("14",Vector3(-1.57,2.03,.391),.39,.27,Color.WHITE,Kit.PAINT)
	Kit.place(self,sign.bake(),"Address",25.)
	_walk(body)

static func _walk(body: Node3D):
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/north/walk.gdshader")
	for key in ["snow","salt"]:
		for channel in ["diff","nor_gl","arm"]:
			var stem := "snow_02" if key=="snow" else "asphalt_snow"
			var suffix := "" if channel=="diff" else "_n" if channel=="nor_gl" else "_arm"
			mat.set_shader_parameter(key+suffix,Maps.vram_plate("res://assets/north/%s_%s.jpg"%[stem,channel],channel=="nor_gl"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := [7.24,7.55,7.94,8.44,10.,11.8,15.8,20.7,23.7,24.72]
	for i in 30:
		var z := 21.+float(i)
		for j in xs.size():
			var x: float = xs[j]
			var bank := maxf(0.,1.-absf(x-7.67)*1.63)
			var base := maxf(0.,1.-absf(x-24.72)*.93)
			var ridges := .68+.21*cos(z*1.69)+.11*sin(z*3.13+x)
			var h := (bank*.34+base*.26)*ridges*smoothstep(1.6,2.9,absf(z-35.))
			var shade := 1.-.34*base-.16*bank
			st.set_color(Color(shade,shade,shade))
			st.set_uv(Vector2(-x,z))
			st.add_vertex(Vector3(-x,-.061+h,z))
			if i and j:
				var k := i*xs.size()+j
				for index in [k,k-xs.size(),k-1,k-1,k-xs.size(),k-1-xs.size()]:
					st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	var walk := Kit.place(body,st.commit(),"SnowWalk",87.)
	walk.material_override = mat
