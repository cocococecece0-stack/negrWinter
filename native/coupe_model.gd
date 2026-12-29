extends RefCounted
## Original "Pacific GT" touring coupe surfacing. The model is made from
## smoothed closed cross-sections, not scaled boxes or imported game assets.
## Units are metres. No coupling to input or vehicle physics.
const STATIONS := [
	Vector4(-2.22,.61,.76,.43),Vector4(-2.14,.83,.836,.37),
	Vector4(-1.89,.96,.90,.31),Vector4(-1.46,1.008,.976,.27),
	Vector4(-.98,1.003,.958,.27),Vector4(-.48,.972,.944,.29),
	Vector4(.22,.969,.963,.29),Vector4(.76,1.004,.997,.27),
	Vector4(1.30,1.028,1.025,.27),Vector4(1.78,.990,.968,.31),
	Vector4(2.08,.87,.875,.39),Vector4(2.19,.623,.765,.445)]
const CABIN := [
	Vector4(-1.04,.678,.936,.86),Vector4(-.82,.714,1.117,.905),
	Vector4(-.56,.735,1.385,.925),Vector4(-.25,.74,1.493,.94),
	Vector4(.22,.738,1.488,.952),Vector4(.53,.704,1.421,.970),
	Vector4(.82,.662,1.244,.99),Vector4(1.19,.565,1.015,.978)]
const WHEEL_Z := [-1.35,1.28]
var car
var trim:=StandardMaterial3D.new()
var interior:=StandardMaterial3D.new()
var seats:=ShaderMaterial.new()
var lens:=StandardMaterial3D.new()
var rotor:=StandardMaterial3D.new()
var plate:=StandardMaterial3D.new()


func box(pos:Vector3,size:Vector3,m:Material,parent:Node3D)->MeshInstance3D:
	return car.box_piece(pos,size,m,parent)


func oval(pos:Vector3,size:Vector3,m:Material,parent:Node3D,segments:=24,rings:=14)->MeshInstance3D:
	var shape:=SphereMesh.new()
	shape.radius=.5
	shape.height=1.
	shape.radial_segments=segments
	shape.rings=rings
	var mesh:MeshInstance3D=car.mesh_piece(shape,m,pos,parent)
	mesh.scale=size
	return mesh


# Catmull sections with clamped extrema keep bumper and roof silhouettes
# continuously rounded, without spline overshoot at the shoulder line.
func section(rows:Array,z:float)->Vector4:
	var k:=1
	while k<rows.size()-1 and rows[k].x<z:
		k+=1
	var b:Vector4=rows[k-1]
	var c:Vector4=rows[k]
	var a:Vector4=rows[maxi(0,k-2)]
	var d:Vector4=rows[mini(rows.size()-1,k+1)]
	var t:=clampf((z-b.x)/maxf(.0001,c.x-b.x),0.,1.)
	var t2:=t*t
	var t3:=t2*t
	var result:=.5*(2.*b+(-a+c)*t+(2.*a-5.*b+4.*c-d)*t2+(-a+3.*b-3.*c+d)*t3)
	return Vector4(z,clampf(result.y,minf(b.y,c.y),maxf(b.y,c.y)),
		clampf(result.z,minf(b.z,c.z),maxf(b.z,c.z)),clampf(result.w,minf(b.w,c.w),maxf(b.w,c.w)))


func arch(z:float)->float:
	var h:=.27
	for origin in WHEEL_Z:
		var dz:=absf(z-origin)
		if dz<.59:
			var radius:=.51
			var arc:=.45+sqrt(maxf(0.,radius*radius-dz*dz))
			h=maxf(h,lerpf(.27,arc,1.-smoothstep(.487,.59,dz)))
	return h


