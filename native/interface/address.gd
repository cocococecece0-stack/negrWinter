extends RefCounted
## Optional atlas-only annotations, beside favourites. No save migrations.
## A stale annotation can never populate a missing or different waypoint.
static func file(slot:String) -> String:
	return "user://atlas_"+slot.validate_filename()+".cfg"

static func remember(slot:String,key:String,p:Vector2,floor_y:int,method:int):
	var cfg:=ConfigFile.new()
	var path:=file(slot)
	var result:=cfg.load(path)
	if result not in [OK,ERR_FILE_NOT_FOUND]: return
	if p.is_finite(): cfg.set_value("guidance",key,[p,floor_y,method])
	elif cfg.has_section_key("guidance",key): cfg.erase_section_key("guidance",key)
	else: return
	if cfg.save(path)!=OK: push_warning("Atlas annotation not saved")

static func restore(slot:String,key:String,p:Vector2,altitude:float) -> Vector2i:
	var fallback:=Vector2i(roundi(altitude),0)
	if not p.is_finite(): return fallback
	var cfg:=ConfigFile.new()
	if cfg.load(file(slot))!=OK: return fallback
	var row=cfg.get_value("guidance",key,[])
	if row is Array and row.size()==3 and row[0] is Vector2 and row[0].is_equal_approx(p) and row[1] is int and row[1] in [0,32,48,64] and row[2] is int and row[2] in range(5):
		return Vector2i(row[1],row[2])
	return fallback
