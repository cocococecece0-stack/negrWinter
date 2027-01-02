extends SceneTree
## Build immutable data only. Real signing is an offline operation on payload.json.
## --fixture generates only test envelopes, never persists a private key.
const Catalog=preload("res://native/core/packs/catalog.gd")
const Archive=preload("res://native/core/packs/media_archive.gd")
const District=Catalog.District
var folder_root:=OS.get_environment("NW_PACK_OUT")
var mobile:=not "--pc" in OS.get_cmdline_user_args()
var terrain:bool="--corridors" in OS.get_cmdline_user_args()
var cities:bool="--cities" in OS.get_cmdline_user_args()
var groups:=District.groups(terrain,cities)
var profile:="astc" if mobile else "bptc"
var evidence:={}
var reused:=0
var total:=0
var crypto:=Crypto.new()
var key:CryptoKey
var host:="test.invalid"

func _initialize():
	folder_root=folder_root.simplify_path()
	if not folder_root.is_absolute_path() or (folder_root+"/").begins_with(ProjectSettings.globalize_path("res://")):
		printerr("NW_PACK_OUT must be outside the checkout")
		quit(2)
		return
	folder_root=folder_root.path_join(profile)
	if DirAccess.make_dir_recursive_absolute(folder_root)!=OK:
		quit(2)
		return
	if "--fixture" in OS.get_cmdline_user_args():
		key=crypto.generate_rsa(2048)
		host="localhost"
		if not key or not save("public.pem",key.save_to_string(true)):
			quit(1)
			return
	var generation:=1
	if not key and OS.has_environment("NW_GENERATION"):
		generation=int(OS.get_environment("NW_GENERATION"))
		host=OS.get_environment("NW_ORIGIN")
	var ok:=bake(generation,32)
	# Second signed layout exercises real generation changes with the same art.
	if ok and key: ok=bake(2,128 if terrain else 64)
	quit(0 if ok else 1)

func save(name:String, text:String)->bool:
	var path:=folder_root.path_join(name)
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f or not f.store_string(text):return false
	f.flush()
	var ok:=f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(path+".tmp",path)==OK

func envelope(payload:String)->String:
	var sig:=crypto.sign(HashingContext.HASH_SHA256,Catalog.digest(payload.to_utf8_buffer()),key)
	return JSON.stringify({"key_id":"local-qa","payload":payload,"signature":Marshalls.raw_to_base64(sig)})

func bake(generation:int, alignment:int)->bool:
	var start:=Time.get_ticks_usec()
	var rows:=[]
	reused=0
	total=0
	for id in groups:
		# The larger fixture updates only the terrain archive in generation 2.
		var row:=build(id,32 if terrain and id!=District.ROADS else alignment)
		if row.is_empty():
			printerr("Cannot validate ",profile," ",id)
			return false
		rows.append(row)
	var manifest:={"schema_version":6 if cities else (5 if terrain else 4),"game_version":ProjectSettings.get_setting("application/config/version"),
		"min_build":Catalog.BUILD,"max_build":Catalog.BUILD,"engine":Engine.get_version_info().hash,
		"platform":"ios" if mobile else "pc","renderer":"mobile" if mobile else "forward_plus",
		"texture":"astc" if mobile else "desktop","generation":generation,"key_id":"local-qa" if key else "offline","packs":rows}
	if not key and OS.has_environment("NW_KEY_ID"):manifest.key_id=OS.get_environment("NW_KEY_ID")
	var payload:=Catalog.canonical(manifest)
	if (not key or generation==1) and (not save("payload.json",payload) or not save("inputs.json",JSON.stringify(evidence,"  "))):return false
	if key:
		if not save("fixture%d.json"%generation,envelope(payload)):return false
		# Signed negative controls keep schema compatibility separate from
		# boot eligibility. A signed pair alone cannot unlock split roads.
		if terrain and generation==1:
			var pair:=manifest.duplicate(true)
			if cities:
				var negative:=manifest.duplicate(true)
				negative.packs.pop_back()
				if not save("absent_city.json",envelope(Catalog.canonical(negative))):return false
				negative=manifest.duplicate(true)
				negative.packs[-1].depends_on=[]
				if not save("bad_edge.json",envelope(Catalog.canonical(negative))):return false
				negative=manifest.duplicate(true)
				negative.engine="wrong-engine"
				if not save("bad_engine.json",envelope(Catalog.canonical(negative))):return false
				pair.packs.resize(3)
				pair.schema_version=5
				if not save("legacy_roads.json",envelope(Catalog.canonical(pair))):return false
			pair.packs.pop_back()
			if not save("missing_road.json",envelope(Catalog.canonical(pair))):return false
			pair.schema_version=4
			if not save("legacy_pair.json",envelope(Catalog.canonical(pair))):return false
		manifest.min_build=Catalog.BUILD+1
		manifest.max_build=Catalog.BUILD+1
		if not save("locked.json",envelope(Catalog.canonical(manifest))):return false
	print("DISTRICT_BAKE ",profile," generation=",generation," bytes=",total," reused=",reused," us=",Time.get_ticks_usec()-start)
	return true