func body_point(u:float,v:float)->Vector3:
	var z:=lerpf(STATIONS[0].x,STATIONS[-1].x,u)
	var sec:=section(STATIONS,z)
	var a:=TAU*v
	var x:=signf(sin(a))*pow(absf(sin(a)),.73)
	var shoulder:=sec.z-.115
	var y:float
	if cos(a)>=0.:
		y=lerpf(shoulder,sec.z,pow(cos(a),.61))
	else:
		var base:=lerpf(sec.w,maxf(sec.w,arch(z)),smoothstep(.53,.85,absf(x)))
		base=minf(base,shoulder-.035)
		y=lerpf(shoulder,base,pow(-cos(a),.50))
	return Vector3(x*sec.y,y,z)


func canopy_point(u:float,v:float)->Vector3:
	var z:=lerpf(CABIN[0].x,CABIN[-1].x,u)
	var sec:=section(CABIN,z)
	var a:=v*PI
	return Vector3(-cos(a)*sec.y,sec.w+(sec.z-sec.w)*pow(maxf(0.,sin(a)),.60),z)


# Indexed, shared smooth normals with independent material patches for the
# canopy. Mesh winding deliberately matches normals under Godot's convention.
func surface(sample:Callable,res_u:int,res_v:int,mat:Material,parent:Node3D,
		flip:=false)->MeshInstance3D:
	var surf:=SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in res_u+1:
		for k in res_v+1:
			var u:=float(j)/res_u
			var v:=float(k)/res_v
			var p:Vector3=sample.call(u,v)
			var dp:Vector3=sample.call(minf(1.,u+.001),v)-sample.call(maxf(0.,u-.001),v)
			var dq:Vector3=sample.call(u,minf(1.,v+.001))-sample.call(u,maxf(0.,v-.001))
			var normal:=dq.cross(dp).normalized()
			if flip:normal=-normal
			if normal.length_squared()<.1:normal=Vector3.UP
			surf.set_normal(normal)
			surf.set_uv(Vector2(v,u))
			surf.add_vertex(p)
	for j in res_u:
		for k in res_v:
			var a:=j*(res_v+1)+k
			var b:=a+res_v+1
			var order:=[a,b,b+1,a,b+1,a+1] if not flip else [a,b+1,b,a,a+1,b+1]
			for i in order:surf.add_index(i)
	surf.generate_tangents()
	return car.mesh_piece(surf.commit(),mat,Vector3.ZERO,parent)


func band(u0:float,u1:float,v0:float,v1:float,mat:Material)->void:
	var sample:=func(u:float,v:float):return canopy_point(lerpf(u0,u1,u),lerpf(v0,v1,v))
	surface(sample,18,15,mat,car,true)


func rod(path:Array,r:float,m:Material,parent:Node3D)->void:
	# Continuous tube with averaged tangents, capped by its fitting.
	var sample:=func(u:float,v:float):
		var k:=clampf(u,0.,1.)*(path.size()-1)
		var i:=mini(floori(k),path.size()-2)
		var t:=k-i
		var p:Vector3=path[i].lerp(path[i+1],t)
		var direction:Vector3=(path[mini(path.size()-1,i+2)]-path[maxi(0,i-1)]).normalized()
		var axis:=direction.cross(Vector3.UP)
		if axis.length_squared()<.01:axis=direction.cross(Vector3.RIGHT)
		axis=axis.normalized()
		return p+(axis.rotated(direction,v*TAU))*r
	surface(sample,mini(64,(path.size()-1)*3),8,m,parent,false)


