extends Node3D
## Cells own the deterministic roots. The renderer owns at most two
## three-tier sets and rebuilds the nearest stem cohort on a 16 m stride.
const G=preload("geo.gd")
const Wood=preload("../vegetation/wood.gd")
const Sedge=preload("../vegetation/sedge.gd")
var plots:={}
var near_batches:=[]
var last:=Vector2.INF
var change:=false
var cover:=0.
var trees:=0
var crown:ShaderMaterial
var materials:=[]
var cards:=[]

static func group(mesh:Mesh,items:Array,limit:float,shadows:=false) -> MultiMeshInstance3D:
	var batch:=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.mesh=mesh
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.instance_count=items.size()
	for i in items.size():
		mm.set_instance_transform(i,items[i])
		mm.set_instance_custom_data(i,Color(i%2,0,0))
	batch.multimesh=mm
	batch.visibility_range_end=limit
	batch.visibility_range_end_margin=4.
	batch.extra_cull_margin=8.
	if not shadows: batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return batch

func _species(f:int):
	var name_part:String=["silver_fir","broadleaf"][f]
	var leaves:=ShaderMaterial.new()
	if f==0:
		leaves.shader=preload("../morozov_fir.gdshader")
		var src:="res://assets/two_city_v5/fir"
		leaves.set_shader_parameter("needles",load(src+".png"))
		leaves.set_shader_parameter("needle_n",load(src+"_nor_gl.jpg"))
		leaves.set_shader_parameter("needle_arm",load(src+"_arm.jpg"))
		preload("res://assets/pbr_library/catalog.gd").bind(leaves,"powder","snow")
		crown=leaves
	else:
		leaves.shader=preload("../aurelia_canopy.gdshader")
		leaves.set_shader_parameter("foliage",load("res://assets/environment/broadleaf_foliage.png"))
	var layers:=[]
	var bark:=Wood.bark(f==0)
	for lod in ["near","far"]:
		var tree=load("res://assets/environment/"+name_part+"_0_"+lod+".glb").instantiate()
		var part=tree if tree is MeshInstance3D else tree.find_children("*","MeshInstance3D",true,false)[0]
		var mesh:Mesh=part.mesh.duplicate()
		mesh.surface_set_material(0,bark)
		mesh.surface_set_material(1,leaves)
		layers.append(mesh)
		tree.free()
	var cut:=QuadMesh.new()
	cut.size=Vector2.ONE*13.4
	var sh:=ShaderMaterial.new()
	sh.shader=preload("crown.gdshader")
	sh.set_shader_parameter("plate",load("res://assets/country/"+name_part+".png"))
	cut.material=sh
	cards.append(sh)
	layers.append(cut)
	materials.append(layers)
	for level in 3:
		var batch:=group(layers[level],[],[84.,230.,1280.][level],level==0)
		near_batches.append(batch)
		add_child(batch)

func plant(k:Vector2i,section,root:Node3D):
	if section.stems.is_empty(): return
	if materials.is_empty():
		for species in 2: _species(species)
	plots[k]=section.stems
	change=true
	if not section.reeds.is_empty():
		Sedge.batch(root,Sedge.Site.WATER if section.base.z>6650 else Sedge.Site.FROST,section.reeds,195.,1.27)

func update_visible(q:Vector2,storm:float):
	if plots.is_empty() and not change: return
	if crown and not is_equal_approx(cover,storm):
		cover=storm
		crown.set_shader_parameter("load_snow",cover)
		cards[0].set_shader_parameter("load_snow",cover)
	if not change and last.distance_to(q)<16.: return
	# Limit the cost while the outer ring fills, even with a slow renderer.
	if change and last.distance_to(q)<8. and Engine.get_physics_frames()%16: return
	last=q
	change=false
	var sets:=[[],[],[],[],[],[]]
	trees=0
	for k:Vector2i in plots:
		for root:Vector4 in plots[k]:
			var at:=Vector3(root.x,root.y,root.z)
			var d2:=q.distance_squared_to(G.xz(at))
			if d2>1080.*1080.: continue
			var tier:=0 if d2<40.*40. else (1 if d2<143.*143. else 2)
			var size:=absf(root.w)
			var pose:=Basis(Vector3.UP,root.x*.65+root.z*.273).scaled_local(Vector3.ONE*size)
			sets[tier+(3 if root.w<0. else 0)].append(Transform3D(pose,at))
			trees+=1
	for j in 6:
		var mm:MultiMesh=near_batches[j].multimesh
		var list:Array=sets[j]
		if list.size()>mm.instance_count: mm.instance_count=list.size()+16
		mm.visible_instance_count=list.size()
		for i in list.size():
			mm.set_instance_transform(i,list[i])
			var pt:Vector3=list[i].origin
			mm.set_instance_custom_data(i,Color(posmod(int(pt.x/5),2),0,0))

static func sow(section,k:Vector2i):
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(k.x,4821,k.y))
	var roads:=[]
	for z in range(-1,2):
		for x in range(-1,2):
			roads.append_array(G.bins.get(k+Vector2i(x,z),[]))
	var managed:=PackedVector2Array()
	for f in [6,7,8,9,10]: managed.append(G.xz(G.tracks[f][-1]))
	for spot in 116:
		var u:=rng.randi_range(0,19)*2+1
		var v:=rng.randi_range(0,19)*2+1
		var size:=rng.randf_range(.64,1.34)
		var dice:=rng.randf()
		var q:=G.origin(k)+Vector2(u,v)*5.
		if G.inside(q)>=0 or not G.WORLD.has_point(q): continue
		var x:=int(q.x)
		var z:=int(q.y)
		var h:=G.sample(x,z)
		if h<G.SEA+.84 or h>276. or absf(G.sample(x+5,z)-G.sample(x-5,z))+absf(G.sample(x,z+5)-G.sample(x,z-5))>7.2: continue
		var cold:=1.-smoothstep(6250,7520,z-1.8*h)
		var canopy:=.46+.29*sin(x*.018+sin(z*.021))+.24*cos(z*.023-x*.01)+.18*sin(x*.08+z*.041)
		if canopy<dice or (z>7120 and dice>.37): continue
		var clear:=true
		for site in managed:
			if q.distance_squared_to(site)<62.*62.: clear=false; break
		if not clear: continue
		for e:Vector2i in roads:
			if G.xz(G.tracks[e.x][e.y]).distance_squared_to(q)<pow(G.widths[e.x]*.5+6.4,2.): clear=false; break
		if not clear: continue
		var local:Vector3=Vector3(x,h-.17,z)-section.base
		if local in section.roots: continue
		section.roots.append(local)
		section.stems.append(Vector4(x,h-.17,z,size if cold>dice else -size))
		if section.step!=5: continue
		var radius:=.21*size
		for i in 5:
			var a:=local+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.)*radius
			var b:=local+Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/5.)*radius
			var t:=Vector3.UP*3.2
			section.points.append_array(PackedVector3Array([a,b,a+t,b,b+t,a+t]))
		if spot%2==0:
			for j in 3:
				var p:=q+Vector2(1.3+j*.34,j*.49)
				section.reeds.append(Vector3(p.x,G.height(p)-.045,p.y)-section.base)
