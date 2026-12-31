extends RefCounted
## Geometry port. No path solver, save writes, physics objects or one-off
## copies of the watershed. City clients must explicitly supply the chart.
const Regions=preload("res://native/core/regions_v4/registry.gd")
const Geo=Regions.Geo
const Plan=preload("res://native/horizon/parcel.gd")
const ENTRY=preload("res://native/interface/geography.gd")
const CADASTRE=[Rect2i(-30,-20,81,81),Rect2i(70,-10,21,21),Rect2i(118,-3,5,7),Rect2i(160,0,3,1)]
const PROFILES=["north","station","steel","river_port","campus","broadcast","heat","airfield",
	"exchange","copper","terraces","cape","gardens","canal","shipyard","silence","belfry","rift"]
const L3={"terrain":"res://native/country/ridges.res","lots":"res://native/country/relief.res",
	"height_water_and_rails":"res://native/country/basin.res"}
const AXIS_MODE=["road","road","road","road","road","walk","road","road","road","road","walk","rail","rail"]

static func chart_position(canonical:Vector3,chart:int)->Vector3:
	return canonical-Geo.SHIFT[chart]

static func profile(key:Vector2i)->String:
	var d:=Plan.district(key)
	if d<8: return PROFILES[d]
	if d==8: return PROFILES[8+Plan.zone(key)]
	if d==9: return PROFILES[12+int(key.y>=-1)+int(key.y>=2)]
	return PROFILES[15+clampi(key.x-160,0,2)]

static func parcel_id(key:Vector3i)->String:
	return "parcel.%d.%d.%d"%[key.x,key.y,key.z]

static func cell(key:Vector2i)->Array:
	if not CADASTRE[Geo.chart(Plan.district(key))].has_point(key): return []
	if key.x<160: return Plan.survey(key)
	var lots:=[]
	for side in [-1,1]:
		for j in 4: lots.append(Plan.pier(key.x-160,side,j))
	return lots

static func row(x:Vector3)->Array:
	return [snappedf(x.x,.001),snappedf(x.y,.001),snappedf(x.z,.001)]

static func point_id(region:String,kind:String,p:Vector3)->String:
	return "%s.%s.%d.%d.%d"%[region.to_lower(),kind,roundi(p.x*100.),roundi(p.y*100.),roundi(p.z*100.)]

static func sample(track:int,offset:int,side:=0.)->Transform3D:
	Geo.prepare()
	var line:PackedVector3Array=Geo.tracks[track]
	var i:=clampi(offset,0,line.size()-1)
	var path:=line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]
	var frame:=Basis.looking_at(path,Vector3.UP)
	var p:=line[i]+frame.x*side
	if absf(side)>Geo.widths[track]*.5: p.y=Geo.surface(Geo.xz(p))
	return Transform3D(frame,p)

static func survey(track:int)->Dictionary:
	Geo.prepare()
	var line:PackedVector3Array=Geo.tracks[track]
	var path:=0.
	var low:=INF
	var high:=-INF
	var bridge:=[]
	var grade:=0.
	var opened:=-1
	for i in line.size():
		var p:=line[i]
		if i>0:
			path+=p.distance_to(line[i-1])
			grade=maxf(grade,absf(p.y-line[i-1].y)/maxf(.01,Geo.xz(p-line[i-1]).length()))
		low=minf(low,p.y)
		high=maxf(high,p.y)
		if Geo.bridges[track][i] and opened<0: opened=i
		if opened>=0 and (not Geo.bridges[track][i] or i==line.size()-1):
			bridge.append([opened,i if Geo.bridges[track][i] else i-1])
			opened=-1
	var rail:bool=AXIS_MODE[track]=="rail"
	return {"id":Regions.axis(track),"region":"CORRIDORS","label":Geo.LANDMARKS[track],"mode":AXIS_MODE[track],
		"modes":["rail"] if rail else (["foot"] if AXIS_MODE[track]=="walk" else ["foot","road"]),
		"directions":"both","length_m":snappedf(path,.001),"width_m":Geo.widths[track],"height_m":[low,high],
		"max_grade":grade,"ends":[row(line[0]),row(line[-1])],"samples":line.size(),"bridge_spans":bridge,
		"stops":[row(line[4]),row(line[-5])] if rail else [],"story":"NOCTIS" if track==5 else ("XINHAI" if rail else "gate_at_chart"),
		"geometry":L3.height_water_and_rails,"collision":"deck + ground","lod":"5/10/25 m + L3"}

# Merge projected closures conservatively. An unknown story state never
# enables a locked exit. Retain the edge ID even while closed.
static func availability(track:int,manager,projection:Dictionary)->Dictionary:
	var id:=Regions.axis(track)
	if id.is_empty(): return {"open":false,"reason":"unknown_axis"}
	var reasons:=[]
	if track==5 and (not manager or not manager.noctis_open()): reasons.append("story")
	if track>=11 and (not manager or not manager.canal_open()): reasons.append("story")
	for flag in ["seasonal","damage","closure"]:
		if projection.get(flag,false)==true: reasons.append(flag)
	return {"id":id,"open":reasons.is_empty(),"reason":reasons,"mode":AXIS_MODE[track]}

static func marker(ground:Dictionary,offset:=.012)->Dictionary:
	if not ground.has("position") or not ground.has("normal"): return {}
	var n:Vector3=ground.normal
	if n.y<.65 or not n.is_finite() or not ground.position.is_finite(): return {}
	return {"base":ground.position+n.normalized()*offset,"up":n.normalized()}
