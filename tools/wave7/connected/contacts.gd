extends "res://tools/living_v4/scene.gd"
## Reuse the existing positioned city route and USE interactions. No photos,
## new event commands, injected contacts or independent relationship flags.
var opened:=0

func _run():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").get_file().begins_with("w4-fixture-campaign-w7-"):
		quit(2)
		return
	root.size=Vector2i(960,444)
	await super()

func meet(who:String,offset:Vector3):
	await super(who,offset)
	await follow(who,"meet")

func shot(tag:String):
	if tag=="family_drawing":
		await follow("alina","child")
		check(opened==5,"four contacts and family history")

func touch_row(sheet,key:String):
	var button=sheet.items.get(key)
	assert(button and not button.disabled)
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=3
		e.position=button.get_global_rect().get_center()
		e.pressed=down
		root.push_input(e,true)
	await process_frame
	await process_frame

func follow(who:String,op:String):
	var evt:Dictionary=manager.life.event(who,op)
	if evt.is_empty():
		check(false,"Missing "+who+" "+op)
		return
	var hub=touch.overlay.hub
	var prior:String=JSON.stringify(demo.causal.db.events)
	hub.open("people")
	await process_frame
	await process_frame
	var sheet=hub.surface
	var journal=sheet.journal
	var id:="life."+who+".contact"
	var wanted:=-1
	for i in journal.contacts.size():
		if journal.contacts[i].id==id:wanted=i
	assert(wanted>=0)
	var key:="journal/contact/"+str(wanted)
	if not sheet.items.has(key):await touch_row(sheet,"journal/contacts/next")
	await touch_row(sheet,key)
	assert(journal.selected_contact==id)
	await touch_row(sheet,"journal/open/"+evt.event_id)
	check(sheet.active=="seams" and journal.selected_event==evt.event_id,"real event "+id+" "+op)
	assert(not journal.selected.has("participants") and not journal.selected.has("idempotency_key"))
	var private_copy:Dictionary=evt.duplicate(true)
	private_copy.visibility="private"
	private_copy.idempotency_key="background.note"
	assert(not journal.visible_event(private_copy,evt.region_id))
	check(prior==JSON.stringify(demo.causal.db.events),"read only "+who)
	print("CONTACT_PATH ",who," ",op," ",evt.event_id," ",journal.subject(journal.selected))
	opened+=1
	hub.close()
	await process_frame
