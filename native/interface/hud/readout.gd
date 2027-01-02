extends RefCounted
const T=preload("../theme/graphite.gd")
const G=preload("../../mobile/skin.gd")
static func objective(game)->String:
	match game.stage:
		0: return "Осмотреть спуск часов"
		1: return "Вернуть башню Откатом"
		2: return "Собор  ·  Кольца %d/5"%game.step
		3: return "Кузня  ·  Осталось стопоров %d"%game.boss_hp
		4: return "Сад  ·  Голоса %d/3"%game.step
		5: return ("Око  ·  Ещё %.1f с"%maxf(0.,12.-game.hold)).replace(".",",")
		6: return "Принять решение на площади"
	return game.objective()

static func courier(canvas:CanvasItem,at:Vector2,game,radar,width:=307.):
	var level:int=game.level()
	var exp:String="Опыт %d / %d"%[game.xp,level*100] if level<20 else "Опыт %d"%game.xp
	var ready:float=1.-clampf(game.surge/1.4,0.,1.)
	G.field_card(canvas,Rect2(at,Vector2(width,60)),5,true)
	G.text(canvas,at+Vector2(12,17),"Курьер · Ур. %d"%level,150,20,T.PAPER)
	G.text(canvas,at+Vector2(165,17),exp,width-170,17,Color("d9dfe2"))
	var values:=[clampf(game.hp*.01,0.,1.),ready]
	for i in 2:
		var b:=Rect2(at+Vector2(12,31+i*12),Vector2(width-24,6))
		canvas.draw_rect(b,Color("4e575c"))
		b.size.x*=values[i]
		canvas.draw_rect(b,Color("9fcf9b") if i==0 else T.GOLD)
	var dest=game.goal()
	var pin:bool=radar!=null and radar.pin.is_finite()
	var distance:=""
	if pin: distance="Нет пути" if radar.route.is_empty() else "%d м"%roundi(preload("../atlas.gd").metres(radar.route))
	elif dest!=null: distance="%d м"%roundi(game.hero.position.distance_to(dest))
	field_goal(canvas,at+Vector2(0,68),width,"Метка" if pin else "Сюжет", "Маршрут" if pin else objective(game),distance)

static func field_goal(canvas:CanvasItem,at:Vector2,width:float,title:String,goal:String,distance:String):
	G.field_card(canvas,Rect2(at,Vector2(width,58)),5,true)
	G.icon(canvas,"pin",at+Vector2(18,16),20,T.GOLD)
	var dw:=minf(width*.40,ThemeDB.fallback_font.get_string_size(distance,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+8) if not distance.is_empty() else 0.
	G.text(canvas,at+Vector2(32,17),title,width-46-dw,18,T.GOLD)
	if dw>0: G.text(canvas,at+Vector2(width-dw-9,17),distance,dw,17,T.GOLD,true)
	G.text(canvas,at+Vector2(12,42),goal,width-24,17,T.PAPER)
