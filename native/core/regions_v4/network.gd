extends RefCounted
## Only metric data. Canonical terrain axes and local city streets never share a frame.
const R = preload("registry.gd")
const G = R.Geo
var zones:={}
var regions:={}
var landmarks:={}
const TYPES:=["patrol","rescue","medical","repair"]

func add(id:String,region:String,chart:int,point:Vector3,route:PackedVector3Array,venue:String,axis:Vector3,street:bool):
	assert(not zones.has(id) and R.IDS.has(region) and point.is_finite() and route.size()>=2)
	var length:=0.
	for i in range(1,route.size()): length+=route[i-1].distance_to(route[i])
	var row:={"id":id,"region":region,"chart":chart,"point":point,"path":route,
		"length":length,"venue":venue,"along":axis.normalized(),"vehicle":street}
	zones[id]=row
	if not regions.has(region): regions[region]=[]
	regions[region].append(id)

func survey(city):
	# Depots are dispatch points at the local stopping streets, in the same
	# frame as Districts and Navigation.street. Keep off the boarding strips.
	for i in 8:
		var p:Vector3=city.point(i)
		var side:=signf(city.STOPS[i].x)
		var side_x:=side*3.15
		var end:=p+Vector3(side_x,0.,-24.)
		add("morozov.stop.%d"%i,"MOROZOV",0,p+Vector3(side*9.85,0.,-24.),
			PackedVector3Array([p+Vector3(side_x,0.,city.STOPS[i].z),end]),city.NAMES[i],Vector3.BACK,true)
	for i in 4:
		var p:Vector3=city.Aurelia.HUB+city.Aurelia.PLAZAS[i]
		add("aurelia.plaza.%d"%i,"AURELIA",1,p+Vector3(10.,0.,-29.),
			PackedVector3Array([p+Vector3(3.15,0.,31.),p+Vector3(3.15,0.,-29.)]),city.Aurelia.NAMES[i],Vector3.BACK,true)
	for i in 3:
		var p:Vector3=city.Xinhai.HUB+city.Xinhai.ROUTE[i]
		var side:=signf(p.z)
		add("xinhai.pier.%d"%i,"XINHAI",2,p+Vector3(-8.,0.,side*14.),
			PackedVector3Array([p,p+Vector3(-5.,0.,0.),p+Vector3(-5.,0.,side*14.)]),city.Xinhai.STATIONS[i],Vector3.BACK,false)
		var court:Vector3=city.Noctis.HUB+Vector3(100*i,-.1,0)
		add("noctis.court.%d"%i,"NOCTIS",3,court+Vector3(7.,0.,27.),
			PackedVector3Array([court+Vector3(-5,0,33),court+Vector3(4,0,33),court+Vector3(4,0,27)]),city.Noctis.TITLES[i],Vector3.BACK,false)
	G.prepare()
	for i in G.tracks.size():
		var path:PackedVector3Array=G.tracks[i]
		var mid:=path.size()/2
		# The entire Gates spur is the Noctis deck, inside chart 3.
		if i==5:
			var deck:=PackedVector3Array()
			for node in path: deck.append(node-G.SHIFT[3])
			add(R.axis(i),"NOCTIS",3,deck[mid]+Vector3(0.,0.,1.92),
				deck.slice(0,mid+1),G.LANDMARKS[i],Vector3.RIGHT,false)
			continue
		# Do not seat a repair assembly under a span or inside a town.
		var furniture:={}
		var best:=INF
		for j in range(5,path.size()-2):
			if G.bridges[i][j] or G.inside(G.xz(path[j]))>=0: continue
			var probe:Vector3=path[j]+(path[j+1]-path[j-1]).normalized().cross(Vector3.UP)*(G.widths[i]*.5+1.8)
			var base:=G.height(G.xz(probe))
			if base<G.SEA+.24 or absf(base-path[j].y)>2.: continue
			# Preserve the forecourt of the streamed balustrades and lanterns.
			var key:=G.key(G.xz(probe))
			if not furniture.has(key):
				furniture[key]=preload("../../world/wave4/anchors.gd").roads(key)
			var clear:=true
			for post in furniture[key]:
				if post.anchor.origin.distance_squared_to(probe)<25.:
					clear=false
					break
			if not clear: continue
			var score:=absf(float(j-path.size()/2))+absf(base-path[j].y)*7.
			if score<best:
				best=score
				mid=j
		if not is_finite(best): continue
		var along:=path[mid+1]-path[mid-1]
		along.y=0.
		along=along.normalized()
		var q:=path[mid]+along.cross(Vector3.UP)*(G.widths[i]*.5+1.8)
		q.y=G.height(G.xz(q))
		add(R.axis(i),"CORRIDORS",-1,q,path.slice(maxi(0,mid-10),mid+1),G.LANDMARKS[i],along,i not in [5,10,11,12])
	if city.country.sites.layout.size()>12:
		for i in [0,10,12]: landmarks["country.site.%d"%i]=city.country.sites.layout[i][1]

func atlas(city):
	landmarks=R.atlas_features(city)
	for i in city.gates.size():
		var p:Vector3=city.gates[i]
		add("atlas.gate.%d"%i,"ATLAS",-2,p+Vector3(5.,0.,3.),
			PackedVector3Array([p+Vector3(-5,0,3),p+Vector3(3,0,3)]),"Врата %d"%(i+1),Vector3.BACK,false)

func at(row:Dictionary,d:float)->Vector3:
	var line:PackedVector3Array=row.path
	for j in range(1,line.size()):
		var length:=line[j-1].distance_to(line[j])
		if d<=length: return line[j-1].lerp(line[j],clampf(d/maxf(.0001,length),0.,1.))
		d-=length
	return line[-1]
