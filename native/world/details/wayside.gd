extends RefCounted
const K=preload("kit.gd")
const G=preload("res://native/country/geo.gd")
const PROFILE={
	7:["Linesman",10,[-24,-18,-12,-6]],
	8:["Receiver",11,[-18,-5]],
	9:["Sounding",12,[-22,-20,-18,-12,-9,-6,-3]],
	6:["Pilot",13,[-26,-14,-8,-4]]
}

# Use the surveyed shoulder. Ground anchors follow the chart on a rebase.
static func socket(track: int, i: int, side: int) -> Transform3D:
	var line: PackedVector3Array=G.tracks[track]
	var along := (line[i+1]-line[i-1]).slide(Vector3.UP).normalized()
	var out := Vector3.UP.cross(along)*side
	var foot := line[i]+out*(G.widths[track]*.5+1.36)
	foot.y = G.surface(G.xz(foot))
	return Transform3D(Basis.looking_at(out,Vector3.UP),foot)

static func dress(k: K, row: Array):
	G.prepare()
	var road: int = row[4]
	k.configure(row[0],0 if road in [7,8] else 2,["wayside"])
	var recipe: Array=PROFILE[road]
	for i in recipe[2]:
		var t := socket(road,i,1 if road in [7,9] else -1)
		if road==7:
			# The two buried feet are 7.6 m apart. Seat both, not just the pivot.
			var d:=t.basis.x*3.8
			var a:=G.surface(G.xz(t.origin-d))
			var b:=G.surface(G.xz(t.origin+d))
			if absf(a-b)>1.7: continue
			t.origin.y=maxf(a,b)
		k.put(recipe[0],t,250. if road!=9 else 134.,34.)
	var post:=socket(road,-7,-1 if road in [7,9] else 1)
	k.put("Mile",post,109.)
	k.plaque(recipe[1],post.translated_local(Vector3(0,1.719,.193)),1.218,.727)
	k.flush()
