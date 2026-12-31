extends RefCounted
## Secondary light bounces off the instrument hood. One short-range light for
## the occupied near cabin only, no shadows, probes or additional viewport.
var dome:OmniLight3D
var token:MeshInstance3D
var angle:=Vector2.ZERO
var rate:=Vector2.ZERO
var speed:=0.
static var enamel:ArrayMesh

static func pendant()->ArrayMesh:
	if enamel: return enamel
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Woven loop, rolled brass edge and a two-tone enamel compass.
	var brass:=Color("be9053")
	for i in 18:
		var a:=TAU*i/18.
		var b:=TAU*(i+1)/18.
		for v in [0,1,2,2,1,3]:
			var phi:=a if v%2==0 else b
			st.set_uv(Vector2(float(i+v%2)/18.,float(v>>1)))
			st.set_color(Color("453527"))
			st.add_vertex(Vector3(.0016*cos(phi),-.092*(v>>1),.0016*sin(phi)))
		for j in 4:
			for v in [0,1,2,2,1,3]:
				var k:int=j+(v>>1)
				var r:float=[.0,.015,.016,.018,.018][k]
				var z:float=[.004,.004,.005,.003,-.003][k]
				var phi:=a if v%2==0 else b
				st.set_uv(Vector2(float(i+v%2)/18.,k/4.))
				st.set_color((Color("1c5660") if i%3 else Color("d3c7a4")) if j==0 else brass)
				st.add_vertex(Vector3(r*cos(phi),-.108+r*sin(phi),z))
	st.generate_normals()
	var surface:=StandardMaterial3D.new()
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.vertex_color_use_as_albedo=true
	surface.roughness=.31
	surface.metallic=.46
	st.set_material(surface)
	enamel=st.commit()
	return enamel

func sync(car,dt:float):
	var enabled:bool=car.occupied and car.cockpit and not car.coach.distant
	if not enabled:
		if is_instance_valid(dome): dome.hide()
		if is_instance_valid(token): token.hide()
		angle=Vector2.ZERO
		rate=Vector2.ZERO
		speed=car.velocity
		return
	if not is_instance_valid(dome):
		dome=OmniLight3D.new()
		dome.name="InstrumentBounce"
		dome.light_color=Color("ffdfbc")
		dome.light_energy=.36
		dome.omni_range=.83
		dome.omni_attenuation=1.45
		dome.light_specular=.17
		dome.shadow_enabled=false
		dome.position=car.spec.eye+Vector3(.14,.045,-.15)
		car.coach.live.add_child(dome)
	dome.show()
	if not car.registry.current.charm:
		if is_instance_valid(token): token.hide()
		return
	if not is_instance_valid(token):
		token=MeshInstance3D.new()
		token.mesh=pendant()
		token.name="NorthStar"
		token.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		token.position=Vector3(-.043,car.spec.eye.y+.088,car.spec.column.z-.065)
		car.coach.live.add_child(token)
	token.show()
	if dt<=0.: return
	var accel:=clampf((car.velocity-speed)/dt,-8.,8.)
	speed=car.velocity
	var target:=Vector2(-accel,clampf(car.handling.yaw_rate*car.velocity,-8.,8.))*.036
	var t:=minf(.05,dt)
	rate+=((target-angle)*78.-rate*6.2)*t
	angle=(angle+rate*t).limit_length(.46)
	token.rotation=Vector3(angle.x,angle.y*.25,angle.y)
