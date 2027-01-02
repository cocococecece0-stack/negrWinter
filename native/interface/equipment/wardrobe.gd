extends "stage_sheet.gd"
const Catalog=preload("res://assets/skins/v4/catalog.tres")
const Art=preload("art.gd")
const OUTFITS={
	"frost":["Морозов","Зимняя куртка","coat"],
	"harbor":["Аурелия","Прибрежный комплект","jacket"],
	"monsoon":["Синьхай","Дождевой комплект","jacket"],
	"vesper":["Ноктис","Вечерний комплект","coat"],
	"aviator":["Авиатор","Комплект с крыльями","aviator"]
}
const CATEGORIES={"outfits":"Одежда","shoes":"Обувь","extras":"Аксессуары"}
const ACCESS={"visor":"Визор","gloves":"Перчатки","scarf":"Шарф","pack":"Рюкзак"}
const Appearance=preload("appearance.gd")
var confirmed:=""
var preferred:=""
var attachments:={}
var fitting:=false
var poses:=[]
var selected:=""
var first:=0
var records:Array=[]
var selected_row:Dictionary={}
var cards_box:=Rect2()
var deck_finger:=-1
var deck_slide:=0.

func mount(hub,_initial:String):
	yaw=.1
	pitch=.08
	distance=3.6
	near_dist=1.7
	far_dist=5.5
	view_fov=41.
	bias=.10
	pivot_height=.91
	var director=hub.game.get_node_or_null("MotionV2")
	if director and director.body.actor:
		# MotionV2 owns restoration and the one timeline_loaded subscription.
		confirmed=director.body.outfit
		preferred=director.body.chosen
		attachments=director.body.slots.duplicate()
		var skeleton:Skeleton3D=director.body.actor.rig
		for i in skeleton.get_bone_count(): poses.append(skeleton.get_bone_pose(i))
	super(hub,"outfits")
	if available():
		var owner:Node=hub.game.player if hub.field else hub.game.hero
		lease(motion.body.actor,owner,true)
	else:notice="Примерка доступна в пешем режиме"
	rebuild()

func available()->bool:
	if not is_instance_valid(motion) or not is_instance_valid(motion.body.actor):return false
	if h.field:
		var p=h.game.player
		return not p.driver and not p.passenger and not p.flight.enabled and p.is_physics_processing() and not h.game.transit.opened
	return not h.game.flying and not h.game.car.occupied and not h.game.car.swinging and not h.game.wallwalk.active and h.game.anchor==null

func current_plan()->Dictionary:
	if not is_instance_valid(motion):return {}
	var slots:Dictionary=attachments.duplicate()
	if not slots.has("scarf"):slots.scarf="scarf0"
	return Catalog.resolve(confirmed,slots)

func listing()->Array:
	var rows:Array=[]
	var plan:=current_plan()
	var outfit:String=plan.get("cut","frost")
	var tint:=Color(Catalog.outfits[outfit][0])
	if active=="outfits":
		for key in OUTFITS:
			if not Catalog.outfits.has(key):continue
			rows.append({"id":key,"name":OUTFITS[key][0],"detail":OUTFITS[key][1],"icon":OUTFITS[key][2],"color":Color(Catalog.outfits[key][0]),"worn":key==outfit,"allowed":true})
	elif active=="shoes":
		rows.append({"id":"lower","name":"Базовые ботинки","detail":"Общая нижняя модель Курьера","icon":"shoe","color":Color("4a4b48"),"worn":true,"allowed":false})
	else:
		for slot in Catalog.SLOTS:
			for variant in (2 if slot=="gloves" else 3):
				var id:String=slot+str(variant) if variant!=2 else ""
				var changes:Dictionary=attachments.duplicate()
				changes[slot]=id
				var permitted:bool=Catalog.resolve(outfit,changes).get(slot,"")==id and (id!="" or plan.has(slot))
				var color:=tint.lightened(.15) if variant==1 else tint.darkened(.15)
				if slot=="scarf":color=Color("ad373b") if variant==0 else Color("a88250")
				if id=="" and not permitted:continue
				var label:String=ACCESS[slot]+" "+str(variant+1) if id!="" else {"pack":"Без рюкзака","scarf":"Без шарфа","visor":"Без визора"}[slot]
				rows.append({"id":id if id!="" else "off_"+slot,"item":id,"slot":slot,"name":label,"detail":OUTFITS[outfit][0],"icon":slot,"color":color,"worn":plan.get(slot,"")==id,"allowed":permitted})
	return rows

func refresh_selection():
	records=listing()
	var idx:=0
	for i in records.size():
		if records[i].id==selected:
			idx=i
			break
		elif records[i].worn and selected=="" and active=="outfits":idx=i
	selected_row=records[idx] if not records.is_empty() else {}
	selected=selected_row.get("id","")
	first=clampi(first,0,maxi(0,2*ceili(float(records.size()-6)/2.)))
	if idx<first or idx>=first+6:first=clampi(floori(idx/2.)*2,0,maxi(0,2*ceili(float(records.size()-6)/2.)))

