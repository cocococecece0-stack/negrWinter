extends SceneTree
## Build an inexpensive single-surface miniature from the *production* courts,
## aisles, belfry and spires. Never instantiate actors or collisions at map open.
const Court=preload("../../noctis_architecture.gd")
const Precinct=preload("../../noctis_precinct.gd")
const Spire=preload("../../noctis_spire.gd")
const Belfry=preload("../../noctis_belfry.gd")
const Market=preload("../../noctis_market.gd")
const PATH:="res://native/interface/noctis_miniature.res"
const MAX_FACES:=8000
var candidates:=[]
var model:=Node3D.new()
var total:=0
func _initialize(): call_deferred("bake")
func group(parent:Node3D,at:Vector3) -> Node3D:
	var n:=Node3D.new()
	parent.add_child(n)
	n.position=at
	return n
func collect(part:MeshInstance3D):
	if not part.mesh or part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var pose:=part.global_transform
	for surf in part.mesh.get_surface_count():
		var a:=part.mesh.surface_get_arrays(surf)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var colors:PackedColorArray=a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		for j in range(0,idx.size() if idx.size()>0 else v.size(),3):
			total+=1
			var i:int=idx[j] if idx.size()>0 else j
			var p:=pose*v[i]
			var q:=pose*v[idx[j+1] if idx.size()>0 else j+1]
			var r:=pose*v[idx[j+2] if idx.size()>0 else j+2]
			var normal:Vector3=(r-p).cross(q-p)
			var area:=normal.length()
			if area<1.2 or normal.y/area<-.93: continue
			var color:=colors[i] if i<colors.size() else Color("81766f")
			color=color.lerp(Color("b9ad95"),.26) * (.62+.54*maxf(0,normal.normalized().dot(Vector3(-.46,.68,-.56).normalized())))
			color.a=1.
			candidates.append([area,p,q,r,color])
func bake():
	root.add_child(model)
	for i in 3:
		var piece:=group(model,Vector3(100.*i,0,0))
		Court.court(piece,i)
		Precinct.build(piece,i)
		# Reuse the real lower market's distant roof. The drawing method
		# is the same as in Market.distant; no shop interiors in the atlas.
		var roof=preload("../../noctis_masonry.gd").new()
		roof.pose=Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,79.))
		Market._roof(roof,i,true)
		preload("../../noctis_masonry.gd").place(piece,roof.bake(),"GuildRoof",100.)
	var spire:=group(model,Vector3(150,0,21.5)) # same shaft origin as Belfry.setup
	Spire.tower(spire)
	for side in [-1,1]:
		var place:=group(spire,Belfry.ARCHIVE if side<0 else Belfry.DOME)
		Spire.hall(place,side)
	for part in model.find_children("*","MeshInstance3D",true,false): collect(part)
	candidates.sort_custom(func(a,b): return a[0]>b[0])
	var xyz:=PackedVector3Array()
	var rgba:=PackedColorArray()
	for i in mini(MAX_FACES,candidates.size()):
		var tri:Array=candidates[i]
		for corner in [1,2,3]:
			xyz.append(tri[corner])
			rgba.append(tri[4])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_COLOR]=rgba
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	assert(xyz.size()>=300 and mesh.get_aabb().size.y>55.)
	assert(ResourceSaver.save(mesh,PATH,ResourceSaver.FLAG_COMPRESS)==OK)
	print("NOCTIS_MAP_BAKED ",xyz.size()/3," actual silhouette faces from ",total,". Bounds ",mesh.get_aabb())
	quit()
