extends RefCounted
## A cut follows a confirmed action, never proximity or the contents of an
## old save. Starting to move, opening another sheet, or leaving cancels it.
var ticket:={}
var elapsed:=0.
var received:=0

func observe(film):
	var s=film.story
	cancel()
	if not s or s.memory.locked: return
	var log:Array=s.memory.data.get("log",[])
	if log.is_empty(): return
	var entry:Dictionary=log.back()
	var id:String=entry.get("event","")
	if id not in ["breach","passenger","answer","credits"]: return
	var actor=s.previous_speaker
	ticket={"event":id,"choice":int(entry.get("choice",0)),"count":log.size(),
		"zone":film.game.districts.district,"position":film.game.player.global_position,
		"actor":weakref(actor) if is_instance_valid(actor) else null}
	received+=1

func cancel():
	ticket.clear()
	elapsed=0.

func advance(film,dt:float):
	if ticket.is_empty(): return
	var g=film.game
	var s=film.story
	if g.leaving or g.districts.district!=ticket.zone or s.memory.locked or s.opened or \
		(not s.aisle.active and g.player.global_position.distance_squared_to(ticket.position)>.36) or \
		s.memory.data.get("log",[]).size()!=ticket.count:
		cancel()
		return
	elapsed+=dt
	if elapsed<.55: return
	var entry:=ticket.duplicate()
	cancel()
	if entry.event=="credits":
		if s.memory.id()=="free": film.after_credits(film.generation)
		return
	if entry.event=="answer" and s.memory.id()!="credits": return
	var who=entry.actor.get_ref() if entry.actor else null
	if is_instance_valid(who) and (not who.is_inside_tree() or not who.is_visible_in_tree()): who=null
	film.committed(entry.event,entry.choice,who,film.generation)

func input(event:InputEvent):
	if ticket.is_empty(): return
	if event.is_pressed() or event is InputEventScreenDrag or (event is InputEventJoypadMotion and absf(event.axis_value)>.22):
		cancel()
