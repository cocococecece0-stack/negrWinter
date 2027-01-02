extends RefCounted
## Local release diagnostics. No gameplay saves, device identifiers or log text.
## The SceneTree owns callbacks. A second Hub or a sector swap cannot add a sampler.
const Startup=preload("res://native/core/boot/startup.gd")
const JOURNAL := "user://startup-v1."
const STAGES := ["ui_start","title_frame","shell_ready","shell_tick","shell_draw","scenic_title_ready",
	"save_header","request","resource_ready","instantiate_start","instantiate_end",
	"activation_start","activation_end","interactive_ready","blocked","field_request",
	"field_load_start","field_loaded","field_instantiated","field_mount","field_failed",
	"atlas_ui","atlas_apply","atlas_frame","field_ui","field_apply","field_frame",
	"suspend","resume","shutdown"]
const COUNT := 300
const LONG_US := 100000
const LIMIT := 8192
static var running := false
static var stages := []
static var previous := ""
static var prior_stage := ""
static var serial := 0
static var last_us := 0
static var peak_us := 0
static var slow := 0
static var next_write := 0
static var next_check := 0
static var pending := ""
static var last_error := 0
static var errors: Counter
static var sampled := false
static var writes_failed := false
static var profile := ""
static var data := [[], [], []]
static var index := 0
static var estimated_peak := 0
static var near_peak := 0
static var last_boot := ""
static var last_sample := 0
static var last_calls := 0
static var paused := false

class Counter extends Logger:
	var guard := Mutex.new()
	var counts := [0,0,0,0]
	func _log_error(_fn:String,_src:String,_line:int,_code:String,_why:String,
			_notify:bool,kind:int,_stack:Array[ScriptBacktrace]) -> void:
		if kind<0 or kind>=counts.size(): return
		guard.lock()
		counts[kind]+=1
		guard.unlock()
	func snapshot() -> Array:
		guard.lock()
		var result:=counts.duplicate()
		guard.unlock()
		return result

static func start():
	if running: return
	var tree:=Engine.get_main_loop() as SceneTree
	if not tree or not tree.root or not tree.root.is_inside_tree(): return
	running=true
	for i in 2:
		var path:=JOURNAL+str(i)
		if not FileAccess.file_exists(path): continue
		var f:=FileAccess.open(path,FileAccess.READ)
		if not f or f.get_length()>LIMIT: continue
		var parser:=JSON.new()
		if parser.parse(f.get_as_text())!=OK:continue
		var record=parser.data
		if not record is Dictionary or not record.get("body") is String: continue
		if not (record.get("seq") is float and record.seq>serial and record.seq<2147483647): continue
		if record.get("stage") not in STAGES or record.body.sha256_text()!=record.get("check"): continue
		serial=int(record.seq)
		previous=record.body
		prior_stage=record.stage
	errors=Counter.new()
	OS.add_logger(errors)
	tree.process_frame.connect(_tick)
	tree.root.tree_exiting.connect(_exit,CONNECT_ONE_SHOT)
	if DisplayServer.get_name()!="headless":
		var rid:=tree.root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid,true)
		RenderingServer.frame_post_draw.connect(_drawn)
		sampled=true
	mark("ui_start")
	_watch_shell()
	tree.scene_changed.connect(_watch_shell)

static func _watch_shell():
	var scene:Node=(Engine.get_main_loop() as SceneTree).current_scene
	if not scene or scene.scene_file_path!="res://native/core/boot/BootShell.tscn": return
	if not scene.is_connected("progress",_progress):
		last_boot=""
		if sampled: pending="title_frame"
		scene.connect("progress",_progress)
		scene.connect("interactive_ready",_interactive)

static func _interactive(_scene:Node):
	mark("interactive_ready")

static func _progress(dto:Dictionary):
	# Use state only. Do not persist the header, URL, location, slot or path.
	var stage:String={"preparing":"request","failed":"blocked","error":"blocked"}.get(dto.get("state",""),"")
	if dto.has("allowed"): stage="save_header" if dto.allowed else "blocked"
	if stage!="" and stage!=last_boot:
		last_boot=stage
		mark(stage)

static func mark(stage:String):
	if stage not in STAGES: return
	if running and stage in ["interactive_ready","request"] and stages and stages.back().get_slice(" ",1)==stage: return
	if not running:
		start()
		if stage=="ui_start": return
	if not running: return
	if stages.size()>=20: stages.pop_front()
	stages.append("%d %s %d" % [Time.get_ticks_msec(),stage,OS.get_static_memory_peak_usage()])
	if stage in ["field_request","field_failed","blocked","suspend","shutdown"]: pending=""
	if stage in ["resume","suspend"]:
		paused=stage=="suspend"
		last_us=0
	_write(stage)

static func applied(field:bool,quality:int,sun:DirectionalLight3D,flakes:Node3D):
	if not running: return
	var light:="н/д"
	if is_instance_valid(sun):
		light="%.1f м"%sun.directional_shadow_max_distance if sun.shadow_enabled else "выкл"
	profile="%s · тени %s · осадки %s"%[["Баланс","Высокий","Низкий"][clampi(quality,0,2)],
		light,("вкл" if flakes.visible else "выкл") if is_instance_valid(flakes) else "н/д"]
	var scene:="field" if field else "atlas"
	mark(scene+"_apply")
	if sampled: pending=scene+"_frame"

static func _drawn():
	if pending!="":
		var done:=pending
		pending=""
		mark(done)

