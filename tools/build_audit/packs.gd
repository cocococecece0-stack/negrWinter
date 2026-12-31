extends SceneTree
## Local, detached test key. No host is contacted. Requires an isolated user directory.
const Store=preload("res://native/core/packs/store.gd")
const Catalog=preload("res://native/core/packs/catalog.gd")
const Transfer=preload("res://native/core/packs/transfer.gd")
const Delivery=preload("res://native/core/packs/delivery.gd")
var crypto:=Crypto.new()
var key:CryptoKey
var database:={}
var dir:String
var failures:=0
var checks:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)
	else: print("PASS ",label)

func leaf(id:String, rev:int) -> Dictionary:
	var image:=Image.create(16+rev*12+Catalog.IDS.find(id),16,false,Image.FORMAT_RGBA8)
	image.fill(Color("d8b46c"))
	var content:=image.save_png_to_buffer()
	var hash:=Catalog.digest(content).hex_encode()
	database[hash]=content
	var path:="packs/%s/%d/%s.png"%[id,rev,hash]
	return {"id":id,"version":rev,"kind":"png","sha256":hash,"bytes":content.size(),"path":path,"policy":"data_only",
		"host":"test.invalid","url":"https://test.invalid/"+path,"depends_on":[] if id=="core_shared" else (["core_shared","corridors"] if id=="city_aurelia" else ["core_shared"]),"required_for":[id]}

func catalog(rev:int) -> Dictionary:
	var rows:=[]
	for id in Catalog.IDS:
		if id!="pc_ultra": rows.append(leaf(id,rev))
	return {"schema_version":1,"game_version":ProjectSettings.get_setting("application/config/version"),"min_build":1,"max_build":1,
		"engine":Engine.get_version_info().hash,"platform":"ios","renderer":"mobile","texture":"astc","generation":rev,"key_id":"test","packs":rows}

func signed(data:Dictionary) -> Dictionary:
	var body:=Catalog.canonical(data)
	return {"payload":body,"key_id":"test","signature":Marshalls.raw_to_base64(crypto.sign(HashingContext.HASH_SHA256,Catalog.digest(body.to_utf8_buffer()),key))}

func fresh():
	var s:=Store.new()
	s.base=dir
	s.policy.mobile=true
	s.policy.hosts=["test.invalid"]
	s.policy.keys={"test":key.save_to_string(true)}
	return s

func pump(s,network:bool) -> bool:
	for i in 100:
		if s.state=="queued" and s.transfer.state=="queued" and network:
			var t=s.transfer
			var data=database[t.row.sha256]
			if not t.response(t.token,200,'"v1"',"",data.size()) or not t.write(t.token,data): return false
		if s.state in ["active","staged"]: return true
		if not s.tick(): return false
	return false

func _initialize():
	if not OS.is_debug_build() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	call_deferred("run")

