extends RefCounted
## Slot-independent local diagnostic for support. No identifiers, file names,
## scene references, save values or device identifiers are recorded.
const PATH="user://startup-v1.json"
const LIMIT=32
const MAX_BYTES=16384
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
			if not last is Dictionary or last.get("pending")!=true:continue
			# An interrupted load isn't proof of a crash or a memory kill.
			var event=last.get("last")
			if event is String and event.length()<=40 and event.is_valid_identifier():
				previous={"last":event,"elapsed_ms":int(last.ms) if last.get("ms") is float else -1}
			break
	sequence+=1
	start_us=Time.get_ticks_usec()
	events.clear()
	mark("shell")
	return sequence

static func mark(stage:String,error:=OK,done:=false):
	if not start_us:return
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
	var file:=FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if not file:return
	var text:=JSON.stringify(report())
	if text.length()>MAX_BYTES:return
	file.store_string(text)
	var written:=file.get_error()==OK and file.get_position()==text.to_utf8_buffer().size()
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

static func summary()->String:
	var log:=report()
	var prev:String=previous.get("last","—")
	return "nw1 %s/%s %s %dms peak=%dMiB prev=%s"%[log.renderer,log.profile,log.last,log.ms,OS.get_static_memory_peak_usage()/1048576,prev]
