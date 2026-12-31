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
		5: return "Око  ·  Ещё %.1f с"%maxf(0.,12.-game.hold)
		6: return "Принять решение на площади"
	return game.objective()

static func courier(canvas:CanvasItem,at:Vector2,game,radar):
	var level:int=game.level()
	var exp:String="Опыт %d / %d"%[game.xp,level*100] if level<20 else "Опыт %d"%game.xp
	var style:=Vector2(383,105)
	G.panel(canvas,Rect2(at,style),false,18)
	G.text(canvas,at+Vector2(16,22),"Курьер  ·  Ур. %d"%level,184,18,T.PAPER)
	G.text(canvas,at+Vector2(200,22),exp,170,16,T.GOLD,true)
	var ready:float=1.-clampf(game.surge/1.4,0.,1.)
	var values:=[clampf(game.hp*.01,0.,1.),ready]
	for i in 2:
		var y:=54.+29*i
		var copy:String="Здоровье  %d"%roundi(game.hp) if i==0 else ("Рывок готов" if ready>=1. else "Рывок  %.1f с"%game.surge)
		G.text(canvas,at+Vector2(16,y),copy,147,16,T.PAPER)
		var b:=Rect2(at+Vector2(165,y-3),Vector2(196,6))
		canvas.draw_rect(b,Color("46494b"))
		b.size.x*=values[i]
		canvas.draw_rect(b,T.GOLD if i==0 else Color("b3c9d7"))
	var dest=game.goal()
	var pin:bool=radar!=null and radar.pin.is_finite()
	var distance:=""
	if pin: distance="Нет пути" if radar.route.is_empty() else "%d м"%roundi(preload("../atlas.gd").metres(radar.route))
	elif dest!=null: distance="%d м"%roundi(game.hero.position.distance_to(dest))
	var origin:=at+Vector2(0,112)
	G.panel(canvas,Rect2(origin,Vector2(383,54)))
	G.icon(canvas,"pin",origin+Vector2(23,27),25,T.GOLD)
	G.text(canvas,origin+Vector2(43,27),"Метка на карте" if pin else objective(game),247,16,T.PAPER)
	G.text(canvas,origin+Vector2(292,27),distance,86,16,T.GOLD,true)
