extends SceneTree
const Ports=preload("../../phone/ports.gd")
class World extends Node:
	var save_slot:="ticket_02"
class Runtime extends Node:
	var ABI:="nw.causal/4.1"
	var region:="CORRIDORS"
	var world=World.new()
	func current_region(): return region
	func get_projection(_domain,_id): return {}
class Provider extends Node:
	var requests:=0
	func ui_abi(): return "nw.ui/1"
	func ui_snapshot(ctx):
		return {"slot":ctx.slot,"region_id":ctx.region_id,"timeline_id":"chapter.qa","actions":{"record.qa":["read"]},"revision":1}
	func ui_request(cmd):
		requests+=1
		return {"status":"accepted","request_id":cmd.request_id}
class Host extends Node:
	var game:Node
	var field:=false
func _initialize(): call_deferred("run")
func run():
	var port=Ports.new()
	var host=Host.new()
	host.game=Node.new()
	root.add_child(host)
	host.add_child(host.game)
	var runtime=Runtime.new()
	var provider=Provider.new()
	host.game.add_child(runtime)
	runtime.add_child(runtime.world)
	host.game.add_child(provider)
	runtime.add_to_group("causal_v4")
	provider.add_to_group("wave4_ui")
	port.refresh(host)
	assert(port.scope.slot=="ticket_02" and port.scope.region_id=="CORRIDORS" and port.current_scope())
	assert(port.request("read","record.qa").status=="accepted")
	assert(port.request("read","record.qa").status=="accepted" and provider.requests==1)
	runtime.world.save_slot="ticket_03"
	assert(not port.current_scope() and port.request("read","record.qa").status=="unavailable")
	port.refresh(host)
	runtime.region="NOCTIS"
	assert(not port.current_scope() and port.request("read","record.qa").status=="unavailable")
	port.refresh(host)
	assert(port.current_scope() and port.scope.region_id=="NOCTIS" and port.scope.slot=="ticket_03")
	assert(port.request("read","record.qa").status=="accepted" and provider.requests==2)
	runtime.ABI="bad-version"
	port.refresh(host)
	assert(port.ledger==null and port.scope.slot!=runtime.world.save_slot)
	host.queue_free()
	print("PHONE_CAUSAL_ABI_PASS scene scoped, runtime ABI property, ticket_02/03, corridor, changed region, no double requests")
	quit()
