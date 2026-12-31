extends SceneTree
## Address census, independent from mesh instances, with actual sector
## uploads checked separately in live.gd. No campaign or slot state here.
const Orders=preload("res://native/world/streets/orders.gd")
const Plan=preload("res://native/horizon/parcel.gd")
const G=preload("res://native/country/geo.gd")
const Stream=preload("res://native/horizon/stream.gd")
var families:={}
var tally:={}
var hulls:={}
var ids:={}
var fitted:=0
var galleries:=0
var ports:=0

func check_mesh(id:int):
	var tris:=[]
	for lod in 3:
		var mesh:=Orders.mesh(id*3+lod)
		assert(mesh.get_surface_count()==1)
		var a:=mesh.surface_get_arrays(0)
		var positions:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		assert(positions.size()==a[Mesh.ARRAY_NORMAL].size())
		assert(positions.size()==a[Mesh.ARRAY_TEX_UV].size())
		for index in a[Mesh.ARRAY_INDEX]: assert(index>=0 and index<positions.size())
		for normal:Vector3 in a[Mesh.ARRAY_NORMAL]: assert(normal.is_normalized(),str(id))
		var n:=mesh.surface_get_array_index_len(0)/3
		if lod: assert(n<tris[-1] and hulls[id].intersects(mesh.get_aabb()),str([id,n,tris]))
		else: hulls[id]=mesh.get_aabb()
		tris.append(n)
	print("KIT ",id," near, mid, far ",tris)

func check(k:Vector2i):
	var sector:=Stream.Sector.new()
	sector.make(k,null)
	var eligible:=0
	for r:Plan.Lot in sector.lots:
		assert(not ids.has(r.id))
		ids[r.id]=true
		if r.kind==Plan.Use.FERRY: ports+=1
		if r.kind==Plan.Use.GALLERY: galleries+=1
		if not r.built(): continue
		var region:=Plan.zone(k)+8 if r.district==8 else (12+preload("res://native/urban_art/bund.gd").zone(k.y) if r.district==9 else r.district)
		if not tally.has(region): tally[region]=Vector2i.ZERO
		tally[region].y+=1
		var fit:=Orders.target(r)
		if not fit: continue
		assert(not r.entrance and r.kind!=Plan.Use.FERRY)
		var pose:Transform3D=fit[1]
		assert(pose.is_finite() and pose.basis.determinant()>0.)
		var id:int=fit[0]
		if not hulls.has(id): check_mesh(id)
		families[id]=1+families.get(id,0)
		var rect:AABB=pose*hulls[id]
		var signx:=signf(r.base.x)
		var signz:=signf(r.base.z)
		for j in 8:
			var p:=rect.get_endpoint(j)-sector.origin
			assert(signx*p.x>7. and signz*p.z>7.,str([r.id,p]))
			assert(absf(p.x)<50. and absf(p.z)<50.)
		eligible+=1
		tally[region].x+=1
	var submitted:=0
	for group in sector.boxes:
		if group>=Orders.START: submitted+=sector.boxes[group].size()/12
	assert(eligible==submitted)
	fitted+=submitted

func _initialize():
	G.prepare()
	var ways:Mesh=load("res://native/country/wayshell.res")
	assert(ways.get_meta("basin_sha256")==FileAccess.get_sha256("res://native/country/basin.res"))
	assert(ways.get_meta("paths")==G.tracks.size())
	for city:int in 3:
		for x in range([-30,70,118][city],[51,91,123][city]):
			for z in range([-20,-10,-3][city],[61,11,4][city]):
				check(Vector2i(x,z))
	print("REGIONS fitted / built ",tally)
	print("KITS ",families)
	print("CENSUS_PASS addresses=",ids.size()," orders=",fitted," galleries=",galleries," ferries=",ports)
	quit()
