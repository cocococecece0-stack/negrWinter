extends "res://tools/living_v4/scene.gd"
## Exercise the existing production home and Echo pin capability without
## installing a second writer or synthetic UI snapshot.
const Contract=preload("res://native/core/causal_v4/contract.gd")
func _run():
	if not OS.get_cmdline_user_args().has("--life-test") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2);return
	await launch()
	manager=demo.causal.get_node_or_null("Neighborhood")
	var core=demo.causal
	if not demo.transit.opened:demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(18)
	await spawn(Vector3(-15.,0.,-1.3))
	await ticks(37)
	assert(manager.context().home and stream.inside)
	assert(core.submit_command(Contract.command("item","gift.bread","MOROZOV","qa.inventory.home")).ok)
	demo.world.create_checkpoint()
	assert(core.submit_command(Contract.command("item","gift.chain","MOROZOV","qa.inventory.later")).ok)
	var ui=demo.get_node("TouchControls").overlay.hub
	ui.open("items")
	await process_frame
	var own=ui.surface
	assert(own.active=="pocket" and own.entry.id=="life.pocket.alina" and own.anchor_id!="")
	var before:int=core.db.seq
	own.choose("anchor")
	assert(own.pending=="anchor" and core.db.seq==before)
	own.choose("cancel")
	assert(not own.pending and not core.db.anchors.has("gift.bread"))
	own.choose("anchor")
	own.choose("confirm")
	assert(core.db.anchors.has("gift.bread") and core.db.anchors.size()==1)
	if ui.visible:
		assert(ui.surface.entry.pinned and ui.surface.anchor_id=="")
		ui.close()
	ui.open("items")
	assert(ui.surface.stream.size()==2)
	var prev:=str(core.db.generation)
	demo.world.restore_checkpoint()
	await process_frame
	assert(not ui.visible and prev!=str(core.db.generation))
	assert(core.db.anchors.has("gift.bread") and core.get_projection("item","gift.chain").get("value",0)==0)
	ui.open("items")
	assert(ui.surface.stream.size()==1 and ui.surface.entry.pinned)
	ui.close()
	print("INVENTORY_ANCHOR_PASS cancel, real home capability, one pin, macro invalidation, retained anchor")
	quit()
