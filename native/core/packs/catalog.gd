extends RefCounted
## Signed, data-only catalog. No URL or filename comes from the UI. One immutable
## media leaf per bundle in v1. v2 admits only namespaced data PCKs.
const District=preload("district.gd")
const Plates=preload("plates.gd")
const IDS := ["core_shared","city_morozov","corridors","city_aurelia","city_xinhai","city_noctis","atlas","audio_extra","pc_ultra"]
const REGIONS := ["city_morozov","city_aurelia","city_xinhai","city_noctis"]
const MAX_BYTES := 16*1024*1024
const MAX_ARCHIVE := 512*1024*1024
const BUILD := 1
const TRUST := {} # Delivery disabled until coordinator supplies reviewed public keys.
const HOSTS := []
var keys:=TRUST.duplicate()
var hosts:=HOSTS.duplicate()
var mobile:=OS.get_name()=="iOS"
var error:=""

static func digest(data:PackedByteArray) -> PackedByteArray:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish()

static func canonical(value:Dictionary) -> String:
	# Wire numbers use Godot JSON's parsed representation. Only safe integers admitted.
	return JSON.stringify(JSON.parse_string(JSON.stringify(value)), "", true)

func fail(reason:String) -> Dictionary:
	error=reason
	return {}

func inspect(envelope:Dictionary) -> Dictionary:
	error=""
	var kid=envelope.get("key_id")
	var payload=envelope.get("payload")
	var sig=envelope.get("signature")
	if envelope.size()!=3: return fail("envelope")
	if not kid is String or not keys.has(kid): return fail("unknown_key")
	if not payload is String or payload.length()>65536 or not sig is String or sig.length()>1024: return fail("envelope")
	var key:=CryptoKey.new()
	if key.load_from_string(keys[kid],true)!=OK: return fail("key")
	if not Crypto.new().verify(HashingContext.HASH_SHA256,digest(payload.to_utf8_buffer()),Marshalls.base64_to_raw(sig),key):
		return fail("signature")
	var parsed:=JSON.new()
	if parsed.parse(payload)!=OK or not parsed.data is Dictionary: return fail("json")
	var m:Dictionary=parsed.data
	if m.size()!=11 or canonical(m)!=payload or m.get("key_id")!=kid or not integer(m.get("schema_version")) or m.schema_version>6: return fail("schema")
	if m.get("game_version")!=ProjectSettings.get_setting("application/config/version") or m.get("engine")!=Engine.get_version_info().hash: return fail("build")
	for n in ["min_build","max_build","generation"]:
		if not integer(m.get(n)): return fail("version")
	if m.min_build>BUILD or m.max_build<BUILD: return fail("build")
	if m.get("platform")!=("ios" if mobile else "pc") or m.get("renderer")!=("mobile" if mobile else "forward_plus") or m.get("texture")!=("astc" if mobile else "desktop"): return fail("profile")
	var packs=m.get("packs")
	if not packs is Array or packs.size()>IDS.size(): return fail("packs")
	var plates:bool=m.schema_version==3
	var cities:bool=m.schema_version==6
	var terrain:bool=m.schema_version==5 or cities
	var district:bool=m.schema_version==4 or terrain
	var files:=District.groups(terrain,cities)
	if (district and packs.size()!=files.size()) or (plates and packs.size()!=2):return fail("pair")
	var rows:={}
	for row in packs:
		if not row is Dictionary or row.size()!=11 or not row.get("id") in IDS or rows.has(row.id): return fail("duplicate")
		if row.id=="pc_ultra" and mobile: return fail("profile")
		if not integer(row.get("version")) or not integer(row.get("bytes")) or row.bytes>(MAX_BYTES if m.schema_version==1 else MAX_ARCHIVE): return fail("size")
		if district and (not files.has(row.id) or row.bytes>District.limit(row.id) or row.get("required_for")!=[row.id]):return fail("district")
		if plates and (not Plates.NAMES.has(row.id) or row.bytes>Plates.MAX_SIZE):return fail("plate")
		if row.get("policy")!="data_only" or row.get("kind") not in (["png","ogg"] if m.schema_version==1 else ["pck"]): return fail("kind")
		var hash=row.get("sha256")
		if not hash is String or hash.length()!=64: return fail("hash")
		for ch in hash:
			if ch not in "0123456789abcdef": return fail("hash")
		var path:="packs/%s/%d/%s.%s"%[row.id,row.version,hash,row.kind]
		if row.get("path")!=path or not hosts.has(row.get("host")) or row.get("url")!="https://"+row.host+"/"+path: return fail("origin")
		for k in ["depends_on","required_for"]:
			if not row.get(k) is Array or row[k].size()>IDS.size(): return fail("dependencies")
			for id in row[k]:
				if not id in IDS: return fail("dependency")
		rows[row.id]=row
	if not rows.has("core_shared") or not rows.core_shared.depends_on.is_empty(): return fail("core")
	if district and (not rows.has(District.CITY) or rows[District.CITY].depends_on!=[District.CORE]):return fail("district")
	if terrain and (not rows.has(District.ROADS) or rows[District.ROADS].depends_on!=[District.CORE]):return fail("terrain")
	if cities:
		for id in District.Cities.GROUPS:
			if not rows.has(id) or rows[id].depends_on!=[District.CORE]:return fail("cities")
	if plates and (not rows.has("atlas") or rows.atlas.depends_on!=["core_shared"]):return fail("pair")
	var sorted_ids:=[]
	while sorted_ids.size()<rows.size():
		var before:=sorted_ids.size()
		for id in rows:
			if id not in sorted_ids and rows[id].depends_on.all(func(dep):return dep in sorted_ids): sorted_ids.append(id)
		if before==sorted_ids.size(): return fail("cycle_or_missing")
	return {"cities":cities,"terrain":terrain,"district":district,"plates":plates,"rows":rows,"order":sorted_ids,"generation":int(m.generation)}

static func integer(v) -> bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and v>=1 and v<=2147483647 and floor(v)==v

static func plan(verified:Dictionary, region:String, full:=false) -> Array:
	if not region in REGIONS+["atlas","corridors"] or not verified.has("rows"): return []
	var needs:=["core_shared",region]
	# In a split client both regions are reachable from the same save.
	if verified.get("terrain",false):needs.append_array([District.CITY,District.ROADS])
	if verified.get("cities",false):needs.append_array(District.Cities.GROUPS.keys())
	if full: needs.append_array(REGIONS+["corridors","atlas","audio_extra"])
	for id in verified.rows:
		if full or region in verified.rows[id].required_for: needs.append(id)
	var ordered:Array=verified.order.duplicate()
	ordered.reverse()
	for id in ordered:
		if id in needs: needs.append_array(verified.rows[id].depends_on)
	if not needs.all(func(dep):return dep in verified.order): return []
	return verified.order.filter(func(id): return id in needs)
