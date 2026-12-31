extends "stage_sheet.gd"
const Catalog=preload("res://native/transport/garage/catalog.gd")
const Hold=preload("res://native/transport/vehicle_registry/hold.gd")
const Art=preload("art.gd")
const TABS={"paint":"Цвет","wheels":"Колёса","cabin":"Салон","trunk":"Багажник"}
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
	if not available() or car.hold.key or car.coach.extended():return false
	if h.field:
		return not is_current()
	# Atlas ships only the safe next-model selector, not a free purchase API.
	return car.selector(h.game.hero.position) and car.cargo_action(h.game.hero.position)==""

func can_drive()->bool:
	if not available() or not is_current() or car.hold.key or car.coach.extended():return false
	if h.field:
		var p:Vector3=tour.to_local(h.game.player.global_position)
		if p.length()>3.25:return false
		return absf(p.x)>=car.spec.extent.x and p.z<minf(1.37,car.spec.extent.z)
	return not car.selector(h.game.hero.position)

func can_service()->bool:
	return available() and is_current() and not car.hold.key and not car.coach.extended()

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
	if not can_select():return
	var ok:bool=false
	if h.field:
		ok=tour.select_model(chosen().key)
		if ok:notice="Модель выбрана и сохранена" if not h.game.world.save_failed else "Модель выбрана, запись не удалась"
	else:
		ok=car.cycle(h.game.hero.position)
		if ok:notice="Следующая доступная модель · сохранено" if persist() else "Модель изменена, запись не удалась"
	if not ok:notice="Проверьте свободное место рядом с машиной"
	else:
		selected=Catalog.lookup(car.spec.key)
		first=clampi(selected-2,0,Catalog.Fleet.size()-4)
		refresh_pose()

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
	var arrow_w:=37.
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
		fit("Стоянка • "+car.spec.name,flag.grow(-8),18,T.PAPER)
		fit("Проведите для поворота • Щипок для зума",Rect2(inspect_rect.position.x,inspect_rect.end.y-32,inspect_rect.size.x,32),18,T.MUTED,true)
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
	fit(row.name,Rect2(d.position+Vector2(0,59),Vector2(d.size.x,42)),25,T.GOLD)
	var copy:String=""
	var extra_button:=""
	var extra_action:=""
	var details_top:=d.position.y+109.
	if active=="paint":
		plate(Rect2(d.position.x+2,details_top,47,42),Color(Catalog.Paint[selected]),T.GOLD,18)
		fit("Цвет модели",Rect2(d.position.x+61,details_top,d.size.x-62,40),18,T.PAPER)
		details_top+=52.
		copy="Смена окраски ещё не подключена."
		if state:copy+="\n\nЗагрязнение: %d%%\nСоль: %d%%"%[roundi(float(state.dirt)*100),roundi(float(state.salt)*100)]
		extra_button="Помыть кузов";extra_action="wash"
	elif active=="wheels":
		copy="Радиус колеса: %.2f м\nМасса шасси: %.0f кг\n\nВыбор дисков и шин ещё не подключён."%[row.radius,row.mass]
		if is_current():copy+="\n\nПокрытие — по текущей дороге."
	elif active=="cabin":
		copy="Салон действующей модели.\n\nОтдельная обивка и тюнинг не подключены."
		if state:
			copy+="\nТопливо: %d%%\nПодвеска: %s"%[roundi(float(state.fuel)*100),"есть" if state.charm else "нет"]
			extra_button="Снять подвеску" if state.charm else "Повесить подвеску"
			extra_action="remove" if state.charm else "hang"
	elif active=="trunk":
		copy="Багажник / грузовой отсек.\n\nВес и ёмкость инвентаря пока не заведены."
		if is_current() and Hold.CUT.has(row.key):
			copy+="\nКрышка: %s"%("открыта" if car.hold.amount>.5 else "закрыта")
		elif row.key=="courier":copy+="\nГрузовой лоток обслуживается у машины."
		extra_button="Закрыть в мире" if is_current() and car.hold.key!="" else "Открыть в мире"
		extra_action="trunk"
	if not is_current():copy+="\n\nВыбранная запись — не смонтирована."
	if not notice.is_empty():copy=notice+"\n\n"+copy
	var extra_h:=50. if extra_button!="" else 0.
	var desc:=text(copy,Rect2(d.position.x,details_top,d.size.x,maxf(46.,d.end.y-details_top-62.-extra_h)),19,T.PAPER,true)
	desc.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	desc.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	if extra_button!="":
		cell(extra_action,extra_button,Rect2(d.position.x,d.end.y-106,d.size.x,44),false,can_trunk() if extra_action=="trunk" else can_service())
	var primary_text:="ВЫЕХАТЬ"
	var primary_id:="drive"
	var enabled:=can_drive()
	if not is_current():
		primary_id="select"
		primary_text="ВЫБРАТЬ МАШИНУ" if h.field else "СЛЕДУЮЩАЯ МАШИНА"
		enabled=can_select()
	elif not can_drive() and not h.field and can_select():
		primary_id="select"
		primary_text="СЛЕДУЮЩАЯ МАШИНА"
		enabled=true
	cell(primary_id,primary_text,Rect2(d.position.x,d.end.y-54,d.size.x,54),false,enabled,true)
	var footer:=Rect2(r.position.x,r.end.y-40,r.size.x,40)
	plate(footer,Color("151f26e9"),Color("8f99a243"),7)
	fit("Выбор шасси • Действия владельца • Выезд у свободной двери",footer.grow(-6),18,T.MUTED,true)

func choose(id:String):
	if id=="back":back();return
	if id.begins_with("tab/"):
		active=id.substr(4)
		notice=""
	elif id.begins_with("car/"):
		selected=clampi(int(id.substr(4)),0,Catalog.Fleet.size()-1)
		notice=""
	elif id=="prev" or id=="next":
		first=clampi(first+(4 if id=="next" else -4),0,Catalog.Fleet.size()-4)
	elif id=="select":select_model()
	elif id=="drive":drive();return
	elif id=="trunk":open_trunk();return
	elif id in ["wash","refill","hang","remove"]:service(id)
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