func build():
	backdrop()
	refresh_selection()
	var r:=area.grow(-5)
	var top:=Rect2(r.position,Vector2(r.size.x,58.))
	plate(top,Color("151d24eb"))
	fit("ГАРДЕРОБ",Rect2(top.position+Vector2(16,0),Vector2(top.size.x*.38,58)),34,T.GOLD)
	var named:String=OUTFITS.get(current_plan().get("cut","frost"),["Курьер"])[0]
	fit("НА ГЕРОЕ: "+named,Rect2(top.position+Vector2(top.size.x*.40,0),Vector2(top.size.x*.43,58)),20,T.PAPER,true)
	cell("back","‹  Назад",Rect2(top.end.x-133,top.position.y+6,120,46))
	var body:=Rect2(r.position+Vector2(0,68),Vector2(r.size.x,r.size.y-118))
	var left:=Rect2(body.position,Vector2(floorf(body.size.x*.338),body.size.y))
	var right:=Rect2(body.end.x-body.size.x*.238,body.position.y,body.size.x*.238,body.size.y)
	inspect_rect=Rect2(left.end.x+10,body.position.y,right.position.x-left.end.x-20,body.size.y)
	plate(left,Color("182028ed"),Color("b7bfc44d"),9)
	plate(right,Color("182028ed"),Color("b9aa8b70"),9)
	var l:=left.grow(-9)
	var tabs_w:=(l.size.x-12.)/3.
	for i in CATEGORIES.size():
		var category:String=CATEGORIES.keys()[i]
		cell("category/"+category,CATEGORIES[category],Rect2(l.position+Vector2(i*(tabs_w+6),0),Vector2(tabs_w,48)),active==category)
	cards_box=Rect2(l.position+Vector2(0,57),Vector2(l.size.x,l.size.y-97))
	var card_size:=Vector2((cards_box.size.x-7.)*.5,(cards_box.size.y-14.)/3.)
	for i in 6:
		var tile:=Rect2(cards_box.position+Vector2((i%2)*(card_size.x+7),floori(i/2.)*(card_size.y+7)),card_size)
		if first+i>=records.size():
			plate(tile,Color("252c315c"),Color("77858b22"),5)
			continue
		var row:Dictionary=records[first+i]
		var b:=cell("card/"+str(first+i),"",tile,selected==row.id)
		b.accessibility_name=row.name
		picture(Art.wearable(row.id) if not row.id.begins_with("off_") else Art.icon(row.icon,row.color),Rect2(tile.position+Vector2(6,6),Vector2(tile.size.x-12,maxf(10.,tile.size.y-39.))),Color.WHITE if row.allowed or row.worn else Color("a5a5a5"))
		fit(row.name,Rect2(tile.position.x+5,tile.end.y-31,tile.size.x-10,27),20,T.PAPER,true)
		if row.worn:fit("✓",Rect2(tile.end.x-31,tile.position.y+2,24,22),17,T.GOLD,true)
		elif not row.allowed:fit("×",Rect2(tile.end.x-31,tile.position.y+2,24,22),16,T.MUTED,true)
	if records.size()>6:
		cell("prev","‹",Rect2(l.position.x,l.end.y-40,48,44),false,first>0)
		cell("next","›",Rect2(l.end.x-48,l.end.y-40,48,44),false,first+6<records.size())
	fit("%d–%d из %d"%[first+1,mini(first+6,records.size()),records.size()],Rect2(l.position.x+48,l.end.y-34,l.size.x-96,34),16,T.MUTED,true)
	var d:=right.grow(-13)
	var name_copy:String=selected_row.get("name","Нет выбора")
	fit(name_copy.to_upper(),Rect2(d.position,Vector2(d.size.x,53)),24,T.GOLD)
	plate(Rect2(d.position.x,d.position.y+57,d.size.x,1),Color("d8b46c73"),Color.TRANSPARENT,0,0)
	var status:="НАДЕТО" if selected_row.get("worn",false) else ("ДОСТУПНО" if selected_row.get("allowed",false) else "НЕДОСТУПНО")
	fit(status,Rect2(d.position+Vector2(0,61),Vector2(d.size.x,34)),17,T.GOLD)
	var copy:String=selected_row.get("detail","")
	if active=="outfits":
		copy+="\n"+{"frost":"Шарф и походный рюкзак","harbor":"Лёгкая куртка с рюкзаком","monsoon":"Капюшон вместо визора","vesper":"Пальто без рюкзака","aviator":"Место для крыльев"}[selected]
	elif active=="shoes":
		copy="Ботинки входят в каждый комплект."
	elif not selected_row.get("allowed",false):
		copy="Не подходит к этому комплекту"
	else:
		copy+=" · "+ACCESS[selected_row.slot]
	if not notice.is_empty():copy=notice
	var can_auto:bool=active=="outfits" and not preferred.is_empty() and not fitting
	var cap:=d.end.y-(108 if can_auto else 58)
	var detail:=text(copy,Rect2(d.position+Vector2(0,97),Vector2(d.size.x,maxf(32.,cap-d.position.y-98.))),17,T.PAPER,true)
	detail.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	if can_auto:cell("auto","По региону",Rect2(d.position.x,d.end.y-103,d.size.x,46),false,leased)
	var pin_current:bool=active=="outfits" and preferred=="" and selected_row.get("worn",false)
	cell("wear","ЗАКРЕПИТЬ" if pin_current else "НАДЕТЬ",Rect2(d.position.x,d.end.y-52,d.size.x,52.),false,leased and available() and (fitting or pin_current),true)
	if leased:fit("Примерка" if fitting else "По региону" if preferred=="" else "На Курьере",Rect2(inspect_rect.position.x,inspect_rect.end.y-35,inspect_rect.size.x,33),19,T.PAPER,true)
	else:
		plate(inspect_rect,Color("172127bf"),Color("8b9ca53a"),8)
		fit("Примерка недоступна",Rect2(inspect_rect.position.x,inspect_rect.get_center().y-22,inspect_rect.size.x,44),24,T.MUTED,true)
	var footer:=Rect2(r.position.x,r.end.y-42,r.size.x,42)
	plate(footer,Color("141d24e9"),Color("9faab33c"),7)
	fit("Смахните для поворота  ·  Щипок для приближения  ·  Esc — назад",footer.grow(-6),18,T.MUTED,true)

