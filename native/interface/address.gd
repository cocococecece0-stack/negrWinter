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

# Plain X Z is always a country address, independent of the viewed chart.
# A city name switches to local metres. Only real, named decks are valid.
static func coordinates(query:String) -> Array:
	const Town=preload("geography.gd")
	const Geo=preload("../country/geo.gd")
	var values:=query.strip_edges().to_lower().replace("−","-").replace(", ", " ").replace(",",".").replace(";", " ").replace("/", " ").split(" ",false)
	if values.size()<2: return []
	var scope:=5
	for i in 4:
		if values[0]==Town.TITLES[i].to_lower():
			scope=i
			values.remove_at(0)
			break
	if values[0] in ["мир","world"] and scope==5: values.remove_at(0)
	if values.size() not in [2,3]: return []
	if not values[0].is_valid_float() or not values[1].is_valid_float(): return []
	var p:=Vector2(values[0].to_float(),values[1].to_float())
	var bounds:Rect2=Geo.WORLD if scope==5 else Town.LIMIT[scope]
	if not p.is_finite() or not bounds.has_point(p): return []
	var deck:=0
	if values.size()==3:
		if not values[2].is_valid_int(): return []
		deck=values[2].to_int()
		if deck!=0 and not (scope==3 and deck in [32,64] or scope==1 and deck==48): return []
		if scope==3 and deck==64 and not Rect2(16137,8.5,26,26).has_point(p): return []
		if scope==3 and deck==32 and not Rect2(16136,-56.5,28,156).has_point(p): return []
	return [scope,["%s / %s"%[str(p.x),str(p.y)],p,"pin",deck]]
