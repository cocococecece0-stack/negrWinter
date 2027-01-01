extends "stage_sheet.gd"
const Catalog=preload("res://native/transport/garage/catalog.gd")
const Hold=preload("res://native/transport/vehicle_registry/hold.gd")
const Art=preload("art.gd")
const TABS={"paint":"Цвет","wheels":"Колёса","cabin":"Салон","trunk":"Багажник"}
const Store=preload("appearance.gd")
const Finish=preload("options.gd")
const DisplayCar=preload("display_car.gd")
var stand:Node3D
var interior:=false
var pan:=0.
var lift:=0.
var preview_style:={}
var tour
var car
var selected:=0
var first:=0
var carousel:=Rect2()
var deck_finger:=-1
var deck_slide:=0.

func mount(hub,_initial:String):
	yaw=.63
	pitch=.20
	distance=8.1
	near_dist=4.05
	far_dist=11.5
	view_fov=44.
	bias=-.21
	pivot_height=.85
	if hub.field:
		tour=hub.game.districts.country.tour
		if is_instance_valid(tour):car=tour.car
	else:car=hub.game.car
	if is_instance_valid(car):selected=Catalog.lookup(car.spec.key)
	first=clampi(selected-2,0,maxi(0,Catalog.Fleet.size()-4))
	super(hub,"paint")
	if available():
		lease(car,tour if hub.field else car)
		show_model()
	else:notice="Подойдите к стоящему автомобилю"
	rebuild()

func available()->bool:
	if not is_instance_valid(car) or not car.is_inside_tree() or not car.is_visible_in_tree():return false
	if car.occupied or car.swinging or absf(car.velocity)>.12:return false
	if h.field:
		return is_instance_valid(tour) and tour.visible and not tour.riding and h.game.player.is_physics_processing() and h.game.player.global_position.distance_to(tour.global_position)<=4.85
	return h.game.car_near() and not h.game.flying and not h.game.wallwalk.active and h.game.anchor==null

func chosen()->Dictionary:
	return Catalog.Fleet[clampi(selected,0,Catalog.Fleet.size()-1)]

func is_current()->bool:
	return is_instance_valid(car) and car.spec.key==chosen().key

func condition()->Dictionary:
	if not is_instance_valid(car):return {}
	var id:String=car.registry.id(chosen().key)
	return car.registry.rows.get(id,{})

func can_select()->bool:
	if not leased or is_current() or not available() or car.hold.key or car.coach.extended() or not Store.writable(h.game):return false
	if h.field:
		return not is_current()
	# Same staging zone and footprint test as Coupe.cycle().
	return car.selector(h.game.hero.position) and car.cargo_action(h.game.hero.position)==""

func can_drive()->bool:
	if not available() or not is_current() or car.hold.key or car.coach.extended():return false
	if h.field:
		var p:Vector3=tour.to_local(h.game.player.global_position)
		if p.length()>3.25:return false
		return absf(p.x)>=car.spec.extent.x and p.z<minf(1.37,car.spec.extent.z)
	return not car.selector(h.game.hero.position)

func can_service()->bool:
	return leased and available() and is_current() and not car.hold.key and not car.coach.extended() and Store.writable(h.game)

func can_trunk()->bool:
	if not h.field or not available() or not is_current() or car.coach.extended():return false
	var at:Vector3=h.game.player.global_position
	if car.hold.key!="":return at.distance_to(tour.global_position)<3.25
	var p:Vector3=tour.to_local(at)
	return Hold.CUT.has(car.spec.key) and absf(p.x)<=.55 and p.z>car.spec.extent.z and p.length()<3.25 and car.hold.fits(car,at)

func persist()->bool:
	if h.field:
		tour._store()
		return h.game.world.save_world() and not h.game.world.save_failed
	return h.game.save_game()

func refresh_pose():
	if not leased:return
	camera_exclude.clear()
	_exclude(tour if h.field else car)
	pose()

