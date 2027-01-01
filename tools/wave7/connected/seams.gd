extends "res://tools/wave7/connected/closet.gd"
const C=preload("res://native/core/causal_v4/contract.gd")
func run():
	await boot(false)
	var core=scene.causal
	var db=core.db
	var zone:String=core.network.regions["ATLAS"][0]
	var before:Vector3=scene.hero.position
	var place:Dictionary=core.network.zones[zone]
	scene.hero.position=place.point+Vector3.UP*.03+place.along.cross(Vector3.UP)*2.55
	await frames(16)
	core.refresh()
	assert(core.has_zone(zone))
	var actual:Dictionary=core.strike(zone)
	assert(actual.ok)
	var source:String=core.last_hit(zone)
	assert(source!="" and db.children.has(source))
	scene.hero.position=before
	# Disposable load on the same ledger. In particular, filter before
	# indexing, and never expose a hidden parent to a public child.
	var group:=[]
	for i in 134:
		group.append(C.command("report","qa.note","ATLAS","qa.note."+str(i)))
	for at in range(0,group.size(),50):assert(db.transaction(group.slice(at,at+50)).ok)
	var pin:Dictionary=db.submit_command(C.command("item","qa.anker","ATLAS","qa.pin"))
	assert(pin.ok and db.pin("qa.anker"))
	var parent:=C.command("choice","qa.hidden","ATLAS","qa.secret")
	parent.visibility="private"
	var secret:Dictionary=db.submit_command(parent)
	var contact:Dictionary=db.submit_command(C.command("choice","life.alina.meet","ATLAS","qa.meet"))
	var photos:Dictionary=db.submit_command(C.command("report","qa.photo","ATLAS","qa.photo",1,[secret.event_id,contact.event_id],"all"))
	assert(photos.ok)
	var undo:Dictionary=db.submit_command(C.command("report","qa.archive","ATLAS","qa.revert"))
	assert(undo.ok and db.restore(undo.event_id).ok)
	print("REAL_EVENT ",source," target=",zone," children=",db.children[source])
	for viewport in [Vector2i(960,444),Vector2i(2436,1125)]:
		root.size=viewport
		hub.open("people")
		await frames(4)
		var snap:=JSON.stringify([db.events,db.anchors,db.archive,db.effective,db.generation,db.seq,db.tick])
		var ui=hub.surface
		await tap("app/seams")
		var j=ui.journal
		assert(j.index_by_id.has(source) and not j.index_by_id.has(secret.event_id))
		assert(j.index_by_id[photos.event_id].causes==[contact.event_id])
		layout()
		await tap("journal/filter/pinned")
		assert(j.selected_event==pin.event_id and j.status(j.selected)=="Якорь")
		await tap("journal/filter/lost")
		assert(j.selected_event==undo.event_id)
		await tap("journal/filter/people")
		assert(j.selected_event==contact.event_id)
		await tap("journal/link/"+photos.event_id)
		assert(j.selected_event==photos.event_id)
		await tap("journal/trail/back")
		assert(j.selected_event==contact.event_id)
		# Reach the physical event through the same paged list as a player.
		for i in 40:
			var pos:int=j.displayed.find(j.index_by_id[source])
			var key:="journal/event/"+str(pos)
			if ui.items.has(key):
				await tap(key)
				break
			await tap("journal/events/next")
		assert(j.selected_event==source)
		layout()
		var child:String=j.links[source][0]
		await tap("journal/link/"+child)
		assert(j.selected_event==child)
		await tap("journal/link/"+source)
		await tap("app/archive")
		assert(j.archive.any(func(row):return row.event_id==undo.event_id))
		await tap("app/events")
		layout()
		assert(snap==JSON.stringify([db.events,db.anchors,db.archive,db.effective,db.generation,db.seq,db.tick]))
		print("SEAMS viewport=",viewport," rows=",j.chronology.size()," hidden=true read_only=true")
		await tap("back")
		assert(not hub.visible and not paused)
	unload_current_scene()
	await frames(10)
	print("SEAMS_PASS")
	quit()
