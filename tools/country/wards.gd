extends SceneTree
## Compare each streamed stair/elevator tower to its actual chart parcel.
const G=preload("res://native/interface/geography.gd")
const S=preload("res://native/horizon/stream.gd")
const Bays=preload("res://native/urban_art/bays.gd")
const Cloister=preload("res://native/architecture_identity/cloister.gd")

func _initialize():
	var seen:={}
	var counts:={}
	for f in 3:
		for k in G.cover(G.LIMIT[f],f):
			var sector:=S.Sector.new()
			sector.make(k,null)
			var row:=G.tile(k)
			for i in range(0,row.size(),G.STRIDE):
				var corner:=int(row[i+G.Col.CORNER])
				var lot:=sector.lots[corner]
				var bay:=Bays.bay(k,corner,int(row[i+7]),Vector3(row[i],0,row[i+1]),Vector3(row[i+2],row[i+4],row[i+3]))
				if not bay: continue
				var id:=G.stable(k,corner)
				assert(not seen.has(id) and not lot.entrance and lot.built())
				seen[id]=true
				var t:Transform3D=bay[1]
				assert(t.basis.determinant()>0 and t.origin.y>=4.)
				assert(lot.bounds.grow(.01).has_point(t.origin))
				var data:PackedFloat32Array=sector.boxes[S.BAY+bay[0]]
				var found:=false
				for j in range(0,data.size(),12):
					var v:=Vector3(data[j+3],data[j+7],data[j+11])
					if v.is_equal_approx(t.origin): found=true
				assert(found)
				counts[bay[0]]=counts.get(bay[0],0)+1
	for i in 15:
		assert(counts.get(i,0)>0,str(i))
		var mesh:=Bays.mesh(i)
		assert(mesh.get_surface_count()==1 and mesh.get_aabb().size.y>=15.)
	var arches:=[]
	for i in 3:
		var n:=0
		for side in [-1,1]:
			for j in 3: n+=int(Cloister.rise(i,side,j)>0.)
		arches.append(n)
	assert(arches==[6,6,4])
	print("WARDS_OK ",seen.size()," slots ",counts," clerestories ",arches)
	quit()
