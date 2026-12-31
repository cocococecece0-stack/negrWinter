extends RefCounted
## Wing arena in its own metric chart. Never rebase this array onto Noctis.
## Keep the original 224 registered collision surfaces and every landing.
const Rock = preload("uplands_rock.gd")
const SPOKES := 384

static func grade(city:Node3D):
	var rim:=city.get_node_or_null("SkylineApron") as MeshInstance3D
	if not rim or rim.has_meta("graded"): return
	var source:=rim.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=source[Mesh.ARRAY_INDEX]
	if indices.size()%(6*SPOKES) or indices.size()<5*6*SPOKES: return
	# SurfaceTool reindexes by first use. Reconstruct each radial station
	# from the two triangles of the strip, never from storage order.
	var src:=PackedVector3Array()
	for k in range(0,indices.size(),6): src.append(vertices[indices[k]])
	for k in range(indices.size()-6*SPOKES,indices.size(),6): src.append(vertices[indices[k+1]])
	# The original strip has long radial edges. Blend angular neighbours at
	# the seam too. Preserve the surveyed apron contact and the outer skirt.
	var rings:=src.size()/SPOKES
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row:=0
	for j in rings:
		var splits:=2 if j>=3 and j<rings-1 else 1
		for part in splits:
			var t:=float(part)/splits
			for i in SPOKES:
				var p:=src[j*SPOKES+i]
				if splits>1:
					var a:=_shoulder(src,j-1,i)
					var b:=_shoulder(src,j,i)
					var c:=_shoulder(src,j+1,i)
					var d:=_shoulder(src,mini(rings-1,j+2),i)
					p=p.lerp(src[(j+1)*SPOKES+i],t)
					p.y=clampf(cubic_interpolate(b,c,a,d,t),minf(b,c),maxf(b,c))
				st.set_uv(Vector2(p.x,p.z)*.085)
				st.add_vertex(p)
				if row==0: continue
				var k:=(row-1)*SPOKES+i
				var l:=(row-1)*SPOKES+(i+1)%SPOKES
				for idx in [k,k+SPOKES,l,l,k+SPOKES,l+SPOKES]: st.add_index(idx)
			row+=1
	st.generate_normals()
	# The apron material samples world XZ and strata. No tangent-space UV seam.
	rim.mesh=st.commit()
	rim.set_meta("graded",true)
	_foreland(city)

# HLOD draws a distant *group* of scans. The originals remain in solids,
# registered with the wing controller and owning exactly the same BVH.
# Substituting the individual rock visibility independently opened holes
# beyond the old 1,650 m end when looking back from the opposite ridge.
static func _foreland(city:Node3D):
	var packs:={}
	for record in city.solids:
		var rock:=record[1] as MeshInstance3D
		if not rock or not rock.has_meta("relief"): continue
		var p:=rock.position
		var key:=Vector2i(floori(p.x/288.),floori(p.z/288.))
		if not packs.has(key): packs[key]=[]
		packs[key].append(rock)
	for key:Vector2i in packs:
		var rocks:Array=packs[key]
		var group:=MultiMeshInstance3D.new()
		group.name="Foreland_%d_%d"%[key.x,key.y]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=preload("foreland.res")
		mm.instance_count=rocks.size()
		for i in rocks.size():
			mm.set_instance_transform(i,rocks[i].transform)
		group.multimesh=mm
		group.material_override=rocks[0].get_active_material(0)
		group.visibility_range_begin=840.
		group.visibility_range_begin_margin=32.
		group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.add_child(group)
		for rock:MeshInstance3D in rocks: rock.visibility_parent=rock.get_path_to(group)


static func _shoulder(src:PackedVector3Array,j:int,i:int) -> float:
	var k:=j*SPOKES+i
	if k+SPOKES>=src.size(): return src[k].y
	var left:=j*SPOKES+posmod(i-1,SPOKES)
	var right:=j*SPOKES+(i+1)%SPOKES
	var ll:=j*SPOKES+posmod(i-2,SPOKES)
	var rr:=j*SPOKES+(i+2)%SPOKES
	var h:=(src[ll].y+4.*src[left].y+6.*src[k].y+4.*src[right].y+src[rr].y)/16.
	# Do not average the negative outer skirt into the last real ridge.
	# The first three rings remain bit-identical at the join to the arena.
	var radial:=(src[k-SPOKES].y+src[k+SPOKES].y)*.5
	if k+2*SPOKES>=src.size(): radial=src[k-SPOKES].y
	var relief:=lerpf(h,radial,.26)
	var spur:=maxf(0.,h-.5*(src[ll].y+src[rr].y)-8.)
	return relief-minf(23.,spur*.24)

static func miniature() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in Rock.VERTICES: st.add_vertex(vertex)
	for idx in Rock.FACES: st.add_index(idx)
	st.generate_normals()
	return st.commit()