func select_model():
	if not can_select():
		notice="Для смены модели встаньте позади машины" if not h.field else "Нет доступа к стоянке"
		return
	var ok:=false
	var saved:=false
	var old:Dictionary=car.checkpoint()
	clear_stand()
	if h.field:
		ok=tour.select_model(chosen().key)
		saved=ok and not h.game.world.save_failed
	else:
		ok=Catalog.try_model(car,selected,car.position,car.heading)
		if ok:
			car.pick_up()
			car.telemetry.emit(car.status())
			saved=persist()
	if (not ok and car.spec.key!=old.model) or (ok and not saved):
		if h.field:
			tour.requested=old.model
			tour._mount(Catalog.lookup(old.model))
			car.registry.load_book(old[car.registry.FIELD],old.model)
			car.pick_up()
			tour.park(tour.position,old.yaw)
		else:
			car.restore(old)
			car.telemetry.emit(car.status())
		refresh_pose()
	if not saved:
		notice="Нет свободного места" if not ok else "Слот недоступен. Выбор отменён"
		show_model()
		return
	selected=Catalog.lookup(car.spec.key)
	first=clampi(selected-2,0,Catalog.Fleet.size()-4)
	notice="Машина сохранена"
	preview_style=style_for(chosen().key)
	Finish.apply(car.coach,preview_style)
	refresh_pose()

func style_for(key:String)->Dictionary:
	return Store.read(h.game.causal.world).get("vehicles",{}).get(key,Finish.DEFAULT).duplicate()

func clear_stand():
	if is_instance_valid(stand):
		stand.hide()
		if stand.is_inside_tree():stand.queue_free()
		else:stand.free()
		stand=null
		if is_instance_valid(car) and is_instance_valid(car.coach):car.coach.show()

func show_model():
	clear_stand()
	interior=false
	pan=0.
	lift=0.
	if not leased:return
	preview_style=style_for(chosen().key)
	if not is_current():
		var display:=DisplayCar.new()
		if not display.prepare(car,selected,preview_style,condition()):
			display.free()
			notice="Модель недоступна"
			selected=Catalog.lookup(car.spec.key)
			preview_style=style_for(car.spec.key)
			return
		stand=display
		car.add_child(stand)
		car.coach.hide()
	distance=clampf(7.8+(chosen().extent.z-2.25)*1.9,near_dist,far_dist)
	pivot_height=chosen().extent.y*.54
	pose()

func pose(initial:=false)->bool:
	if not interior:return super(initial)
	if not leased or not is_instance_valid(car) or not is_instance_valid(camera):return false
	var row:=chosen()
	camera.near=.036
	camera.fov=car.coach.cabin.fov_for(row.key)
	camera.global_transform=Transform3D(car.global_basis*Basis(Vector3.UP,pan)*Basis(Vector3.RIGHT,lift-.081),car.to_global(row.eye))
	camera.force_update_transform()
	return true

func rotate(v:Vector2):
	if not interior:super(v);return
	pan=clampf(pan-v.x*.006,-1.32,1.32)
	lift=clampf(lift-v.y*.004,-.68,.38)
	pose()

func zoom(f:float):
	if not interior:super(f)

func unlease():
	if leased and is_instance_valid(car) and is_instance_valid(car.coach) and is_current() and is_instance_valid(h.game) and is_instance_valid(h.game.causal) and is_instance_valid(h.game.causal.world):
		Finish.apply(car.coach,style_for(chosen().key))
	clear_stand()
	super()

func suspend():
	deck_finger=-1
	super()

func dirty()->bool:
	return leased and is_current() and not preview_style.is_empty() and preview_style!=style_for(chosen().key)

func tune(field:String,value:String):
	if not can_service():return
	var next:=preview_style.duplicate()
	next[field]=value
	if not Finish.valid(next):return
	preview_style=next
	Finish.apply(car.coach,next)
	notice="Примерка · сохраните изменения" if dirty() else ""

func save_style():
	if not can_service() or not dirty():return
	var data:=Store.read(h.game.causal.world)
	data.vehicles[chosen().key]=preview_style.duplicate()
	if Store.commit(h.game,data):notice="Отделка сохранена"
	else:
		preview_style=style_for(chosen().key)
		Finish.apply(car.coach,preview_style)
		notice="Слот недоступен. Отделка возвращена"

