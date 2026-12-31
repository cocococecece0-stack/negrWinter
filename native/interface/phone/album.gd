extends RefCounted
## Local game viewport only. Media is separate from gameplay saves and evidence.
const CAP:=40
var folder:String
var files:=PackedStringArray()

func _init(slot:String):
	folder=ProjectSettings.globalize_path("user://album/"+slot).simplify_path()+"/"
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
	var evict:=PackedStringArray()
	var excess:=maxi(0,files.size()+1-CAP)
	if excess>0:
		for i in range(files.size()-1,-1,-1):
			if not metadata(files[i]).get("pinned",false): evict.append(files[i])
			if evict.size()>=excess: break
		if evict.size()<excess: return false
	var stamp:=int(Time.get_unix_time_from_system()*1000.)
	while FileAccess.file_exists(folder+str(stamp)+".webp"): stamp+=1
	var name:=str(stamp)+".webp"
	var tags:={"region_id":scope.region_id,"timeline_id":scope.timeline_id,"poi_id":context.get("poi_id",""),
		"weather":context.get("weather",""),"clock":context.get("clock",""),"actors":[] if free else context.get("visible_actor_ids",[]),
		"zoom":float(context.get("zoom",1.)),"pinned":false,"free_camera":free,"evidence":false}
	var width:=mini(frame.get_width(),floori(frame.get_height()*16./9.))
	var height:=floori(width*9./16.)
	var crop:=frame.get_region(Rect2i((frame.get_width()-width)/2,(frame.get_height()-height)/2,width,height))
	crop.resize(512,288,Image.INTERPOLATE_LANCZOS)
	var cfg:=ConfigFile.new()
	cfg.set_value("view","tags",tags)
	var tmp:=folder+name+".part"
	var sidecar:=folder+name+".cfg"
	if crop.save_webp(tmp,true,.85)!=OK: return false
	if cfg.save(sidecar+".part")!=OK:
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(sidecar+".part",sidecar)!=OK:
		DirAccess.remove_absolute(sidecar+".part")
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp,folder+name)!=OK:
		DirAccess.remove_absolute(sidecar)
		DirAccess.remove_absolute(tmp)
		return false
	files.insert(0,name)
	for old in evict:
		if not remove(old):
			remove(name)
			return false
	return true
