extends RefCounted
## Five constrained links drive the original scarf pattern. No simulation nodes or timers.
const COUNT:=5
const LINK:=.136
var joints:=PackedVector3Array()
var strip:Skeleton3D
var angle:=PackedVector2Array()
var spin:=PackedVector2Array()
var phase:=0.
var roots:=[]
var tips:=[]
var mount:=Vector3(-.058,.486,.146)

static func stitch(chest:Node3D,skin:Material):
	var chain:=Skeleton3D.new()
	chain.name="ScarfV1"
	chest.add_child(chain)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in COUNT+1:
		chain.add_bone("Fold"+str(j))
		chain.set_bone_rest(j,Transform3D(Basis.IDENTITY,Vector3.DOWN*LINK*j))
		for x in 7:
			var u:=x/6.
			var point:=Vector3((u-.5)*.139,-LINK*j,.012*sin(u*11.+j))
			if j==COUNT: point.y+=.014*(x%3)
			st.set_bones(PackedInt32Array([j,0,0,0]))
			st.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
			st.set_color(Color(.45,.39,.31,.93) if j==COUNT-1 else Color(.41,.16,.115,.93))
			st.set_uv(Vector2(u,float(j)/COUNT))
			st.add_vertex(point)
	for y in COUNT:
		for x in 6:
			var at:=y*7+x
			for idx in [0,1,8,0,8,7]: st.add_index(at+idx)
	st.generate_normals()
	var item:=MeshInstance3D.new()
	item.mesh=st.commit()
	item.skeleton=^".."
	item.skin=chain.create_skin_from_rest_transforms()
	item.material_override=skin
	item.custom_aabb=AABB(Vector3(-.88,-.42,-.2),Vector3(1.7,1.3,1.35))
	item.visibility_range_end=43.
	chain.add_child(item)
	chain.reset_bone_poses()

func bind(hero):
	strip=hero.chest.get_node_or_null("ScarfV1")
	roots=hero.frames
	tips=hero.tips
	reset()

func reset():
	phase=0.
	joints.resize(COUNT+1)
	angle.resize(COUNT)
	spin.resize(COUNT)
	spin.fill(Vector2.ZERO)
	angle.fill(Vector2(.42,-.16))

func apply(hero,drive,s:Dictionary,dt:float,distance:float):
	var attack:float={"takeoff":.44,"deploy":.24,"climb":.14,"brake":.67,"dive":-.43,"glide":-.085,
		"bank":.056,"landing":.48,"burst":-.28,"fold":.16}.get(drive.wing,0.)
	var opening:float=drive.opening
	var speed:float=s.velocity.length()
	var lean:=clampf(drive.turn*.9,-.52,.52)
	phase=fposmod(phase+dt*(2.6+minf(speed*.042,2.)),TAU)
	for i in mini(2,roots.size()):
		var side:=-1. if i==0 else 1.
		var frame:Node3D=roots[i]
		if not is_instance_valid(frame): continue
		frame.visible=opening>.022
		frame.scale=Vector3.ONE*lerpf(.13,1.,opening)
		var flutter:=sin(phase)*(.08 if speed<18. else .026)
		frame.rotation=Vector3(attack*opening,-side*lerpf(.55,.14+flutter,opening),
			side*lerpf(-.27,.14+flutter,opening)+lean*.68*opening)
		if i<tips.size() and is_instance_valid(tips[i]):
			tips[i].rotation.z=side*lerpf(-1.38,-.16+attack*.52+flutter*1.3,opening)
	if distance>43. or not strip: return
	var local:Vector3=hero.global_basis.inverse()*(s.get("wind",Vector3.ZERO)-s.velocity)
	var point:=mount
	var last:=Vector2(.53,-.19)
	for i in COUNT+1:
		joints[i]=point
		strip.set_bone_pose_position(i,point)
		if i==COUNT: break
		var trail:=clampf(.34+local.z*.026-local.y*.008,.12,1.06)
		var crosswind:=clampf(-.23+.024*local.x+.061*sin(phase-i*.71),-.6,.36)
		var desired:=Vector2(trail,crosswind)
		var n:=maxi(1,ceili(dt*90.))
		var h:=dt/n
		for j in n:
			spin[i]+=((desired-angle[i])*96.-spin[i]*15.)*h
			angle[i]+=spin[i]*h
			angle[i]=last+(angle[i]-last).limit_length(.29)
		last=angle[i]
		var d:=Vector3(sin(last.y),-cos(last.x),sin(last.x)).normalized()
		# Keep the first folds outside the jacket and behind the pack.
		d.z=maxf(d.z,(.292-point.z)/LINK if i==1 else .095)
		d=d.normalized()
		strip.set_bone_pose_rotation(i,Quaternion(Vector3.DOWN,d))
		point+=LINK*d
	strip.set_bone_pose_rotation(COUNT,strip.get_bone_pose_rotation(COUNT-1))
