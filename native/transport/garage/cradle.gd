extends RefCounted
## Landscape phone on a vent clamp. Chassis-space metres. The sleeping glass
## is a physical surface, not an extra PhoneOS window or a camera feed.
static var shared:ArrayMesh

static func attach(coach)->MeshInstance3D:
	if not shared:shared=_build()
	var item:=MeshInstance3D.new()
	item.name="ConsoleCradle"
	item.mesh=shared
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Move the GT clamp inboard and forward. Keep both corners in the
	# narrower 16:9 frustum, below the instrument and above the tunnel.
	item.position=coach.instrument.position+Vector3(-.018,-.134,.204)
	if coach.spec.key=="pacific":item.position+=Vector3(-.034,0.,-.055)
	item.rotation=Vector3(-.27,-.43,0.)
	item.visibility_range_end=5.
	coach.live.add_child(item)
	return item

# Perimeter traversed counterclockwise as viewed by the driver.
static func _corner(i:int,w:float,h:float,r:float,z:float)->Vector3:
	var quarter:=i/5
	var a:=PI*.5*(quarter+(i%5)*.25)
	return Vector3((w-r)*(1. if quarter in [0,3] else -1.)+r*cos(a),
		(h-r)*(1. if quarter<2 else -1.)+r*sin(a),z)

static func _plate(st:SurfaceTool,at:Vector3,w:float,h:float,r:float,d:float,lip:float,color:Color):
	# Four loops, a single rolled rim on either side, no internal faces.
	for i in 20:
		var j:=(i+1)%20
		for k in 3:
			st.set_smooth_group(k)
			for n in [0,3,1,0,2,3]:
				var q:int=k+(n>>1)
				var bevel:=lip if q==0 or q==3 else 0.
				var z:=(-d+lip*q) if q<2 else (d-lip*(3-q))
				var v:=_corner(i if not n%2 else j,w-bevel,h-bevel,r-bevel,z)
				st.set_color(color)
				st.set_uv(Vector2(v.x,v.y)*6.)
				st.add_vertex(at+v)
		for sign_z:float in [-1.,1.]:
			st.set_smooth_group(3 if sign_z>0 else 4)
			var a:=_corner(i,w-lip,h-lip,r-lip,d*sign_z)
			var b:=_corner(j,w-lip,h-lip,r-lip,d*sign_z)
			for v:Vector3 in [Vector3(0,0,sign_z*d),b if sign_z>0 else a,a if sign_z>0 else b]:
				st.set_color(color)
				st.set_uv(Vector2(v.x,v.y)*6.)
				st.add_vertex(at+v)

static func _build()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Vertex alpha encodes roughness only. All parts are opaque, one draw.
	var graphite:=Color(.048,.053,.058,.75)
	var steel:=Color(.32,.31,.29,.29)
	_plate(st,Vector3(0,0,-.119),.011,.008,.004,.104,.0015,graphite)
	_plate(st,Vector3(0,0,-.016),.041,.026,.009,.009,.002,graphite)
	_plate(st,Vector3.ZERO,.078,.0375,.009,.005,.0017,steel)
	_plate(st,Vector3(0,0,.0054),.076,.0357,.008,.001,.00045,Color(.011,.016,.021,.105))
	_plate(st,Vector3(-.071,0,.0066),.0019,.008,.0015,.0005,.0002,graphite)
	for side:float in [-1.,1.]:
		_plate(st,Vector3(.035*side,-.038,0),.009,.0036,.0025,.010,.001,graphite)
	_plate(st,Vector3(.032,.0375,0),.012,.0012,.0009,.002,.00045,steel)
	st.index()
	st.generate_normals()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("cradle.gdshader")
	st.set_material(mat)
	return st.commit()
