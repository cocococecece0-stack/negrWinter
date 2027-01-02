extends Node
## No endpoints, keys, network requests or global registration on startup.
## Add to the owning boot scene only after native storage policy is established.
signal changed(dto:Dictionary)
# Network is an explicit native opt-in. iOS must confirm the backup exclusion first.
var network_enabled:=false
var resume_on_foreground:=false
var online:=true # Existing non-native callers control network_enabled directly.

# Called on the game thread by the optional public iOS adapter. A path update
# cannot authorize storage, install trust, or start/restart a user transfer.
func native_path(available:bool,unmetered_wifi:bool):
	online=available
	wifi=available and unmetered_wifi
	if not can_download() and store.state in ["queued","downloading"]:
		pause()
	else:
		_emit()

func can_download()->bool:
	return network_enabled and online and (not wifi_only or wifi)

func authorize_network(storage_ready:bool) -> bool:
	network_enabled=storage_ready and not store.policy.keys.is_empty() and not store.policy.hosts.is_empty()
	if not network_enabled and http: pause()
	return network_enabled

func open_installed():
	if not store.cold_open():
		_emit()
		return
	run()

func request(envelope:Dictionary, region:String, full:bool) -> bool:
	if not store.begin(envelope,region,full):
		_emit()
		return false
	run()
	_emit()
	return true

var store:=preload("store.gd").new()
var http:HTTPClient
var wifi_only:=true
var wifi:=false
var sent:=false
var epoch:=-1
var keep=false
var held:=false
var last:={}

func _ready():
	set_process(false)

func run():
	if store.state=="paused" and not store.resume():
		_emit()
		return
	set_process(true)

func _close():
	if http: http.close()
	http=null
	if held:
		DisplayServer.screen_set_keep_on(keep)
		held=false

func cancel() -> bool:
	resume_on_foreground=false
	if not store.cancel(): return false
	_close()
	_emit()
	set_process(false)
	return true

func pause():
	_close()
	store.pause()
	_emit()
	set_process(false)

func _emit():
	var dto:=store.progress()
	dto["wifi_only"]=wifi_only
	dto["network_available"]=can_download()
	if dto!=last:
		last=dto
		changed.emit(dto.duplicate(true))

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and is_processing():
		resume_on_foreground=true
		pause()
	elif what==NOTIFICATION_APPLICATION_RESUMED and resume_on_foreground:
		resume_on_foreground=false
		run()

func _exit_tree():
	_close()
	store.pause()

func _process(_dt):
	var t=store.transfer
	if t.state in ["queued","downloading"] and store.state in ["queued","downloading"]:
		if not can_download():
			pause()
			return
		_poll(t)
	else: _close()
	store.tick()
	# Bound disk work per frame. A 512 MiB local file must not require 8192 frames.
	var until:=Time.get_ticks_usec()+1700
	for i in 31:
		if store.state!="verify" or Time.get_ticks_usec()>=until: break
		store.tick()
	if store.state=="staged": store.publish_for_restart()
	if store.state=="active" and store.candidate.get("district",false):
		if not preload("district.gd").activate(store):
			store.error="mount"
			store.state="failed"
	_emit()
	if store.state not in ["verify","queued","downloading"]:
		_close()
		set_process(false)

# Override only in the editor fixture to trust a loopback test CA.
func _connect_origin(client:HTTPClient,host:String)->Error:
	return client.connect_to_host(host,443,TLSOptions.client())

func _poll(t):
	if Time.get_ticks_msec()>t.deadline:
		t.fail("timeout")
		return
	if epoch!=t.token or not http:
		_close()
		sent=false
		epoch=t.token
		http=HTTPClient.new()
		http.read_chunk_size=t.CHUNK
		if _connect_origin(http,t.row.host)!=OK:
			t.fail("connect")
			return
		keep=DisplayServer.screen_is_kept_on()
		DisplayServer.screen_set_keep_on(true)
		held=true
	if http.poll()!=OK:
		t.fail("network")
		return
	match http.get_status():
		HTTPClient.STATUS_RESOLVING,HTTPClient.STATUS_CONNECTING,HTTPClient.STATUS_REQUESTING: return
		HTTPClient.STATUS_CONNECTED,HTTPClient.STATUS_BODY:
			if not sent:
				sent=true
				if http.request(HTTPClient.METHOD_GET,"/"+t.row.path,t.headers())!=OK: t.fail("request")
			elif http.has_response():
				var headers:={}
				for line in http.get_response_headers():
					var key:=line.get_slice(":",0).strip_edges().to_lower()
					if key in headers and key in ["etag","content-range","content-length","content-encoding"]:
						t.fail("headers")
						return
					headers[key]=line.substr(line.find(":")+1).strip_edges()
				if headers.get("content-encoding","identity")!="identity" or http.is_response_chunked():
					t.fail("encoding")
					return
				t.response(epoch,http.get_response_code(),headers.get("etag",""),headers.get("content-range",""),http.get_response_body_length())
			elif http.get_status()==HTTPClient.STATUS_BODY:
				var buf:=http.read_response_body_chunk()
				if buf.size(): t.write(epoch,buf)
			else: t.fail("truncated")
		HTTPClient.STATUS_CANT_RESOLVE: t.fail("dns")
		HTTPClient.STATUS_TLS_HANDSHAKE_ERROR: t.fail("tls")
		_: t.fail("disconnected")