func drive():
	if not can_drive():return
	var hub=h
	var old_tour=tour
	var owner=h.game
	hub.close()
	var ok:=false
	if hub.field:ok=old_tour.board() and old_tour.riding
	else:
		owner.use_car()
		ok=owner.car.occupied
	if not ok:
		hub.open("garage")
		hub.surface.notice="Посадка недоступна: подойдите к свободной двери"
		hub.surface.rebuild()

func open_trunk():
	if not can_trunk():return
	var hub=h
	var vehicle=tour
	hub.close()
	if not vehicle.board():
		hub.open("garage")
		hub.surface.notice="Нет безопасного доступа к крышке"
		hub.surface.rebuild()

func service(action:String):
	if not can_service():return
	if not car.workshop(action):
		notice="Обслуживание недоступно"
	elif persist():
		notice="Действие применено и сохранено"
	else:
		notice="Действие применено, запись не удалась"

func card_icon(key:String)->String:
	if key=="pacific" or key=="vector":return "coupe"
	if key in ["courier","porter"]:return "van"
	if key=="country":return "suv"
	return "sedan"

func build():
	backdrop()
	var r:=area.grow(-5)
	var top:=Rect2(r.position,Vector2(r.size.x,64.))
	plate(top,Color("151e25ef"))
	cell("back","‹  Назад",Rect2(top.position+Vector2(9,8),Vector2(110,48)))
	fit("ГАРАЖ И ОСМОТР",Rect2(top.position+Vector2(133,0),Vector2(top.size.x*.36-125,64)),29,T.GOLD)
	var title_copy:String=car.spec.name if is_instance_valid(car) else "Нет автомобиля рядом"
	var current:Dictionary=car.registry.current if is_instance_valid(car) else {}
	var rows:int=car.registry.rows.size() if is_instance_valid(car) else 0
	fit(title_copy,Rect2(top.position.x+top.size.x*.4,top.position.y,top.size.x*.29,64),25,T.PAPER)
	var stat:="Топливо %d%%   ·   Реестр %d/%d"%[roundi(float(current.get("fuel",0.))*100),rows,Catalog.Fleet.size()] if current else "Реестр недоступен"
	fit(stat,Rect2(top.position.x+top.size.x*.69,top.position.y,top.size.x*.30-12,64),19,T.MUTED,true)
	var body:=Rect2(r.position+Vector2(0,74),Vector2(r.size.x,r.size.y-120))
	var rw:=floorf(body.size.x*.309)
	var right:=Rect2(body.end.x-rw,body.position.y,rw,body.size.y)
	var left:=Rect2(body.position,Vector2(body.size.x-rw-12.,body.size.y))
	var deck_h:=clampf(left.size.y*.22,90.,126.)
	carousel=Rect2(left.position.x,left.end.y-deck_h,left.size.x,deck_h)
	inspect_rect=Rect2(left.position,Vector2(left.size.x,left.size.y-deck_h-9.))
	plate(right,Color("192229ed"),Color("b7aa8d71"),9)
	plate(carousel,Color("192229ed"),Color("aeb8bf58"),8)
	var span:=carousel.grow(-7)
	var arrow_w:=48.
	var cw:=(span.size.x-arrow_w*2.-36.)/4.
	cell("prev","‹",Rect2(span.position,Vector2(arrow_w,span.size.y)),false,first>0)
	cell("next","›",Rect2(span.end.x-arrow_w,span.position.y,arrow_w,span.size.y),false,first+4<Catalog.Fleet.size())
	for i in mini(4,Catalog.Fleet.size()-first):
		var ix:=first+i
		var item:Dictionary=Catalog.Fleet[ix]
		var tile:=Rect2(span.position+Vector2(arrow_w+8+i*(cw+7.),0),Vector2(cw,span.size.y))
		var btn:=cell("car/"+str(ix),"",tile,selected==ix)
		btn.accessibility_name=item.name
		picture(Art.icon(card_icon(item.key),Color(Catalog.Paint[ix])),Rect2(tile.position+Vector2(6,4),Vector2(tile.size.x-12,tile.size.y-30)))
		fit(item.name,Rect2(tile.position.x+2,tile.end.y-26,tile.size.x-4,23),17,T.PAPER,true)
		if is_instance_valid(car) and item.key==car.spec.key:fit("✓",Rect2(tile.end.x-22,tile.position.y+1,19,20),15,T.GOLD,true)
	if leased:
		var flag:=Rect2(inspect_rect.position+Vector2(10,10),Vector2(minf(inspect_rect.size.x*.63,294),53))
		plate(flag,Color("1c262de3"))
		fit(("Стоянка · " if is_current() else "Осмотр · ")+chosen().name,flag.grow(-8),18,T.PAPER)
		cell("inside","Снаружи" if interior else "В салон",Rect2(inspect_rect.end.x-154,inspect_rect.position.y+10,144,53),interior)
		fit("Проведите для осмотра салона" if interior else "Проведите для поворота • Щипок для зума",Rect2(inspect_rect.position.x,inspect_rect.end.y-32,inspect_rect.size.x,32),18,T.MUTED,true)
	else:
		plate(inspect_rect,Color("111a22cd"),Color("a5b0b44d"),8)
		fit("Нет доступного осмотра",Rect2(inspect_rect.position.x+8,inspect_rect.get_center().y-25,inspect_rect.size.x-16,50),26,T.MUTED,true)
	var d:=right.grow(-12)
	var tw:=(d.size.x-15.)/4.
	for i in TABS.size():
		var key:String=TABS.keys()[i]
		cell("tab/"+key,TABS[key],Rect2(d.position+Vector2(i*(tw+5),0),Vector2(tw,48)),active==key)
	var row:=chosen()
	var state:=condition()
	fit(row.name+"   ·   %d кг   ·   Ø %d мм"%[row.mass,roundi(2000.*row.radius)],Rect2(d.position+Vector2(0,53),Vector2(d.size.x,38)),19,T.GOLD)
	var top_y:=d.position.y+97
	var width:=d.size.x
	var can:=can_service()
	var material:Dictionary=preview_style if leased and not preview_style.is_empty() else style_for(row.key)
	if active=="paint":
		choices("paint",Finish.COLORS,d.position.x,top_y,width,3,material,can)
		choices("coat",Finish.COATS,d.position.x,top_y+110,width,3,material,can)
		var wash:="Помыть кузов"
		if state: wash+="  ·  Грязь %d%%  ·  Соль %d%%"%[roundi(state.dirt*100),roundi(state.salt*100)]
		cell("wash",wash,Rect2(d.position.x,top_y+167,width,48),false,can and not dirty())
	elif active=="wheels":
		choices("hub",Finish.HUBS,d.position.x,top_y,width,2,material,can)
		fit("Отделка штатных дисков",Rect2(d.position.x,top_y+118,width,40),18,T.PAPER)
		var dimensions:="База %.2f м   ·   Колея %.2f м"%[absf(row.rear-row.front),2.*row.track]
		fit(dimensions,Rect2(d.position.x,top_y+160,width,40),18,T.MUTED)
	elif active=="cabin":
		choices("trim",Finish.TRIMS,d.position.x,top_y,width,2,material,can)
		var charm:bool=state.get("charm",false)
		cell("remove" if charm else "hang","Снять подвеску" if charm else "Повесить подвеску",Rect2(d.position.x,top_y+117,width,50),false,can and not dirty())
	elif active=="trunk":
		var lid:bool=Hold.CUT.has(row.key)
		var msg:="Подойдите к центру крышки" if lid and h.field else "Грузовой лоток у задних дверей" if row.key=="courier" else "Доступ снаружи у машины"
		fit(msg,Rect2(d.position.x,top_y,width,44),18,T.PAPER)
		if lid and h.field:
			cell("trunk","Закрыть" if is_current() and car.hold.key else "Открыть",Rect2(d.position.x,top_y+56,width,52),false,can_trunk() and not dirty())
		if lid and is_current():
			fit("Крышка открыта" if car.hold.amount>.5 else "Крышка закрыта",Rect2(d.position.x,top_y+119,width,40),18,T.MUTED)
	var msg:=notice
	if msg=="" and not is_current():msg="Встаньте за машиной у места смены" if not h.field and not can_select() else "Осмотр выбранной модели"
	if msg=="" and not can_drive():msg="Для посадки подойдите к свободной двери"
	if msg=="":msg="Пробег %.2f км  ·  Топливо %d%%"%[state.get("km",0.),roundi(state.get("fuel",0.)*100)]
	fit(msg,Rect2(d.position.x,d.end.y-99,width,40),18,T.PAPER,true)
	var primary:=Rect2(d.position.x,d.end.y-54,width,54)
	if dirty():
		cell("revert","Отменить",Rect2(primary.position,Vector2(width*.34,54)))
		cell("save","СОХРАНИТЬ",Rect2(primary.end.x-width*.64,primary.position.y,width*.64,54),false,can,true)
	elif is_current():cell("drive","ВЫЕХАТЬ",primary,false,can_drive(),true)
	else:cell("select","ВЫБРАТЬ МАШИНУ",primary,false,can_select(),true)
	var footer:=Rect2(r.position.x,r.end.y-40,r.size.x,40)
	plate(footer,Color("151f26e9"),Color("8f99a243"),7)
	fit("Осмотр · "+row.name+"   /   "+("Изменения ещё не сохранены" if dirty() else "Отделка хранится отдельно для каждой машины"),footer.grow(-6),18,T.MUTED,true)

