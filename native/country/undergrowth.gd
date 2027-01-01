extends RefCounted
## All local placements are pure functions of world coordinates. Worker jobs
## record poses, never load a resource or access the rendering server.
const G=preload("geo.gd")
enum { ROCK, SHARD, CLIFF, STUMP, REED, FERN, GRASS, BUSH, DISTANT }
const SCANS=["rock_moss_set_01","rock_moss_set_01","namaqualand_cliff_02","tree_stump_01","grass_medium_01","fern_02","grass_medium_01","shrub","namaqualand_cliff_02"]
const PARTS=["erratic","shard","tor","snag","rush","bracken","bent","shrub","tor_far"]
const HEIGHT=[1.22,1.22,7.16,.56,.32,.28,.082,1.23,7.16]
const RANGES=[170.,121.,112.,70.,74.,43.,37.,111.,710.]
const FOLDER="res://assets/country/field/"
var views:=[]
var collision:={}
var bank:={}
var visible:=0

func init(parent:Node3D):
	for id in PARTS.size():
		var path:String=FOLDER if id!=BUSH else "res://assets/two_city_v5/"
		var scene=load(path+PARTS[id]+".glb").instantiate()
		var node=scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
		var mesh:Mesh=node.mesh
		scene.free()
		var mat:=ShaderMaterial.new()
		var leaf:=id>=REED and id<=BUSH
		mat.shader=preload("rush.gdshader") if leaf else preload("field.gdshader")
		var key:String=path+SCANS[id]
		mat.set_shader_parameter("plate",load(key+("_rgba.png" if id==BUSH else ("_Diffuse.png" if leaf else "_Diffuse.jpg"))))
		mat.set_shader_parameter("relief",load(key+"_nor_gl.jpg"))
		mat.set_shader_parameter("arm",load(key+"_arm.jpg"))
		mat.set_shader_parameter("frost",load("res://assets/north/snow_02_diff.jpg"))
		mat.set_shader_parameter("stem_height",HEIGHT[id])
		var group:=MultiMeshInstance3D.new()
		group.name="Terrain_"+PARTS[id]
		group.material_override=mat
		group.multimesh=MultiMesh.new()
		group.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		group.multimesh.use_custom_data=true
		group.multimesh.mesh=mesh
		if id not in [ROCK,CLIFF,STUMP,BUSH]: group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if id in [ROCK,SHARD,STUMP]: collision[id]=mesh.get_faces()
		if id==DISTANT: collision[CLIFF]=mesh.get_faces()
		group.extra_cull_margin=1.
		views.append(group)
		parent.add_child(group)

func receive(k:Vector2i,section):
	if section.flora.is_empty(): return
	bank[k]=section.flora
	if section.step!=5: return
	# Reuse the exact low-poly silhouettes of large stones in the terrain
	# body's triangle soup. No separate physics nodes for scatter.
	for kind in collision:
		if not section.flora.has(kind): continue
		var entries:Array=section.flora[kind]
		var faces:PackedVector3Array=collision[kind]
		for j in range(0,entries.size(),2):
			var xf:Transform3D=entries[j]
			if kind in [ROCK,SHARD] and xf.basis.y.length()<.84: continue
			xf.origin-=section.base
			section.points.append_array(xf*faces)

func update(q:Vector2):
	if views.is_empty(): return
	visible=0
	var groups:=[]
	for i in PARTS.size(): groups.append([])
	for key:Vector2i in bank:
		var box:=Rect2(G.origin(key),Vector2.ONE*G.SIZE)
		var ds:=q.distance_squared_to(q.clamp(box.position,box.end))
		if ds>710.*710.: continue
		var packed:Dictionary=bank[key]
		for id:int in packed:
			if id!=CLIFF and ds>RANGES[id]*RANGES[id]: continue
			var items:Array=packed[id]
			for j in range(0,items.size(),2):
				var pose:Transform3D=items[j]
				var d2:=q.distance_squared_to(G.xz(pose.origin))
				var slot:=DISTANT if id==CLIFF and d2>112.*112. else id
				if d2>RANGES[slot]*RANGES[slot]: continue
				groups[slot].append(pose)
				groups[slot].append(items[j+1])
	for i in groups.size():
		var batch:MultiMesh=views[i].multimesh
		var count:int=groups[i].size()/2
		visible+=count
		if batch.instance_count<count: batch.instance_count=count+8
		batch.visible_instance_count=count
		for j in count:
			batch.set_instance_transform(j,groups[i][j*2])
			batch.set_instance_custom_data(j,groups[i][j*2+1])

static func deposit(section,id:int,p:Vector2,yaw:float,size:float,env:Color,embed:float,lean:=0.):
	var at:=Vector3(p.x,section.soil(p),p.y)
	var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lean)
	if id==CLIFF:
		# Survey +Z is the outward face and +Y is up. Match its original
		# 45 degree bedding to the fall line. Seat the *centre of the face*
		# against the rendered triangle, not the corner of the scan AABB.
		var width:=.59+.35*fract(p.x*.017+p.y*.071)
		basis=basis.scaled_local(Vector3(width,1.,1.)*size)
		at-=basis*Vector3(0.,3.13,embed)
	else:
		basis=basis.scaled_local(Vector3.ONE*size)
		at.y-=embed*size
	if not section.flora.has(id): section.flora[id]=[]
	section.flora[id].append(Transform3D(basis,at))
	section.flora[id].append(Color(env.r,env.g,fract(p.x*.134+p.y*.27),smoothstep(4410.,5910.,p.x)))