func show_look(key:String,slots:Dictionary)->bool:
	if not is_instance_valid(motion) or not is_instance_valid(motion.body.actor):return false
	if not motion.wardrobe(key,slots):return false
	var skeleton:Skeleton3D=motion.body.actor.rig
	if poses.size()==skeleton.get_bone_count():
		for i in poses.size():skeleton.set_bone_pose(i,poses[i])
	# During a menu the physics clock is stopped. Sample the existing
	# folded-wing pose once, even when this is the first Aviator fitting.
	if motion.body.outfit=="aviator":
		motion.body.secondary({"velocity":Vector3.ZERO},motion.motion,0.)
	elif motion.body.wings:motion.body.wings.hide()
	if leased:expose_actor()
	return true

func revert():
	if not fitting:return
	fitting=false
	if is_instance_valid(motion) and motion.is_inside_tree() and is_instance_valid(camera) and camera.is_inside_tree():
		show_look(confirmed,attachments)
		motion.body.chosen=preferred

func preview():
	refresh_selection()
	if not leased or not available() or not selected_row.get("allowed",false) or selected_row.worn:
		revert()
		return
	var target:=confirmed
	var slots:=attachments.duplicate()
	if active=="outfits":
		target=selected
		slots={}
		# Respect the authored scarf choice over MotionV2's generic default.
		if Catalog.resolve(target).has("scarf"):slots.scarf=Catalog.resolve(target).scarf
	else:slots[selected_row.slot]=selected_row.item
	if show_look(target,slots):fitting=true
	else:
		revert()
		notice="Комплект сейчас недоступен"

func accept(auto:bool):
	if not leased or not available() or not Appearance.writable(h.game):
		notice="Сейчас слот недоступен"
		revert()
		return
	if auto:
		if not show_look("",{}):return
		fitting=true
	elif not fitting and not (active=="outfits" and selected_row.worn and preferred==""):return
	var data:=Appearance.read(h.game.causal.world)
	data.equipped_outfit_id="" if auto else motion.body.outfit
	data.slots=motion.body.slots.duplicate()
	if not Appearance.commit(h.game,data):
		notice="Не удалось сохранить выбор"
		revert()
		return
	preferred=data.equipped_outfit_id
	motion.body.chosen=preferred
	confirmed=motion.body.outfit
	attachments=data.slots.duplicate()
	fitting=false
	if auto:selected=confirmed
	notice="Сохранено в этом слоте"

func choose(id:String):
	if id=="back":back();return
	notice=""
	if id.begins_with("category/"):
		revert()
		active=id.substr(9)
		selected=""
		first=0
	elif id.begins_with("card/"):
		var i:=int(id.substr(5))
		if i<0 or i>=records.size():return
		selected=records[i].id
		preview()
	elif id=="prev" or id=="next":
		revert()
		first=clampi(first+(6 if id=="next" else -6),0,maxi(0,2*ceili(float(records.size()-6)/2.)))
		selected=records[first].id
		preview()
	elif id=="wear" or id=="auto":accept(id=="auto")
	rebuild()

func unlease():
	revert()
	super()

func suspend():
	deck_finger=-1
	super()

func handle(e:InputEvent)->bool:
	if e is InputEventScreenTouch:
		if e.pressed and cards_box.has_point(e.position) and records.size()>6:
			deck_finger=e.index
			deck_slide=0.
		elif not e.pressed and e.index==deck_finger:
			deck_finger=-1
			if not e.canceled and absf(deck_slide)>38.:
				fingers.erase(e.index)
				choose("next" if deck_slide<0 else "prev")
				return true
	elif e is InputEventScreenDrag and e.index==deck_finger:
		deck_slide+=e.relative.y
	return super(e)
