extends RefCounted
## Three original small props. Radial cross sections, opaque cloth, brushed rims.
static func build(id:String)->Node3D:
	var root:=Node3D.new()
	root.name="Equipment"
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leather:=Color("653e2d")
	var metal:=Color("ae8953")
	var slate:=Color("32464b")
	lathe(st,Vector3.ZERO,Vector3.ONE,[[-.074,.011],[-.068,.016],[.068,.016],[.074,.012]],leather)
	match id:
		"guard":
			lathe(st,Vector3(0,.01,-.085),Vector3(.86,1.12,1.),[[.019,.01],[.017,.143],[0.,.18],[-.012,.18],[-.04,.136],[-.064,.001]],slate,true)
			lathe(st,Vector3(0,.01,-.085),Vector3(.86,1.12,1.),[[.014,.171],[.01,.185],[-.014,.185],[-.021,.168]],metal,true)
		"lantern":
			lathe(st,Vector3.ZERO,Vector3.ONE,[[-.078,.015],[-.097,.057],[-.18,.057],[-.194,.046]],metal)
			lathe(st,Vector3.ZERO,Vector3.ONE,[[-.10,.056],[-.11,.062],[-.17,.062],[-.176,.057]],Color("e6ab57"))
			var light:=OmniLight3D.new()
			light.name="Light"
			light.position=Vector3(0,-.14,0)
			light.light_color=Color("ffd393")
			light.omni_range=3.2
			light.light_energy=1.35
			light.shadow_enabled=false
			root.add_child(light)
		"catcher":
			lathe(st,Vector3(0,.165,0),Vector3(.78,1.,1.),[[.018,.094],[.017,.112],[-.017,.112],[-.018,.094],[.018,.094]],metal,true)
			lathe(st,Vector3(0,.165,0),Vector3(.78,1.,1.),[[.013,.101],[.08,.066],[.108,.002]],slate,true)
	st.generate_normals()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.62
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=st.commit()
	root.add_child(mesh)
	return root

static func lathe(st:SurfaceTool,base:Vector3,scale:Vector3,profile:Array,color:Color,flat:=false):
	for i in profile.size()-1:
		for j in 20:
			for v in [0,1,2,2,1,3]:
				var line=profile[i+(v>>1)]
				var a:float=TAU*(j+(v&1))/20.
				var p:=Vector3(cos(a)*line[1],sin(a)*line[1],line[0])
				st.set_color(color)
				st.add_vertex(base+scale*(p if flat else Vector3(p.x,p.z,p.y)))
