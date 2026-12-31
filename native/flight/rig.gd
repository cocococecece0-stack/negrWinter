extends RefCounted
## Cut panels for the existing articulated glider. The sewn edge follows
## mechanisms.py's outer spar exactly. Elbow-local metres, +Z towards the pilot camera.
var shoulders:Array[Node3D]=[]
var elbows:Array[Node3D]=[]
var vanes:Array[MeshInstance3D]=[]
var tail:MeshInstance3D
var brake:=0.
var sweep:=0.
var pressure:=0.

func bind(wings:Node3D,mobile:bool):
	var weave:=StandardMaterial3D.new()
	weave.cull_mode=BaseMaterial3D.CULL_DISABLED
	weave.vertex_color_use_as_albedo=true
	weave.vertex_color_is_srgb=true
	weave.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	weave.normal_enabled=true
	weave.normal_texture=load("res://assets/denim_fabric_nor_gl_1k.jpg")
	weave.normal_scale=.63
	var arm=load("res://assets/living/denim_arm.jpg")
	weave.roughness_texture=arm
	weave.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	weave.ao_enabled=true
	weave.ao_texture=arm
	for side in [-1,1]:
		var suffix:="L" if side<0 else "R"
		shoulders.append(wings.find_child("Shoulder"+suffix,true,false))
		var elbow:Node3D=wings.find_child("Elbow"+suffix,true,false)
		elbows.append(elbow)
		var sheet:=MeshInstance3D.new()
		sheet.name="Reef"+suffix
		sheet.mesh=_cut(side,mobile,weave)
		elbow.add_child(sheet)
		vanes.append(sheet)
	tail=MeshInstance3D.new()
	tail.name="Slipstream"
	tail.mesh=_cut(0,mobile,weave)
	wings.add_child(tail)

static func _cut(side:int,mobile:bool,mat:Material)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var index:=0
	var count:=6 if side else 1
	var rows:=6 if mobile else 12
	var cross:=PackedFloat32Array([0.,.055,.41,.73,.94,1.])
	for panel in count:
		for step in rows+1:
			var v:=float(step)/rows
			for i in cross.size():
				var w:=cross[i]
				var pos:Vector3
				var color:=Color("763526") if panel%2 else Color("94472f")
				if i in [0,5]: color=Color("382d2e")
				elif i==1 or step==rows: color=Color("d6a963")
				if side:
					var u:=(panel+w)/count
					var edge:=.03*u-.16*u*u-(.362-.304*u)
					var billow:=sin(PI*w)
					var length:=.45+.12*sin(PI*u)-.33*u*u
					var sweep_out:=.13+.51*u
					var tip:=v*(1.-.04*billow*v)
					var rake:=.022*(w-.5)*v*v
					pos=Vector3(side*(1.034*u+sweep_out*tip-rake),
						edge-length*tip+.014-.16*v*v*(1.-w)*u,
						.012+.135*tip*tip-.032*billow*sin(PI*v)+.009*w*v)
					st.set_uv(Vector2(u*1.58,v*.87))
				else:
					var wave:=v*PI*2.3
					color=Color("c12426") if step!=rows-1 else Color("d68d54")
					pos=Vector3((w-.5)*.144+.043*sin(wave)*v,
						.06*sin(wave)*v+.032*sin(w*PI)+.075*(w-.5)*sin(wave*1.4),
						v*.86+.034*w*v)
					st.set_uv(Vector2(w*.24,v*1.38))
				st.set_color(color)
				st.add_vertex(pos)
				if step>0 and i>0:
					var a:=index-cross.size()-1
					for j in [a,a+1,index,a,index,index-1] if side>=0 else [a,index,a+1,a,index-1,index]:
						st.add_index(j)
				index+=1
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

func animate(s:Dictionary,opening:float,clock:float,dt:float,crosswind:float,crimson:bool):
	var mode:String=s.get("flight_phase","")
	var t:=smoothstep(.19,1.,opening)
	var f:=1.-exp(-6.*dt)
	var roll:float=s.get("bank_angle",0.)
	var flow:Vector3=s.velocity-s.get("wind",Vector3.ZERO)
	var lift:float=s.get("wing_load",0.)
	var buffet:float=s.get("buffet",0.)
	pressure=lerpf(pressure,smoothstep(3.,39.,flow.length()),f)
	brake=lerpf(brake,float(mode in ["landing","brake","flare","recover"]),f)
	sweep=lerpf(sweep,float(mode in ["boost","dive"]),f)
	for i in 2:
		var side:=1. if i else -1.
		var twist:=sin(4.6*clock+.28*side)*(.014+.028*buffet)*pressure
		shoulders[i].rotation.y=-side*t*(.07+.39*sweep+twist)
		shoulders[i].rotation.x=t*(.08*pressure+.105*lift+twist+.12*roll*side)
		elbows[i].rotation.z+=side*t*(.19*brake+.14*maxf(lift-.12,0.)-.27*sweep-.12*roll*side)
		# Reef around the sewn edge, not the centre of the elbow.
		var edge:=Vector3(side*.52,-.239,.01)
		var hinge:=Vector3(side,.17,0.).normalized()
		var panel:=vanes[i]
		panel.visible=t>.01
		var basis:=Basis(hinge,side*(.19*pressure+.115*lift-.82*brake+.18*side*roll+twist))
		basis=basis.scaled(Vector3.ONE*maxf(.01,t))
		panel.transform=Transform3D(basis,edge-basis*edge)
	tail.visible=t>.01 and crimson
	tail.position=Vector3(-.043,1.463,.106)
	if not tail.visible:return
	# The scarf is sewn to a moving rig. Its length runs along local +Z.
	# Resolve the slipstream into the attachment frame so a prone chest
	# doesn't turn the scarf into a vertical fin in cruise.
	var parent_basis:=tail.get_parent_node_3d().global_basis.orthonormalized()
	var trailing:Vector3=-flow-Vector3.UP*2.7
	trailing+=parent_basis.x*((.55+.48*buffet)*sin(clock*6.3)+crosswind*.35)*pressure
	var z:Vector3=(parent_basis.inverse()*trailing).normalized()
	if z.length_squared()<.001:z=Vector3.BACK
	var x:=Vector3.RIGHT.slide(z)
	if x.length_squared()<.001:x=Vector3.UP.slide(z)
	x=x.normalized()
	var wanted:=Basis(x,z.cross(x).normalized(),z)
	var current:=tail.basis.orthonormalized()
	tail.basis=current.slerp(wanted,1.-exp(-11.*dt)).scaled_local(Vector3(1.,1.,maxf(.01,t)))
