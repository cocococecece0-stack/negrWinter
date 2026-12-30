extends RefCounted
## Optional presentation metadata only. The campaign owns its own journal and awards.
const KEY := "played_cutscenes"
var writable := true
var played := {}

func read(source: Dictionary):
	played.clear()
	writable=false
	var old=source.get(KEY,[])
	if old is Array:
		for id in old:
			if not id is String: return
			played[id]=true
	elif old is Dictionary and old.get("version")==1 and old.get("ids") is Dictionary:
		for id in old.ids:
			if not id is String or old.ids[id]!=true: return
		played=old.ids.duplicate()
	else: return
	writable=true

func finish(id: String, owner):
	if not writable: return
	if owner and (owner.transient or owner.has_meta("ticket_read_only")): return
	played[id]=true
	# Let the game's next normal save commit this with the rest of progress.
	if owner: owner.progress[KEY]={"version":1,"ids":played.duplicate()}