func run():
	key=crypto.generate_rsa(2048)
	dir="user://fixture-"+str(Time.get_ticks_usec())
	var marker:=FileAccess.open("user://tide.cfg",FileAccess.WRITE)
	marker.store_string("; negrWinter profile v9\n")
	marker.close()
	var before:=FileAccess.get_sha256("user://tide.cfg")
	var s=fresh()
	var m:=catalog(1)
	var env:=signed(m)
	var v:Dictionary=s.policy.inspect(env)
	check(not v.is_empty(),"signed catalog")
	if not v: quit(1);return
	check(Catalog.plan(v,"city_aurelia")==["core_shared","corridors","city_aurelia"],"saved city closure")
	check(Catalog.plan(v,"atlas",true).size()==8,"whole compatible offline set")
	check(Catalog.new().inspect(env).is_empty(),"untrusted key")
	var bad:=env.duplicate()
	bad.payload+=" "
	check(not s.policy.inspect(bad),"modified signature")
	for field in ["schema_version","engine","platform","texture","renderer","min_build","game_version"]:
		var invalid=m.duplicate(true)
		invalid[field]=2 if field in ["schema_version","min_build"] else "bad"
		check(not s.policy.inspect(signed(invalid)),"reject "+field)
	for field in ["path","url","kind","bytes","depends_on","sha256"]:
		var invalid=m.duplicate(true)
		invalid.packs[1][field]={"path":"../tide.cfg","url":"file:///bad","kind":"gd","bytes":-1,"depends_on":["unknown"],"sha256":"x"}[field]
		check(not s.policy.inspect(signed(invalid)),"reject "+field)
	var cyc=m.duplicate(true)
	cyc.packs[2].depends_on=["city_aurelia"]
	check(not s.policy.inspect(signed(cyc)),"cycle")
	cyc=m.duplicate(true)
	cyc.packs.append(leaf("pc_ultra",1))
	check(not s.policy.inspect(signed(cyc)),"no PC on iOS")
	cyc=m.duplicate(true)
	cyc.packs.remove_at(3)
	check(not s.begin(signed(cyc),"city_aurelia",false),"missing saved city")
	check(s.begin(env,"city_aurelia",false),"clean transaction")
	var tr=s.transfer
	var data:PackedByteArray=database[tr.row.sha256]
	var n:=int(data.size()*.6)
	var old:int=tr.token
	check(tr.response(old,200,'"one"',"",data.size()) and tr.write(old,data.slice(0,n)),"first 60 percent")
	s.pause()
	check(not tr.write(old,data.slice(n)) and s.resume() and tr.received==n and tr.headers().has('If-Range: "one"'),"late completion ignored and resumed")
	var cr:="bytes %d-%d/%d"%[n,data.size()-1,data.size()]
	check(tr.response(tr.token,206,'"one"',cr,data.size()-n) and tr.write(tr.token,data.slice(n)),"206 append")
	check(pump(s,true) and s.publish_for_restart() and s.active.is_empty(),"staged transaction no remount")
	s=fresh()
	check(s.cold_open() and pump(s,false) and s.active.size()==3,"offline cold activation")
	var current=s.active.duplicate()
	check(not s.recycle(m.packs[0],true),"live pin")
	var rev2:=signed(catalog(2))
	check(s.begin(rev2,"city_morozov",false) and pump(s,true),"new generation staged")
	check(s._save("journal",s.pending),"interrupt before switch")
	var reboot=fresh()
	check(reboot.cold_open() and pump(reboot,false) and reboot.active==current,"interrupted update preserves old")
	check(s.publish_for_restart() and s.active==current,"old generation held")
	var cold=fresh()
	check(cold.cold_open() and pump(cold,false) and cold.active.has("city_morozov"),"new complete generation")
	check(not cold.begin(env,"city_morozov",false),"rollback defense")
	var broken:=FileAccess.open(cold.active.city_morozov,FileAccess.WRITE)
	broken.store_string("damaged")
	broken.close()
	var back=fresh()
	var returned=back.cold_open() and pump(back,false)
	check(returned and back.active==current and back.fallback_boot,"failed leaf falls back atomically")
	var unused:=leaf("atlas",5)
	var trash:=FileAccess.open(back._file(unused),FileAccess.WRITE)
	trash.store_buffer(database[unused.sha256])
	trash.close()
	check(not back.recycle(unused,false) and back.recycle(unused,true),"confirmed inactive recycle")
	for scenario in ["range","etag","restart","space","hash","length","416","portal","disk","truncated"]:
		var t:=Transfer.new()
		var row:Dictionary=m.packs[0]
		var root_path:String=dir+"/"+scenario
		if scenario=="space":
			t.space_probe=func():return 0
			check(not t.queue(root_path,row) and t.reason=="space","reserve")
			continue
		t.queue(root_path,row)
		if scenario=="portal":
			check(not t.response(t.token,302,'"one"',"",0),"redirect denied")
			continue
		t.response(t.token,200,'"one"',"",data.size())
		if scenario=="disk":
			t.space_probe=func():return 0
			check(not t.write(t.token,data),"disk pressure mid-write")
			continue
		if scenario=="hash":
			var wrong:=data.duplicate()
			wrong[0]=0
			check(t.write(t.token,wrong) and not t.step() and t.reason=="hash","hash mismatch")
			continue
		if scenario=="length":
			check(not t.write(t.token,data+data),"oversize")
			continue
		t.write(t.token,data if scenario=="416" else data.slice(0,n))
		t.pause()
		t.queue(root_path,row)
		match scenario:
			"range": check(not t.response(t.token,206,'"one"',"bytes 0-8/9",9),"bad range")
			"etag": check(t.response(t.token,206,'"two"',cr,data.size()-n) and t.received==0 and t.headers().size()==1,"changed ETag")
			"restart": check(t.response(t.token,200,'"one"',"",data.size()) and t.write(t.token,data) and t.step(),"200 restart truncates")
			"416": check(t.response(t.token,416,'"one"',"bytes */%d"%data.size(),0) and t.step(),"416 complete rehash")
			"truncated": check(not t.response(t.token,206,'"one"',cr,1),"short body")
	var transport:=Delivery.new()
	root.add_child(transport)
	transport.store=fresh()
	transport.store.begin(signed(catalog(6)),"city_morozov",false)
	transport.run()
	transport._process(.01)
	check(not transport.http and transport.store.state=="paused","no live endpoint")
	check(transport.cancel() and transport.store.state=="unavailable" and not transport.http,"cancel paused intent")
	var extra:=m.duplicate(true)
	extra.packs[1]["script"]="unexpected"
	check(not s.policy.inspect(signed(extra)),"closed leaf schema")
	var pending=fresh()
	check(pending.cold_open() and pump(pending,false) and pending.active==current,"cold restore before cancel")
	check(pending.begin(signed(catalog(7)),"city_xinhai",false) and pending.cancel() and pending.active==current,"cancel keeps active generation")
	transport.free()
	archives()
	check(FileAccess.get_sha256("user://tide.cfg")==before,"future slot unchanged")
	print("PACK_TESTS ",checks," failed=",failures)
	quit(int(failures!=0))

