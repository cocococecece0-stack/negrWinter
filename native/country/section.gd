extends RefCounted
## CPU-only builder. No Resource or SceneTree access in worker jobs.
const G=preload("geo.gd")
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var codes:=PackedColorArray()
var uv:=PackedVector2Array()
var indices:=PackedInt32Array()
var solid:=PackedInt32Array()
var base:=Vector3.ZERO
var step:=5
var roots:=PackedVector3Array()
var stems:=PackedVector4Array()
var reeds:Array[Vector3]=[]

var points:=PackedVector3Array()

func add(v:Vector3,n:Vector3,t:Vector2,code:int):
	vertices.append(v-base)
	normals.append(n)
	uv.append(t)
	codes.append(Color(code*.1,clampf((7300.-v.z)*.0018+v.y*.006,0.,1.),0))

func join(a:int,b:int,c:int,d:int,collision:bool):
	indices.append_array(PackedInt32Array([a,b,c,c,b,d]))
	if collision and step==5: solid.append_array(PackedInt32Array([a,b,c,c,b,d]))

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,code:int,collision:=false,s:=0.,width:=0.):
	var n:=(c-a).cross(b-a).normalized()
	var w:=width if width else a.distance_to(b)
	var l:=s+a.distance_to(c)
	var i:=vertices.size()
	add(a,n,Vector2(0,s),code)
	add(b,n,Vector2(w,s),code)
	add(c,n,Vector2(0,l),code)
	add(d,n,Vector2(w,l),code)
	join(i,i+1,i+2,i+3,collision)

func terrain(x:int,z:int):
	var start:=vertices.size()
	var count:=50/step
	var row:=count+1
	for j in row:
		for i in row:
			var u:=x+i*step
			var v:=z+j*step
			var h:=G.sample(u,v)
			var normal:=Vector3(G.sample(u-5,v)-G.sample(u+5,v),10,G.sample(u,v-5)-G.sample(u,v+5)).normalized()
			add(Vector3(u,h,v),normal,Vector2(u,v),0)

			if i>0 and j>0:
				var at:=vertices.size()-1
				join(at-row-1,at-row,at-1,at,true)
	# Drop a short rock skirt at each coarse border. No extra colliders.
	if step>5:
		for side in 4:
			for r in count:
				var i:int=start+[0,count,row*count,0][side]+r*(1 if side%2==0 else row)
				var a:=vertices[i]+base
				var b:=vertices[i+(1 if side%2==0 else row)]+base
				quad(a,b,a-Vector3.UP*18,b-Vector3.UP*18,4)

func post(p:Vector3,side:Vector3,h:float,w:float,code:int):
	var up:=Vector3.UP*h
	var u:=side*w*.5
	var v:=side.cross(Vector3.UP)*w*.5
	for i in 4:
		quad(p-u-v,p+u-v,p-u-v+up,p+u-v+up,code,true)
		var tmp:=u
		u=v
		v=-tmp
	quad(p-u-v+up,p+u-v+up,p-u+v+up,p+u+v+up,code)

func section(id:int,i:int):
	var path:=G.tracks[id]
	var a:=path[i]
	var b:=path[i+1]
	var w:=G.widths[id]*.5
	var u:=(a-path[maxi(0,i-1)]+b-a).cross(Vector3.UP).normalized()*-1.
	var v:=(path[mini(path.size()-1,i+2)]-a).cross(Vector3.UP).normalized()*-1.
	var rail:=id>=11
	var bridge:=G.bridges[id][i]!=0
	var lift:=Vector3.UP*(.025 if id>4 else .0)
	# Endpoints meet the -9 cm city footway with no step over a tyre.
	a+=lift
	b+=lift
	quad(a-u*w,a+u*w,b-v*w,b+v*w,2 if rail else (1 if id<=4 else 3),true,i*5.,12. if id<=4 else 2.*w)
	if step>=25: return
	var apron:=Vector3.DOWN*(.88 if bridge else .36)
	for direction in [-1.,1.]:
		var p:Vector3=a+u*w*direction
		var q:Vector3=b+v*w*direction
		quad(p,p+apron,q,q+apron,4)
		if bridge:
			var edge:=Vector3.UP*.8
			quad(p+edge,p+edge+Vector3.UP*.19,q+edge,q+edge+Vector3.UP*.19,5)
			if step==5:
				# Solid parapet, visually open between posts.
				post(p,u,1.,.14,5)
				var wall:=PackedVector3Array([p,q,q+edge,p,q+edge,p+edge])
				for pt in wall: points.append(pt-base)
		if rail:
			var r:Vector3=u*direction*.7175
			var t:Vector3=v*direction*.7175
			quad(a+r,a+r+Vector3.UP*.15,b+t,b+t+Vector3.UP*.15,5)
			quad(a+r+Vector3.UP*.15,a+r+Vector3.UP*.15+u*.076,b+t+Vector3.UP*.15,b+t+Vector3.UP*.15+v*.076,5)
	if bridge:
		quad(a+u*w+apron,a-u*w+apron,b+v*w+apron,b-v*w+apron,4)
		if i%7==0 and not (id==11 and absf(a.x+2000.)<13.):
			var foot:=G.height(G.xz(a))-2.
			if a.y-foot>1.5:
				for hand in [-.54,.54]:
					post(Vector3(a.x,foot,a.z)+u*w*float(hand),u,a.y-foot-.6,1.38,4)

func build(k:Vector2i,lod:int):
	var p:=G.origin(k)
	base=Vector3(p.x,0,p.y)
	step=lod
	for j in 4:
		for i in 4:
			var origin:=Vector2(p.x+i*50,p.y+j*50)
			var mid:=origin+Vector2.ONE*25.
			if not G.WORLD.has_point(mid) or G.inside(mid)>=0: continue
			terrain(int(origin.x),int(origin.y))
	for e:Vector2i in G.bins.get(k,[]): section(e.x,e.y)
	for index in solid: points.append(vertices[index])
	preload("woodland.gd").sow(self,k)


func create(material:Material) -> Node3D:
	var root:=StaticBody3D.new()
	root.position=base
	if not vertices.is_empty():
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_COLOR]=codes
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_INDEX]=indices
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var instance:=MeshInstance3D.new()
		instance.mesh=mesh
		instance.material_override=material
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	if not points.is_empty():
		var collision:=CollisionShape3D.new()
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(points)
		collision.shape=shape
		root.add_child(collision)
	return root