static func fract(x:float) -> float: return x-floorf(x)

static func colony(section,q:Vector2,y:float,slope:Vector2,env:Color,r:float,pad:float,margin:float):
	var shore:=1.-smoothstep(.55,3.1,y-G.SEA)
	var crag:=slope.length()
	var alpine:=smoothstep(4700.,5600.,q.x)
	var angle:=TAU*fract(q.x*.371+q.y*.062)
	var s:=fract(q.x*.121+q.y*.319)
	# Jointed runs of crags. Follow contour, key the rear into the slope.
	if margin>17. and pad>18. and crag>.49 and r<.036+alpine*.046:
		var az:=atan2(-slope.x,-slope.y)
		# Keep elevation and slope coherent on the 25 m terrain as well.
		# Do not place an open overhang on the opposite side of a ridge.
		var step_size:=minf(6.,section.step*.6)
		var downhill:=slope.normalized()*step_size
		var gradient:float=(section.soil(q+downhill)-section.soil(q-downhill))/(2.*step_size)
		if gradient>.21:
			var tilt:=atan(gradient)-PI*.25
			deposit(section,CLIFF,q,az,.62+.69*s,env,.28+.21*s,tilt)
		return
	if section.step>10: return
	# Deliberately break the hard shoulder of the raised causeway. Wet
	# tussocks can reach the pilings but never grow through the deck.
	if section.step==5 and shore>.36 and margin>1.75 and crag<.83:
		for j in 9:
			var spot:=q+Vector2.from_angle(angle+2.4*j)*(1.14+.39*j)
			var h:float=section.soil(spot)
			if h<G.SEA-.30 or h>G.SEA+1.46: continue
			if G.shoulder(spot,h)<1.06 or G.pad(spot)<4.87 or G.inside(spot)>=0: continue
			deposit(section,REED,spot,angle+j*1.71,3.6+1.8*fract(s*.44+.27*j),env,.026)
	if pad<6.: return
	var scree:=clampf(.048+shore*.28+crag*.38+alpine*.18+env.a*.16,0.,.8)
	if margin>2.4 and r<scree:
		var scale:=(.23+s*.69+shore*.32+alpine*.31)*minf(1.,margin*.23)
		if crag<1.2:
			deposit(section,ROCK if r<.6*scree else SHARD,q,angle,scale,env,.38)
			if r<scree*.51: deposit(section,SHARD,q+Vector2.from_angle(angle)*1.3,angle+.78,scale*.48,env,.34)
	if section.step>5 or crag>.69 or margin<1.5 or y<G.SEA-.13: return
	if r>.94 and env.b>.32 and margin>4.: deposit(section,STUMP,q,angle,.84+s,env,.084)
	var skirt:=smoothstep(7.,11.,pad)*(1.-smoothstep(14.,24.,pad))
	var belt:=maxf(skirt,shore*.65)
	if y>G.SEA+.59 and margin>3.1 and env.b+.31*belt>.19 and r<.19+.35*belt:
		deposit(section,BUSH,q,angle,.63+s*1.05,env,.089)
	# Coarse cliff talus breaks down into fans of smaller chips beneath.
	if crag>.21 and margin>4.9 and r<.31 and pad>11.:
		for j in 3:
			var fan:=q-slope.normalized()*float(1+j)+Vector2.from_angle(angle+j*1.71)*.98
			if G.inside(fan)<0: deposit(section,SHARD,fan,angle+j,.26+.27*fract(s+j*.732),env,.38)
	# Windrows of frost-shattered chips below the cut. Never put a rock
	# on the inside of the shoulder. Only sub-collider shards, limited to
	# one asymmetric pair per selected glade on the 5 m tier.
	var roadside:=margin>3.5 and margin<13. and pad>10. and G.margin(q,3)>450.
	if roadside and crag>.073 and r>.64 and r<.8:
		var cross_slope:=slope.orthogonal().normalized()
		for j in 2:
			var flake:=q+cross_slope*(.9+j*.67)
			if G.inside(flake)<0 and G.shoulder(flake,section.soil(flake))>2.6:
				deposit(section,SHARD,flake,angle+.31*j,.21+.18*s-.068*j,env,.43,-.18)
	var damp:=shore>.15 or env.g>.54
	if (damp and r<.78) or r<.49+env.b*.22 or margin<6.:
		var n:=7 if damp else 5
		for j in n:
			var o:=Vector2.from_angle(angle+j*2.4)*(.43+j*.29)
			var spot:=q+o
			if margin<o.length()+.73 or G.inside(spot)>=0: continue
			var f:=fract(s+j*.618)
			if section.soil(spot)<G.SEA-.12: continue
			if roadside and not damp and env.b>.17 and j==2 and env.r<.54:
				# A broad leaf breaks the grass line at the edge of clearings.
				deposit(section,FERN,spot,angle+s,1.47+.57*f,env,.041)
			elif damp and (shore>.1 or f>.55):
				deposit(section,REED,spot,angle+j,1.87+2.41*f,env,.024)
			elif env.b>.3 and f>.53 and env.r<.69:
				deposit(section,FERN,spot,angle+j,.99+1.52*f,env,.027)
			else: deposit(section,GRASS,spot,angle+j,3.32+3.6*f,env,.01)
