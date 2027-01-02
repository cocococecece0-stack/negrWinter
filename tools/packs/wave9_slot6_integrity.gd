extends "res://tools/packs/wave9_slot6_delivery.gd"
## Only runs in a fresh disposable profile. Install and supersede the real
## archives, then tear one byte of the second generation and boot offline.
const Catalog=Store.Catalog
var crypto:=Crypto.new()
var secret:CryptoKey
var count:=0
var failures:=[]
var first:Dictionary

func check(value:bool,tag:String):
	count+=1
	if not value:failures.append(tag)
	print("PASS " if value else "FAIL ",tag)

func configure(store):
	super.configure(store)
	store.policy.keys["other-qa"]=secret.save_to_string(true)

func signed(manifest:Dictionary)->Dictionary:
	var m:=manifest.duplicate(true)
	m.key_id="other-qa"
	var text:=Catalog.canonical(m)
	var bytes:=crypto.sign(HashingContext.HASH_SHA256,Catalog.digest(text.to_utf8_buffer()),secret)
	return {"key_id":m.key_id,"payload":text,"signature":Marshalls.raw_to_base64(bytes)}

func store_for_test():
	var store:=Store.new()
	configure(store)
	return store

func run():
	if FileAccess.file_exists(Store.ROOT+"/current"):
		quit(2)
		return
	secret=crypto.generate_rsa(2048)
	var a=store_for_test()
	var m:Dictionary=JSON.parse_string(envelope.payload)
	var v=a.policy.inspect(envelope)
	check(not v.is_empty(),"signed import")
	for field in ["engine","renderer","texture","platform","game_version","schema_version","min_build"]:
		var wrong:=m.duplicate(true)
		wrong[field]=99 if field in ["min_build","schema_version"] else "other"
		check(not a.policy.inspect(signed(wrong)),"reject "+field)
	var tampered:=envelope.duplicate()
	tampered.payload+=" "
	check(not a.policy.inspect(tampered),"wrong signature")
	var t=Transfer.new()
	t.space_probe=func():return 16
	check(not t.queue(Store.ROOT,v.rows.atlas) and t.reason=="space","disk reserve")
	var reader:=Store.Archive.new()
	var one:String=source+"/"+v.rows.atlas.sha256+".pck"
	check(reader.begin(one,"atlas",true,not mobile) and not reader.step(),"cross-profile GPU data")
	reader=Store.Archive.new()
	check(reader.begin(one,"core_shared",true,mobile) and not reader.step(),"path conflict")
	var wrong_pack:=PCKPacker.new()
	var invalid:=Store.ROOT+"/bad.pck"
	check(wrong_pack.pck_start(invalid)==OK and wrong_pack.add_file_from_buffer("res://media/atlas/script.gd",PackedByteArray([1,2,3,4]))==OK and wrong_pack.flush()==OK,"wrong type fixture")
	reader=Store.Archive.new()
	check(reader.begin(invalid,"atlas",true,mobile) and not reader.step(),"refuse script entry")
	check(a.begin(envelope,"atlas",false) and await pump(a) and a.publish_for_restart(),"durable install")
	first=a._record("current")
	var b=store_for_test()
	check(b.cold_open() and await pump(b) and b.state=="active","cold verify")
	check(not b.recycle(v.rows.atlas,true),"active pinned")
	# Produce a different valid container for the same image (256B alignment).
	var second:=m.duplicate(true)
	second.generation=2
	var row:Dictionary=second.packs[1]
	var config:=ConfigFile.new()
	if config.load(Plates.SOURCES.atlas+".import")!=OK:
		quit(1)
		return
	var src:String=config.get_value("remap","path.astc" if mobile else "path.bptc")
	var pack:=PCKPacker.new()
	var temp:=Store.ROOT+"/staged.pck"
	check(pack.pck_start(temp,256)==OK and pack.add_file(Plates.key("atlas"),src)==OK and pack.flush()==OK,"new revision")
	row.sha256=FileAccess.get_sha256(temp)
	row.bytes=FileAccess.open(temp,FileAccess.READ).get_length()
	row.version=2
	row.path="packs/atlas/2/"+row.sha256+".pck"
	row.url="https://test.invalid/"+row.path
	var target:String=b._file(row)
	check(row.sha256!=v.rows.atlas.sha256 and DirAccess.rename_absolute(temp,target)==OK,"immutable digest")
	check(b.begin(signed(second),"atlas",false) and await pump(b),"staged data")
	check(b._record("current")==first,"unpublished restart still points to old data")
	check(b.publish_for_restart() and b._record("previous")==first,"atomic switch")
	var f:=FileAccess.open(target,FileAccess.READ_WRITE)
	f.seek(160)
	f.store_8(f.get_8()^255)
	f.close()
	var c=store_for_test()
	check(c.cold_open() and await pump(c) and c.fallback_boot and c.active.atlas==c._file(v.rows.atlas),"corrupt bytes rollback")
	f=FileAccess.open(target,FileAccess.READ_WRITE)
	f.resize(123)
	f.close()
	args.append("--rollback")
	check(await show(),"truncated current boots previous through BootShell")
	if current_scene:unload_current_scene()
	for i in 6:await process_frame
	print("W9_INTEGRITY checks=",count," failures=",failures)
	quit(int(not failures.is_empty()))
