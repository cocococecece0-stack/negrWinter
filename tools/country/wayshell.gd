extends SceneTree
## Bake one immutable, unlit-by-night geometry stream for the outer relief.
## No controller or collision data. Keep every bank joint and every bend.
const G=preload("res://native/country/geo.gd")
const OUT="res://native/country/wayshell.res"
var points:=PackedVector3Array()
var ink:=PackedColorArray()
var indices:=PackedInt32Array()
var sections:=0

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color):
	var n:=points.size()
	for p in [a,b,c,d]:
		points.append(p)
		ink.append(tone)
	indices.append_array(PackedInt32Array([n,n+2,n+1,n+1,n+2,n+3]))

func station(track:int,k:int,half:float) -> Vector3:
	var line:=G.tracks[track]
	var tangent:=line[mini(line.size()-1,k+1)]-line[maxi(0,k-1)]
	return Vector3.UP.cross(tangent).normalized()*half

func bake(track:int):
	var line:=G.tracks[track]
	var span:=G.bridges[track]
	var w:=G.widths[track]*.5
	var tint:=Color("656466") if track>=11 else Color("525960") if track<=4 else Color("8c8271")
	var prev:=0
	for j in range(1,line.size()):
		if j<line.size()-1 and span[j]==span[j-1] and j-prev<3:
			var chord:=Geometry3D.get_closest_point_to_segment(line[j],line[prev],line[j+1])
			if chord.distance_to(line[j])<.06: continue
		var a:=line[prev]-Vector3.UP*.28
		var b:=line[j]-Vector3.UP*.28
		var u:=station(track,prev,w)
		var v:=station(track,j,w)
		var deck:=span[prev]!=0
		quad(a-u,a+u,b-v,b+v,tint)
		# Both shoulders meet the relief beneath the deck. Never skirt
		# across a waterway: the girders and piers have actual openings.
		var drop:=Vector3.DOWN*(1.46 if deck else 4.3)
		for hand:float in [-1.,1.]:
			var p:=a+u*hand
			var q:=b+v*hand
			var paint:=Color("616977") if deck else Color("66635d")
			quad(p,q,p+drop,q+drop,paint)
		if deck:
			quad(a-u+drop,b-v+drop,a+u+drop,b+v+drop,Color("363f49"))
			for i in range(prev,j):
				if i%7 or track==11 and absf(line[i].x+2000.)<13.: continue
				var pos:=line[i]-Vector3.UP*1.7
				var bed:=G.height(G.xz(pos))-2.
				if bed>=pos.y: continue
				var crossbeam:=station(track,i,.83)
				var along:=crossbeam.cross(Vector3.UP)
				for side:float in [-.54,.54]:
					var cap:=pos+station(track,i,w*side)
					var foot:=Vector3(cap.x,minf(bed,G.height(G.xz(cap))-1.),cap.z)
					for axis:Vector3 in [along,crossbeam]:
						quad(cap-axis,cap+axis,foot-axis,foot+axis,Color("616573"))
		sections+=1
		prev=j

func _initialize():
	G.prepare()
	for id in G.tracks.size(): bake(id)
	assert(sections>0 and ink.size()==points.size())
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=ink
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta("basin_sha256",FileAccess.get_sha256("res://native/country/basin.res"))
	mesh.set_meta("paths",G.tracks.size())
	mesh.set_meta("sections",sections)
	assert(ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)==OK)
	print("WAY_SHELL paths=",G.tracks.size()," sections=",sections," tris=",indices.size()/3)
	quit()
