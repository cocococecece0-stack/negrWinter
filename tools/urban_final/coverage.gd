extends "res://tools/urban_final/parcels.gd"
## Count new street sockets separately from the existing roof and high orders.
## Cataloguing a parcel does not mean it received a new model.
const Hardware = preload("res://native/architecture_identity/batches.gd")
var installations := {}
var equipped := {}
var addresses := {}
var frontage_only := {}

func _inspect(key: Vector2i, body: Node3D, batch):
	if seen.has(key): return
	super._inspect(key,body,batch)
	var plan: Array = body.get_meta("parcels")
	for record in batch.owners[body.get_instance_id()]:
		var type: String = record[0]
		if not Hardware.HARDWARE.has(type): continue
		var at: Vector3 = record[1].origin-body.position
		# Canal survey indexes the bank before the side of the block.
		var index := 2*int(at.x>0)+int(at.z>0)
		if batch.library=="xinhai": index = 2*int(at.z>0)+int(at.x>0)
		var lot: P.Lot = plan[index]
		assert(lot.built() and lots.has(lot.id),str(key,lot.id,type))
		assert(signf(at.x)==signf(lot.base.x) and signf(at.z)==signf(lot.base.z))
		if type in ["ArcadeShoe","Fanlight"]: assert(not lot.entrance)
		if batch.library=="xinhai": assert(lot.kind!=P.Use.FERRY)
		var zone := lot.district
		if zone==8: zone += P.zone(key)
		elif zone==9: zone = 12+Bund.zone(key.y)
		if type!="CourtCut": frontage_only[lot.id] = true
		if not addresses.has(lot.id):
			addresses[lot.id] = true
			equipped[zone] = equipped.get(zone,0)+1
		installations[type] = installations.get(type,0)+1

func _run():
	await super._run()
	for zone in 15:
		print("ADDRESS ",zone," ",equipped.get(zone,0)," of ",counts[zone])
	assert(installations.size()==7)
	print("SOCKETS_PASS unique=",addresses.size()," facade=",frontage_only.size()," parts=",installations)
