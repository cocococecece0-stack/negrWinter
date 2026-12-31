extends RefCounted
const Regions = preload("../regions_v4/registry.gd")
const ABI := Regions.ABI
const REV := 1
const LIMIT := 1500
const ANCHORS := 6
const OWNERS := {
	"impact":"damage", "front":"climate", "closure":"transport", "delay":"supply",
	"order":"services", "witness":"society", "report":"news", "choice":"story",
	"trust":"society", "balance":"economy", "item":"inventory", "repair":"services"
}
const MODES := ["any","all","sum","max","min"]
const ACCESS := ["local","public","private"]

static func identifier(value:Variant) -> bool:
	if not value is String or value.is_empty() or value.length()>100: return false
	for i in value.length():
		var n:int=value.unicode_at(i)
		if not (n>=48 and n<=57 or n>=65 and n<=90 or n>=97 and n<=122 or n in [45,46,58,95]): return false
	return true

static func command(kind:String, target:String, region:String, key:String, amount:=1, causes:Array=[], mode:="any") -> Dictionary:
	return {"owner_system":OWNERS.get(kind,""),"kind":kind,"target_ref":target,"region_id":region,
		"idempotency_key":key,"amount":amount,"causes":causes.duplicate(),"mode":mode}
