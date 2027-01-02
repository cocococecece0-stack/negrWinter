extends SceneTree
## Exercise a hostile index even when the whole-file envelope is authentic.
const Archive=preload("res://native/core/packs/media_archive.gd")
const D=Archive.District
var dir:=OS.get_environment("NW_PACK_OUT")
var mobile:=not "--pc" in OS.get_cmdline_user_args()
var count:=0
var failed:=0

func check(ok:bool,label:String):
	count+=1
	if not ok:
		printerr("FAIL ",label)
		failed+=1

func accepts(path:String,id:String,ios:bool)->bool:
	var archive:=Archive.new()
	return archive.begin(path,id,false,ios,true) and archive.step() and not archive.remaining

func edit(path:String,at:int,bytes:PackedByteArray)->bool:
	var f:=FileAccess.open(path,FileAccess.READ_WRITE)
	if not f:return false
	f.seek(at)
	return f.store_buffer(bytes)

func _initialize():
	if not OS.has_feature("editor") or not dir.is_absolute_path() or not "--disposable" in OS.get_cmdline_user_args():
		quit(2)
		return
	dir=dir.path_join("astc" if mobile else "bptc")
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("payload.json")))
	var target:=dir.path_join("probe.part")
	for row in manifest.packs:
		var path:=dir.path_join(row.path)
		check(accepts(path,row.id,mobile),"accept "+row.id)
		check(not accepts(path,"atlas",mobile),"wrong scope")
		if row.id in [D.CITY,D.ROADS] or D.Cities.GROUPS.has(row.id):
			check(not accepts(path,row.id,not mobile),"profile")
		var f:=FileAccess.open(path,FileAccess.READ)
		f.seek(24)
		var start:=f.get_64()
		var index:=f.get_64()
		f.seek(index+4)
		var n:=f.get_32()
		var offset:=index+8+n
		var first:=f.get_64()
		f.close()
		var cases:={"leaf":[start+first,"x".to_ascii_buffer()],"flags":[offset+32,PackedByteArray([1])],
			"offset":[offset,PackedByteArray([255,255,255,255])],"tail":[row.bytes,PackedByteArray([1])],
			"traversal":[index+8,"../".to_ascii_buffer()],"null":[index+9,PackedByteArray([0])],
			"script":[index+8+("media/"+row.id+"/").length(),"door.gdc".to_ascii_buffer()]}
		for label in cases:
			var test:Array=cases[label]
			check(DirAccess.copy_absolute(path,target)==OK and edit(target,test[0],test[1]) and not accepts(target,row.id,mobile),label)
		DirAccess.remove_absolute(target)
	print("DISTRICT_INTEGRITY checked=",count," failed=",failed)
	quit(int(failed>0))
