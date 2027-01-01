extends SceneTree
## Offline Linux packaging. PCKPacker streams the imported file itself.
## No executable sources. The fixture key never leaves this process.
const Catalog=preload("res://native/core/packs/catalog.gd")
const Plates=Catalog.Plates
var directory:=OS.get_environment("W9_OUTPUT")
var mobile:=not "--pc" in OS.get_cmdline_user_args()
var reused:=0
var written:=0
var profile:="astc" if mobile else "bptc"
var evidence:={}

func _initialize():
	if not directory.is_absolute_path() or directory.begins_with(ProjectSettings.globalize_path("res://")):
		printerr("Set W9_OUTPUT outside the checkout")
		quit(2)
		return
	var start:=Time.get_ticks_usec()
	directory=directory.path_join(profile)
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		quit(2)
		return
	var rows:=[]
	for id in ["core_shared","atlas"]:
		var record:=build(id)
		if not record:
			printerr("Cannot build ",profile," ",id,". Check the import and engine.")
			quit(1)
			return
		rows.append(record)
	var payload:=Catalog.canonical({"schema_version":3,"game_version":ProjectSettings.get_setting("application/config/version"),
		"min_build":Catalog.BUILD,"max_build":Catalog.BUILD,"engine":Engine.get_version_info().hash,
		"platform":"ios" if mobile else "pc","renderer":"mobile" if mobile else "forward_plus",
		"texture":"astc" if mobile else "desktop","generation":1,"key_id":"local-qa","packs":rows})
	if not save("payload.json",payload) or not save("inputs.json",JSON.stringify(evidence,"  ")):
		quit(1)
		return
	if "--fixture" in OS.get_cmdline_user_args():
		var crypto:=Crypto.new()
		var key:=crypto.generate_rsa(2048)
		var sig:=crypto.sign(HashingContext.HASH_SHA256,Catalog.digest(payload.to_utf8_buffer()),key)
		if sig.is_empty() or not save("public.pem",key.save_to_string(true)) or not save("fixture.json",JSON.stringify(
			{"key_id":"local-qa","payload":payload,"signature":Marshalls.raw_to_base64(sig)})):
			quit(1)
			return
	print("W9_BUILD ",profile," files=",rows.size()," reused=",reused," bytes=",written," us=",Time.get_ticks_usec()-start)
	quit()

func save(key:String,value:String)->bool:
	var file:=FileAccess.open(directory.path_join(key),FileAccess.WRITE)
	return file!=null and file.store_string(value)

func build(id:String)->Dictionary:
	var input:String=Plates.SOURCES[id]
	var config:=ConfigFile.new()
	if config.load(input+".import")!=OK:return {}
	var path:String=config.get_value("remap","path."+profile,"")
	if not path.begins_with("res://.godot/imported/"):return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or not Plates.valid(file,id,file.get_length(),mobile):return {}
	var hash:=FileAccess.get_sha256(path)
	var recipe:=("%s:%s:%s:%s"%[Engine.get_version_info().hash,profile,Plates.key(id),hash]).sha256_text()
	var receipt:=directory.path_join(recipe+".sha256")
	var sha:=FileAccess.get_file_as_string(receipt) if FileAccess.file_exists(receipt) else ""
	var output:=directory.path_join(sha+".pck")
	if sha.length()==64 and sha.is_valid_hex_number(false) and FileAccess.file_exists(output) and FileAccess.get_sha256(output)==sha:
		reused+=1
	else:
		var tmp:=directory.path_join(recipe+".part")
		var builder:=PCKPacker.new()
		if builder.pck_start(tmp)!=OK or builder.add_file(Plates.key(id),path)!=OK or builder.flush()!=OK:return {}
		sha=FileAccess.get_sha256(tmp)
		output=directory.path_join(sha+".pck")
		if sha.length()!=64 or DirAccess.rename_absolute(tmp,output)!=OK or not save(recipe+".sha256",sha):return {}
	var size:=FileAccess.open(output,FileAccess.READ).get_length()
	written+=size
	evidence[id]={"source":input,"source_sha256":FileAccess.get_sha256(input),"imported":path,"sha256":hash,
		"recipe":recipe,"blob":sha,"attribution":"dark_rock_02 · Amal Kumar · CC0-1.0 · https://polyhaven.com/a/dark_rock_02"}
	var local:="packs/%s/1/%s.pck"%[id,sha]
	return {"id":id,"version":1,"kind":"pck","sha256":sha,"bytes":size,"path":local,"policy":"data_only",
		"host":"test.invalid","url":"https://test.invalid/"+local,"depends_on":[] if id=="core_shared" else ["core_shared"],"required_for":[id]}
