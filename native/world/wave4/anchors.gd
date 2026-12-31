extends RefCounted
## Public, stateless scene anchors. No routing decisions, progress writes or
## service spawns. The host projects these metric records into its own state.
const W=preload("geography.gd")
const G=W.Geo
const F=preload("frontages.gd")
const K=F.K
const Tags=["Whole","Chip","Breach","Lost","Works","Patch"]
const SIZES={"Cabinet":Vector3(2,1.93,.65),"Lantern":Vector3(.66,3.65,.66),
	"Parapet":Vector3(1.98,1.35,.42),"Floe":Vector3(2.54,.08,2.54)}
const HOUSES={"morozov/flat01":"panel","morozov/workshop":"depot","aurelia/1":"studio",
	"aurelia/3":"bay","xinhai/tea":"canal","xinhai/0":"workshop","noctis/0":"cell","noctis/2":"attic"}

static func location(id:String,region:String,kind:String,at:Transform3D,road:="",use_proxy:=false)->Dictionary:
	return {"zone_id":id,"region_id":region,"family":kind,"anchor":at,"dimensions":SIZES[kind],
		"proxy":use_proxy,"road_edge":road,"work":at.translated_local(Vector3(0,0,.78))}

static func urban(k:Vector2i)->Array:
	var out:=[]
	var profile:=W.profile(k)
	for r in W.cell(k):
		if not r.built() or r.entrance and r.kind!=W.Plan.Use.CLOISTER: continue
		if r.district==0 and k.x==0 and k.y in [0,1]: continue
		var at:Transform3D
		if r.district==10:
			at=K.pose(r.position()+Vector3(0,2.65,-1.97),PI)
		else:
			# Ground-floor blind return, away from the entry and the two frontages.
			at=F.flank(r)
			at.origin+=r.position()-r.base
			at=at.translated_local(Vector3(1.8 if r.seed&1 else -1.8,1.21,.082))
		var id:=W.parcel_id(r.id)+".return"
		var spec:=location(id,W.Regions.region(r.district),"Cabinet",at)
		spec.profile=profile
		spec.parcel=W.parcel_id(r.id)
		out.append(spec)
		if r.district!=10: break
	return out

static func forge(site:Vector3)->Array:
	var out:=[]
	for j in [3,6,9,12,15,18,21]:
		var a:float=(j+.5)*TAU/24.
		var socket:=K.pose(site+Vector3(sin(a),0,cos(a))*37.*cos(PI/24.),a)
		var at:=socket.translated_local(Vector3(-4.8,1.145,0))
		out.append(location("atlas.site.1.socket.%d"%j,"ATLAS","Lantern",at))
	return out

static func quay()->Array:
	var out:=[]
	for z in [258,282,314,374]:
		out.append(location("aurelia.quay.%d"%z,"AURELIA","Lantern",K.pose(Vector3(6950.79,.275,z)), "",false))
	return out

# Sample the same 5 m line, with Section.section's exact deck offset.
static func frame(id:int,i:int)->Transform3D:
	var f:=W.sample(id,i)
	if id>4: f.origin.y+=.025
	return f

static func platform(id:int,arrival:bool)->Vector3:
	G.prepare()
	var line:PackedVector3Array=G.tracks[id]
	var at:=line.size()-5 if arrival else 4
	var k:=at-1
	var b:=Basis.looking_at((line[k+1]-line[k-2]).normalized(),Vector3.UP)
	return line[at]-b.x*4.12+Vector3.UP*1.47

static func margin_site(id:int,i:int,side:float,margin:float)->Transform3D:
	var stance:=frame(id,i)
	var offset:=stance.basis.x*side
	var pivot:=stance.origin+offset*(G.widths[id]*.5+margin)
	pivot.y=G.floor_at(G.xz(pivot))
	return Transform3D(Basis.looking_at(offset),pivot)

