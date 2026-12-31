extends "res://tools/living_v4/rules.gd"
const Lines=Model.Letters.Threads
func _initialize():
	life.core=port
	var all:={}
	var replies:={}
	var cases:=0
	for who in Lines.NAMES:
		ctx=context(who)
		var forms:Array=Lines.NAMES[who]
		var place:Array=Lines.PLACE[ctx.region_id]
		assert(forms.size()==6 and place.size()==6 and forms[0]==Model.Book.PEOPLE[who][0])
		for form in forms+place: assert(form and not "{" in form)
		cases+=12
		var available:={}
		act(who,"meet")
		act(who,"invite")
		port.db.advance(25.)
		act(who,"visit")
		act(who,"reply")
		var recent:=[]
		for i in 25:
			var offer:=get_req(who,"post")
			var index:int=life.offers[offer.target_ref].amount
			assert(index not in recent)
			recent.push_front(index)
			recent.resize(mini(recent.size(),10))
			var id:String=act(who,"post").event_id
			var event:Dictionary=port.db.by_id[id]
			assert(Model.Letters.state(life,who,event)==0)
			ctx.online=false
			port.db.advance(2.)
			assert(not life.snapshot(ctx).messages and Model.Letters.state(life,who,event)==1)
			var on_shift:=Model.Pop.shift(life.pop.records[who],event.tick)==1
			port.db.advance(17. if on_shift else 3.)
			assert(Model.Letters.state(life,who,event)==2)
			port.db.advance(4.)
			ctx.online=true
			assert(Model.Letters.state(life,who,event)==3 and life.snapshot(ctx).unread==1)
			act(who,"read")
			assert(life.snapshot(ctx).unread==0 and get_req(who,"read").is_empty())
		var last:=life.event(who,"post")
		port.db.advance(13.)
		assert(not port.db.restore(last.event_id,true).ok)
		var now:String=act(who,"post").event_id
		assert(port.db.restore(now,true).ok and life.event(who,"post").event_id==last.event_id)
		ctx.photo={"region_id":ctx.region_id,"timeline_id":str(port.db.generation),"free_camera":true,"evidence":false,"actors":[],"ref":"test"}
		var valid:=get_req(who,"post")
		assert(valid.kind=="share")
		ctx.photo.evidence=true
		assert(life.request(valid,ctx).status=="rejected")
		ctx.photo.evidence=false
		assert(life.request(valid,ctx).status=="accepted")
		port.db.advance(24.)
		act(who,"read")
		port.db=Disk.decode(Disk.encode(port.db))
		assert(port.db and life.event(who,"post").participants.has("photo.test"))
		for row in Lines.LINES[who]:
			assert(row.size()==3 and row[0] in Model.Letters.flags(life,who,ctx))
			for line in row.slice(1): assert(line.length()>=8 and line.length()<122 and not "{" in line)
			assert(not all.has(row[1]) and not replies.has(row[2]))
			all[row[1]]=true
			replies[row[2]]=true
			available[row[0]]=true
		print("FORMS ",who," · Написать ",forms[2]," · Разговор с ",forms[4]," · с " if who=="nikita" else " · из ",place[1]," · ",available.size()," contexts")
	assert(all.size()>=200 and not failures)
	print("W5_MESSAGES_PASS distinct_turns=",all.size()," distinct_replies=",replies.size()," forms=",cases," delayed_ack=150 recent_window=10 tests=",checks)
	quit()
