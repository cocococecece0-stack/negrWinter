extends RefCounted
## Local game viewport only. Media is separate from gameplay saves and evidence.
const CAP:=40
var folder:String
var files:=PackedStringArray()

func _init(slot:String):
	folder="user://album/"+slot+"/"
	reload()

func reload():
	files.clear()
	if not DirAccess.dir_exists_absolute(folder): return
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".webp") and name.get_basename().is_valid_int() and FileAccess.file_exists(folder+name+".cfg"): files.append(name)
	files.sort()
	files.reverse()

func metadata(name:String)->Dictionary:
	if not files.has(name): return {}
	var cfg:=ConfigFile.new()
	if cfg.load(folder+name+".cfg")!=OK: return {}
	var value=cfg.get_value("view","tags",{})
	return value if value is Dictionary else {}

func remove(name:String)->bool:
	if not files.has(name) or metadata(name).get("pinned",false): return false
	if DirAccess.remove_absolute(folder+name)!=OK: return false
	DirAccess.remove_absolute(folder+name+".cfg")
	files.remove_at(files.find(name))
	return true

func add(frame:Image,scope:Dictionary,context:Dictionary,free:bool)->bool:
	if not frame or frame.is_empty(): return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	var stamp:=int(Time.get_unix_time_from_system()*1000.)
	while FileAccess.file_exists(folder+str(stamp)+".webp"): stamp+=1
	var name:=str(stamp)+".webp"
	var tags:={"region_id":scope.region_id,"timeline_id":scope.timeline_id,"poi_id":context.get("poi_id",""),
		"weather":context.get("weather",""),"clock":context.get("clock",""),"actors":[] if free else context.get("visible_actor_ids",[]),
		"pinned":false,"free_camera":free,"evidence":false}
	var width:=mini(frame.get_width(),floori(frame.get_height()*16./9.))
	var height:=floori(width*9./16.)
	var crop:=frame.get_region(Rect2i((frame.get_width()-width)/2,(frame.get_height()-height)/2,width,height))
	crop.resize(512,288,Image.INTERPOLATE_LANCZOS)
	var cfg:=ConfigFile.new()
	cfg.set_value("view","tags",tags)
	if crop.save_webp(folder+name,true,.85)!=OK: return false
	if cfg.save(folder+name+".cfg")!=OK:
		DirAccess.remove_absolute(folder+name)
		return false
	files.insert(0,name)
	var ordinary:=0
	for file in files.duplicate():
		if metadata(file).get("pinned",false): continue
		ordinary+=1
		if ordinary>CAP: remove(file)
	return true