# Consolidate stationary detail meshes by material. A complete wheel
# remains its own moving node; windows remain independent for transparency
# sorting. No extra nodes/draw calls per individual bolt at city distance.
func batch_materials(parent:Node3D,skip: Array) -> void:
	var groups := {}
	for child in parent.get_children():
		if not child is MeshInstance3D or not child.mesh or child.material_override in skip:
			continue
		if child.name=="SculptedBody":
			continue
		var mat:Material=child.material_override
		if not groups.has(mat):groups[mat]=[]
		groups[mat].append(child)
	for mat in groups:
		var parts: Array=groups[mat]
		if parts.size()<2:continue
		var surf:=SurfaceTool.new()
		surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for node in parts:
			for i in node.mesh.get_surface_count():
				surf.append_from(node.mesh,i,node.transform)
		var merged: ArrayMesh=surf.commit()
		if merged==null or merged.get_surface_count()==0:
			continue
		car.mesh_piece(merged,mat,Vector3.ZERO,parent)
		for node in parts:
			parent.remove_child(node)
			node.free()


func wheel_model(pivot:Node3D,s:float)->void:
	var tyre_sections:= [
		Vector2(-.155,.271),Vector2(-.165,.343),Vector2(-.146,.398),
		Vector2(-.104,.430),Vector2(-.063,.438),Vector2(.066,.438),
		Vector2(.105,.430),Vector2(.145,.396),Vector2(.163,.346),Vector2(.145,.273)]
	var tyre_sample:=func(u:float,v:float):
		var angle:=u*TAU
		var k:=v*(tyre_sections.size()-1)
		var i:=mini(floori(k),tyre_sections.size()-2)
		var prof:Vector2=tyre_sections[i].lerp(tyre_sections[i+1],k-i)
		var groove:=.0023*smoothstep(.63,.90,absf(sin(angle*43.+prof.x*25.)))*smoothstep(.411,.437,prof.y)
		return Vector3(prof.x,cos(angle)*(prof.y-groove),sin(angle)*(prof.y-groove))
	surface(tyre_sample,64 if OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch") else 96,18,car.rubber,pivot,true)
	# Machined alloy concave rim, rotor and structural spokes.
	var circles:=[Vector2(.158,.272),Vector2(.182,.279),Vector2(.180,.329),
		Vector2(.162,.336),Vector2(.146,.324),Vector2(.142,.303),Vector2(.094,.284)]
	var rim_sample:=func(u:float,v:float):
		var a:=u*TAU
		var k:=v*(circles.size()-1)
		var i:=mini(floori(k),circles.size()-2)
		var p:Vector2=circles[i].lerp(circles[i+1],k-i)
		return Vector3(s*p.x,cos(a)*p.y,sin(a)*p.y)
	surface(rim_sample,48,12,car.metal,pivot,s<0)
	var disc:=CylinderMesh.new()
	disc.top_radius=.278
	disc.bottom_radius=.278
	disc.height=.042
	disc.radial_segments=48
	var m:MeshInstance3D=car.mesh_piece(disc,rotor,Vector3(s*.075,0,0),pivot)
	m.rotation.z=PI*.5
	var hub:=CylinderMesh.new()
	hub.top_radius=.087
	hub.bottom_radius=.087
	hub.height=.060
	hub.radial_segments=32
	m=car.mesh_piece(hub,car.metal,Vector3(s*.145,0,0),pivot)
	m.rotation.z=PI*.5
	for k in 10:
		var angle:=k*TAU/10.
		var spoke:=box(Vector3(s*.137,.171*cos(angle),.171*sin(angle)),Vector3(.043,.25,.040),car.metal,pivot)
		spoke.rotation.x=angle+.12
		if k%2==0:
			var bolt:=CylinderMesh.new()
			bolt.top_radius=.0115
			bolt.bottom_radius=.0115
			bolt.height=.018
			bolt.radial_segments=6
			var cap:MeshInstance3D=car.mesh_piece(bolt,trim,Vector3(s*.179,.062*cos(angle),.062*sin(angle)),pivot)
			cap.rotation.z=PI*.5
	batch_materials(pivot,[])


# Extract matching paint patches from the original smooth 100 x 60 skin.
# Do not leave a closed side under the moving door or a painted shelf in
# the cockpit. Vertices on shared seam lines keep their original normals.
func _cut_doors(shell: MeshInstance3D):
	var arrays := shell.mesh.surface_get_arrays(0)
	var source: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for j in 100:
		for k in 60:
			if j>=36 and j<62 and ((k>=8 and k<21) or (k>=39 and k<52)): continue
			if j>=40 and j<62 and (k<8 or k>=52): continue
			var off := (j*60+k)*6
			keep.append_array(source.slice(off,off+6))
	arrays[Mesh.ARRAY_INDEX] = keep
	var fixed := ArrayMesh.new()
	fixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	shell.mesh = fixed
	for side: int in [-1,1]:
		var root := Node3D.new()
		root.name = "DriverDoor" if side<0 else "PassengerDoor"
		root.position = Vector3(.928*side,.685,body_point(.36,.25).z)
		car.add_child(root)
		car.leaves[side] = root
		var door := Node3D.new()
		root.add_child(door)
		door.position = -root.position
		var moving := preload("res://native/transport/carriage.gd")._body(root,"DoorVolume")
		preload("res://native/transport/carriage.gd")._box(moving,Vector3(-side*.067,.191,.566),Vector3(.18,.84,1.15))
		var v0 := (8. if side>0 else 39.)/60.
		var skin := func(u: float,v: float): return body_point(.36+.26*u,v0+13.*v/60.)
		surface(skin,26,13,car.paint,door,true)
		var glass := func(u: float,v: float): return canopy_point(.325+.375*u,(0. if side<0 else .76)+v*.24)
		surface(glass,18,15,car.glass,door,true)
		var inner := Vector3(.73*side,.677,-.016)
		box(inner,Vector3(.096,.467,1.132),interior,door)
		oval(inner+Vector3(-.062*side,.029,.028),Vector3(.139,.085,.51),seats,door)
		rod([inner+Vector3(-.066*side,.142,-.15),inner+Vector3(-.077*side,.147,.017)],.019,car.metal,door)
		for j in [0,26]:
			var seam := []
			for k in 14: seam.append(skin.call(j/26.,k/13.))
			rod(seam,.008,trim,door)
		var sill := []
		var welt := []
		for j in 27:
			sill.append(skin.call(j/26.,1. if side>0 else 0.))
			welt.append(skin.call(j/26.,0. if side>0 else 1.))
		rod(sill,.013,trim,door)
		rod(welt,.019,trim,door)
		# Side return at the rocker and the upper glass gasket.
		for edge in [0.,1.]:
			var lip := func(u: float,v: float): return skin.call(u,edge).lerp(Vector3(side*.724,.903 if (edge==0.)==(side>0) else .442,lerpf(sill[0].z,sill[-1].z,u)),v)
			surface(lip,26,1,trim,door,edge==1.)
		# Close each return against the inner trim. The fixed sill stays
		# attached to the floor when the door opens away from the driver.
		for end in [0.,1.]:
			var cap := func(u: float,v: float):
				var lower: Vector3 = skin.call(end,1.-u if side<0 else u)
				return lower.lerp(Vector3(side*.724,lerpf(.903,.442,u),lower.z),v)
			surface(cap,13,1,trim,door,(end==0.)==(side>0))
		box(Vector3(side*.728,.372,-.06),Vector3(.182,.117,1.193),trim,car)
		for z in [-.652,.549]:
			box(Vector3(side*.722,.657,z),Vector3(.101,.59,.052),trim,car)
		# Security post on the side glass. Attached to the leaf, not the frame.
		var post := []
		for k in 13: post.append(glass.call(.968,k/12.))
		rod(post,.012,trim,door)


func build(vehicle:Node3D)->void:
	car=vehicle
	car.material(trim,Color("182126"),.42,.14)
	car.material(interior,Color("352d26"),.76,.06)
	seats.shader = preload("res://native/transport/cloth.gdshader")
	for map in ["diff","nor_gl","arm"]:
		seats.set_shader_parameter(map,load("res://assets/interior_world/"+map+".jpg"))
	car.material(lens,Color("607685"),.15,.38)
	car.material(rotor,Color("444952"),.53,.61)
	car.material(plate,Color("d7d3c2"),.48,.08)
	# Main body, central closed lower floor, curved end faces.
	var shell:=surface(body_point,100,60,car.paint,car,true)
	shell.name="SculptedBody"
	_cut_doors(shell)
	box(Vector3(0,.305,0),Vector3(1.35,.13,3.96),trim,car)
	for flank in [-1.,1.]:
		# Pedestal and inset runners support the bucket seat above the new footwell.
		box(Vector3(.367*flank,.523,.122),Vector3(.394,.315,.456),trim,car)
		for rail in [-.139,.139]:
			box(Vector3(.367*flank+rail,.711,.121),Vector3(.049,.093,.521),car.metal,car)
	for end in [-.481,.544]:
		box(Vector3(0,.64,end),Vector3(1.424,.572,.051),interior,car)
	for side in [0,1]:
		var endpoint:=float(side)
		var center:=Vector3(0,.61,STATIONS[0].x if side==0 else STATIONS[-1].x)
		var cap:=func(u:float,v:float):return center.lerp(body_point(endpoint,v),u)
		surface(cap,7,60,car.paint,car,side==0)
	# Cabin partition: painted roof down the spine, separate windshield,
	# rear windshield and left/right transparent door glass panes.
	band(0.,.325,0.,1.,car.glass)
	band(.325,.70,.24,.76,car.paint)
	band(.70,1.,0.,1.,car.glass)
	for border in [0.,.325,.70,1.]:
		var arc_path: Array=[]
		for j in 33:
			arc_path.append(canopy_point(border,j/32.)+Vector3(0,.004,0))
		rod(arc_path,.014,trim,car)
	for edge in [0.,1.]:
		var path:Array=[]
		for segment in [Vector2(0,.325),Vector2(.325,.7),Vector2(.7,1.)]:
			path.clear()
			for j in 10: path.append(canopy_point(lerpf(segment.x,segment.y,j/9.),edge)+Vector3(0,.007,0))
			var side := -1 if edge==0. else 1
			rod(path,.022,trim,car.leaves[side].get_child(0) if segment.x>.3 and segment.x<.4 else car)
	for edge in [.24,.76]:
		var path:Array=[]
		for j in 17:path.append(canopy_point(lerpf(.325,.70,j/16.),edge)+Vector3(0,.006,0))
		rod(path,.018,car.paint,car)
	for s in [-1,1]:
		# Upholstered seats and headrests with rounded volumes.
		oval(Vector3(s*.37,.83,.11),Vector3(.48,.19,.57),seats,car)
		var back:=oval(Vector3(s*.37,1.06,.37),Vector3(.48,.54,.22),seats,car)
		back.rotation.x=-.18
		for edge in [-1.,1.]:
			var x: float = .37*s+.193*edge
			var rib := oval(Vector3(x,1.06,.288),Vector3(.11,.496,.18),interior,car,12,7)
			rib.rotation.x = -.18
			oval(Vector3(x,.874,.094),Vector3(.116,.141,.47),interior,car,12,7)
			rod([Vector3(x,1.245,.233),Vector3(x,1.063,.197),Vector3(x,.881,.187)],.0045,trim,car)
			rod([Vector3(.37*s+edge*.066,1.178,.38),Vector3(.37*s+edge*.066,1.302,.402)],.008,car.metal,car)
		oval(Vector3(s*.37,1.28,.40),Vector3(.23,.20,.17),interior,car)
		oval(Vector3(s*.65,.945,-.42),Vector3(.18,.21,.41),interior,car)
		var door: Node3D = car.leaves[s].get_child(0)
		oval(Vector3(s*.969,.805,.25),Vector3(.020,.041,.18),trim,door)
		oval(Vector3(s*.99,.803,.25),Vector3(.023,.019,.135),car.metal,door)
		# Curved aerodynamic side mirror.
		oval(Vector3(s*.877,1.012,-.54),Vector3(.18,.068,.12),trim,door)
		oval(Vector3(s*1.028,1.032,-.54),Vector3(.23,.14,.19),car.paint,door)
		oval(Vector3(s*1.04,1.036,-.447),Vector3(.175,.096,.013),lens,door)
		batch_materials(door,[car.glass])
		for z in WHEEL_Z:
			var rimpath:Array=[]
			for j in 25:
				var a:=PI*j/24.
				var x:float=s*section(STATIONS,z+.505*cos(a)).y
				rimpath.append(Vector3(x*.988,.44+.493*sin(a),z+.505*cos(a)))
			rod(rimpath,.021,trim,car)
			var pivot:=Node3D.new()
			pivot.position=Vector3(s*.905,.445,z)
			car.add_child(pivot)
			wheel_model(pivot,float(s))
			car.wheels.append(pivot)
		# Light capsules follow the bonnet shoulder and wrap around corners.
		var front:Array=[Vector3(s*.34,.789,-2.177),Vector3(s*.61,.811,-2.136),
			Vector3(s*.79,.834,-2.029),Vector3(s*.90,.848,-1.88)]
		# Offset the lenses along the shoulder normal. Previously both
		# emission strips were enclosed by the larger opaque gasket.
		rod(front,.049,trim,car)
		var lamp := []
		var optic := []
		for k in front.size():
			var out := Vector3(s*k*.258,.21,-1.+.198*k).normalized()
			optic.append(front[k]+out*.042)
			lamp.append(front[k]+out*.066)
		rod(optic,.031,lens,car)
		rod(lamp,.013,car.light_material,car)
		for k in 2:
			var centre := Vector3(s*(.448+k*.139),.758,-2.208+.021*k)
			var ring := []
			for j in 17:
				var angle := TAU*j/16.
				ring.append(centre+Vector3(.05*cos(angle),.042*sin(angle),0))
			rod(ring,.008,car.metal,car)
			oval(centre,Vector3(.094,.083,.052),lens,car,12,7)
			oval(centre+Vector3.FORWARD*.023,Vector3(.051,.043,.018),car.light_material,car,10,6)
		var seam := []
		for j in 21:
			var ratio := j/20.
			seam.append(body_point(lerpf(.033,.294,ratio),fposmod(s*(.093+.018*ratio),1.))+Vector3.UP*.001)
		rod(seam,.004,trim,car)
		var rear:Array=[Vector3(s*.24,.781,2.153),Vector3(s*.58,.812,2.117),
			Vector3(s*.78,.845,2.011),Vector3(s*.88,.859,1.964)]
		rod(rear,.047,trim,car)
		for j in rear.size(): rear[j] += Vector3(s*j*.19,.16,1.-j*.21).normalized()*.052
		rod(rear,.018,car.tail_material,car)
		var l:=OmniLight3D.new()
		car.add_child(l)
		l.position=Vector3(s*.69,.78,-2.05)
		l.light_color=Color("d0deff")
		l.omni_range=5.
		l.light_energy=.52
		l.shadow_enabled=false
		l.visible=false
		car.head.append(l)
	# Dash, steering rim, center console remain visible through glazing.
	oval(Vector3(0,1.006,-.66),Vector3(1.35,.18,.45),interior,car)
	oval(Vector3(0,.86,-.02),Vector3(.18,.18,.70),interior,car)
	# Ribbed pedal pads swing about the hanging arms. Slats, surrounds
	# and control rings are folded into the existing static trim batches.
	for x: float in [-.41,-.258]:
		var pedal := Node3D.new()
		car.add_child(pedal)
		car.pedals.append(pedal)
		pedal.position = Vector3(x,.755,-.437)
		rod([Vector3.ZERO,Vector3(0,-.128,.046)],.009,car.metal,pedal)
		var width := .094 if x<-.3 else .055
		box(Vector3(0,-.145,.053),Vector3(width,.08,.014),car.rubber,pedal)
		for rib in 4:
			box(Vector3(0,-.171+rib*.018,.062),Vector3(width*.88,.006,.004),rotor,pedal)
		batch_materials(pedal,[])
	for vent: float in [-.557,-.075,.075,.47]:
		var depth := -.432-absf(vent)*.153
		box(Vector3(vent,1.025,depth),Vector3(.129,.059,.036),trim,car)
		for slat in 4:
			box(Vector3(vent,1.004+slat*.0135,depth+.02),Vector3(.118,.005,.009),rotor,car)
	var wheel:=TorusMesh.new()
	wheel.outer_radius=.158
	wheel.inner_radius=.125
	wheel.rings=40
	wheel.ring_segments=12
	car.add_child(car.column)
	car.column.position = Vector3(-.35,1.075,-.452)
	car.column.rotation.x = -.266
	var steering: MeshInstance3D = car.mesh_piece(wheel,trim,Vector3.ZERO,car.column)
	steering.rotation.x = PI*.5
	for j in [-1,0,1]:
		var v := Vector3(.136*j,-.127 if j==0 else -.012,0.)
		rod([Vector3.ZERO,v],.012,trim,car.column)
		rod([v*.43,v*.92],.006,car.metal,car.column)
	oval(Vector3.ZERO,Vector3(.12,.10,.062),interior,car.column)
	batch_materials(car.column,[])
	var pod := Vector3(-.35,1.119,-.586)
	oval(pod,Vector3(.206,.174,.068),trim,car)
	for j in 21:
		var axis := Vector3.UP.rotated(Vector3.BACK,2.18-4.36*j/20.)
		var at := pod+Vector3.BACK*.039
		rod([at+axis*(.048 if j%5==0 else .055),at+axis*.063],.0017,car.light_material,car)
	car.add_child(car.gauge)
	car.gauge.position = pod+Vector3.BACK*.043
	rod([Vector3.DOWN*.009,Vector3.UP*.052],.003,car.tail_material,car.gauge)
	# Hinge in the windshield plane so the sweep clears the dashboard.
	for side in [-1.,1.]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side*.317+.153,1.068,-.916)
		hinge.rotation.x = .766
		car.add_child(hinge)
		var blade := Node3D.new()
		hinge.add_child(blade)
		car.blades.append(blade)
		rod([Vector3.ZERO,Vector3(-.175,.066,0.)],.009,trim,blade)
		rod([Vector3(-.427,.056,0.),Vector3(.077,.072,0.)],.011,trim,blade)
		batch_materials(blade,[])
	var grille:=box(Vector3(0,.53,-2.207),Vector3(.91,.19,.025),trim,car)
	grille.rotation.x=-.06
	for k in 7:rod([Vector3(-.41,.458+k*.023,-2.225),Vector3(.41,.458+k*.023,-2.225)],.007,car.metal,car)
	box(Vector3(0,.671,2.198),Vector3(.51,.112,.022),plate,car)
	box(Vector3(0,.654,-2.227),Vector3(.46,.103,.023),plate,car)
	var letters:=Label3D.new()
	letters.text="PACIFIC"
	letters.position=Vector3(0,.672,2.214)
	letters.font_size=32
	letters.pixel_size=.00118
	letters.modulate=Color("35444a")
	letters.outline_size=0
	letters.rotation.y=0.
	car.add_child(letters)
	batch_materials(car,[car.glass])


