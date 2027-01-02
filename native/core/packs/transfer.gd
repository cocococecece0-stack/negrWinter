extends RefCounted
## One in-flight blob. The caller pumps at most one 64 KiB chunk per frame.
const CHUNK:=65536
const RESERVE:=32*1024*1024
var state:="unavailable"
var reason:=""
var row:Dictionary
var file:FileAccess
var part:String
var target:String
var etag:=""
var received:=0
var checked:=0
var token:=0
var hasher:HashingContext
var space_probe:Callable
var restarted:=false
var repairable:=false
var deadline:=0

func _close():
	if file: file.close()
	file=null

func fail(why:String) -> bool:
	_close()
	state="failed"
	reason=why
	token+=1
	return false

func pause():
	if state in ["active","staged","ready","unavailable"]: return
	_close()
	token+=1
	state="paused"

func available() -> int:
	if space_probe.is_valid(): return space_probe.call()
	return DirAccess.open(target.get_base_dir()).get_space_left()

func _length(p:String) -> int:
	var f:=FileAccess.open(p,FileAccess.READ)
	return f.get_length() if f else 0

func queue(root:String,verified:Dictionary, repair:=false) -> bool:
	_close()
	if not root.begins_with("user://") or ".." in root or not verified.get("sha256") is String or verified.sha256.length()!=64 or not verified.sha256.is_valid_hex_number(false) or not verified.get("kind") in ["png","ogg","pck"]: return fail("path")
	row=verified.duplicate(true)
	received=0
	checked=0
	token+=1
	reason=""
	restarted=false
	target=root.path_join(row.sha256+"."+row.kind)
	part=target+".part"
	if DirAccess.make_dir_recursive_absolute(root)!=OK: return fail("directory")
	repairable=repair
	if FileAccess.file_exists(target):
		if _length(target)==row.bytes: return _verify(target)
		if not _discard_damaged():return fail("damaged_cache")
	return _prepare()

# Only a foreground retry may replace a failed, unmounted digest. Offline
# readers never mutate current/previous, even when one snapshot is torn.
func _discard_damaged()->bool:
	if not repairable or DirAccess.remove_absolute(target)!=OK:return false
	repairable=false
	received=0
	checked=0
	token+=1
	return true

func _saved_tag(path:String)->String:
	var tag_file:=path+".etag"
	return FileAccess.get_file_as_string(tag_file) if FileAccess.file_exists(tag_file) and _length(tag_file)<=128 else ""

# Size is only a reservation hint. Each present or resumed file must still
# pass the full signed digest and archive reader before it can be published.
func missing(path:String,size:int)->int:
	if _length(path)==size:return 0
	var partial:=path+".part"
	var saved:=_length(partial)
	if saved<=size and _strong(_saved_tag(partial)):return size-saved
	return size

func _prepare()->bool:
	etag=_saved_tag(part)
	received=_length(part)
	if received>row.bytes or not _strong(etag):
		received=0
		etag=""
	if available()<int(row.bytes)-received+RESERVE: return fail("space")
	return _queue()

func _queue() -> bool:
	state="queued"
	deadline=Time.get_ticks_msec()+30000
	return true

func _strong(value:String) -> bool:
	if value.length()<3 or value.length()>128 or not value.begins_with('"') or not value.ends_with('"'): return false
	for ch in value.substr(1,value.length()-2):
		if ch.unicode_at(0)<33 or ch.unicode_at(0)>126 or ch=='"': return false
	return true

func headers() -> PackedStringArray:
	var h:=PackedStringArray(["Accept-Encoding: identity"])
	if received:
		h.append("Range: bytes=%d-"%received)
		h.append("If-Range: "+etag)
	return h

func response(epoch:int, code:int, tag:String, content_range:String, count:int) -> bool:
	if epoch!=token or state!="queued": return false
	if not _strong(tag): return fail("etag")
	if code==416 and received==row.bytes and etag==tag and content_range=="bytes */%d"%row.bytes:
		return _verify(part)
	if code==416 or (code==206 and tag!=etag):
		if restarted: return fail("range")
		restarted=true
		received=0
		etag=""
		token+=1
		return _queue()
	if code==200:
		if content_range!="": return fail("range")
		received=0
	elif code==206:
		if received==0 or content_range!="bytes %d-%d/%d"%[received,row.bytes-1,row.bytes]: return fail("range")
	else: return fail("http")
	if count<=0 or count!=int(row.bytes)-received: return fail("length")
	if available()<count+RESERVE: return fail("space")
	file=FileAccess.open(part, FileAccess.READ_WRITE if received else FileAccess.WRITE)
	if not file or file.get_length()!=received: return fail("disk")
	file.seek(received)
	var meta:=FileAccess.open(part+".etag", FileAccess.WRITE)
	if not meta or not meta.store_string(tag): return fail("disk")
	meta.close()
	etag=tag
	state="downloading"
	return true

func write(epoch:int, chunk:PackedByteArray) -> bool:
	if epoch!=token or state!="downloading": return false
	if chunk.is_empty() or chunk.size()>CHUNK or received+chunk.size()>row.bytes: return fail("length")
	if available()<int(row.bytes)-received+RESERVE: return fail("space")
	if not file.store_buffer(chunk) or file.get_error()!=OK: return fail("disk")
	received+=chunk.size()
	deadline=Time.get_ticks_msec()+30000
	if received==row.bytes:
		_close()
		return _verify(part)
	return true

func _verify(path:String) -> bool:
	file=FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length()!=row.bytes: return fail("length")
	received=int(row.bytes)
	checked=0
	state="verify"
	hasher=HashingContext.new()
	return hasher.start(HashingContext.HASH_SHA256)==OK or fail("hash")

func step() -> bool:
	if state!="verify": return false
	var chunk:=file.get_buffer(mini(CHUNK,received-checked))
	if chunk.is_empty() or hasher.update(chunk)!=OK: return fail("read")
	checked+=chunk.size()
	if checked<received: return true
	var existing:=file.get_path()==target
	_close()
	if hasher.finish().hex_encode()!=row.sha256:
		if existing and _discard_damaged():return _prepare()
		if not existing: DirAccess.remove_absolute(part)
		return fail("hash")
	if not existing:
		if FileAccess.file_exists(target) or DirAccess.rename_absolute(part,target)!=OK: return fail("staging")
		if FileAccess.file_exists(part+".etag"): DirAccess.remove_absolute(part+".etag")
	state="staged"
	return true