func build(id:String, alignment:int)->Dictionary:
	var inputs:={}
	for leaf:String in groups[id]:
		var src:String=groups[id][leaf]
		var path:=src
		if leaf.ends_with(".ctex"):
			var config:=ConfigFile.new()
			if config.load(src+".import")!=OK:return {}
			path=config.get_value("remap","path."+profile,"")
			if not path.begins_with("res://.godot/imported/") or not path.ends_with("."+profile+".ctex") or ".." in path:return {}
		var f:=FileAccess.open(path,FileAccess.READ)
		if not f or not District.valid(f,leaf,f.get_length(),mobile):return {}
		inputs[District.uri(id,leaf)]={"path":path,"source":src,"source_hash":FileAccess.get_sha256(src),
			"settings":FileAccess.get_sha256(src+".import"),"bytes":f.get_length(),"hash":FileAccess.get_sha256(path)}
	var recipe:=JSON.stringify([4,Engine.get_version_info().hash,profile,alignment,inputs]).sha256_text()
	var folder:="packs/%s/1/"%id
	if DirAccess.make_dir_recursive_absolute(folder_root.path_join(folder))!=OK:return {}
	var receipt:=folder_root.path_join(recipe+".sha256")
	var sha:=FileAccess.get_file_as_string(receipt) if FileAccess.file_exists(receipt) else ""
	var dir:=folder_root.path_join(folder)
	var output:=dir.path_join(sha+".pck")
	if sha.length()==64 and sha.is_valid_hex_number(false) and FileAccess.file_exists(output) and FileAccess.get_sha256(output)==sha and matches(output,id,inputs):
		reused+=1
	else:
		var tmp:=dir.path_join(recipe+".part")
		var builder:=PCKPacker.new()
		if builder.pck_start(tmp,alignment)!=OK:return {}
		for uri in inputs:
			if builder.add_file(uri,inputs[uri].path)!=OK:return {}
		if builder.flush()!=OK or not matches(tmp,id,inputs):return {}
		sha=FileAccess.get_sha256(tmp)
		output=dir.path_join(sha+".pck")
		if sha.length()!=64 or DirAccess.rename_absolute(tmp,output)!=OK or not save(recipe+".sha256",sha):return {}
	var size:=FileAccess.open(output,FileAccess.READ).get_length()
	total+=size
	evidence[id]={"inputs":inputs,"recipe":recipe,"sha256":sha,"bytes":size}
	var local:=folder+sha+".pck"
	return {"id":id,"version":1,"kind":"pck","sha256":sha,"bytes":size,"path":local,"policy":"data_only",
		"host":host,"url":"https://"+host+"/"+local,"depends_on":[] if id==District.CORE else [District.CORE],"required_for":[id]}

func matches(path:String,id:String,inputs:Dictionary)->bool:
	var archive:=Archive.new()
	if not archive.begin(path,id,false,mobile,true) or not archive.step() or archive.remaining:return false
	for leaf in archive.entries:
		if Catalog.digest(archive.read(leaf)).hex_encode()!=inputs[District.uri(id,leaf)].hash:return false
	return true