# Static winter street variant. Reuses the exact original body curves, omits
# cabin interior behind opaque glass, and reduces tessellation for five props.
func build_parked(vehicle: Node3D, axle: Node3D = null, winter_rim: Mesh = null) -> void:
	car = vehicle
	car.material(trim, Color("202b31"), .66, .15)
	surface(body_point, 42, 28, car.paint, car, true)
	for side in [0, 1]:
		var endpoint := float(side)
		var center := Vector3(0, .61, STATIONS[0].x if side == 0 else STATIONS[-1].x)
		var cap := func(u: float, v: float): return center.lerp(body_point(endpoint, v), u)
		# Flat end cap. Preserve the contour without subdividing its radius.
		surface(cap, 1, 28, car.paint, car, side == 0)
	for patch in [[0., .325, 0., 1., car.glass], [.325, .70, 0., .24, car.glass],
			[.325, .70, .24, .76, car.paint], [.325, .70, .76, 1., car.glass],
			[.70, 1., 0., 1., car.glass]]:
		var sample := func(u: float, v: float):
			return canopy_point(lerpf(patch[0], patch[1], u), lerpf(patch[2], patch[3], v))
		surface(sample, 10, 10, patch[4], car, true)
	# Thin rounded snow cap lies above the roof; it does not cover the glazing.
	var roof_snow := func(u: float, v: float):
		var p := canopy_point(lerpf(.35, .67, u), lerpf(.26, .74, v))
		p.y += .013 + .038 * sin(u * PI) * sin(v * PI)
		return p
	surface(roof_snow, 7 if winter_rim else 14, 6 if winter_rim else 12, car.snow, car, true)
	var hood_snow := func(u: float, v: float):
		var p := body_point(lerpf(.08, .23, u), fposmod(lerpf(-.095, .095, v), 1.0))
		p.y += .012 + .024 * sin(u * PI) * sin(v * PI)
		return p
	surface(hood_snow, 7 if winter_rim else 12, 5 if winter_rim else 10, car.snow, car, true)
	for s in [-1, 1]:
		var wheel_parent := axle if axle else vehicle
		var y := 0. if axle else .442
		for z in ([0.] if axle else WHEEL_Z):
			if winter_rim:
				var fitted := car.mesh_piece(winter_rim, car.rubber, Vector3(s*.904,y,z), wheel_parent) as MeshInstance3D
				if s<0: fitted.rotation.y = PI
				continue
			var tyre := CylinderMesh.new()
			tyre.top_radius = .438
			tyre.bottom_radius = .438
			tyre.height = .30
			tyre.radial_segments = 24
			tyre.rings = 0
			var wheel: MeshInstance3D = car.mesh_piece(tyre, car.rubber, Vector3(s * .904, y, z), wheel_parent)
			wheel.rotation.z = PI * .5
			var rim := CylinderMesh.new()
			rim.top_radius = .29
			rim.bottom_radius = .29
			rim.height = .04
			rim.radial_segments = 24
			rim.rings = 0
			var hub: MeshInstance3D = car.mesh_piece(rim, car.metal, Vector3(s * 1.061, y, z), wheel_parent)
			hub.rotation.z = PI * .5
			for k in 5:
				var angle := k * TAU / 5.
				var spoke := box(Vector3(s * 1.086, y + .14 * cos(angle), z + .14 * sin(angle)), Vector3(.016, .22, .046), trim, wheel_parent)
				spoke.rotation.x = angle
		# Mirrors and two pairs of inset lamp lenses.
		oval(Vector3(s * .99, 1.08, -.68), Vector3(.23, .12, .18), car.paint, car, 12, 6)
		box(Vector3(s * .63, .79, -2.12), Vector3(.43, .085, .075), car.light_material, car)
		box(Vector3(s * .62, .78, 2.10), Vector3(.42, .10, .085), car.tail_material, car)
		box(Vector3(s * .97, .80, .22), Vector3(.035, .036, .15), trim, car)
	box(Vector3(0, .53, -2.205), Vector3(.9, .15, .025), trim, car)
	box(Vector3(0, .65, 2.19), Vector3(.46, .09, .025), car.metal, car)
