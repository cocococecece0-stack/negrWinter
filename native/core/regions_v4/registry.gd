extends RefCounted
## Authority for chart names. Keep City.gates in its own coordinate space.
const Geo = preload("../../country/geo.gd")
const IDS := ["MOROZOV","AURELIA","XINHAI","NOCTIS","CORRIDORS","ATLAS"]
const ATLAS_LINK := "NOCTIS"
const ABI := "nw.causal/4.1"

static func region(index:int, outside:=false) -> String:
	if index < 0 or index > 10: return ""
	return "CORRIDORS" if outside else IDS[Geo.chart(index)]

static func location(p:Vector3, index:int, outside:=false) -> Dictionary:
	var id:=region(index,outside)
	if id.is_empty() or not p.is_finite(): return {}
	var xyz:=Geo.address(p,index)
	return {"region_id":id,"chart":Geo.chart(index),"district":index,"point":xyz,"inside":Geo.WORLD.has_point(Geo.xz(xyz))}

static func atlas_features(city:Node3D) -> Dictionary:
	var out:={}
	for i in city.gates.size(): out["atlas.gate.%d"%i]=city.gates[i]
	for i in city.sites.size(): out["atlas.site.%d"%i]=city.sites[i]
	return out

static func axis(i:int) -> String:
	return "corridors.axis.%02d"%i if i>=0 and i<Geo.LANDMARKS.size() else ""
