extends SceneTree
## Local byte ranges, no socket or installed app. The HTTPS/process tests
## are separate in district_check.py. Never run this in the user's profile.
const Delivery=preload("res://native/core/packs/delivery.gd")
const Catalog=preload("res://native/core/packs/catalog.gd")
const Transfer=preload("res://native/core/packs/transfer.gd")
const BASE="user://test-media"
const TAG='"revision-1"'
var failures:=[]
var checks:=0

func check(ok:bool,what:String):
	checks+=1
	if not ok:failures.append(what)

func _initialize():
	if not OS.has_feature("editor") or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w11-transport-") or DirAccess.dir_exists_absolute(BASE):
		quit(2)
		return
	call_deferred("run")

func run():
	var d:=Delivery.new()
	root.add_child(d)
	d.native_path(true,true)
	check(not d.authorize_network(true) and not d.can_download(),"unconfigured")
	d.store.policy.hosts=["localhost"]
	d.store.policy.keys={"offline":"not a trust anchor"}
	check(not d.authorize_network(false),"storage")
	d.native_path(false,false)
	check(d.authorize_network(true) and not d.can_download(),"offline")
	d.native_path(true,false)
	check(not d.can_download(),"metered")
	d.native_path(true,true)
	check(d.can_download() and not d.is_processing(),"no automatic request")
	var body:="original data from a disposable profile".to_utf8_buffer()
	var row:={"kind":"pck","sha256":Catalog.digest(body).hex_encode(),"bytes":body.size()}
	var t=d.store.transfer
	check(t.queue(BASE,row),"queue")
	d.store.state="queued"
	check(t.response(t.token,200,TAG,"",body.size()) and t.write(t.token,body.slice(0,7)),"start")
	d.store.state="downloading"
	var stale:int=t.token
	d.native_path(false,false)
	check(d.store.state=="paused" and not t.write(stale,body),"suspend token")
	d.native_path(true,true)
	check(not d.is_processing() and t.missing(t.target,body.size())==body.size()-7,"partial budget")
	check(t.queue(BASE,row) and t.received==7 and "If-Range: "+TAG in t.headers(),"strong tag")
	var content:="bytes 7-%d/%d"%[body.size()-1,body.size()]
	check(t.response(t.token,206,'"changed"',content,body.size()-7) and t.received==0 and t.headers().size()==1,"etag restart")
	check(not t.response(t.token,416,TAG,"bytes */0",0) and t.reason=="range","retry bounded")
	check(t.queue(BASE,row) and not t.response(t.token,206,TAG,"bytes 8-38/39",body.size()-7),"offset")
	check(t.queue(BASE,row) and not t.response(t.token,200,"W/"+TAG,"",body.size()),"weak ETag")
	check(t.queue(BASE,row) and t.response(t.token,200,TAG,"",body.size()) and t.received==0,"range ignored")
	check(t.write(t.token,body) and t.state=="verify","full body")
	t.pause()
	check(t.queue(BASE,row) and t.response(t.token,416,TAG,"bytes */%d"%body.size(),0),"complete 416")
	check(t.step() and t.state=="staged" and not FileAccess.file_exists(t.part),"verified publish")
	var reader:=Transfer.new()
	reader.space_probe=func():return 0
	check(reader.queue(BASE,row) and reader.step(),"offline existing low space")
	check(not reader.queue(BASE,{"kind":"pck","sha256":"b".repeat(64),"bytes":10}) and reader.reason=="space","new low space")
	d.free()
	print("WAVE11_TRANSPORT checks=",checks," errors=",failures)
	quit(int(not failures.is_empty()))
