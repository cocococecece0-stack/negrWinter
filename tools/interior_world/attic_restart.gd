extends "res://tools/interior_world/qualification.gd"
## Two processes and the normal slot loader. This award exists only in the
## disposable fixture, submitted to the same ledger as existing Noctis QA.
const Contract=preload("res://native/core/causal_v4/contract.gd")
const TOKEN="qa.noctis.memory"

func inspect_wall():
	var board=manager.kitchen.attic_corner
	check(board.is_visible_in_tree() and board.has_node("ArchivistJoinery"),"mounted board")
	check(board.cards.size()==Contract.ANCHORS,"all six labels")
	var keys:=demo.causal.db.anchors.keys() as Array
	keys.sort()
	check(Array(board.actual_ids)==keys and keys.has(TOKEN),"ledger ids")
	var found:=0
	for label in board.cards:
		if label.get_meta("anchor_id")==TOKEN: found+=1
	check(stream.active.finish.get_shader_parameter("seals")==keys.size(),"wax matches occupied cards")
	check(found==1 and demo.causal.db.get_projection("item",TOKEN).value==1,"one physical card and one item")
	print("ANCHORS ",keys," event=",demo.causal.db.anchors.get(TOKEN)," zone=",stream.zone)

func _run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	var fresh:bool="--write-attic" in args
	if not await launch_field(fresh):
		quit(1)
		return
	if fresh:
		await unlock_for_route()
		if not await visit_home("attic"):
			quit(1)
			return
	if stream.zone!="home/attic":
		push_error("Continue did not restore home/attic")
		quit(1)
		return
	var r=stream.active
	check(stream.lease=="attic" and city.district==10 and city.night_city.court==2,"Noctis attic")
	check(p.is_on_floor() and p.is_physics_processing(),"active control")
	if fresh:
		check(demo.causal.submit_command(Contract.command("item",TOKEN,demo.causal.current_region(),"qa.noctis.anchor.award")).ok,"disposable item")
		check(demo.causal.db.pin(TOKEN),"pin")
		await ticks(42)
		inspect_wall()
		await go(r.to_global(Vector3(3.57,0,5.25)))
		await use_at(r.to_global(r.LAMP))
		check(not r.lounge.visible,"lamp off")
		check(demo.world.save_world(),"save")
	else:
		inspect_wall()
		check(not r.lounge.visible,"lamp restored")
		demo.world.rewind_sector()
		await ticks(54)
		check(r.lounge.visible,"room rewind")
		inspect_wall()
		await leave_home(r,"noctis/2")
		check(demo.world.save_world(),"landed save")
	print("ATTIC_BOOT fresh=",fresh," checks=",checks," issues=",issues)
	quit(int(not issues.is_empty()))