static func _tick():
	if paused: return
	var now:=Time.get_ticks_usec()
	if sampled and now>=last_sample:
		last_sample=now+500000
		near_peak=maxi(near_peak,OS.get_static_memory_usage())
		last_calls=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		estimated_peak=maxi(estimated_peak,int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))
	if last_us:
		var gap:=now-last_us
		peak_us=maxi(peak_us,gap)
		if gap>=LONG_US: slow+=1
		var cpu:=0.
		var gpu:=0.
		if sampled:
			var rid:=(Engine.get_main_loop() as SceneTree).root.get_viewport_rid()
			cpu=RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		_sample(0,gap*.001)
		_sample(1,cpu)
		_sample(2,gpu)
		index=(index+1)%COUNT
	last_us=now
	if now>=next_check:
		next_check=now+1000000
		var n:=errors.snapshot()
		if now>=next_write or n[0]+n[2]+n[3]>last_error: _write("")

static func _sample(channel:int,ms:float):
	var series:Array=data[channel]
	if series.size()<COUNT: series.append(ms)
	else: series[index]=ms

static func _stats(channel:int) -> String:
	var a:Array=data[channel].filter(func(x):return x>0. and is_finite(x))
	if not a: return "н/д"
	a.sort()
	return "%.1f / %.1f / %.1f / %.1f (%d)" % [a[ceili(a.size()*.5)-1],
		a[ceili(a.size()*.95)-1],a[ceili(a.size()*.99)-1],a.back(),a.size()]

static func _warnings() -> String:
	var warnings:=PackedStringArray()
	if slow: warnings.append("пауза ≥100 мс")
	for k in 3:
		var samples:Array=data[k].filter(func(x):return x>0. and is_finite(x))
		if samples.size()<30: continue
		var budget:=1000./60. if Engine.max_fps==60 else 1000./30.
		var late:=samples.filter(func(x):return x>budget*1.05).size()
		if late>samples.size()*.05:
			warnings.append(["цикл","CPU","GPU"][k]+" вне бюджета +5%")
	if last_calls>450: warnings.append("отрисовок >450")
	if max(OS.get_static_memory_peak_usage(),near_peak)>536870912: warnings.append("Godot >512 МиБ")
	return "Пороги · "+(", ".join(warnings) if warnings else "без превышений в доступных данных")

static func _bytes(value:int) -> String:
	return str(value) if value>0 else "н/д"

static func _snapshot() -> String:
	var vp:Window=(Engine.get_main_loop() as SceneTree).root
	var counts:=errors.snapshot()
	var video:=int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	estimated_peak=maxi(estimated_peak,video)
	var graphics:="Данные отрисовки недоступны"
	if sampled:
		graphics="Примитивы %d · вызовы %d · компиляции при отрисовке %d"%[
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),last_calls,
			int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))]
	var engine:=Engine.get_version_info()
	var renderer:="headless" if not sampled else RenderingServer.get_current_rendering_method()
	var mode:=" · fixed step" if "--fixed-fps" in OS.get_cmdline_args() or "--fixed-step-test" in OS.get_cmdline_user_args() else ""
	return "\n".join([
		"negrWinter · %s · %s · %s%s"%[engine.string,OS.get_name(),renderer,mode],
		"%s · %s"%[vp.size,profile],
		"Лимит %d (0 без лимита) · 3D %d%% · MSAA %s"%[Engine.max_fps,roundi(100*vp.scaling_3d_scale),["выкл","2×","4×","8×"][vp.msaa_3d]],
		Startup.describe(),
		"мс   медиана / p95 / p99 / пик (до %d последних)"%COUNT,
		"Главный цикл   "+_stats(0),
		"Рендер CPU   "+_stats(1)+"   GPU   "+_stats(2),
		"Бюджет %.1f мс · пауз ≥100 мс %d · максимум %.1f мс"%[1000./(60 if Engine.max_fps==60 else 30),slow,peak_us*.001],
		graphics,_warnings(),
		"Godot байт %s · пик %s"%[_bytes(OS.get_static_memory_usage()),_bytes(maxi(OS.get_static_memory_peak_usage(),near_peak))],
		"Видео, оценка байт %s · пик выборки %s"%[str(video) if video else "н/д",str(estimated_peak) if estimated_peak else "н/д"],
		"Память процесса и температура не измерены.",
		"Ошибки %d · предупреждения %d · скрипт %d · шейдер %d"%counts,
		"мс от запуска · этап · пик Godot (байт, 0 нет данных)",
		"\n".join(stages)])

static func report() -> String:
	var text:=_snapshot()
	# Append once for display/copy only. Never nest history inside the journal.
	if not Startup.previous.is_empty():text+="\n"+Startup.interruption()
	if writes_failed: text+="\nНе удалось записать диагностику."
	if previous!="":
		var note:="штатный выход" if prior_stage=="shutdown" else "нет отметки выхода, причина неизвестна"
		text+="\n\nПредыдущий запуск · "+note+"\n"+previous
	return text

static func _write(stage:String):
	next_write=Time.get_ticks_usec()+15000000
	var counts:=errors.snapshot()
	last_error=counts[0]+counts[2]+counts[3]
	# Two alternating, bounded snapshots. Preserve the previous launch in RAM.
	if stage=="": stage=stages.back().get_slice(" ",1)
	var body:=_snapshot()
	var blob:=JSON.stringify({"seq":serial+1,"stage":stage,"body":body,"check":body.sha256_text()}).to_utf8_buffer()
	if blob.size()>LIMIT:
		writes_failed=true
		return
	var f:=FileAccess.open(JOURNAL+str((serial+1)%2),FileAccess.WRITE)
	if not f:
		writes_failed=true
		return
	if not f.store_buffer(blob): writes_failed=true
	f.flush()
	if f.get_error()!=OK: writes_failed=true
	f.close()
	serial+=1

static func _exit():
	if sampled: RenderingServer.frame_post_draw.disconnect(_drawn)
	mark("shutdown")
	OS.remove_logger(errors)
	errors=null
	running=false