static func roads(key:Vector2i)->Array:
	var out:=[]
	for pair:Vector2i in G.bins.get(key,[]):
		var id:=pair.x
		var i:=pair.y
		var n:=G.tracks[id].size()
		if i<7 or i>=n-7: continue
		var station:=posmod(i+id*13,37 if id<5 else 23)==0
		var bridge:=G.bridges[id][i]!=0
		var start:=bridge and not G.bridges[id][i-1]
		if not station and not start: continue
		var axis:=W.Regions.axis(id)
		var side:=1. if (i+id)%3 else -1.
		var pose:=frame(id,i)
		if G.inside(G.xz(pose.origin))>=0: continue
		var spec:Dictionary
		if bridge:
			# Short independent inspection balustrade on the deck edge only.
			# Face the carriageway. The railway keeps its full clearance.
			if id>=11 or G.widths[id]<5.5: continue
			var edge:=pose.translated_local(Vector3(side*(G.widths[id]*.5-.155),0,0))
			edge=edge.rotated_local(Vector3.UP,-side*PI*.5)
			spec=location(axis+".coping."+str(i),"CORRIDORS","Parapet",edge,axis)
		else:
			var verge:=margin_site(id,i,side,3.75 if id>=11 else 2.87)
			var xz:=G.xz(verge.origin)
			if G.shoulder(xz,verge.origin.y)<1.82 or G.pad(xz)<9.: continue
			if verge.origin.y<G.SEA+.13 or absf(verge.origin.y-pose.origin.y)>2.3: continue
			spec=location(axis+".watch."+str(i),"CORRIDORS","Lantern",verge,axis,true)
			if id in [3,4,7,8,11,12] and i%3==1:
				var q:=verge.translated_local(Vector3(1.42,0,0))
				q.origin.y=G.floor_at(G.xz(q.origin))
				var flat:=true
				for dx in [-.6,.6]:
					for dz in [-.6,.6]:
						var pt:=G.xz(q*Vector3(dx,0,dz))
						if absf(G.floor_at(pt)-q.origin.y)>.077 or G.shoulder(pt,q.origin.y)<1.6: flat=false
				if flat: spec.cargo=q
		spec.sample=i
		spec.axis=id
		out.append(spec)
	return out

# Station on a real paved lane for a service dispatcher. Deliberately a
# candidate only; dynamic occupancy must still be tested before placement.
static func access(id:int,i:int)->Dictionary:
	if id>4 or id<0: return {}
	G.prepare()
	if i<8 or i>=G.tracks[id].size()-8 or G.bridges[id][i] or G.widths[id]<6.: return {}
	var at:=frame(id,i).translated_local(Vector3(G.widths[id]*.25,0,0))
	var size:=Vector3(2.58,3.52,6.42)
	if absf(at.basis.z.y)>.10: return {}
	for q in [at.origin-at.basis.z*3.21,at.origin+at.basis.z*3.21]:
		if absf(G.surface(G.xz(q))-q.y)>.18: return {}
	return {"id":W.Regions.axis(id)+".access."+str(i),"road_edge":W.Regions.axis(id),"sample":i,
		"anchor":at,"access_volume":size,"clearance_m":G.widths[id]*.5-size.x,"occupancy_required":true}

# Bind to the *active* room only. Potential furniture locations are local to
# the host fixture. A slot is not an offer to buy or a new interaction.
static func interior(interior_stream)->Dictionary:
	if not interior_stream or not is_instance_valid(interior_stream.active) or not interior_stream.inside: return {}
	var id:String=interior_stream.zone
	var desk=interior_stream.active
	var anchors:={"fixture":desk.global_transform}
	if desk is preload_fixture:
		if desk.counter: return {"source":id,"anchors":anchors}
		anchors.light=desk.lamp.global_transform
		anchors.drawer=desk.slide.global_transform
		if desk.seat: anchors.seat=desk.seat.global_transform
	if HOUSES.has(id):
		anchors.trophy=desk.global_transform.translated_local(Vector3(-.53,.85,-.21))
		anchors.coffee=desk.global_transform.translated_local(Vector3(.117,.852,-.232))
	return {"source":id,"variant":HOUSES.get(id,"host"),"anchors":anchors}

const preload_fixture=preload("res://native/interior_world/fixture.gd")