func choices(field:String,palette:Dictionary,x:float,y:float,w:float,cols:int,row:Dictionary,can:bool):
	var step:=(w+6.)/cols
	for i in palette.size():
		var key:String=palette.keys()[i]
		var item=palette[key]
		var rect:=Rect2(x+(i%cols)*step,y+floori(float(i)/cols)*55,step-6.,48.)
		var label:String=item if item is String else item[0]
		var btn:=cell("tune/"+field+"/"+key,label,rect,row[field]==key,can)
		if item is Array and item[1]!="":
			plate(Rect2(rect.position.x+5,rect.end.y-7,rect.size.x-10,4),Color(item[1]),Color.TRANSPARENT,2,0)
		btn.accessibility_name=label+(" · выбрано" if row[field]==key else "")

func choose(id:String):
	if id=="back":back();return
	notice=""
	if id.begins_with("tab/"):
		active=id.substr(4)
	elif id.begins_with("car/"):
		var ix:=int(id.substr(4))
		if ix<0 or ix>=Catalog.Fleet.size():return
		if dirty():notice="Сохраните или отмените изменения"
		elif selected!=ix:
			selected=ix
			show_model()
	elif id=="inside" and leased:
		interior=not interior
		pan=0.
		lift=0.
		camera.near=.07
		pose()
	elif id.begins_with("tune/"):tune(id.get_slice("/",1),id.get_slice("/",2))
	elif id=="save":save_style()
	elif id=="revert" and dirty():
		preview_style=style_for(chosen().key)
		Finish.apply(car.coach,preview_style)
	elif id=="prev" or id=="next":
		first=clampi(first+(4 if id=="next" else -4),0,Catalog.Fleet.size()-4)
	elif id=="select":select_model()
	elif id=="drive" and not dirty():drive();return
	elif id=="trunk" and not dirty():open_trunk();return
	elif id in ["wash","refill","hang","remove"] and not dirty():service(id)
	rebuild()

func handle(e:InputEvent)->bool:
	if e is InputEventScreenTouch:
		if e.pressed and carousel.has_point(e.position):
			deck_finger=e.index
			deck_slide=0.
		elif not e.pressed and deck_finger==e.index:
			deck_finger=-1
			if not e.canceled and absf(deck_slide)>38.:
				fingers.erase(e.index)
				choose("next" if deck_slide<0 else "prev")
				return true
	elif e is InputEventScreenDrag and e.index==deck_finger:
		deck_slide+=e.relative.x
	return super(e)
