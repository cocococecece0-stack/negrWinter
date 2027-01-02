extends SceneTree
## Disposable profile only. The tests use the same report shown by Settings.
const Trail=preload("res://native/core/boot/startup.gd")
const Report=preload("res://native/interface/acceptance.gd")

func _initialize():
	call_deferred("test")

func put(path:String,data:String):
	var f:=FileAccess.open(path,FileAccess.WRITE)
	assert(f and f.store_string(data))
	f.close()

func test():
	if not OS.is_debug_build() or not "--disposable" in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	# Older valid entry plus torn successor. The parser must not log an engine error.
	var text:="field_request"
	put(Report.JOURNAL+"0",JSON.stringify({"seq":2,"stage":text,"body":text,"check":text.sha256_text()}))
	put(Report.JOURNAL+"1","{")
	put(Trail.PATH,JSON.stringify({"schema":1,"pending":true,"last":"arbitrary_user_label","ms":3}))
	put(Trail.PATH+".tmp",JSON.stringify({"schema":1,"pending":true,"last":"field_sectors","ms":1729}))
	Trail.begin()
	Report.start()
	var report:=Report.report()
	assert(report.contains("нет отметки выхода") and report.contains(text))
	assert(report.contains("ближние участки · 1729 мс") and not report.contains("arbitrary_user_label"))
	for i in 600:
		Report._sample(0,float((i%Report.COUNT)+1))
		Report.index=(Report.index+1)%Report.COUNT
	assert(Report._stats(0)=="150.0 / 285.0 / 297.0 / 300.0 (300)")
	for i in 40:Trail.mark("field_physics")
	Trail.mark("field_stream_ready",OK,true)
	Report.mark("field_apply")
	assert(not Trail.pending and Trail.events.size()==32)
	assert(Report.report().contains("район загружен") and not Report.writes_failed)
	assert(Report.report().count("ближние участки")==1)
	for path in [Report.JOURNAL+"0",Report.JOURNAL+"1",Trail.PATH]:
		var f:=FileAccess.open(path,FileAccess.READ)
		assert(f and f.get_length()<=(Trail.MAX_BYTES if path==Trail.PATH else Report.LIMIT))
	print("W11_REPORT_PASS ",Trail.summary()," ",Report._stats(0))
	quit()
