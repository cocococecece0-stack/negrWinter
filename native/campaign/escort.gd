extends RefCounted
## Walk *with* one of the existing market couriers. The original pedestrian
## graph owns his job, acceleration, waits, collision probes and gates.
const SPAN := 6.
var partner
var previous := Vector3.ZERO
var walker := Vector3.ZERO
var metres := 0.
var answer

func clear():
	partner = null
	answer = null
	metres = 0.

func sample(street, player: Vector3):
	answer = null
	var pos: Vector3 = street.to_local(player)
	if pos.y>2.5 or absf(pos.z-70.)>4.8:
		clear()
		return
	if not is_instance_valid(partner) or partner.get_parent()!=street or partner.position.distance_to(pos)>5.5:
		clear()
		for j in [1,3,5]:
			var actor = street.actors[j]
			if actor.position.distance_to(pos)<4.6:
				partner = actor
				previous = pos
				walker = actor.position
				break
		return
	var dx := pos.x-previous.x
	var step: float = partner.position.x-walker.x
	previous = pos
	walker = partner.position
	if absf(dx)>2.:
		clear()
		return
	var on_span := (pos.x>=28. and pos.x<=72.) or (pos.x>=128. and pos.x<=172.)
	if on_span and dx*step>0.: metres += minf(absf(dx),absf(step))
	if metres>=SPAN and pos.distance_to(walker)<3.1: answer = partner
