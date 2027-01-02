extends RefCounted
## Slot-independent local diagnostic for support. No identifiers, file names,
## scene references, save values or device identifiers are recorded.
const PATH="user://startup-v1.json"
const LIMIT=32
const MAX_BYTES=16384
# Keep stage identifiers stable for support. Never echo strings read from disk.
const NAMES:={
	"shell":"окно запуска", "title_link":"загрузка меню", "title_ready":"меню готово",
	"read_header":"проверка слота", "atlas_resources":"ресурсы Атласа",
	"atlas_link":"зависимости Атласа", "atlas_instantiate":"создание Атласа",
	"atlas_generate":"построение Атласа", "atlas_built":"Атлас собран",
	"atlas_tick":"физика Атласа", "atlas_draw":"первый кадр Атласа",
	"atlas_released":"выгрузка Атласа", "field_link":"зависимости района",
	"field_scene":"загрузка сцены района", "field_instantiate":"создание района",
	"field_save":"чтение прогресса", "field_streets":"загрузка улиц",
	"field_interiors":"помещения", "field_player":"подготовка персонажа",
	"field_sectors":"ближние участки", "field_systems":"системы района",
	"field_attached":"подключение района", "field_tick":"первый шаг района",
	"field_draw":"первый кадр района", "field_physics":"физика района",
	"field_stream_ready":"район загружен", "suspended":"приложение приостановлено",
	"cancelled":"переход отменён", "load_error":"ошибка загрузки"
}
static var events:Array=[]
static var previous:={}
static var start_us:=0
static var pending:=false
static var sequence:=0

static func begin()->int:
	if not start_us:
		for path in [PATH,PATH+".tmp"]:
			if not FileAccess.file_exists(path):continue
			var f:=FileAccess.open(path,FileAccess.READ)
			if not f or f.get_length()>MAX_BYTES:continue
			var json:=JSON.new()
			if json.parse(f.get_as_text())!=OK:continue
			var last=json.data
			if not last is Dictionary or last.get("schema")!=1 or not last.get("pending") is bool:continue
			var event=last.get("last")
			if not event is String or not NAMES.has(event):continue
			# A committed completed launch wins over a stale temp file.
			if not last.pending:break
			var elapsed=last.get("ms")
			if elapsed is float and elapsed>=0. and elapsed<=31536000000.:
				previous={"last":event,"elapsed_ms":int(elapsed)}
			break
	sequence+=1
	start_us=Time.get_ticks_usec()
	events.clear()
	mark("shell")
	return sequence

static func mark(stage:String,error:=OK,done:=false):
	if not start_us or not NAMES.has(stage):return
	var mem:=OS.get_memory_info()
	var row:={"stage":stage,"ms":(Time.get_ticks_usec()-start_us)/1000,
		"static":OS.get_static_memory_usage(),"peak":OS.get_static_memory_peak_usage(),
		"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))}
	if mem.get("available",-1)>0:row.available=mem.available
	if DisplayServer.get_name()!="headless":
		row.video=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	if error!=OK:row.error=error
	if events.size()>=LIMIT:events.pop_front()
	events.append(row)
	pending=not done
	var bytes:=JSON.stringify(report()).to_utf8_buffer()
	if bytes.size()>MAX_BYTES:return
	var file:=FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if not file:return
	var written:=file.store_buffer(bytes) and file.get_error()==OK and file.get_position()==bytes.size()
	file.close()
	# A storage failure must never block play, autosave or recovery.
	if written:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH+".tmp"),ProjectSettings.globalize_path(PATH))

static func report()->Dictionary:
	var row:Dictionary=events.back() if events else {}
	return {"schema":1,"pending":pending,"last":row.get("stage","idle"),"ms":row.get("ms",0),
		"renderer":RenderingServer.get_current_rendering_method(),
		"profile":"mobile" if OS.get_name()=="iOS" or "--touch" in OS.get_cmdline_user_args() else "desktop",
		"previous_unfinished":previous.duplicate(),"events":events.duplicate(true)}

static func describe()->String:
	if events.is_empty():return ""
	var row:Dictionary=events.back()
	var text:="Загрузка · %s · %d мс"%[NAMES[row.stage],row.ms]
	if row.has("error"):text+=" · код %d"%row.error
	if row.has("available"):text+=" · доступно системе %d МиБ"%int(row.available/1048576)
	return text

static func interruption()->String:
	if previous.is_empty():return ""
	return "Прошлая загрузка без отметки завершения · %s · %d мс. Причина неизвестна."%[
		NAMES[previous.last],previous.elapsed_ms]

static func summary()->String:
	var log:=report()
	var prev:String=previous.get("last","—")
	return "nw1 %s/%s %s %dms peak=%dMiB prev=%s"%[log.renderer,log.profile,log.last,log.ms,OS.get_static_memory_peak_usage()/1048576,prev]