# A real pack file in a disposable profile. Only the private reader sees it.
func archive_row(id:String, filename:String, data:PackedByteArray, count:=1) -> Dictionary:
	var path:=dir+"/"+id+".pck"
	var builder:=PCKPacker.new()
	assert(builder.pck_start(path)==OK)
	for i in count:
		var name:=filename if i==0 else "item%d.png"%i
		assert(builder.add_file_from_buffer("res://media/"+id+"/"+name,data)==OK)
	assert(builder.flush()==OK)
	var blob:=FileAccess.get_file_as_bytes(path)
	var hash:=Catalog.digest(blob).hex_encode()
	database[hash]=blob
	var row:=leaf(id,10)
	row.merge({"sha256":hash,"kind":"pck","bytes":blob.size(),"path":"packs/%s/10/%s.pck"%[id,hash]},true)
	row.url="https://test.invalid/"+row.path
	return row

func archives():
	dir+="/v2"
	assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
	var m:=catalog(10)
	m.schema_version=2
	m.packs.clear()
	var png:PackedByteArray=database[leaf("core_shared",2).sha256]
	for id in Catalog.IDS:
		if id=="pc_ultra": continue
		var audio:bool=id=="audio_extra"
		var data:=FileAccess.get_file_as_bytes("res://assets/transport/motor.ogg") if audio else png
		m.packs.append(archive_row(id,"motor.ogg" if audio else "sign.png",data,32 if id=="core_shared" else 1))
	var s=fresh()
	var envelope:=signed(m)
	check(s.begin(envelope,"city_morozov",false) and s.order==["core_shared","city_morozov"],"PCK fast path")
	check(pump(s,true) and s.done==s.total and s.publish_for_restart(),"PCK progressive directory verification")
	var cold=fresh()
	check(cold.cold_open() and pump(cold,false) and cold.media_bytes("core_shared","item31.png")==png,"PCK cold offline")
	check(not FileAccess.file_exists("res://media/core_shared/sign.png"),"no resource mount")
	check(cold.media_bytes("core_shared","../sign.png").is_empty(),"no traversal")
	check(cold.begin(envelope,"city_morozov",true) and pump(cold,true) and cold.publish_for_restart(),"expand offline without redownloading core")
	var all_packs=fresh()
	check(all_packs.cold_open() and pump(all_packs,false) and all_packs.media.size()==8,"offline four cities corridors Atlas and audio")
	check(all_packs.media_bytes("audio_extra","motor.ogg")==FileAccess.get_file_as_bytes("res://assets/transport/motor.ogg"),"Ogg byte identity")
	for name in ["entry.gd","a.tscn","x.png.remap","bad.png"]:
		var bad=m.duplicate(true)
		bad.generation=11
		bad.packs[0]=archive_row("core_shared",name,png if name!="bad.png" else PackedByteArray(Array(png).slice(1)))
		var next=fresh()
		check(next.begin(signed(bad),"city_morozov",false) and not pump(next,true) and next.error=="entry","reject signed "+name)
	check(all_packs.media_bytes("core_shared","sign.png")==png,"failed packs cannot alter current generation")
